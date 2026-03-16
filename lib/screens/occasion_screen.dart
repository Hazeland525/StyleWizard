import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart' as firebase_ai;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/style_session.dart';
import '../services/audio_service.dart';
import '../services/session_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_mic_button.dart';
import '../widgets/gold_button.dart';
import '../widgets/step_indicator.dart';
import 'closet_screen.dart';

class OccasionScreen extends StatefulWidget {
  const OccasionScreen({super.key});

  @override
  State<OccasionScreen> createState() => _OccasionScreenState();
}

class _OccasionScreenState extends State<OccasionScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;
  late final Animation<double> _fadeIn;
  late final AudioService _audioService;
  late final TextEditingController _textController;

  String? _transcription;
  bool _isTranscribing = false;
  bool _useTextInput = false;

  final List<String> _examplePrompts = [
    'First date at a rooftop bar, casual but impressive',
    'Wedding guest, garden ceremony, summer afternoon',
    'Board meeting, need to project authority and style',
    'Art gallery opening, downtown, creative crowd',
  ];

  @override
  void initState() {
    super.initState();
    _audioService = AudioService();
    _textController = TextEditingController();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeIn = CurvedAnimation(parent: _entryController, curve: Curves.easeOut);
    _entryController.forward();
  }

  @override
  void dispose() {
    _entryController.dispose();
    _audioService.dispose();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _toggleRecording() async {
    if (_audioService.isRecording) {
      await _stopAndTranscribe();
    } else {
      _transcription = null;
      await _audioService.startRecording();
    }
    setState(() {});
  }

  Future<void> _stopAndTranscribe() async {
    final path = await _audioService.stopRecording();
    if (path == null) return;

    setState(() => _isTranscribing = true);

    try {
      final audioBytes = await _audioService.getAudioBytes();
      if (audioBytes != null && audioBytes.isNotEmpty) {
        final result = await _transcribeWithGemini(audioBytes);
        setState(() {
          _transcription = result;
          _isTranscribing = false;
        });
        return;
      }
    } catch (e) {
      debugPrint('OccasionScreen: transcription error: $e');
    }

    // Fallback: prompt the user to type their description
    setState(() {
      _isTranscribing = false;
      _useTextInput = true;
    });
  }

  Future<String> _transcribeWithGemini(Uint8List audioBytes) async {
    final model = firebase_ai.FirebaseAI.googleAI().generativeModel(
      model: 'gemini-2.5-flash',
    );

    final base64Audio = base64Encode(audioBytes);
    final content = firebase_ai.Content.multi([
      firebase_ai.InlineDataPart('audio/wav', base64Decode(base64Audio)),
      firebase_ai.TextPart(
        'Transcribe the audio VERBATIM, word for word exactly as spoken. '
        'Do not paraphrase, summarize, correct, or add anything. '
        'Return only the raw spoken words.',
      ),
    ]);

    final response = await model.generateContent([content]);
    final text = response.text?.trim() ?? '';
    debugPrint('OccasionScreen: raw transcription = "$text"');
    return text;
  }

  void _applyExamplePrompt(String prompt) {
    setState(() {
      _transcription = prompt;
      _useTextInput = false;
    });
  }

  void _applyTextInput() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _transcription = text;
      _useTextInput = false;
    });
  }

  Future<void> _continue() async {
    final provider = context.read<SessionProvider>();
    provider.setOccasion(OccasionModel(
      transcription: _transcription ?? '',
      audioPath: _audioService.recordingPath ?? '',
      recordedAt: DateTime.now(),
    ));

    if (!context.mounted) return;
    Navigator.of(context).push(_slideRoute(const ClosetScreen()));
  }

  bool get _canContinue =>
      _transcription != null && !_isTranscribing && !_audioService.isRecording;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _audioService,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: FadeTransition(
              opacity: _fadeIn,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 24),
                    ScreenHeader(
                      title: 'What\'s the\nOccasion?',
                      subtitle:
                          'Describe where you\'re going and the vibe you\'re after. '
                          'Tap the mic or type below.',
                      currentStep: 1,
                      totalSteps: 4,
                      onBack: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(height: 40),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            _RecordingCard(
                              audioService: _audioService,
                              transcription: _transcription,
                              isTranscribing: _isTranscribing,
                              onToggleRecording: _toggleRecording,
                            ),
                            if (_useTextInput) ...[
                              const SizedBox(height: 24),
                              _TextInputCard(
                                controller: _textController,
                                onConfirm: _applyTextInput,
                              ),
                            ],
                            if (!_audioService.hasRecording &&
                                _transcription == null &&
                                !_useTextInput) ...[
                              const SizedBox(height: 32),
                              _ExamplePrompts(
                                prompts: _examplePrompts,
                                onSelect: _applyExamplePrompt,
                              ),
                              const SizedBox(height: 16),
                              _TypeInsteadButton(
                                onTap: () => setState(() => _useTextInput = true),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    GoldButton(
                      label: 'Show My Wardrobe',
                      icon: Icons.arrow_forward_rounded,
                      onPressed: _canContinue ? _continue : null,
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Recording card
// ---------------------------------------------------------------------------

class _RecordingCard extends StatelessWidget {
  final AudioService audioService;
  final String? transcription;
  final bool isTranscribing;
  final VoidCallback onToggleRecording;

  const _RecordingCard({
    required this.audioService,
    required this.transcription,
    required this.isTranscribing,
    required this.onToggleRecording,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: audioService.isRecording
              ? AppColors.error.withOpacity(0.4)
              : AppColors.border,
          width: audioService.isRecording ? 1 : 0.5,
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          AnimatedMicButton(
            isRecording: audioService.isRecording,
            onTap: onToggleRecording,
            size: 88,
          ),
          const SizedBox(height: 24),
          if (audioService.isRecording) ...[
            RecordingIndicator(duration: audioService.formattedDuration),
            const SizedBox(height: 8),
            Text(
              'Tap to stop recording',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ] else if (isTranscribing) ...[
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.gold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Transcribing...',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppColors.gold),
            ),
          ] else if (transcription != null) ...[
            _TranscriptionResult(text: transcription!),
          ] else ...[
            Text(
              'Tap to describe your occasion',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Hold for as long as you need',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Text input card (shown when recording fails or user prefers typing)
// ---------------------------------------------------------------------------

class _TextInputCard extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onConfirm;

  const _TextInputCard({required this.controller, required this.onConfirm});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gold.withOpacity(0.3), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DESCRIBE YOUR OCCASION',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textPrimary,
                ),
            maxLines: 3,
            decoration: InputDecoration(
              hintText:
                  'e.g. First date at a rooftop bar, casual but impressive…',
              hintStyle: Theme.of(context).textTheme.bodySmall,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: AppColors.border, width: 0.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: AppColors.border, width: 0.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: AppColors.gold, width: 1),
              ),
              filled: true,
              fillColor: AppColors.background,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onConfirm,
              child: Text(
                'Use This Description →',
                style: TextStyle(color: AppColors.gold, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Transcription result
// ---------------------------------------------------------------------------

class _TranscriptionResult extends StatelessWidget {
  final String text;

  const _TranscriptionResult({required this.text});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(width: 32, height: 1, color: AppColors.goldDark),
        const SizedBox(height: 16),
        Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontStyle: FontStyle.italic,
                color: AppColors.textPrimary,
                height: 1.6,
              ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_rounded, color: AppColors.success, size: 16),
            const SizedBox(width: 6),
            Text(
              'Got it. Ready when you are.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.success),
            ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Example prompts
// ---------------------------------------------------------------------------

class _ExamplePrompts extends StatelessWidget {
  final List<String> prompts;
  final ValueChanged<String> onSelect;

  const _ExamplePrompts({required this.prompts, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('INSPIRATION', style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 12),
        ...prompts.map(
          (prompt) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GestureDetector(
              onTap: () => onSelect(prompt),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border, width: 0.5),
                ),
                child: Text(
                  '"$prompt"',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                        color: AppColors.textSecondary,
                      ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// "Type instead" button
// ---------------------------------------------------------------------------

class _TypeInsteadButton extends StatelessWidget {
  final VoidCallback onTap;

  const _TypeInsteadButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.keyboard_alt_outlined,
              size: 14, color: AppColors.textMuted),
          const SizedBox(width: 6),
          Text(
            'Prefer to type?',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Route helper
// ---------------------------------------------------------------------------

PageRoute _slideRoute(Widget page) {
  return PageRouteBuilder(
    pageBuilder: (_, animation, __) => page,
    transitionDuration: const Duration(milliseconds: 450),
    reverseTransitionDuration: const Duration(milliseconds: 350),
    transitionsBuilder: (_, animation, __, child) {
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
        child: child,
      );
    },
  );
}
