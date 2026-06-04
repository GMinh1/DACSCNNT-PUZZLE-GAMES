import 'dart:math';
import 'package:flutter/material.dart';
import '../main.dart';
import '../services/auth_service.dart';
import 'register_page.dart';
import 'forgot_password_page.dart';
import 'start_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with TickerProviderStateMixin {
  late AnimationController _enterCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;
  late AnimationController _bgCtrl;

  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _fadeAnim =
        CurvedAnimation(parent: _enterCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _enterCtrl, curve: Curves.easeOut));

    _bgCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    _bgCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _goStart(String username) {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, a, __) => StartPage(username: username),
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child),
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final result = await AuthService.login(
      email: _emailCtrl.text,
      password: _passwordCtrl.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.isSuccess) {
      final username = result.user?.displayName ??
          result.user?.email?.split('@').first ??
          'User';
      _goStart(username);
    } else {
      setState(() => _errorMessage = result.error);
    }
  }

  Future<void> _handleGuest() async {
    _goStart('Guest');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          // ── Animated background ──
          AnimatedBuilder(
            animation: _bgCtrl,
            builder: (_, __) {
              return Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [
                            Color(0xFF08080F),
                            Color(0xFF0F0F20),
                            Color(0xFF160D2E),
                          ]
                        : const [
                            Color(0xFFDDD8F5),
                            Color(0xFFD0E8F8),
                            Color(0xFFF5E8D0),
                          ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              );
            },
          ),

          // ── Decorative orbs ──
          _buildOrbs(isDark),

          // ── Dot grid ──
          CustomPaint(
            size: MediaQuery.of(context).size,
            painter: _DotGridPainter(isDark: isDark),
          ),

          // ── Main content ──
          SafeArea(
            child: Row(
              children: [
                // Left panel (visible on wide screens)
                if (MediaQuery.of(context).size.width > 800)
                  Expanded(
                    child: _buildLeftPanel(isDark),
                  ),

                // Form panel
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 36),
                    child: FadeTransition(
                      opacity: _fadeAnim,
                      child: SlideTransition(
                        position: _slideAnim,
                        child: _buildForm(isDark),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Dark mode toggle ──
          Positioned(
            bottom: 24,
            right: 24,
            child: _ThemeToggle(),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftPanel(bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(48),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Logo
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                colors: [Color(0xFF7B6CF7), Color(0xFF5A4FD9)],
              ),
            ),
            child: const Icon(Icons.sports_esports_rounded,
                color: Colors.white, size: 30),
          ),
          const SizedBox(height: 32),
          Text(
            'Game\nCollection',
            style: TextStyle(
              fontSize: 52,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : AppColors.darkBg,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Thư viện game trí tuệ —\nSudoku, Tetris, 2048 & nhiều hơn nữa.',
            style: TextStyle(
              fontSize: 16,
              color: isDark ? Colors.white38 : Colors.black54,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 40),
          // Game badges
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ['🧩 Sudoku', '💣 Dò Mìn', '🟦 Tetris', '🔢 2048']
                .map((g) => Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withOpacity(0.07)
                            : Colors.black.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withOpacity(0.1)
                              : Colors.black.withOpacity(0.07),
                        ),
                      ),
                      child: Text(
                        g,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.white60 : AppColors.darkBg,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildForm(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 80),

        // Mobile logo
        if (MediaQuery.of(context).size.width <= 800) ...[
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  colors: [Color(0xFF7B6CF7), Color(0xFF5A4FD9)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6B5CE7).withOpacity(0.4),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(Icons.sports_esports_rounded,
                  color: Colors.white, size: 34),
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              'Game Collection',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : AppColors.darkBg,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Đăng nhập để tiếp tục',
              style: TextStyle(
                fontSize: 14,
                color: isDark ? Colors.white38 : Colors.black54,
              ),
            ),
          ),
          const SizedBox(height: 36),
        ] else ...[
          Text(
            'Chào mừng trở lại',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : AppColors.darkBg,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Đăng nhập để tiếp tục chơi',
            style: TextStyle(
              fontSize: 15,
              color: isDark ? Colors.white38 : Colors.black54,
            ),
          ),
          const SizedBox(height: 36),
        ],

        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_errorMessage != null) ...[
                _ErrorBanner(message: _errorMessage!),
                const SizedBox(height: 16),
              ],

              // Email
              Text('Email',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white60 : Colors.black54,
                  )),
              const SizedBox(height: 8),
              _AuthTextField(
                controller: _emailCtrl,
                hint: 'example@email.com',
                icon: Icons.email_outlined,
                isDark: isDark,
                keyboardType: TextInputType.emailAddress,
                validator: (v) {
                  if (v == null || v.trim().isEmpty)
                    return 'Vui lòng nhập email';
                  if (!RegExp(r'^[\w-.]+@([\w-]+\.)+[\w]{2,}$')
                      .hasMatch(v.trim()))
                    return 'Email không hợp lệ';
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Password
              Text('Mật khẩu',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white60 : Colors.black54,
                  )),
              const SizedBox(height: 8),
              _AuthTextField(
                controller: _passwordCtrl,
                hint: '••••••••',
                icon: Icons.lock_outline_rounded,
                isDark: isDark,
                obscureText: _obscurePassword,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 20,
                    color: isDark ? Colors.white38 : Colors.black38,
                  ),
                  onPressed: () => setState(
                      () => _obscurePassword = !_obscurePassword),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty)
                    return 'Vui lòng nhập mật khẩu';
                  return null;
                },
              ),

              // Quên mật khẩu
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const ForgotPasswordPage()),
                  ),
                  child: Text(
                    'Quên mật khẩu?',
                    style: TextStyle(
                        color: const Color(0xFF7B6CF7), fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(height: 4),

              // Nút đăng nhập
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6B5CE7),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Đăng nhập',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 12),

              // Divider
              Row(
                children: [
                  Expanded(
                    child: Divider(
                      color: isDark
                          ? Colors.white12
                          : Colors.black12,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'hoặc',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white30 : Colors.black26,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Divider(
                      color: isDark
                          ? Colors.white12
                          : Colors.black12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Guest button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: _handleGuest,
                  icon: Icon(
                    Icons.person_outline_rounded,
                    size: 20,
                    color: isDark ? Colors.white60 : AppColors.darkBg,
                  ),
                  label: Text(
                    'Tiếp tục không cần tài khoản',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white60 : AppColors.darkBg,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: isDark
                          ? Colors.white.withOpacity(0.15)
                          : Colors.black.withOpacity(0.25),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // Đăng ký
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Chưa có tài khoản? ',
                      style: TextStyle(
                        color: isDark ? Colors.white38 : Colors.black54,
                        fontSize: 14,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const RegisterPage()),
                      ),
                      child: Text(
                        'Đăng ký ngay',
                        style: TextStyle(
                          color: const Color(0xFF7B6CF7),
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 80),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOrbs(bool isDark) {
    return Stack(
      children: [
        Positioned(
          top: -80,
          left: -60,
          child: _Orb(
            size: 280,
            color: const Color(0xFF6B5CE7).withOpacity(isDark ? 0.20 : 0.12),
          ),
        ),
        Positioned(
          bottom: 60,
          right: -80,
          child: _Orb(
            size: 320,
            color: const Color(0xFFE75CA8).withOpacity(isDark ? 0.14 : 0.08),
          ),
        ),
        Positioned(
          top: MediaQuery.of(context).size.height * 0.4,
          left: MediaQuery.of(context).size.width * 0.5,
          child: _Orb(
            size: 160,
            color: const Color(0xFF5CE7C8).withOpacity(isDark ? 0.12 : 0.07),
          ),
        ),
      ],
    );
  }
}

// ── Theme toggle ──────────────────────────────────────────────────────────────
class _ThemeToggle extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, mode, __) {
        final isCurrentlyDark = mode == ThemeMode.dark;
        return GestureDetector(
          onTap: () => themeNotifier.value =
              isCurrentlyDark ? ThemeMode.light : ThemeMode.dark,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withOpacity(0.10)
                  : Colors.black.withOpacity(0.07),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark ? Colors.white24 : Colors.black12,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isCurrentlyDark
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded,
                  size: 16,
                  color: isDark ? Colors.white60 : AppColors.darkBg,
                ),
                const SizedBox(width: 6),
                Text(
                  isCurrentlyDark ? 'Dark' : 'Light',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white60 : AppColors.darkBg,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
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
          ? Colors.white.withOpacity(0.035)
          : Colors.black.withOpacity(0.035)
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

// ── Orb ───────────────────────────────────────────────────────────────────────
class _Orb extends StatelessWidget {
  final double size;
  final Color color;
  const _Orb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

// ── Widget phụ ────────────────────────────────────────────────────────────────
class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message,
                style: const TextStyle(color: Colors.red, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class _AuthTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final bool isDark;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;

  const _AuthTextField({
    required this.controller,
    required this.hint,
    required this.icon,
    required this.isDark,
    this.obscureText = false,
    this.keyboardType,
    this.suffixIcon,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      validator: validator,
      style: TextStyle(
        color: isDark ? Colors.white : AppColors.darkBg,
        fontSize: 15,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          color: isDark ? Colors.white24 : Colors.black38,
          fontSize: 15,
        ),
        prefixIcon: Icon(icon,
            size: 20,
            color: isDark ? Colors.white38 : Colors.black54),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: isDark
            ? Colors.white.withOpacity(0.06)
            : Colors.black.withOpacity(0.07),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: isDark
                ? Colors.white.withOpacity(0.1)
                : Colors.black.withOpacity(0.18),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
              color: Color(0xFF7B6CF7), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
            horizontal: 16, vertical: 16),
      ),
    );
  }
}