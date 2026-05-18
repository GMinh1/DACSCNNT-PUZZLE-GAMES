import 'package:flutter/material.dart';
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
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(
      begin: 0.92,
      end: 1.08,
    ).animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  void _goLibrary() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, a, __) => GameLibraryPage(username: widget.username),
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
    final textColor = isDark ? Colors.white : AppColors.darkBg;
    final borderColor = isDark
        ? Colors.white.withOpacity(0.5)
        : AppColors.darkBg.withOpacity(0.4);
    final btnBgColor = isDark
        ? Colors.white.withOpacity(0.05)
        : AppColors.darkBg.withOpacity(0.05);

    return Scaffold(
      body: AppGradientBackground(
        child: SafeArea(
          child: Stack(
            children: [
              // ── Top-right: username + avatar ──
              Positioned(
                top: 12,
                right: 16,
                child: Row(
                  children: [
                    Text(
                      widget.username,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 10),
                    UserAvatar(name: widget.username),
                  ],
                ),
              ),

              // ── Center content ──
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Game Collection',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w300,
                        color: textColor,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 60),

                    // ── Animated <Start> button ──
                    GestureDetector(
                      onTap: _goLibrary,
                      child: AnimatedBuilder(
                        animation: _pulseAnim,
                        builder: (_, child) => Transform.scale(
                          scale: _pulseAnim.value,
                          child: child,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 36,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: borderColor, width: 2),
                            borderRadius: BorderRadius.circular(12),
                            color: btnBgColor,
                          ),
                          child: Text(
                            '<Start>',
                            style: TextStyle(
                              fontSize: 30,
                              color: textColor,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Log out ──
              Positioned(
                bottom: 48,
                left: 0,
                right: 0,
                child: Center(
                  child: RoundedButton(
                    label: 'Log out',
                    color: AppColors.accent,
                    width: 160,
                    onTap: _logOut,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
