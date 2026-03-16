import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../services/app_provider.dart';
import '../theme/app_theme.dart';
import 'back_camera_screen.dart';

class LiveSessionScreen extends StatefulWidget {
  const LiveSessionScreen({super.key});

  @override
  State<LiveSessionScreen> createState() => _LiveSessionScreenState();
}

class _LiveSessionScreenState extends State<LiveSessionScreen> {
  bool _captured = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final provider = context.read<AppProvider>();
    await provider.initCamera(frontCamera: true);
    await provider.startLiveSession();
    await provider.startAudioStream();
  }

  Future<void> _handleCapture() async {
    setState(() => _captured = true);
  }

  Future<void> _flipToBackCamera() async {
    await context.read<AppProvider>().stopAudioStream();
    if (!mounted) return;
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const BackCameraScreen(),
        transitionDuration: const Duration(milliseconds: 400),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  Future<void> _endSession() async {
    await context.read<AppProvider>().endSession();
    if (!mounted) return;
    Navigator.of(context).pop();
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
              // Camera preview
              _CameraLayer(provider: provider),

              // Status + AI speech overlay (top-left)
              _OverlayLayer(provider: provider),

              // X close button — top right, always visible
              Positioned(
                top: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, right: 8),
                    child: GestureDetector(
                      onTap: _endSession,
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

              // Bottom 2 buttons: [Capture / Play]  [Flip]
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 36),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Large capture / play button
                        GestureDetector(
                          onTap: _captured ? _flipToBackCamera : _handleCapture,
                          child: Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _captured ? AppColors.gold : Colors.white,
                              border: Border.all(
                                color: _captured
                                    ? AppColors.gold
                                    : Colors.white38,
                                width: 3,
                              ),
                            ),
                            child: Icon(
                              _captured
                                  ? Icons.play_arrow_rounded
                                  : Icons.camera_alt,
                              color: Colors.black,
                              size: 32,
                            ),
                          ),
                        ),
                        const SizedBox(width: 36),
                        // Smaller flip-camera button
                        GestureDetector(
                          onTap: _flipToBackCamera,
                          child: Container(
                            width: 52,
                            height: 52,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white24,
                            ),
                            child: const Icon(
                              Icons.flip_camera_ios,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Camera layer ──────────────────────────────────────────────────────────────

class _CameraLayer extends StatelessWidget {
  final AppProvider provider;
  const _CameraLayer({required this.provider});

  @override
  Widget build(BuildContext context) {
    if (!provider.cameraInitialized || provider.cameraController == null) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(
          child: CircularProgressIndicator(color: AppColors.gold),
        ),
      );
    }

    return ClipRect(
      child: OverflowBox(
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: provider.cameraController!.value.previewSize?.height ?? 400,
            height: provider.cameraController!.value.previewSize?.width ?? 300,
            child: CameraPreview(provider.cameraController!),
          ),
        ),
      ),
    );
  }
}

// ── Overlay layer (status pill + AI transcript) ───────────────────────────────

class _OverlayLayer extends StatelessWidget {
  final AppProvider provider;
  const _OverlayLayer({required this.provider});

  String get _statusLabel {
    switch (provider.sessionState) {
      case LiveSessionState.connecting:
        return 'Connecting...';
      case LiveSessionState.aiTalking:
        return 'Talking...';
      case LiveSessionState.listening:
        return 'Listening...';
      case LiveSessionState.probing:
        return 'Thinking...';
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasText = provider.displayText.isNotEmpty;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Status pill
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _statusLabel,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),

          // AI speech text
          if (hasText)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.60),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  provider.displayText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.5,
                  ),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),

          // Connection progress
          if (!provider.geminiConnected &&
              provider.sessionState == LiveSessionState.connecting)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.60),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.gold),
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Connecting to StyleWizard...',
                      style: TextStyle(color: Colors.white70, fontSize: 15),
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
