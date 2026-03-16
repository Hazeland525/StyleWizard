import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../services/session_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/gold_button.dart';
import '../widgets/step_indicator.dart';
import 'styling_screen.dart';

class ClosetScreen extends StatefulWidget {
  const ClosetScreen({super.key});

  @override
  State<ClosetScreen> createState() => _ClosetScreenState();
}

class _ClosetScreenState extends State<ClosetScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;
  late final Animation<double> _fadeIn;
  Uint8List? _capturedImageBytes;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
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
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1920,
        maxHeight: 1920,
      );

      if (file == null) {
        setState(() => _isLoading = false);
        return;
      }

      final bytes = await file.readAsBytes();
      setState(() {
        _capturedImageBytes = bytes;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Could not access camera. Please check permissions.';
        _isLoading = false;
      });
    }
  }

  Future<void> _continue() async {
    if (_capturedImageBytes == null) return;

    final provider = context.read<SessionProvider>();
    provider.setClosetImage(_capturedImageBytes!);

    if (!context.mounted) return;
    Navigator.of(context).push(
      _slideRoute(const StylingScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                  title: 'Show Me Your\nWardrobe',
                  subtitle:
                      'Lay your clothes out, open your closet, or hold up your outfit. '
                      'The more I can see, the better I can style.',
                  currentStep: 2,
                  totalSteps: 4,
                  onBack: () => Navigator.of(context).pop(),
                ),
                const SizedBox(height: 32),
                Expanded(
                  child: Column(
                    children: [
                      _ClosetPreview(
                        imageBytes: _capturedImageBytes,
                        isLoading: _isLoading,
                        errorMessage: _errorMessage,
                        onRetake: () => _showSourceSheet(context),
                      ),
                      const SizedBox(height: 20),
                      if (_capturedImageBytes == null && !_isLoading)
                        _CaptureOptions(
                          onCamera: () => _pickImage(ImageSource.camera),
                          onGallery: () => _pickImage(ImageSource.gallery),
                        )
                      else if (_capturedImageBytes != null)
                        _CaptureHint(),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                GoldButton(
                  label: 'Start My Session',
                  icon: Icons.auto_awesome_rounded,
                  onPressed: _capturedImageBytes != null ? _continue : null,
                ),
                const SizedBox(height: 12),
                GoldOutlineButton(
                  label: 'Skip — Describe Verbally',
                  onPressed: () => Navigator.of(context).push(
                    _slideRoute(const StylingScreen()),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showSourceSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _SourceSheet(
        onCamera: () {
          Navigator.pop(context);
          _pickImage(ImageSource.camera);
        },
        onGallery: () {
          Navigator.pop(context);
          _pickImage(ImageSource.gallery);
        },
      ),
    );
  }
}

class _ClosetPreview extends StatelessWidget {
  final Uint8List? imageBytes;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetake;

  const _ClosetPreview({
    required this.imageBytes,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetake,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.border, width: 0.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.gold),
              )
            : errorMessage != null
                ? _ErrorState(message: errorMessage!)
                : imageBytes != null
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.memory(imageBytes!, fit: BoxFit.cover),
                          Positioned(
                            top: 16,
                            right: 16,
                            child: GestureDetector(
                              onTap: onRetake,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color:
                                      AppColors.background.withOpacity(0.85),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.refresh_rounded,
                                        size: 14,
                                        color: AppColors.textPrimary),
                                    SizedBox(width: 6),
                                    Text(
                                      'Retake',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    AppColors.background.withOpacity(0.7),
                                  ],
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.check_circle_rounded,
                                      color: AppColors.success, size: 16),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Looking good. Ready to style.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: AppColors.success),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : const _EmptyPreview(),
      ),
    );
  }
}

class _EmptyPreview extends StatelessWidget {
  const _EmptyPreview();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: AppColors.border.withOpacity(0.5), width: 0.5),
          ),
          child: const Icon(
            Icons.checkroom_rounded,
            color: AppColors.textMuted,
            size: 36,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Your wardrobe preview\nwill appear here',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;

  const _ErrorState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline_rounded,
              color: AppColors.error, size: 40),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: AppColors.error),
          ),
        ],
      ),
    );
  }
}

class _CaptureOptions extends StatelessWidget {
  final VoidCallback onCamera;
  final VoidCallback onGallery;

  const _CaptureOptions({required this.onCamera, required this.onGallery});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _CaptureOption(
            icon: Icons.camera_alt_rounded,
            label: 'Camera',
            subtitle: 'Live shot',
            onTap: kIsWeb ? onGallery : onCamera,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _CaptureOption(
            icon: Icons.photo_library_rounded,
            label: 'Gallery',
            subtitle: 'Pick photo',
            onTap: onGallery,
          ),
        ),
      ],
    );
  }
}

class _CaptureOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  const _CaptureOption({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border, width: 0.5),
        ),
        child: Column(
          children: [
            ShaderMask(
              shaderCallback: (bounds) =>
                  AppColors.goldGradient.createShader(bounds),
              child: Icon(icon, size: 26, color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CaptureHint extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.gold.withOpacity(0.06),
        borderRadius: BorderRadius.circular(12),
        border:
            Border.all(color: AppColors.gold.withOpacity(0.2), width: 0.5),
      ),
      child: Row(
        children: [
          const Icon(Icons.tips_and_updates_rounded,
              color: AppColors.gold, size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Tip: Include shoes, accessories, and full outfit options for the best suggestions.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.gold.withOpacity(0.9)),
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceSheet extends StatelessWidget {
  final VoidCallback onCamera;
  final VoidCallback onGallery;

  const _SourceSheet({required this.onCamera, required this.onGallery});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 24),
          Text('Update Photo',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 20),
          GoldButton(
            label: 'Take New Photo',
            icon: Icons.camera_alt_rounded,
            onPressed: onCamera,
          ),
          const SizedBox(height: 12),
          GoldOutlineButton(
            label: 'Choose from Gallery',
            icon: Icons.photo_library_rounded,
            onPressed: onGallery,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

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
