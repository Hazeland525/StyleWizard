import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_provider.dart';
import '../theme/app_theme.dart';
import 'ootd_closet_screen.dart';

class VirtualTryOnScreen extends StatefulWidget {
  const VirtualTryOnScreen({super.key});

  @override
  State<VirtualTryOnScreen> createState() => _VirtualTryOnScreenState();
}

class _VirtualTryOnScreenState extends State<VirtualTryOnScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  late final PageController _pageCtrl;
  int _currentPage = 0;
  final Set<int> _savedPages = {};

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pageCtrl = PageController();
    _pageCtrl.addListener(() {
      final page = _pageCtrl.page?.round() ?? 0;
      if (page != _currentPage) setState(() => _currentPage = page);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _generate());
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    setState(() {
      _currentPage = 0;
      _savedPages.clear();
    });
    await context.read<AppProvider>().generateTryOn();
  }

  void _saveLook() {
    if (_savedPages.contains(_currentPage)) return;
    final provider = context.read<AppProvider>();
    final rawOccasion = provider.occasion;
    final eventLabel = rawOccasion.isNotEmpty
        ? rawOccasion
            .split(' ')
            .map((w) => w.isNotEmpty
                ? '${w[0].toUpperCase()}${w.substring(1)}'
                : w)
            .join(' ')
        : 'My Event';
    provider.saveCurrentLook(lookIndex: _currentPage, eventName: eventLabel);
    setState(() => _savedPages.add(_currentPage));
  }

  void _closeOrViewOotd() {
    if (_savedPages.isNotEmpty) {
      Navigator.of(context).push(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const OotdClosetScreen(),
          transitionDuration: const Duration(milliseconds: 400),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
        ),
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Consumer<AppProvider>(
        builder: (context, provider, _) {
          final looks = provider.generatedLooks;
          final styleNames = provider.lookStyleNames;
          final outfitNames = provider.lookOutfitNames;
          final isGenerating = provider.isGenerating;

          final showInitialLoader = isGenerating && looks.isEmpty;
          final currentStyleName = (looks.isNotEmpty &&
                  _currentPage < styleNames.length)
              ? styleNames[_currentPage]
              : '';
          final isSaved = _savedPages.contains(_currentPage);
          final canSave = !isGenerating && provider.hasAnyLook && !isSaved;

          return Stack(
            fit: StackFit.expand,
            children: [
              // ── Main column ────────────────────────────────────────────────
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top area: transcript + style-name row
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      // Right-pad 56 to leave room for the X button
                      padding: const EdgeInsets.fromLTRB(20, 16, 56, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // AI transcript
                          if (provider.displayText.isNotEmpty)
                            Text(
                              provider.displayText,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                height: 1.5,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),

                          // Style name + page dots on the same row
                          if (!showInitialLoader && currentStyleName.isNotEmpty) ...[
                            SizedBox(
                                height:
                                    provider.displayText.isNotEmpty ? 10 : 0),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    currentStyleName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.5,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (looks.length > 1) ...[
                                  const SizedBox(width: 8),
                                  _PageDots(
                                      total: looks.length,
                                      current: _currentPage),
                                ],
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // Image area — fills the rest of the screen
                  Expanded(
                    child: showInitialLoader
                        ? _InitialLoadingView(pulseCtrl: _pulseCtrl)
                        : _LooksPageView(
                            looks: looks,
                            outfitNames: outfitNames,
                            isGenerating: isGenerating,
                            pageCtrl: _pageCtrl,
                            pulseCtrl: _pulseCtrl,
                            currentPage: _currentPage,
                            occasion: provider.occasion,
                            selectedItemLabels: provider.selectedItems
                                .map((i) => i.label)
                                .toList(),
                          ),
                  ),
                ],
              ),

              // ── X close button — top right ─────────────────────────────────
              Positioned(
                top: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, right: 8),
                    child: GestureDetector(
                      onTap: _closeOrViewOotd,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.50),
                        ),
                        child: const Icon(Icons.close,
                            color: Colors.white70, size: 20),
                      ),
                    ),
                  ),
                ),
              ),

              // ── Floating action buttons — over bottom of image ─────────────
              Positioned(
                left: 0,
                right: 0,
                bottom: 48,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Regenerate
                    GestureDetector(
                      onTap: isGenerating ? null : _generate,
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.55),
                          border: Border.all(color: Colors.white38),
                        ),
                        child: Icon(
                          Icons.refresh,
                          color: isGenerating ? Colors.white30 : Colors.white70,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    // Save
                    GestureDetector(
                      onTap: canSave ? _saveLook : null,
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isSaved
                              ? AppColors.gold
                              : Colors.black.withValues(alpha: 0.55),
                          border: Border.all(
                            color: isSaved
                                ? AppColors.gold
                                : Colors.white54,
                          ),
                        ),
                        child: Icon(
                          isSaved ? Icons.check : Icons.add,
                          color: isSaved ? Colors.black : Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Multi-look PageView ────────────────────────────────────────────────────────

class _LooksPageView extends StatelessWidget {
  final List<Uint8List?> looks;
  final List<List<String>> outfitNames;
  final bool isGenerating;
  final PageController pageCtrl;
  final AnimationController pulseCtrl;
  final int currentPage;
  final String occasion;
  final List<String> selectedItemLabels;

  const _LooksPageView({
    required this.looks,
    required this.outfitNames,
    required this.isGenerating,
    required this.pageCtrl,
    required this.pulseCtrl,
    required this.currentPage,
    required this.occasion,
    required this.selectedItemLabels,
  });

  @override
  Widget build(BuildContext context) {
    if (looks.isEmpty) {
      return const Center(
        child: Text('No looks to display',
            style: TextStyle(color: Colors.white54)),
      );
    }

    return PageView.builder(
      controller: pageCtrl,
      physics: looks.length > 1
          ? const BouncingScrollPhysics()
          : const NeverScrollableScrollPhysics(),
      itemCount: looks.length,
      itemBuilder: (context, index) {
        final image = index < looks.length ? looks[index] : null;
        final items =
            index < outfitNames.length ? outfitNames[index] : selectedItemLabels;

        final isSlotLoading = image == null && isGenerating;
        final isSlotFailed = image == null && !isGenerating;

        return _LookPage(
          image: image,
          outfitItems: items,
          isLoading: isSlotLoading,
          isFailed: isSlotFailed,
          lookIndex: index + 1,
          totalLooks: looks.length,
          pulseCtrl: pulseCtrl,
          occasion: occasion,
        );
      },
    );
  }
}

class _LookPage extends StatelessWidget {
  final Uint8List? image;
  final List<String> outfitItems;
  final bool isLoading;
  final bool isFailed;
  final int lookIndex;
  final int totalLooks;
  final AnimationController pulseCtrl;
  final String occasion;

  const _LookPage({
    required this.image,
    required this.outfitItems,
    required this.isLoading,
    required this.isFailed,
    required this.lookIndex,
    required this.totalLooks,
    required this.pulseCtrl,
    required this.occasion,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Image / placeholder
        if (image != null)
          Image.memory(image!, fit: BoxFit.cover)
        else if (isLoading)
          _SlotLoadingView(
            pulseCtrl: pulseCtrl,
            lookIndex: lookIndex,
            totalLooks: totalLooks,
          )
        else
          _OutfitFallbackCard(
            outfitNames: outfitItems,
            occasion: occasion,
          ),

        // Swipe hint on first page when multiple looks
        if (totalLooks > 1 && lookIndex == 1 && image != null)
          Positioned(
            right: 12,
            top: 0,
            bottom: 0,
            child: Center(
              child: Icon(
                Icons.chevron_right,
                color: Colors.white.withValues(alpha: 0.35),
                size: 28,
              ),
            ),
          ),
      ],
    );
  }
}

// ── Loading views ──────────────────────────────────────────────────────────────

class _InitialLoadingView extends StatelessWidget {
  final AnimationController pulseCtrl;
  const _InitialLoadingView({required this.pulseCtrl});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: pulseCtrl,
            builder: (_, __) => Opacity(
              opacity: 0.4 + pulseCtrl.value * 0.6,
              child: const Icon(Icons.auto_awesome,
                  color: AppColors.gold, size: 64),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Preparing your looks...',
            style: TextStyle(
                color: Colors.white70, fontSize: 18, letterSpacing: 1),
          ),
          const SizedBox(height: 8),
          const Text(
            'Powered by Nano Banana',
            style: TextStyle(color: Colors.white38, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _SlotLoadingView extends StatelessWidget {
  final AnimationController pulseCtrl;
  final int lookIndex;
  final int totalLooks;
  const _SlotLoadingView({
    required this.pulseCtrl,
    required this.lookIndex,
    required this.totalLooks,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: pulseCtrl,
            builder: (_, __) => Opacity(
              opacity: 0.4 + pulseCtrl.value * 0.6,
              child: const Icon(Icons.auto_awesome,
                  color: AppColors.gold, size: 48),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Creating look $lookIndex of $totalLooks...',
            style: const TextStyle(
                color: Colors.white70, fontSize: 17, letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),
          const Text(
            'Powered by Nano Banana',
            style: TextStyle(color: Colors.white38, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ── Outfit fallback card ───────────────────────────────────────────────────────

class _OutfitFallbackCard extends StatelessWidget {
  final List<String> outfitNames;
  final String occasion;
  const _OutfitFallbackCard(
      {required this.outfitNames, required this.occasion});

  String _titleCase(String s) => s.isEmpty
      ? s
      : s
          .split(' ')
          .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
          .join(' ');

  @override
  Widget build(BuildContext context) {
    final title =
        occasion.isNotEmpty ? '${_titleCase(occasion)} Look' : 'Your Outfit';
    return Container(
      margin: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.style_outlined, color: AppColors.gold, size: 52),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5),
          ),
          const SizedBox(height: 4),
          const Text(
            'Curated by StyleWizard',
            style: TextStyle(
                color: AppColors.textMuted, fontSize: 13, letterSpacing: 1),
          ),
          const SizedBox(height: 20),
          if (outfitNames.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: outfitNames
                    .map((name) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.gold),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(name,
                              style: const TextStyle(
                                  color: AppColors.gold, fontSize: 12)),
                        ))
                    .toList(),
              ),
            ),
          const SizedBox(height: 24),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.refresh, color: AppColors.textMuted, size: 14),
              SizedBox(width: 6),
              Text(
                'Tap Regenerate to create your look',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Page indicator dots ────────────────────────────────────────────────────────

class _PageDots extends StatelessWidget {
  final int total;
  final int current;
  const _PageDots({required this.total, required this.current});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(total, (i) {
        final active = i == current;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: active ? 16 : 5,
          height: 5,
          decoration: BoxDecoration(
            color: active ? AppColors.gold : Colors.white24,
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }
}
