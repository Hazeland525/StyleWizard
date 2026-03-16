import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import 'live_session_screen.dart';

class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _fadeCtrl;
  late final AnimationController _dressCtrl;
  late final Animation<double> _fadeIn;
  late final Animation<double> _dressProgress;

  @override
  void initState() {
    super.initState();

    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _fadeIn = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);

    _dressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    _dressProgress = CurvedAnimation(parent: _dressCtrl, curve: Curves.easeInOut);

    _fadeCtrl.forward();
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _dressCtrl.forward();
    });

    // Subtle idle shimmer after draw-in
    _dressCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        _dressCtrl.repeat(reverse: true, min: 0.92, max: 1.0);
      }
    });
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _dressCtrl.dispose();
    super.dispose();
  }

  void _onStart() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const LiveSessionScreen(),
        transitionDuration: const Duration(milliseconds: 600),
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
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
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 80),
                // App title
                Text(
                  'STYLE',
                  style: GoogleFonts.instrumentSans(
                    fontSize: 52,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    letterSpacing: 4,
                    height: 1.0,
                  ),
                ),
                Text(
                  'WIZARD',
                  style: const TextStyle(
                    fontFamily: 'CanelaCondensed',
                    fontSize: 56,
                    fontWeight: FontWeight.w300,
                    fontStyle: FontStyle.italic,
                    color: AppColors.gold,
                    letterSpacing: 2,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  "Don't know which clothes to wear?\nSimulate it on the go!",
                  style: TextStyle(
                    fontSize: 16,
                    color: AppColors.textSecondary,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 48),
                // Dress illustration
                Expanded(
                  child: Center(
                    child: AnimatedBuilder(
                      animation: _dressProgress,
                      builder: (_, __) => CustomPaint(
                        painter: _DressPainter(progress: _dressProgress.value),
                        size: const Size(180, 240),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                // CTA button
                GestureDetector(
                  onTap: _onStart,
                  child: Row(
                    children: [
                Text(
                  'START JOURNEY',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    letterSpacing: 3,
                    decoration: TextDecoration.underline,
                    decorationColor: AppColors.textPrimary,
                    decorationThickness: 1.2,
                  ),
                ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.arrow_forward,
                        color: AppColors.gold,
                        size: 18,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Dress outline painter ────────────────────────────────────────────────────

class _DressPainter extends CustomPainter {
  final double progress;
  const _DressPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = _buildDressPath(size);
    final metrics = path.computeMetrics().toList();
    final totalLength = metrics.fold(0.0, (sum, m) => sum + m.length);
    final drawn = totalLength * progress;

    double remaining = drawn;
    for (final metric in metrics) {
      if (remaining <= 0) break;
      final extract = metric.extractPath(0, math.min(remaining, metric.length));
      canvas.drawPath(extract, paint);
      remaining -= metric.length;
    }
  }

  Path _buildDressPath(Size s) {
    final w = s.width;
    final h = s.height;

    final path = Path();

    // Left strap
    path.moveTo(w * 0.33, 0);
    path.lineTo(w * 0.33, h * 0.14);

    // Left bodice curve
    path.cubicTo(
      w * 0.18, h * 0.18,
      w * 0.06, h * 0.28,
      w * 0.02, h * 0.40,
    );

    // Left skirt flare
    path.cubicTo(
      w * -0.04, h * 0.55,
      w * 0.00, h * 0.75,
      w * 0.08, h,
    );

    // Bottom hem
    path.lineTo(w * 0.92, h);

    // Right skirt flare
    path.cubicTo(
      w * 1.00, h * 0.75,
      w * 1.04, h * 0.55,
      w * 0.98, h * 0.40,
    );

    // Right bodice curve
    path.cubicTo(
      w * 0.94, h * 0.28,
      w * 0.82, h * 0.18,
      w * 0.67, h * 0.14,
    );

    // Right strap
    path.lineTo(w * 0.67, 0);

    // Neckline
    path.moveTo(w * 0.33, h * 0.14);
    path.quadraticBezierTo(w * 0.50, h * 0.22, w * 0.67, h * 0.14);

    // Waist line
    path.moveTo(w * 0.05, h * 0.44);
    path.quadraticBezierTo(w * 0.50, h * 0.52, w * 0.95, h * 0.44);

    return path;
  }

  @override
  bool shouldRepaint(_DressPainter old) => old.progress != progress;
}
