import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/style_session.dart';
import '../services/session_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/gold_button.dart';
import '../widgets/outfit_card.dart';
import '../widgets/step_indicator.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;
  late final Animation<double> _fadeIn;
  int _selectedSuggestionIndex = 0;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeIn = CurvedAnimation(parent: _entryController, curve: Curves.easeOut);
    _entryController.forward();
  }

  @override
  void dispose() {
    _entryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SessionProvider>(
      builder: (context, provider, _) {
        final suggestions = provider.suggestions;

        return Scaffold(
          backgroundColor: AppColors.background,
          body: FadeTransition(
            opacity: _fadeIn,
            child: CustomScrollView(
              slivers: [
                _ResultsAppBar(
                  onStartOver: () {
                    provider.resetSession();
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 0, 28, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StepIndicator(currentStep: 4, totalSteps: 4),
                        const SizedBox(height: 24),
                        _ResultsHeader(
                          occasionText:
                              provider.session.occasion?.transcription,
                        ),
                        const SizedBox(height: 8),
                        _SuggestionTabs(
                          suggestions: suggestions,
                          selectedIndex: _selectedSuggestionIndex,
                          onSelect: (i) =>
                              setState(() => _selectedSuggestionIndex = i),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
                if (suggestions.isEmpty)
                  const SliverFillRemaining(
                    child: _EmptyResults(),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final suggestion = suggestions[index];
                          return OutfitCard(
                            suggestion: suggestion,
                            index: index,
                            onTap: () =>
                                setState(() => _selectedSuggestionIndex = index),
                          );
                        },
                        childCount: suggestions.length,
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding:
                        const EdgeInsets.fromLTRB(28, 8, 28, 48),
                    child: Column(
                      children: [
                        GoldButton(
                          label: 'Save My Looks',
                          icon: Icons.bookmark_rounded,
                          onPressed: () => _showSaveDialog(context),
                        ),
                        const SizedBox(height: 12),
                        GoldOutlineButton(
                          label: 'Style a New Outfit',
                          icon: Icons.refresh_rounded,
                          onPressed: () {
                            provider.resetSession();
                            Navigator.of(context)
                                .popUntil((route) => route.isFirst);
                          },
                        ),
                        const SizedBox(height: 20),
                        _PoweredByBadge(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSaveDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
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
            const Icon(Icons.bookmark_rounded,
                color: AppColors.gold, size: 36),
            const SizedBox(height: 16),
            Text(
              'Saving to your style library',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'This feature will be available in the full release. '
              'For now, screenshot your favorites!',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            GoldButton(
              label: 'Got It',
              onPressed: () => Navigator.pop(context),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _ResultsAppBar extends StatelessWidget {
  final VoidCallback onStartOver;

  const _ResultsAppBar({required this.onStartOver});

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      backgroundColor: AppColors.background,
      expandedHeight: 0,
      pinned: true,
      leading: GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: const Icon(Icons.arrow_back_ios_new_rounded,
            color: AppColors.textPrimary, size: 18),
      ),
      actions: [
        TextButton(
          onPressed: onStartOver,
          child: const Text(
            'Start Over',
            style: TextStyle(
              color: AppColors.gold,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _ResultsHeader extends StatelessWidget {
  final String? occasionText;

  const _ResultsHeader({this.occasionText});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Your Curated\nLooks',
          style: Theme.of(context).textTheme.displaySmall,
        ),
        if (occasionText != null) ...[
          const SizedBox(height: 12),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.gold.withOpacity(0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: AppColors.gold.withOpacity(0.2), width: 0.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.event_rounded,
                    color: AppColors.gold, size: 14),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    occasionText!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.gold,
                          fontStyle: FontStyle.italic,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

class _SuggestionTabs extends StatelessWidget {
  final List<OutfitSuggestion> suggestions;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const _SuggestionTabs({
    required this.suggestions,
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (suggestions.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 36,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: suggestions.length,
        itemBuilder: (_, index) {
          final isSelected = index == selectedIndex;
          return GestureDetector(
            onTap: () => onSelect(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.only(right: 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.gold.withOpacity(0.15)
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? AppColors.gold : AppColors.border,
                  width: isSelected ? 1 : 0.5,
                ),
              ),
              child: Text(
                'Look ${index + 1}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color:
                      isSelected ? AppColors.gold : AppColors.textMuted,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 48,
            height: 48,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.gold,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Curating your looks...',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Gemini is putting together your style profile',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _PoweredByBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 40,
          height: 1,
          color: AppColors.border,
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.auto_awesome_rounded,
                color: AppColors.textMuted, size: 12),
            const SizedBox(width: 6),
            Text(
              'Styled by Gemini Live API · Mood boards by Imagen 3',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.textMuted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ],
    );
  }
}
