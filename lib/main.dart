import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'services/audio_service.dart';
import 'firebase_options.dart';
import 'pages/login_page.dart';
import 'pages/start_page.dart';

// ─────────────────────────────────────────────
//  Global theme notifier
// ─────────────────────────────────────────────
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.dark);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await AudioService.instance.stopBgm();
  await AudioService.instance.init();
  runApp(const GameCollectionApp());
}

class GameCollectionApp extends StatelessWidget {
  const GameCollectionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, mode, __) {
        return MaterialApp(
          title: 'Game Collection',
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: _buildTheme(Brightness.light),
          darkTheme: _buildTheme(Brightness.dark),
          home: StreamBuilder<User?>(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, snapshot) {
              // Đang kiểm tra trạng thái đăng nhập
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              // Đã đăng nhập → vào thẳng StartPage
              if (snapshot.hasData && snapshot.data != null) {
                final username = snapshot.data!.displayName ??
                    snapshot.data!.email?.split('@').first ??
                    'User';
                return StartPage(username: username);
              }
              // Chưa đăng nhập → LoginPage
              return const LoginPage();
            },
          ),
        );
      },
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;

    final textTheme = GoogleFonts.balooBhai2TextTheme(
      isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      colorScheme: isDark
          ? const ColorScheme.dark(
              primary: AppColors.accent,
              surface: AppColors.darkSurface,
            )
          : const ColorScheme.light(
              primary: AppColors.accent,
              surface: AppColors.lightSurface,
            ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.balooBhai2(
          color: isDark ? Colors.white : AppColors.darkBg,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
        iconTheme: IconThemeData(
          color: isDark ? Colors.white : AppColors.darkBg,
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor:
            isDark ? AppColors.darkSurface : AppColors.lightSurface,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.accent
              : (isDark ? const Color(0xFF3A3A4A) : Colors.black26),
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Design tokens
// ─────────────────────────────────────────────
class AppColors {
  AppColors._();

  static const Color accent = Color(0xFFE53935);
  static const Color blue = Color(0xFF29B6F6);
  static const Color green = Color(0xFF43A047);
  static const Color gameTitle = Color(0xFF4B5FE8);

  static const Color darkBg = Color(0xFF181824);
  static const Color darkSurface = Color(0xFF23233A);
  static const Color darkCard = Color(0xFFD6D6E0);

  static const Color lightBg = Color.fromARGB(255, 255, 250, 226);
  static const Color lightSurface = Color.fromARGB(255, 255, 247, 203);
  static const Color lightCard = Color(0xFFE2E2EC);
}

// ─────────────────────────────────────────────
//  Shared widgets
// ─────────────────────────────────────────────

/// Nút bo tròn dùng chung
class RoundedButton extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback? onTap;
  final double? width;
  final Widget? child;

  const RoundedButton({
    super.key,
    required this.label,
    required this.color,
    this.onTap,
    this.textColor = Colors.white,
    this.width,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width ?? double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: textColor,
          elevation: 4,
          shadowColor: color.withOpacity(0.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
        child: child ??
            Text(
              label,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: textColor,
                letterSpacing: 0.4,
              ),
            ),
      ),
    );
  }
}

/// Avatar chữ cái đầu tên user
class UserAvatar extends StatelessWidget {
  final String name;
  const UserAvatar({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: const Color(0xFFE0E0E0),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        name[0].toUpperCase(),
        style: const TextStyle(
          color: AppColors.darkBg,
          fontWeight: FontWeight.w800,
          fontSize: 16,
        ),
      ),
    );
  }
}

/// Nền gradient — tự đổi theo theme sáng/tối
class AppGradientBackground extends StatelessWidget {
  final Widget child;
  const AppGradientBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [
                  Color(0xFF0F0F1E),
                  Color.fromARGB(255, 58, 58, 90),
                  Color.fromARGB(255, 65, 65, 110),
                ]
              : const [
                  Color.fromARGB(255, 247, 246, 188),
                  Color.fromARGB(255, 255, 255, 234),
                  Color.fromARGB(255, 255, 255, 255),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: child,
    );
  }
}