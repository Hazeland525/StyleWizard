import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:firebase_ai/firebase_ai.dart' as ai;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Size;
import 'package:flutter/services.dart' show rootBundle;
import 'package:record/record.dart';

import '../data/preset_clothes.dart';
import '../data/user_profile.dart';
import '../models/app_models.dart';
import 'gemini_live_service.dart';

/// Describes one outfit variant produced by [AppProvider._generateSubsets].
typedef _LookSpec = ({
  List<({String assetPath, String label})> garments,
  String styleName,
  String vibe,
  List<String> outfitNames,
});

class AppProvider extends ChangeNotifier {
  // ── Camera ────────────────────────────────────────────────────────────────
  List<CameraDescription> _cameras = [];
  CameraController? _cameraController;
  bool _cameraInitialized = false;
  bool _isFrontCamera = true;

  // ── Gemini Live ───────────────────────────────────────────────────────────
  final _gemini = GeminiLiveService();
  LiveSessionState _sessionState = LiveSessionState.connecting;
  String _displayText = '';
  bool _geminiConnected = false;

  // ── Audio ─────────────────────────────────────────────────────────────────
  final _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _audioSub;
  bool _isStreaming = false;

  // Time-based echo suppression: after any AI turn completes, suppress mic
  // for 1.5 s so the phone speaker output isn't picked up by the microphone.
  DateTime _suppressMicUntil = DateTime.fromMillisecondsSinceEpoch(0);

  // ── Frame capture ─────────────────────────────────────────────────────────
  Timer? _frameTimer;
  Uint8List? _userSnapshot; // front-camera photo saved for virtual try-on

  // ── Detection ─────────────────────────────────────────────────────────────
  List<DetectedItem> _detectedItems = [];
  bool _isDetecting = false;

  // ── Freeze-frame (back camera "capture" mode) ──────────────────────────────
  Uint8List? _frozenFrame;     // snapshot shown instead of live feed when frozen
  bool _isFrozen = false;      // true while user is reviewing detected items
  Size? _frozenFrameSize;      // pixel dimensions of the frozen JPEG

  // ── Selection ─────────────────────────────────────────────────────────────
  // Persists across camera movements — keyed by label
  final Map<String, DetectedItem> _selectedByLabel = {};

  // ── OOTD / Closet ─────────────────────────────────────────────────────────
  final List<SavedLook> _savedLooks = [];
  final List<ClosetItem> _closetItems = [];

  // ── Virtual Try-On ────────────────────────────────────────────────────────
  List<Uint8List?> _generatedLooks = []; // one slot per look (null = generating/failed)
  List<String> _lookStyleNames = [];     // style name per look, e.g. "Rooftop Chic"
  List<List<String>> _lookOutfitNames = []; // item names per look
  bool _isGenerating = false;
  String? _outfitError;

  // ── Session context ────────────────────────────────────────────────────────
  String _occasion = ''; // what the user is dressing for

  // ── Getters ───────────────────────────────────────────────────────────────
  CameraController? get cameraController => _cameraController;
  bool get cameraInitialized => _cameraInitialized;
  bool get isFrontCamera => _isFrontCamera;
  LiveSessionState get sessionState => _sessionState;
  String get displayText => _displayText;
  bool get geminiConnected => _geminiConnected;
  List<DetectedItem> get detectedItems => _detectedItems;
  List<DetectedItem> get selectedItems => _selectedByLabel.values.toList();
  bool get hasSelectedItems => _selectedByLabel.isNotEmpty;
  List<SavedLook> get savedLooks => _savedLooks;
  List<ClosetItem> get closetItems => _closetItems;
  Uint8List? get userSnapshot => _userSnapshot;
  List<Uint8List?> get generatedLooks => _generatedLooks;
  List<String> get lookStyleNames => _lookStyleNames;
  List<List<String>> get lookOutfitNames => _lookOutfitNames;
  bool get hasAnyLook => _generatedLooks.any((l) => l != null);
  bool get isGenerating => _isGenerating;
  String? get outfitError => _outfitError;
  String get occasion => _occasion;
  bool get isDetecting => _isDetecting;
  bool get isStreaming => _isStreaming;
  Uint8List? get frozenFrame => _frozenFrame;
  bool get isFrozen => _isFrozen;
  Size? get frozenFrameSize => _frozenFrameSize;

  // ── Camera ────────────────────────────────────────────────────────────────

  Future<void> initCamera({bool frontCamera = true}) async {
    if (_cameras.isEmpty) {
      _cameras = await availableCameras();
    }
    await _initCameraController(frontCamera);
  }

  Future<void> flipCamera() async {
    await _initCameraController(!_isFrontCamera);
  }

  Future<void> switchToBack() async => _initCameraController(false);
  Future<void> switchToFront() async => _initCameraController(true);

