import 'dart:math' show max;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../services/app_provider.dart';
import '../services/audio_session_service.dart';
import '../theme/app_theme.dart';
import 'virtual_tryon_screen.dart';

class BackCameraScreen extends StatefulWidget {
  const BackCameraScreen({super.key});

  @override
  State<BackCameraScreen> createState() => _BackCameraScreenState();
}

class _BackCameraScreenState extends State<BackCameraScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initBack());
  }

  Future<void> _initBack() async {
    // Enable iOS hardware AEC before opening the mic so Gemini can't
    // hear its own speaker output and reply to itself.
    await AudioSessionService.configureForVoiceProcessing();
    final provider = context.read<AppProvider>();
    await provider.switchToBack();
    await provider.startAudioStream();
    // No initial message — avoids hallucination when no frame has been sent.
    // User can speak to the AI or tap the camera button to scan items.
  }

  Future<void> _goBack() async {
    final provider = context.read<AppProvider>();
    provider.resumeCamera();
    await provider.stopAudioStream();
    // Restore plain playback mode now that the live session is ending.
    await AudioSessionService.configureForPlayback();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _goToTryOn() {
    final provider = context.read<AppProvider>();

    // Rule 2: completeness check before navigating
    final rules = provider.applyMixMatchRules();
    if (rules.completenessError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            rules.completenessError!,
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.orange.shade800,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.only(bottom: 110, left: 24, right: 24),
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }

    // Go directly — no color-warning popup
    _navigateToTryOn();
  }

  void _navigateToTryOn() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const VirtualTryOnScreen(),
        transitionDuration: const Duration(milliseconds: 400),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Consumer<AppProvider>(
        builder: (context, provider, _) {
          return Stack(
            fit: StackFit.expand,
            children: [
              // ── Camera / frozen frame ──────────────────────────────────────
              _CameraOrFrozenLayer(provider: provider),

              // ── Bounding boxes (only when frozen & items detected) ─────────
              if (provider.isFrozen &&
                  provider.detectedItems.isNotEmpty &&
                  provider.frozenFrameSize != null)
                LayoutBuilder(builder: (_, constraints) {
                  return _BoundingBoxLayer(
                    items: provider.detectedItems,
                    canvasSize: Size(
                        constraints.maxWidth, constraints.maxHeight),
                    imageSize: provider.frozenFrameSize!,
                    onToggle: provider.toggleItem,
                  );
                }),

              // ── AI speech overlay + floating tray (top) ───────────────────
              _BackOverlay(
                provider: provider,
                onMixAndMatch: provider.hasSelectedItems ? _goToTryOn : null,
              ),

              // ── X close button — top right, always visible ─────────────────
              Positioned(
                top: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, right: 8),
                    child: GestureDetector(
                      onTap: _goBack,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.50),
                        ),
                        child: const Icon(
                          Icons.close,
                          color: Colors.white70,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // ── Bottom toolbar ─────────────────────────────────────────────
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _BackToolbar(
                  isFrozen: provider.isFrozen,
                  isDetecting: provider.isDetecting,
                  captureDisabled: provider.sessionState ==
                      LiveSessionState.aiTalking,
                  onFlip: _goBack,
                  onCapture: () => provider.freezeAndDetect(),
                  onResume: () => provider.resumeCamera(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Camera / Frozen-frame layer ───────────────────────────────────────────────

class _CameraOrFrozenLayer extends StatelessWidget {
  final AppProvider provider;
  const _CameraOrFrozenLayer({required this.provider});

  @override
  Widget build(BuildContext context) {
    // Show frozen snapshot when in detection mode
    if (provider.isFrozen && provider.frozenFrame != null) {
      return Image.memory(
        provider.frozenFrame!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    }

    if (!provider.cameraInitialized || provider.cameraController == null) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(
            child: CircularProgressIndicator(color: AppColors.gold)),
      );
    }

    final previewSize =
        provider.cameraController!.value.previewSize;

    return ClipRect(
      child: OverflowBox(
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: previewSize?.height ?? 400,
            height: previewSize?.width ?? 300,
            child: CameraPreview(provider.cameraController!),
          ),
        ),
      ),
    );
  }
}

// ── Detection pin layer ───────────────────────────────────────────────────────
// No bounding boxes — just a floating pill (label + +/✓ button) near each
// detected item's centre. Clean, uncluttered, and position-agnostic.

/// Maps a Gemini normalized coordinate (0–1000) to a display pixel using
/// BoxFit.cover geometry (scale-to-fill + centre-crop).
Offset _geminiToDisplay(
    double nx, double ny, Size imageSize, Size canvas) {
  final scale =
      max(canvas.width / imageSize.width, canvas.height / imageSize.height);
  final offsetX = (canvas.width - imageSize.width * scale) / 2;
  final offsetY = (canvas.height - imageSize.height * scale) / 2;
  return Offset(
    (nx / 1000.0) * imageSize.width * scale + offsetX,
    (ny / 1000.0) * imageSize.height * scale + offsetY,
  );
}

/// Shorten a verbose Gemini detection label to ≤ 4 words.
/// e.g. "navy blue pleated midi skirt" → "Navy Midi Skirt"
String _shortLabel(String label) {
  // Keep meaningful words: skip filler adjectives if label is too long
  final words = label.split(' ');
  if (words.length <= 4) {
    return words.map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
  }
  // Drop middle adjectives, keep first color word + last 2 type words
  final color = words.first;
  final tail = words.sublist(words.length - 2);
  final short = [color, ...tail];
  return short.map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
}

class _BoundingBoxLayer extends StatelessWidget {
  final List<DetectedItem> items;
  final Size canvasSize;
  final Size imageSize;
  final void Function(DetectedItem) onToggle;

  const _BoundingBoxLayer({
    required this.items,
    required this.canvasSize,
    required this.imageSize,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: items.map((item) {
        // Place pin at the centre of the detected region
        final centre = _geminiToDisplay(
          (item.xMin + item.xMax) / 2,
          (item.yMin + item.yMax) / 2,
          imageSize,
          canvasSize,
        );

        // Keep pill fully on-screen
        const pillH = 32.0;
        const pillMinW = 80.0;
        final dx = (centre.dx - pillMinW / 2).clamp(8.0, canvasSize.width - pillMinW - 8);
        final dy = (centre.dy - pillH / 2).clamp(8.0, canvasSize.height - pillH - 8);

        return Positioned(
          left: dx,
          top: dy,
          child: GestureDetector(
            onTap: () => onToggle(item),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: pillH,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: item.isSelected
                    ? AppColors.gold
                    : Colors.black.withOpacity(0.72),
                borderRadius: BorderRadius.circular(pillH / 2),
                border: Border.all(
                  color: item.isSelected ? AppColors.gold : Colors.white54,
                  width: 1.2,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    item.isSelected ? Icons.check : Icons.add,
                    color: item.isSelected ? Colors.black : Colors.white,
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _shortLabel(item.label),
                    style: TextStyle(
                      color: item.isSelected ? Colors.black : Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ── AI speech overlay + floating tray ────────────────────────────────────────
// Layout (top → down):
//   1. Mode badge ("Tap + to log items" / "Back Cam")
//   2. AI speech text bubble (semi-transparent dark pill)
//   3. Thumbnail tray (transparent, no background — floats below speech)

class _BackOverlay extends StatelessWidget {
  final AppProvider provider;
  final VoidCallback? onMixAndMatch;

  const _BackOverlay({required this.provider, this.onMixAndMatch});

  String get _statusLabel {
    if (provider.isFrozen) {
      return provider.isDetecting ? 'Scanning…' : 'Tap + to log items';
    }
    switch (provider.sessionState) {
      case LiveSessionState.aiTalking:
        return 'Talking...';
      case LiveSessionState.listening:
        return 'Listening...';
      case LiveSessionState.probing:
        return 'Thinking...';
      case LiveSessionState.connecting:
        return 'Connecting...';
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Mode badge ────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: provider.isFrozen
                    ? AppColors.magenta.withValues(alpha: 0.85)
                    : Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _statusLabel,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),

          // ── Unified card: AI transcript + thumbnail tray + Mix & Match ────
          if (provider.displayText.isNotEmpty ||
              provider.selectedItems.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // AI transcript
                    if (provider.displayText.isNotEmpty)
                      Text(
                        provider.displayText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          height: 1.5,
                        ),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),

                    // Divider between transcript and tray
                    if (provider.displayText.isNotEmpty &&
                        provider.selectedItems.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Divider(color: Colors.white12, height: 1),
                      ),

                    // Thumbnail tray + Mix & Match button
                    if (provider.selectedItems.isNotEmpty)
                      _SelectedTray(
                        selectedItems: provider.selectedItems,
                        closetItems: provider.closetItems,
                        onMixAndMatch: onMixAndMatch,
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Selected items tray ───────────────────────────────────────────────────────

class _SelectedTray extends StatelessWidget {
  final List<DetectedItem> selectedItems;
  final List<ClosetItem> closetItems;
  final VoidCallback? onMixAndMatch;

  const _SelectedTray({
    required this.selectedItems,
    required this.closetItems,
    required this.onMixAndMatch,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Thumbnail row
        SizedBox(
            height: 72,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: selectedItems.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final item = selectedItems[i];
                // Look up the matching closet entry for preset image
                final closet = closetItems.firstWhere(
                  (c) => c.id == item.id,
                  orElse: () => ClosetItem(
                      id: item.id,
                      label: item.label,
                      addedAt: DateTime.now()),
                );
                return Column(
                  children: [
                    // Thumbnail: preset asset image or fallback icon
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: AppColors.gold.withOpacity(0.7), width: 1.5),
                        color: AppColors.surface,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: closet.presetAssetPath != null
                          ? Image.asset(
                              closet.presetAssetPath!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(
                                  Icons.checkroom_outlined,
                                  color: AppColors.textMuted,
                                  size: 22),
                            )
                          : const Icon(Icons.checkroom_outlined,
                              color: AppColors.textMuted, size: 22),
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      width: 52,
                      child: Text(
                        _shortLabel(item.label),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // MIX & MATCH — text + underline, no background (like "Start Journey")
          if (onMixAndMatch != null) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: onMixAndMatch,
              child: const Text(
                'MIX & MATCH  →',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                  decoration: TextDecoration.underline,
                  decorationColor: Colors.white,
                  decorationThickness: 1.2,
                ),
              ),
            ),
          ],
        ],
      );
  }
}

// ── Bottom toolbar ────────────────────────────────────────────────────────────

class _BackToolbar extends StatelessWidget {
  final bool isFrozen;
  final bool isDetecting;
  final bool captureDisabled;
  final VoidCallback onFlip;
  final VoidCallback onCapture;
  final VoidCallback onResume;

  const _BackToolbar({
    required this.isFrozen,
    required this.isDetecting,
    required this.captureDisabled,
    required this.onFlip,
    required this.onCapture,
    required this.onResume,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 36),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Centre: capture (live) or play/resume (frozen)
            if (!isFrozen)
              _CaptureButton(
                isDetecting: isDetecting || captureDisabled,
                onTap: onCapture,
              )
            else
              _CircleBtn(
                icon: Icons.play_arrow_rounded,
                color: AppColors.gold,
                onTap: onResume,
                tooltip: 'Resume camera',
              ),

            const SizedBox(width: 36),

            // Flip back to front camera
            _CircleBtn(
              icon: Icons.flip_camera_ios,
              color: Colors.white24,
              onTap: onFlip,
              tooltip: 'Front camera',
            ),
          ],
        ),
      ),
    );
  }
}

/// The main camera-shutter-style capture button shown when live.
class _CaptureButton extends StatelessWidget {
  final bool isDetecting;
  final VoidCallback onTap;

  const _CaptureButton(
      {required this.isDetecting, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isDetecting ? null : onTap,
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          border: Border.all(color: Colors.white38, width: 3),
        ),
        child: isDetecting
            ? const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.gold),
                ),
              )
            : const Icon(Icons.camera_alt,
                color: Colors.black, size: 28),
      ),
    );
  }
}

class _CircleBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? tooltip;

  const _CircleBtn({
    required this.icon,
    required this.color,
    required this.onTap,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final btn = GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        child: Icon(icon, color: Colors.white, size: 24),
      ),
    );
    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: btn);
    }
    return btn;
  }
}
