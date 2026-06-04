import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../main.dart';
import 'login_page.dart';
import 'game_library_page.dart';

class StartPage extends StatefulWidget {
  final String username;
  const StartPage({super.key, required this.username});

  @override
  State<StartPage> createState() => _StartPageState();
}

class _StartPageState extends State<StartPage>
    with TickerProviderStateMixin {
  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;
  late AnimationController _floatCtrl;

  String get _currentUsername {
    final user = FirebaseAuth.instance.currentUser;
    return user?.displayName ?? widget.username;
  }

  @override
  void initState() {
    super.initState();

    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.96, end: 1.04)
        .animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));

    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _fadeCtrl.dispose();
    _floatCtrl.dispose();
    super.dispose();
  }

  void _goLibrary() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, a, __) =>
            GameLibraryPage(username: _currentUsername),
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child),
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  void _logOut() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          // ── Background gradient ──
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? const [
                        Color(0xFF0A0A16),
                        Color(0xFF12122A),
                        Color(0xFF1A1040),
                      ]
                    : const [
                        Color(0xFFD8D0F8),
                        Color(0xFFCEE8F8),
                        Color(0xFFF8EDD0),
                      ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),

          // ── Floating decorative circles ──
          ..._buildFloatingCircles(isDark),

          // ── Grid dots pattern ──
          CustomPaint(
            size: MediaQuery.of(context).size,
            painter: _DotGridPainter(isDark: isDark),
          ),

          // ── Main content ──
          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Column(
                children: [
                  // Top bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Logo pill - thêm Flexible
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withOpacity(0.08)
                                  : Colors.black.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withOpacity(0.12)
                                    : Colors.black.withOpacity(0.08),
                              ),
                            ),
                            child: Text(
                              '🎮 GameZone',
                              style: TextStyle(
                                color: isDark ? Colors.white70 : AppColors.darkBg,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(width: 8),

                        // User info - thêm Flexible
                        Flexible(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  _currentUsername,
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white70
                                        : AppColors.darkBg.withOpacity(0.9),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              UserAvatar(name: _currentUsername),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  // ── Center hero ──
                  Column(
                    children: [
                      // Game icons row
                      _buildGameIconsRow(isDark),
                      const SizedBox(height: 32),

                      // Title
                      ShaderMask(
                        shaderCallback: (bounds) => LinearGradient(
                          colors: isDark
                              ? const [
                                  Color(0xFF8B8BFF),
                                  Color(0xFFFF8BC8),
                                  Color(0xFFFFD08B),
                                ]
                              : const [
                                  Color(0xFF5252CC),
                                  Color(0xFFCC52A0),
                                  Color(0xFFCC8800),
                                ],
                        ).createShader(bounds),
                        child: const Text(
                          'Game Collection',
                          style: TextStyle(
                            fontSize: 42,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Thư viện game giải trí của bạn',
                        style: TextStyle(
                          fontSize: 15,
                          color: isDark
                              ? Colors.white38
                              : Colors.black.withOpacity(0.6),
                          fontWeight: FontWeight.w400,
                          letterSpacing: 0.3,
                        ),
                      ),

                      const SizedBox(height: 48),

                      // ── Start button ──
                      AnimatedBuilder(
                        animation: _pulseAnim,
                        builder: (_, child) => Transform.scale(
                          scale: _pulseAnim.value,
                          child: child,
                        ),
                        child: GestureDetector(
                          onTap: _goLibrary,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 52, vertical: 18),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: isDark
                                    ? const [
                                        Color(0xFF6B5CE7),
                                        Color(0xFF4A3FC9),
                                      ]
                                    : const [
                                        Color(0xFF7B6CF7),
                                        Color(0xFF5A4FD9),
                                      ],
                              ),
                              borderRadius: BorderRadius.circular(50),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF6B5CE7)
                                      .withOpacity(isDark ? 0.5 : 0.35),
                                  blurRadius: 24,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.play_arrow_rounded,
                                    color: Colors.white, size: 24),
                                const SizedBox(width: 8),
                                const Text(
                                  'Bắt đầu',
                                  style: TextStyle(
                                    fontSize: 20,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const Spacer(),

                  // ── Bottom: Log out ──
                  Padding(
                    padding: const EdgeInsets.only(bottom: 36),
                    child: TextButton.icon(
                      onPressed: _logOut,
                      icon: Icon(Icons.logout_rounded,
                          color: AppColors.accent.withOpacity(0.7), size: 18),
                      label: Text(
                        'Đăng xuất',
                        style: TextStyle(
                          color: AppColors.accent.withOpacity(0.7),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGameIconsRow(bool isDark) {
    final icons = [
      ('🧩', 'Sudoku'),
      ('💣', 'Dò Mìn'),
      ('🟦', 'Tetris'),
      ('🔢', '2048'),
    ];

    return AnimatedBuilder(
      animation: _floatCtrl,
      builder: (_, __) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: icons.asMap().entries.map((e) {
            final i = e.key;
            final item = e.value;
            // offset lệch pha nhau
            final phase = (i / icons.length) * pi;
            final floatOffset =
                sin(_floatCtrl.value * pi * 2 + phase) * 6;

            return Transform.translate(
              offset: Offset(0, floatOffset),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 8),
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withOpacity(0.07)
                      : Colors.black.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withOpacity(0.1)
                        : Colors.black.withOpacity(0.15),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(item.$1,
                        style: const TextStyle(fontSize: 24)),
                    const SizedBox(height: 2),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          item.$2,
                          style: TextStyle(
                            fontSize: 10,
                            color: isDark ? Colors.white38 : Colors.black.withOpacity(0.6),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  List<Widget> _buildFloatingCircles(bool isDark) {
    return [
      Positioned(
        top: -60,
        left: -40,
        child: _GlowCircle(
          size: 220,
          color: const Color(0xFF6B5CE7).withOpacity(isDark ? 0.18 : 0.10),
        ),
      ),
      Positioned(
        bottom: 80,
        right: -60,
        child: _GlowCircle(
          size: 260,
          color: const Color(0xFFE7805C).withOpacity(isDark ? 0.13 : 0.08),
        ),
      ),
      Positioned(
        top: 200,
        right: 20,
        child: _GlowCircle(
          size: 120,
          color: const Color(0xFF5CE7C8).withOpacity(isDark ? 0.12 : 0.08),
        ),
      ),
    ];
  }
}

// ── Dot grid painter ──────────────────────────────────────────────────────────
class _DotGridPainter extends CustomPainter {
  final bool isDark;
  _DotGridPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isDark
          ? Colors.white.withOpacity(0.04)
          : Colors.black.withOpacity(0.04)
      ..style = PaintingStyle.fill;

    const spacing = 28.0;
    for (double x = 0; x < size.width; x += spacing) {
      for (double y = 0; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1.5, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotGridPainter old) => false;
}

// ── Glow circle ───────────────────────────────────────────────────────────────
class _GlowCircle extends StatelessWidget {
  final double size;
  final Color color;
  const _GlowCircle({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
      ),
    );
  }
}