  Future<void> _initCameraController(bool front) async {
    _frameTimer?.cancel();
    _frameTimer = null;

    final old = _cameraController;
    _cameraController = null;
    _cameraInitialized = false;
    notifyListeners();

    try {
      await old?.dispose();
    } catch (_) {}

    if (_cameras.isEmpty) {
      _cameras = await availableCameras();
    }
    if (_cameras.isEmpty) return;

    final direction = front ? CameraLensDirection.front : CameraLensDirection.back;
    final cam = _cameras.firstWhere(
      (c) => c.lensDirection == direction,
      orElse: () => _cameras.first,
    );

    final controller = CameraController(
      cam,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    try {
      await controller.initialize();
      _cameraController = controller;
      _isFrontCamera = front;
      _cameraInitialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Camera init error: $e');
      _cameraInitialized = false;
      notifyListeners();
    }
  }

  // ── Gemini Live Session ───────────────────────────────────────────────────

  Future<void> startLiveSession({String occasionHint = ''}) async {
    _occasion = occasionHint.trim();
    _sessionState = LiveSessionState.connecting;
    _displayText = '';
    notifyListeners();

    debugPrint('[Session] Connecting to Gemini Live...');
    final sw = Stopwatch()..start();
    await _gemini.connect(
      onText: _handleGeminiText,
      onError: _handleGeminiError,
    );
    debugPrint('[Session] Connect call finished in ${sw.elapsedMilliseconds}ms — connected: ${_gemini.isConnected}');

    if (_gemini.isConnected) {
      _geminiConnected = true;
      _sessionState = LiveSessionState.listening;
      notifyListeners();

      final greeting = occasionHint.isNotEmpty
          ? 'The user is going to: "$occasionHint". Greet them warmly as StyleWizard and ask one short clarifying question about their style preference.'
          : 'Greet the user warmly as StyleWizard. Ask them what occasion they\'re dressing for today.';
      debugPrint('[Session] Sending greeting (occasion: "${occasionHint.isEmpty ? "none" : occasionHint}")');
      await _gemini.sendText(greeting);
      debugPrint('[Session] Greeting sent — waiting for AI response (audio should arrive soon)');
      // Note: we do NOT start automatic frame capture here.
      // Continuous frames cause the native audio model to proactively
      // comment on everything it sees. Frames are only sent on-demand
      // in analyzeBackCameraFrame() for object detection.
    } else {
      debugPrint('[Session] ERROR: could not connect after ${sw.elapsedMilliseconds}ms');
    }
  }

  void _handleGeminiText(String text, bool turnComplete) {
    // Detect occasion from the AI's echoed-back transcript.
    // The model repeats what the user said ("A rooftop party sounds fun!"),
    // so scanning AI text for occasion keywords is reliable and happens
    // automatically in the first 1-2 turns of conversation.
    if (_occasion.isEmpty && turnComplete) {
      final lower = text.toLowerCase();
      // Ordered by specificity — first match wins
      const keywords = [
        'rooftop', 'night out', 'black tie',
        'wedding', 'gala', 'formal',
        'date night', 'romantic dinner', 'dinner',
        'brunch', 'lunch', 'café', 'cafe',
        'office', 'work', 'meeting', 'corporate',
        'beach', 'vacation', 'resort', 'tropical',
        'casual', 'weekend', 'errand',
        'party',
      ];
      for (final kw in keywords) {
        if (lower.contains(kw)) {
          _occasion = kw;
          debugPrint('[Session] Occasion detected from AI transcript: "$_occasion"');
          break;
        }
      }
    }

    // Extend echo suppression window: 1.5 s from NOW every time an AI turn
    // completes. This covers both turns with audio and silent "processing"
    // turns between speech bursts.
    _suppressMicUntil = DateTime.now().add(const Duration(milliseconds: 1500));

    _displayText = text;
    _sessionState =
        turnComplete ? LiveSessionState.listening : LiveSessionState.aiTalking;
    notifyListeners();
  }

  void _handleGeminiError(String error) {
    debugPrint('Gemini error: $error');
    _geminiConnected = false;
    _sessionState = LiveSessionState.connecting;
    notifyListeners();
  }

  Future<void> sendUserText(String text) async {
    if (!_gemini.isConnected || text.trim().isEmpty) return;
    _sessionState = LiveSessionState.probing;
    notifyListeners();
    await _gemini.sendText(text);
  }

  // ── Audio Streaming ───────────────────────────────────────────────────────

  Future<void> startAudioStream() async {
    if (_isStreaming) return;
    try {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        debugPrint('AppProvider: mic permission denied');
        return;
      }
      // Native audio model requires 16kHz PCM input (NOT 24kHz)
      // Output from model is 24kHz, but input must be 16kHz
      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      _isStreaming = true;
      _audioSub = stream.listen((bytes) {
        // Time-based echo gate: suppress mic for 1.5 s after every AI turn
        // so speaker output doesn't feed back into Gemini as user speech.
        if (bytes.isNotEmpty && DateTime.now().isAfter(_suppressMicUntil)) {
          _gemini.sendAudio(Uint8List.fromList(bytes));
        }
      });
      notifyListeners();
    } catch (e) {
      debugPrint('AppProvider: audio stream error: $e');
    }
  }

  Future<void> stopAudioStream() async {
    _audioSub?.cancel();
    _audioSub = null;
    try {
      await _recorder.stop();
    } catch (_) {}
    _isStreaming = false;
    notifyListeners();
  }

  // ── Frame Capture ─────────────────────────────────────────────────────────

