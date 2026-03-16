import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../services/app_provider.dart';
import '../theme/app_theme.dart';
import 'live_session_screen.dart';

class OotdClosetScreen extends StatefulWidget {
  const OotdClosetScreen({super.key});

  @override
  State<OotdClosetScreen> createState() => _OotdClosetScreenState();
}

class _OotdClosetScreenState extends State<OotdClosetScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  int _currentTab = 0; // 0 = OOTD (default), 1 = CLOSET

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _tabCtrl.addListener(() {
      if (_tabCtrl.index != _currentTab) {
        setState(() => _currentTab = _tabCtrl.index);
      }
    });
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  void _resumeSession() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const LiveSessionScreen(),
        transitionDuration: const Duration(milliseconds: 400),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  void _selectTab(int index) {
    _tabCtrl.animateTo(index);
    setState(() => _currentTab = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // ── Custom tab header (no traditional header row) ──────────────────
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 16, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  // "MY" — Instrument Sans, always full opacity
                  Text(
                    'MY',
                    style: GoogleFonts.instrumentSans(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(width: 10),

                  // "OOTD" tab — Canela, highlighted when selected
                  GestureDetector(
                    onTap: () => _selectTab(0),
                    child: Text(
                      'OOTD',
                      style: TextStyle(
                        fontFamily: 'CanelaCondensed',
                        fontWeight: FontWeight.w300,
                        fontStyle: FontStyle.italic,
                        fontSize: 26,
                        letterSpacing: 1.0,
                        color: _currentTab == 0
                            ? AppColors.gold
                            : Colors.white.withValues(alpha: 0.30),
                        decoration: _currentTab == 0
                            ? TextDecoration.none
                            : TextDecoration.lineThrough,
                        decorationColor: Colors.white.withValues(alpha: 0.30),
                        decorationThickness: 2.0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // "CLOSET" tab — Canela, highlighted when selected
                  GestureDetector(
                    onTap: () => _selectTab(1),
                    child: Text(
                      'CLOSET',
                      style: TextStyle(
                        fontFamily: 'CanelaCondensed',
                        fontWeight: FontWeight.w300,
                        fontStyle: FontStyle.italic,
                        fontSize: 26,
                        letterSpacing: 1.0,
                        color: _currentTab == 1
                            ? AppColors.gold
                            : Colors.white.withValues(alpha: 0.30),
                        decoration: _currentTab == 1
                            ? TextDecoration.none
                            : TextDecoration.lineThrough,
                        decorationColor: Colors.white.withValues(alpha: 0.30),
                        decorationThickness: 2.0,
                      ),
                    ),
                  ),

                  const Spacer(),

                  // Resume session icon
                  IconButton(
                    icon: const Icon(Icons.phone_in_talk_outlined,
                        color: AppColors.gold),
                    tooltip: 'Resume AI session',
                    onPressed: _resumeSession,
                  ),
                ],
              ),
            ),
          ),

          const Divider(height: 1, color: AppColors.border),

          Expanded(
            child: Consumer<AppProvider>(
              builder: (context, provider, _) {
                return TabBarView(
                  controller: _tabCtrl,
                  children: [
                    _OotdTab(looks: provider.savedLooks),
                    _ClosetTab(items: provider.closetItems),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── OOTD tab ──────────────────────────────────────────────────────────────────

class _OotdTab extends StatelessWidget {
  final List<SavedLook> looks;
  const _OotdTab({required this.looks});

  @override
  Widget build(BuildContext context) {
    if (looks.isEmpty) {
      return const _EmptyState(
        icon: Icons.style_outlined,
        message: 'No saved looks yet',
        subMessage:
            'Complete a virtual try-on and tap ✓ to save your look here.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      itemCount: looks.length,
      itemBuilder: (_, i) => _LookCard(look: looks[i]),
    );
  }
}

class _LookCard extends StatelessWidget {
  final SavedLook look;
  const _LookCard({required this.look});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Full-bleed image, no rounding
          AspectRatio(
            aspectRatio: 3 / 4,
            child: look.generatedImage != null
                ? Image.memory(look.generatedImage!, fit: BoxFit.cover)
                : Container(
                    color: AppColors.surfaceElevated,
                    child: const Icon(
                      Icons.checkroom_outlined,
                      color: AppColors.textMuted,
                      size: 48,
                    ),
                  ),
          ),
          // Info — no background, left-aligned
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_fmtDate(look.savedAt)}  ${look.eventName}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  look.styleDescription,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _fmtDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[d.month - 1]} ${d.day}';
  }
}

// ── Closet tab ────────────────────────────────────────────────────────────────

class _ClosetTab extends StatelessWidget {
  final List<ClosetItem> items;
  const _ClosetTab({required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const _EmptyState(
        icon: Icons.checkroom_outlined,
        message: 'Your closet is empty',
        subMessage:
            'Select clothing items with the back camera and they\'ll appear here.',
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.75,
      ),
      itemCount: items.length,
      itemBuilder: (_, i) => _ClosetItemCard(item: items[i]),
    );
  }
}

class _ClosetItemCard extends StatelessWidget {
  final ClosetItem item;
  const _ClosetItemCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _buildImage()),
          Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            item.presetName ?? item.label,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildImage() {
    if (item.presetAssetPath != null) {
      return Image.asset(
        item.presetAssetPath!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    }
    if (item.regeneratedImage != null) {
      return Image.memory(item.regeneratedImage!, fit: BoxFit.cover);
    }
    if (item.rawCrop != null) {
      return Image.memory(item.rawCrop!, fit: BoxFit.cover);
    }
    return _placeholder();
  }

  Widget _placeholder() => Container(
        color: AppColors.surfaceElevated,
        child: const Center(
          child: Icon(
            Icons.checkroom_outlined,
            color: AppColors.textMuted,
            size: 32,
          ),
        ),
      );
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String subMessage;

  const _EmptyState({
    required this.icon,
    required this.message,
    required this.subMessage,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.textMuted, size: 56),
            const SizedBox(height: 20),
            Text(
              message,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              subMessage,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 15,
                height: 1.6,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
