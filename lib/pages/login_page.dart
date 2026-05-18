import 'package:flutter/material.dart';
import '../main.dart';
import 'start_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward();
    _fadeAnim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _goStart(String username) {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, a, __) => StartPage(username: username),
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child),
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : AppColors.darkBg;
    final iconBorderColor = isDark
        ? Colors.white.withOpacity(0.1)
        : Colors.black.withOpacity(0.08);
    final iconBgColor = isDark
        ? Colors.white.withOpacity(0.06)
        : Colors.black.withOpacity(0.04);

    return Scaffold(
      body: AppGradientBackground(
        child: SafeArea(
          child: Stack(
            children: [
              // ── Nội dung chính căn giữa ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 44),
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: SlideTransition(
                    position: _slideAnim,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // ── Logo icon ──
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: iconBgColor,
                            border: Border.all(
                              color: iconBorderColor,
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            Icons.sports_esports_rounded,
                            size: 56,
                            color: isDark
                                ? Colors.white70
                                : AppColors.darkBg.withOpacity(0.6),
                          ),
                        ),

                        const SizedBox(height: 28),

                        // ── Title ──
                        Text(
                          'Game Collection',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w300,
                            color: titleColor,
                            letterSpacing: 1.2,
                            height: 1.2,
                          ),
                        ),

                        const SizedBox(height: 64),

                        // ── Sign in ──
                        RoundedButton(
                          label: 'Sign in',
                          color: AppColors.blue,
                          onTap: () => _goStart('User'),
                        ),
                        const SizedBox(height: 16),

                        // ── Login ──
                        RoundedButton(
                          label: 'Login',
                          color: AppColors.green,
                          onTap: () => _goStart('User'),
                        ),
                        const SizedBox(height: 16),

                        // ── Guess ──
                        RoundedButton(
                          label: 'Guess',
                          color: isDark ? Colors.white : AppColors.darkBg,
                          textColor: isDark ? AppColors.darkBg : Colors.white,
                          onTap: () => _goStart('Guess'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Nút Dark mode góc dưới phải ──
              Positioned(
                bottom: 24,
                right: 24,
                child: ValueListenableBuilder<ThemeMode>(
                  valueListenable: themeNotifier,
                  builder: (_, mode, __) {
                    final isCurrentlyDark = mode == ThemeMode.dark;
                    return GestureDetector(
                      onTap: () {
                        themeNotifier.value = isCurrentlyDark
                            ? ThemeMode.light
                            : ThemeMode.dark;
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isCurrentlyDark
                              ? Colors.white.withOpacity(0.12)
                              : AppColors.darkBg.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isCurrentlyDark
                                ? Colors.white24
                                : Colors.black12,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isCurrentlyDark
                                  ? Icons.dark_mode_rounded
                                  : Icons.light_mode_rounded,
                              size: 18,
                              color: isCurrentlyDark
                                  ? Colors.white70
                                  : AppColors.darkBg.withOpacity(0.7),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isCurrentlyDark ? 'Dark' : 'Light',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isCurrentlyDark
                                    ? Colors.white70
                                    : AppColors.darkBg.withOpacity(0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