  void _startFrameCapture() {
    _frameTimer?.cancel();
    _frameTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _captureAndSendFrame();
    });
  }

  Future<void> _captureAndSendFrame() async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized || !_gemini.isConnected) {
      return;
    }
    try {
      final file = await ctrl.takePicture();
      final bytes = Uint8List.fromList(await file.readAsBytes());
      if (_isFrontCamera) {
        _userSnapshot = bytes;
      }
      await _gemini.sendFrame(bytes);
    } catch (e) {
      debugPrint('Frame capture error: $e');
    }
  }

  // ── Freeze-frame + Object Detection ──────────────────────────────────────

  /// Captures the current back-camera frame, freezes the preview, then runs
  /// a SEPARATE non-live Gemini vision call for reliable JSON detection.
  /// The live audio session is NOT interrupted — AI continues to speak.
  Future<void> freezeAndDetect() async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized || _isDetecting || _isFrozen) {
      debugPrint('[Detect] freezeAndDetect skipped — cam=${ctrl != null}, init=${ctrl?.value.isInitialized}, detecting=$_isDetecting, frozen=$_isFrozen');
      return;
    }

    debugPrint('[Detect] ── Capture start ──────────────────────────────');
    final sw = Stopwatch()..start();
    _isDetecting = true;
    notifyListeners();

    try {
      final file = await ctrl.takePicture();
      final bytes = Uint8List.fromList(await file.readAsBytes());
      debugPrint('[Detect] Capture done (${bytes.length}B) in ${sw.elapsedMilliseconds}ms');

      // Decode the JPEG to get exact pixel dimensions (needed for coordinate mapping)
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final imageSize = Size(
        frame.image.width.toDouble(),
        frame.image.height.toDouble(),
      );
      frame.image.dispose();
      debugPrint('[Detect] Image decoded: ${imageSize.width.toInt()}×${imageSize.height.toInt()} in ${sw.elapsedMilliseconds}ms');

      // Freeze the UI
      _frozenFrame = bytes;
      _frozenFrameSize = imageSize;
      _isFrozen = true;
      _detectedItems = [];
      notifyListeners();

      // Run detection via a dedicated non-live vision model call
      // (does not touch the live session — AI keeps talking uninterrupted)
      debugPrint('[Detect] Sending to Gemini vision model...');
      await _detectWithVisionModel(bytes);
      debugPrint('[Detect] Detection complete — ${_detectedItems.length} items found in ${sw.elapsedMilliseconds}ms total');
    } catch (e) {
      debugPrint('[Detect] FreezeDetect error at ${sw.elapsedMilliseconds}ms: $e');
    } finally {
      _isDetecting = false;
      notifyListeners();
    }
  }

  /// Resizes a JPEG to a max-width of 480px before sending to the detection
  /// model.  Reduces token usage ~75%, cutting detection time from ~9s to ~4s.
  Future<(Uint8List bytes, String mimeType)> _resizeForDetection(Uint8List jpeg) async {
    try {
      const targetWidth = 480;
      final codec = await ui.instantiateImageCodec(jpeg, targetWidth: targetWidth);
      final frame = await codec.getNextFrame();
      final pngData = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      if (pngData != null) {
        final pngBytes = pngData.buffer.asUint8List();
        debugPrint('[Detect] Resized: ${jpeg.length}B → ${pngBytes.length}B (PNG)');
        return (pngBytes, 'image/png');
      }
    } catch (e) {
      debugPrint('[Detect] resize error, using original: $e');
    }
    return (jpeg, 'image/jpeg'); // fallback to original
  }

  /// Uses gemini-3.1-flash-lite-preview (non-live, non-streaming) to reliably
  /// return structured JSON bounding boxes from a frozen JPEG frame.
  Future<void> _detectWithVisionModel(Uint8List jpeg) async {
    // Retry up to 3 times with exponential backoff for transient 503 errors
    const maxAttempts = 3;
    final delays = [Duration(seconds: 1), Duration(seconds: 2), Duration(seconds: 4)];

    // Resize before sending to reduce token count and improve speed
    final (smallBytes, mimeType) = await _resizeForDetection(jpeg);

    final model = ai.FirebaseAI.vertexAI().generativeModel(
      model: 'gemini-2.5-flash',
    );

    final prompt = ai.Content.multi([
      ai.InlineDataPart(mimeType, smallBytes),
      ai.TextPart(
        'You are a precision clothing detector. Examine this image carefully.\n'
        'Identify ONLY clothing items, shoes, bags, and accessories that are '
        'CLEARLY and ACTUALLY visible — never invent or guess items.\n'
        'For each item, write a DETAILED label that includes:\n'
        '  - Color(s): exact shade (e.g. "navy blue", "cream white", "burgundy")\n'
        '  - Silhouette/style: (e.g. "A-line", "straight-leg", "oversized", "fitted")\n'
        '  - Length if relevant: (e.g. "midi", "cropped", "ankle-length")\n'
        '  - Type: (e.g. "skirt", "blazer", "sneakers", "tote bag")\n'
        'Example labels: "navy blue pleated midi skirt", '
        '"white oversized linen button-down shirt", "tan structured leather tote bag"\n'
        'Reply with ONLY a valid JSON array, no other text:\n'
        '[{"label":"detailed item description","box_2d":[y_min,x_min,y_max,x_max]}]\n'
        'Coordinates are integers normalized 0–1000.',
      ),
    ]);

    for (int attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        final response = await model.generateContent([prompt]);
        final text = response.text ?? '';
        debugPrint('Detection response (attempt ${attempt + 1}): $text');
        parseDetectionResponse(text);
        return; // success — stop retrying
      } catch (e) {
        final isTransient = e.toString().contains('503') ||
            e.toString().contains('UNAVAILABLE') ||
            e.toString().contains('500');

        if (isTransient && attempt < maxAttempts - 1) {
          debugPrint('Detection attempt ${attempt + 1} failed (transient) — retrying in ${delays[attempt].inSeconds}s');
          await Future.delayed(delays[attempt]);
        } else {
          debugPrint('Vision model detection error (attempt ${attempt + 1}): $e');
          return; // non-retryable or out of retries
        }
      }
    }
  }

  /// Unfreezes the camera and clears the detection overlay.
  void resumeCamera() {
    _frozenFrame = null;
    _frozenFrameSize = null;
    _isFrozen = false;
    _detectedItems = [];
    _isDetecting = false;
    notifyListeners();
  }

  /// Called by the receive loop when Gemini returns a detection response.
  ///
  /// Handles several known model output quirks:
  ///  - `"label": "label": "value"` — duplicated key (model hallucination)
  ///  - `box_2d` with >4 numbers — take first 4
  ///  - `box_2d` as nested array `[[y,x,y,x]]` — unwrap
  void parseDetectionResponse(String text) {
    // Pre-clean: remove duplicated "label": "label": pattern
    final cleaned = text.replaceAllMapped(
      RegExp(r'"label":\s*"label":\s*"([^"]*)"'),
      (m) => '"label": "${m[1]}"',
    );

    final jsonMatch = RegExp(r'\[.*\]', dotAll: true).firstMatch(cleaned);
    if (jsonMatch == null) {
      debugPrint('[Detect] No JSON array found in response');
      return;
    }

    try {
      final List<dynamic> raw = jsonDecode(jsonMatch.group(0)!);
      final items = <DetectedItem>[];

      for (int i = 0; i < raw.length; i++) {
        try {
          final map = raw[i] as Map<String, dynamic>;
          final label = (map['label'] as String? ?? '').trim();
          if (label.isEmpty) continue;

          final rawBox = map['box_2d'];
          if (rawBox == null) continue;

          // Flatten: handle [[y,x,y,x]] (nested) or [y,x,y,x,extra...] (flat/extra)
          final List<num> flatBox;
          if (rawBox is List && rawBox.isNotEmpty && rawBox[0] is List) {
            flatBox = (rawBox[0] as List).whereType<num>().toList();
          } else if (rawBox is List) {
            flatBox = rawBox.whereType<num>().toList();
          } else {
            continue;
          }

          if (flatBox.length < 4) continue;

          items.add(DetectedItem(
            id: '${label}_$i',
            label: label,
            yMin: flatBox[0].toDouble(),
            xMin: flatBox[1].toDouble(),
            yMax: flatBox[2].toDouble(),
            xMax: flatBox[3].toDouble(), // ignore extra numbers
          ));
        } catch (itemErr) {
          debugPrint('[Detect] Skipping item $i: $itemErr');
        }
      }

      debugPrint('[Detect] Parsed ${items.length} items from response');
      _detectedItems = items;
      notifyListeners();
    } catch (e) {
      debugPrint('Bounding box parse error: $e / text: $text');
    }
  }

  // ── Preset matching ───────────────────────────────────────────────────────

  /// Finds the closest preset item for a given detected label using keyword
  /// overlap. Fast, synchronous — no extra API call needed.
  PresetItem? _matchToPreset(String detectedLabel) {
    if (presetClothes.isEmpty) return null;
    final lower = detectedLabel.toLowerCase();

    // Score each preset by how many of its tags appear in the detected label
    PresetItem? best;
    int bestScore = 0;

    for (final preset in presetClothes) {
      int score = 0;
      for (final tag in preset.tags) {
        if (lower.contains(tag)) score++;
      }
      // Also reward color and category matches
      for (final color in preset.colors) {
        if (lower.contains(color)) score += 2;
      }
      if (lower.contains(preset.category)) score += 2;

      if (score > bestScore) {
        bestScore = score;
        best = preset;
      }
    }

    // Require at least one keyword match to avoid spurious matches
    return bestScore > 0 ? best : null;
  }

  // ── Selection ─────────────────────────────────────────────────────────────

  void toggleItem(DetectedItem item) {
    if (_selectedByLabel.containsKey(item.label)) {
      _selectedByLabel.remove(item.label);
      // Remove from closet too
      _closetItems.removeWhere((c) => c.id == item.id);
    } else {
      _selectedByLabel[item.label] = item;
      // Match to preset and add to closet (with full preset metadata)
      if (!_closetItems.any((c) => c.id == item.id)) {
        final preset = _matchToPreset(item.label);
        _closetItems.add(ClosetItem(
          id: item.id,
          label: item.label,
          addedAt: DateTime.now(),
          presetAssetPath: preset?.assetPath,
          presetName: preset?.name,
          category: preset?.category,
          colors: preset?.colors ?? [],
          matchingSetId: preset?.matchingSetId,
        ));
      }
    }

    // Update isSelected flag on _detectedItems list
    _detectedItems = _detectedItems
        .map((i) => i.label == item.label
            ? i.copyWith(isSelected: _selectedByLabel.containsKey(i.label))
            : i)
        .toList();

    notifyListeners();
  }

  void clearSelection() {
    _selectedByLabel.clear();
    _detectedItems =
        _detectedItems.map((i) => i.copyWith(isSelected: false)).toList();
    notifyListeners();
  }

  // ── Mix & Match Rules Engine ──────────────────────────────────────────────

  /// Result of running all Mix & Match rules on the current selection.
  ({
    List<ClosetItem> items,   // conflict-resolved, priority-ordered items
    bool hasMatchingSet,       // true if any items share a matchingSetId
    String? completenessError, // non-null if no base item exists
    String? colorWarning,      // non-null if colors clash
  }) applyMixMatchRules() {
    // Grab selected closet items in selection order
    final selected = _closetItems
        .where((c) => _selectedByLabel.containsKey(c.label))
        .toList();

    // ── Rule 1: one item per category (keep last selected; preserve matching sets)
    // Shoes, bags, and accessories are exempt — all selected items pass through
    // so _generateSubsets can rotate them across looks.
    const multiSelectCategories = {'shoes', 'bag', 'accessory'};

    final Map<String, ClosetItem> byCategory = {};
    final resolved = <ClosetItem>[];

    for (final item in selected) {
      final cat = item.category ?? 'misc';

      // Items in a matching set always survive conflict resolution
      if (item.matchingSetId != null) {
        resolved.add(item);
        continue;
      }

      // Shoes/bags/accessories: allow multiples for look rotation
      if (multiSelectCategories.contains(cat)) {
        resolved.add(item);
        continue;
      }

      // All other categories: last selected wins
      byCategory[cat] = item;
    }
    // Add non-set, non-multi items (deduplicated by category, last wins)
    resolved.addAll(byCategory.values);

    // ── Rule 3: detect matching sets
    final setIds = resolved
        .where((i) => i.matchingSetId != null)
        .map((i) => i.matchingSetId!)
        .toSet();
    final hasMatchingSet = setIds.isNotEmpty;

    // ── Rule 4: sort into layering order
    const _layerOrder = ['dress', 'top', 'skirt', 'pants', 'outerwear', 'shoes', 'bag', 'misc'];
    resolved.sort((a, b) {
      final ai = _layerOrder.indexOf(a.category ?? 'misc');
      final bi = _layerOrder.indexOf(b.category ?? 'misc');
      return (ai == -1 ? 99 : ai).compareTo(bi == -1 ? 99 : bi);
    });

    // ── Rule 2: outfit completeness check
    final categories = resolved.map((i) => i.category ?? '').toSet();
    final hasBase = categories.contains('dress') ||
        categories.contains('top') ||
        categories.contains('skirt') ||
        categories.contains('pants');
    final completenessError = hasBase
        ? null
        : 'Add a top, dress, or skirt to complete your look!';

    // ── Rule 6: color harmony check
    final colorWarning = _checkColorHarmony(resolved);

    return (
      items: resolved,
      hasMatchingSet: hasMatchingSet,
      completenessError: completenessError,
      colorWarning: colorWarning,
    );
  }

  /// Returns a warning string if the selected item colors clash, or null if ok.
  String? _checkColorHarmony(List<ClosetItem> items) {
    // Collect all non-neutral colors across selected items
    const neutrals = {'black', 'white', 'cream', 'beige', 'grey', 'gray',
        'ivory', 'off-white', 'charcoal', 'nude', 'tan', 'camel'};
    const boldPatterns = {'plaid', 'floral', 'stripe', 'striped', 'checkered',
        'animal print', 'leopard', 'zebra', 'geometric'};

    final nonNeutralColors = <String>{};
    final patterns = <String>{};

    for (final item in items) {
      for (final color in item.colors) {
        if (!neutrals.contains(color.toLowerCase())) {
          nonNeutralColors.add(color.toLowerCase());
        }
      }
      // Check tags from matching preset for pattern keywords
      final preset = presetClothes.firstWhere(
        (p) => p.assetPath == item.presetAssetPath,
        orElse: () => PresetItem(
          id: '', name: '', category: '', colors: [], tags: [], assetPath: ''),
      );
      for (final tag in preset.tags) {
        if (boldPatterns.contains(tag.toLowerCase())) patterns.add(tag);
      }
    }

    // Rule 6a: more than 3 distinct non-neutral colors
    if (nonNeutralColors.length > 3) {
      return 'Bold color mix! For a more cohesive look, swap one item for something in a neutral tone.';
    }
    // Rule 6b: two or more bold patterns
    if (patterns.length >= 2) {
      return "That's a bold pattern mix! Try keeping one statement piece and pairing with a solid.";
    }

    return null; // all good
  }

  // ── Virtual Try-On ────────────────────────────────────────────────────────

  /// Maps the current occasion to a photographic scene/background description.
  String _occasionBackground() {
    final occ = _occasion.toLowerCase();
    if (['rooftop', 'party', 'night out', 'bar'].any(occ.contains)) {
      return 'rooftop terrace at night with warm string lights, blurred city skyline';
    }
    if (['brunch', 'lunch', 'daytime', 'café', 'cafe'].any(occ.contains)) {
      return 'sunlit outdoor café terrace, soft natural light, greenery in background';
    }
    if (['office', 'work', 'meeting', 'corporate'].any(occ.contains)) {
      return 'modern minimalist office lobby, floor-to-ceiling windows, neutral tones';
    }
    if (['date', 'dinner', 'romantic', 'restaurant'].any(occ.contains)) {
      return 'candlelit upscale restaurant, warm amber lighting, elegant interior';
    }
    if (['wedding', 'formal', 'gala', 'black tie'].any(occ.contains)) {
      return 'grand ballroom with floral centrepieces and soft chandelier light';
    }
    if (['beach', 'vacation', 'resort', 'tropical'].any(occ.contains)) {
      return 'tropical beach, turquoise water, golden hour sunlight';
    }
    if (['casual', 'weekend', 'errand', 'street'].any(occ.contains)) {
      return 'stylish urban street, dappled sunlight, soft bokeh background';
    }
    return 'elegant neutral studio with soft diffused light';
  }

  // ── Look subset generation ─────────────────────────────────────────────────

  /// Returns up to 3 distinct look specs built from [items].
  ///
  /// Varies by:
  ///  • Rotating tops/bottoms/shoes/bags across looks
  ///  • Omitting outerwear from look 0, adding it to looks 1+
  ///  • Alternating dress vs top+bottom when both are available
  ///
  /// Duplicate combinations (same garment asset set) are removed.
  List<_LookSpec> _generateSubsets(List<ClosetItem> items) {
    final byCategory = <String, List<ClosetItem>>{};
    for (final item in items) {
      final cat = (item.category ?? 'misc').toLowerCase();
      byCategory.putIfAbsent(cat, () => []).add(item);
    }

    final stylePairs = _occasionStylePairs();
    final specs = <_LookSpec>[];

    for (int i = 0; i < 3; i++) {
      final picked = <ClosetItem>[];

      // Base: dress XOR (top + bottom) — alternate when both are available
      final dresses = byCategory['dress'] ?? [];
      final tops = byCategory['top'] ?? [];
      final skirts = byCategory['skirt'] ?? [];
      final pants = byCategory['pants'] ?? [];
      final bottoms = [...skirts, ...pants];

      if (dresses.isNotEmpty && tops.isNotEmpty) {
        // Even-indexed looks: top + bottom; odd: dress
        if (i.isEven) {
          picked.add(tops[(i ~/ 2) % tops.length]);
          if (bottoms.isNotEmpty) picked.add(bottoms[(i ~/ 2) % bottoms.length]);
        } else {
          picked.add(dresses[((i - 1) ~/ 2) % dresses.length]);
        }
      } else if (dresses.isNotEmpty) {
        picked.add(dresses[i % dresses.length]);
      } else {
        if (tops.isNotEmpty) picked.add(tops[i % tops.length]);
        if (bottoms.isNotEmpty) picked.add(bottoms[i % bottoms.length]);
      }

      if (picked.isEmpty) continue; // no base item — skip this look

      // Outerwear: skip for look 0 (fresh/light), add for looks 1+
      final outerwear = byCategory['outerwear'] ?? [];
      if (i > 0 && outerwear.isNotEmpty) {
        picked.add(outerwear[i % outerwear.length]);
      }

      // Rotate shoes
      final shoes = byCategory['shoes'] ?? [];
      if (shoes.isNotEmpty) picked.add(shoes[i % shoes.length]);

      // Rotate bags
      final bags = byCategory['bag'] ?? [];
      if (bags.isNotEmpty) picked.add(bags[i % bags.length]);

      // Always include all accessories
      for (final item in byCategory['accessory'] ?? []) {
        picked.add(item);
      }

      final garments = picked
          .where((item) => item.presetAssetPath != null)
          .take(4)
          .map((item) => (assetPath: item.presetAssetPath!, label: item.presetName ?? item.label))
          .toList();

      final styleP = stylePairs[i % stylePairs.length];
      specs.add((
        garments: garments,
        styleName: styleP.name,
        vibe: styleP.vibe,
        outfitNames: picked.map((item) => item.presetName ?? item.label).toList(),
      ));
    }

    // Deduplicate: remove looks with identical garment asset sets
    final seen = <String>{};
    return specs.where((spec) {
      final key = (spec.garments.map((g) => g.assetPath).toList()..sort()).join('|');
      return seen.add(key);
    }).toList();
  }

  /// Returns 3 (name, vibe) pairs tailored to the current [_occasion].
  List<({String name, String vibe})> _occasionStylePairs() {
    final occ = _occasion.toLowerCase();
    if (['rooftop', 'party', 'night', 'bar', 'club'].any(occ.contains)) {
      return [
        (name: 'Rooftop Chic', vibe: 'chic and elevated for a stylish night out'),
        (name: 'Evening Edge', vibe: 'edgy and sophisticated, fashion-forward evening'),
        (name: 'Cocktail Ready', vibe: 'refined and glamorous, polished and feminine'),
      ];
    }
    if (['office', 'work', 'meeting', 'corporate', 'interview'].any(occ.contains)) {
      return [
        (name: 'Power Look', vibe: 'professional and authoritative, boardroom-ready'),
        (name: 'Smart Casual', vibe: 'approachable and creative, smart-casual professional'),
        (name: 'After-Hours', vibe: 'transitional from office to evening, versatile and polished'),
      ];
    }
    if (['brunch', 'lunch', 'cafe', 'café', 'coffee', 'daytime'].any(occ.contains)) {
      return [
        (name: 'Daytime Chic', vibe: 'effortlessly chic and fresh, relaxed elegance'),
        (name: 'Weekend Edit', vibe: 'casual and stylish, comfortable and put-together'),
        (name: 'Sunny Afternoon', vibe: 'light and breezy, feminine and relaxed'),
      ];
    }
    if (['date', 'dinner', 'romantic', 'restaurant'].any(occ.contains)) {
      return [
        (name: 'Date Night', vibe: 'elegant and romantic, sophisticated and feminine'),
        (name: 'Dinner Chic', vibe: 'refined and polished, understated glamour'),
        (name: 'Effortless Glam', vibe: 'effortlessly glamorous, confident and captivating'),
      ];
    }
    return [
      (name: 'Style Edit 1', vibe: 'chic and put-together, effortlessly stylish'),
      (name: 'Style Edit 2', vibe: 'elevated casual, relaxed but polished'),
      (name: 'Style Edit 3', vibe: 'bold and fashion-forward, statement-making'),
    ];
  }

  // ── Nano Banana ────────────────────────────────────────────────────────────

  /// Generates a virtual try-on using Gemini Nano Banana image generation.
  ///
  /// Sends the user's full-body photo plus all selected garment photos in a
  /// single multi-part request to `gemini-3.1-flash-image-preview`
  /// (Google AI backend) which understands image inputs and returns a
  /// photorealistic image of the person wearing the outfit.
  ///
  /// Returns the result image bytes, or null if the call failed.
  Future<Uint8List?> _generateWithNanoBanana({
    required Uint8List userBytes,
    required Uint8List? faceBytes,
    required List<({String assetPath, String label})> garmentItems,
    required String background,
    required String vibe,
    required Stopwatch sw,
  }) async {
    try {
      debugPrint('[TryOn] Nano Banana at ${sw.elapsedMilliseconds}ms — ${garmentItems.length} garments...');

      final model = ai.FirebaseAI.googleAI().generativeModel(
        model: 'gemini-3.1-flash-image-preview',
        generationConfig: ai.GenerationConfig(
          responseModalities: [ai.ResponseModalities.text, ai.ResponseModalities.image],
        ),
      );

      // Image 1: full-body (original JPEG — no resize, more pixels = better identity),
      // Image 2: face close-up, Images 3+: garments
      final parts = <ai.Part>[
        ai.InlineDataPart('image/jpeg', userBytes), // Image 1
      ];
      if (faceBytes != null) {
        parts.add(ai.InlineDataPart('image/jpeg', faceBytes)); // Image 2
      }

      final garmentDescriptions = <String>[];
      int imgIdx = faceBytes != null ? 3 : 2;
      for (final g in garmentItems) {
        try {
          final bd = await rootBundle.load(g.assetPath);
          parts.add(ai.InlineDataPart('image/jpeg', bd.buffer.asUint8List()));
          garmentDescriptions.add('Image $imgIdx (${g.label})');
          imgIdx++;
        } catch (e) {
          debugPrint('[TryOn] Failed to load garment ${g.assetPath}: $e');
        }
      }

      final appearance = UserProfile.toPromptString();
      final faceRef = faceBytes != null
          ? 'Image 2 is a close-up of the same person\'s face — use it as the definitive reference for skin tone, facial features, and hair. '
          : '';
      final garmentRef = garmentDescriptions.join(', ');
      parts.add(ai.TextPart(
        'Image 1 shows the full body of the person to dress. '
        '$faceRef'
        '${garmentRef.isNotEmpty ? "$garmentRef are the clothing items to wear." : ""} '
        'Create a photorealistic full-body fashion photograph of the EXACT same person '
        'from Image 1 wearing ALL the clothing items shown. '
        'CRITICAL identity rules — do NOT change any of these: '
        '$appearance '
        'The skin tone, facial features, hair colour and texture MUST be identical to Image 1${faceBytes != null ? " and Image 2" : ""}. '
        'Vibe: $vibe. '
        'Setting: $background. '
        'Full body visible, professional fashion editorial photography, '
        'sharp focus, magazine quality. Output an image.',
      ));

      final response = await model
          .generateContent([ai.Content.multi(parts)])
          .timeout(const Duration(seconds: 45), onTimeout: () {
        throw TimeoutException('Nano Banana timed out after 45s');
      });
      debugPrint('[TryOn] Nano Banana responded at ${sw.elapsedMilliseconds}ms');

      final imageParts = response.inlineDataParts;
      if (imageParts.isNotEmpty) {
        final bytes = imageParts.first.bytes;
        debugPrint('[TryOn] Nano Banana image: ${bytes.length}B');
        return bytes;
      }
      debugPrint('[TryOn] Nano Banana: no image in response (model returned text only)');
    } catch (e) {
      debugPrint('[TryOn] Nano Banana error: $e');
    }
    return null;
  }

  /// Generates 2–3 virtual try-on looks sequentially.
  ///
  /// Each look is a distinct outfit combination built from the selected items
  /// (different top/bottom/shoes rotation, outerwear added for look 2+).
  /// Looks are stored in [_generatedLooks] and [notifyListeners] is called
  /// after each look so the UI can display results as they arrive.
  Future<String?> generateTryOn() async {
    _outfitError = null;
    _isGenerating = true;
    _generatedLooks = [];
    _lookStyleNames = [];
    _lookOutfitNames = [];
    notifyListeners();

    final sw = Stopwatch()..start();
    debugPrint('[TryOn] ── Generate start ─────────────────────────────');

    try {
      // ── Run rules engine ────────────────────────────────────────────────
      final rules = applyMixMatchRules();
      debugPrint('[TryOn] Rules applied — items: ${rules.items.length}, error: ${rules.completenessError}');

      if (rules.completenessError != null) {
        _outfitError = rules.completenessError;
        _isGenerating = false;
        notifyListeners();
        return _outfitError;
      }

      final finalItems = rules.items;
      final background = _occasionBackground();

      // ── Build look subsets ───────────────────────────────────────────────
      final subsets = _generateSubsets(finalItems);
      debugPrint('[TryOn] ${subsets.length} looks: ${subsets.map((s) => s.styleName).join(', ')}');

      // Pre-allocate slots so UI can render page count and style names
      _generatedLooks = List<Uint8List?>.generate(subsets.length, (_) => null);
      _lookStyleNames = subsets.map((s) => s.styleName).toList();
      _lookOutfitNames = subsets.map((s) => List<String>.from(s.outfitNames)).toList();
      notifyListeners();

      // ── Load reference photos once (shared across all looks) ────────────
      debugPrint('[TryOn] Loading user reference photos...');
      final userBD = await rootBundle.load(UserProfile.fullBodyAsset);
      final userBytes = userBD.buffer.asUint8List();

      Uint8List? faceBytes;
      try {
        final faceBD = await rootBundle.load(UserProfile.faceAsset);
        faceBytes = faceBD.buffer.asUint8List();
        debugPrint('[TryOn] Face reference: ${faceBytes.length}B');
      } catch (e) {
        debugPrint('[TryOn] Face reference not found: $e');
      }

      // ── Generate looks sequentially ──────────────────────────────────────
      for (int i = 0; i < subsets.length; i++) {
        final subset = subsets[i];
        debugPrint('[TryOn] Look ${i + 1}/${subsets.length}: ${subset.styleName} (${subset.garments.length} garments)');

        final result = await _generateWithNanoBanana(
          userBytes: userBytes,
          faceBytes: faceBytes,
          garmentItems: subset.garments,
          background: background,
          vibe: subset.vibe,
          sw: sw,
        );

        _generatedLooks[i] = result;
        notifyListeners(); // show this look immediately as it arrives
        debugPrint('[TryOn] Look ${i + 1} ${result != null ? "✓ ${result.length}B" : "✗ no image"} at ${sw.elapsedMilliseconds}ms');
      }

      // ── AI commentary for the primary look ──────────────────────────────
      final occasionCtx = _occasion.isNotEmpty
          ? 'The user is dressing for: "$_occasion".'
          : 'No specific occasion was given.';
      final setNote = rules.hasMatchingSet ? 'Some items form a coordinated matching set.' : '';
      final harmonyNote = rules.colorWarning != null ? 'Color note: ${rules.colorWarning}' : '';
      final primaryOutfit = subsets.first.outfitNames.join(', ');
      final extraLooks = subsets.length > 1
          ? 'Also generated: ${subsets.skip(1).map((s) => "${s.styleName} (${s.outfitNames.join(", ")})").join("; ")}.'
          : '';

      await _gemini.sendText(
        'You just generated ${subsets.length} virtual try-on look${subsets.length > 1 ? "s" : ""} for the user. '
        '$occasionCtx '
        'Main look: $primaryOutfit — styled as "${subsets.first.styleName}". '
        '$extraLooks $setNote $harmonyNote '
        'In 3-4 sentences: introduce the styles, explain why the pieces work, give one tip, rate occasion fit. Warm and specific.',
      );

      debugPrint('[TryOn] ── Done in ${sw.elapsedMilliseconds}ms ──');
      return null;
    } catch (e) {
      debugPrint('[TryOn] ERROR at ${sw.elapsedMilliseconds}ms: $e');
      _outfitError = 'Generation failed — please try again.';
      return _outfitError;
    } finally {
      _isGenerating = false;
      notifyListeners();
    }
  }

  /// Saves the look at [lookIndex] to the OOTD gallery.
  void saveCurrentLook({
    required int lookIndex,
    required String eventName,
  }) {
    final image = lookIndex < _generatedLooks.length ? _generatedLooks[lookIndex] : null;
    final styleName = lookIndex < _lookStyleNames.length ? _lookStyleNames[lookIndex] : 'My Look';
    _savedLooks.insert(
      0,
      SavedLook(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        generatedImage: image,
        savedAt: DateTime.now(),
        eventName: eventName,
        styleDescription: styleName,
      ),
    );
    notifyListeners();
  }

  // ── Cleanup ───────────────────────────────────────────────────────────────

  Future<void> endSession() async {
    _frameTimer?.cancel();
    _frameTimer = null;
    await stopAudioStream();
    await _gemini.disconnect();
    _geminiConnected = false;
    _sessionState = LiveSessionState.connecting;
    _displayText = '';
    notifyListeners();
  }

  @override
  void dispose() {
    _frameTimer?.cancel();
    _gemini.disconnect();
    _cameraController?.dispose();
    _recorder.dispose();
    super.dispose();
  }
}
