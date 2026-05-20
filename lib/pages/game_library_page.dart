import 'package:flutter/material.dart';
import '../main.dart';
import 'login_page.dart';
import 'settings_page.dart';
import 'sudoku_page.dart';
import '../utils/sudoku_generator.dart';

class GameLibraryPage extends StatefulWidget {
  final String username;
  const GameLibraryPage({super.key, required this.username});

  @override
  State<GameLibraryPage> createState() => _GameLibraryPageState();
}

class _GameLibraryPageState extends State<GameLibraryPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _gridCtrl;

  final List<Map<String, dynamic>> _games = [
    {
      'title': 'Sudoku',
      'icon': Icons.grid_4x4_rounded,
      'image': 'assets/images/sudoku.png',
    },
    {
      'title': 'Dò mìn',
      'icon': Icons.dangerous_rounded,
      'image': 'assets/images/domin.png',
    },
    {
      'title': 'Tetris',
      'icon': Icons.view_comfy_rounded,
      'image': 'assets/images/tetris.png',
    },
    {
      'title': '2048',
      'icon': Icons.apps_rounded,
      'image': 'assets/images/2048.png',
    },
  ];

  @override
  void initState() {
    super.initState();
    _gridCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
  }

  @override
  void dispose() {
    _gridCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: const Icon(Icons.menu_rounded, size: 28),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
        title: const Text(
          'Library',
          style: TextStyle(
            color: Color(0xFF9E9E9E),
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          Row(
            children: [
              Text(
                widget.username,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 10),
              UserAvatar(name: widget.username),
              const SizedBox(width: 16),
            ],
          ),
        ],
      ),
      drawer: _buildDrawer(context),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: GridView.builder(
          itemCount: _games.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: 0.9, // thấp hơn so với 0.9
          ),
          itemBuilder: (_, i) {
            final delay = i * 0.15;
            final anim = CurvedAnimation(
              parent: _gridCtrl,
              curve: Interval(delay, delay + 0.5, curve: Curves.easeOut),
            );
            return FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.2),
                  end: Offset.zero,
                ).animate(anim),
                child: GameCard(
                  title: _games[i]['title'] as String,
                  icon: _games[i]['icon'] as IconData,
                  image: _games[i]['image'] as String?,
                  onTap: () {
                    if (_games[i]['title'] == 'Sudoku') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SudokuPage(
                            difficulty: SudokuDifficulty.easy,
                          ),
                        ),
                      );
                    }
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.darkBg;
    final iconColor = isDark
        ? Colors.white70
        : AppColors.darkBg.withOpacity(0.6);

    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  UserAvatar(name: widget.username),
                  const SizedBox(width: 12),
                  Text(
                    widget.username,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),

            // ── Settings ──
            ListTile(
              leading: Icon(Icons.settings_rounded, color: iconColor),
              title: Text('Settings', style: TextStyle(color: textColor)),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsPage()),
                );
              },
            ),

            const Divider(),

            // ── Log out ──
            ListTile(
              leading: const Icon(
                Icons.logout_rounded,
                color: AppColors.accent,
              ),
              title: const Text(
                'Log out',
                style: TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onTap: () {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginPage()),
                  (_) => false,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Game Card widget
// ─────────────────────────────────────────────
class GameCard extends StatefulWidget {
  final String title;
  final IconData icon;
  final String? image;
  final VoidCallback? onTap;

  const GameCard({
    super.key,
    required this.title,
    required this.icon,
    this.image,
    this.onTap,
  });

  @override
  State<GameCard> createState() => _GameCardState();
}

class _GameCardState extends State<GameCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _pressCtrl;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scaleAnim = Tween<double>(
      begin: 1.0,
      end: 0.95,
    ).animate(CurvedAnimation(parent: _pressCtrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.darkCard : AppColors.lightCard;

    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => _pressCtrl.forward(),
      onTapUp: (_) => _pressCtrl.reverse(),
      onTapCancel: () => _pressCtrl.reverse(),
      child: ScaleTransition(
        scale: _scaleAnim,
        child: Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.35 : 0.12),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: widget.image != null
                // ── Có ảnh: hiện ảnh full card, không có text ──
                ? Image.asset(
                    widget.image!,
                    width: double.infinity,
                    height: double.infinity,
                    fit: BoxFit.cover,
                    // Nếu ảnh lỗi thì fallback về icon
                    errorBuilder: (_, __, ___) => _buildIconFallback(),
                  )
                // ── Không có ảnh: hiện icon + text như cũ ──
                : _buildIconFallback(),
          ),
        ),
      ),
    );
  }

  Widget _buildIconFallback() {
    return Stack(
      children: [
        Positioned(
          bottom: -10,
          right: -10,
          child: Icon(
            widget.icon,
            size: 90,
            color: Colors.black.withOpacity(0.06),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title,
                style: const TextStyle(
                  color: AppColors.gameTitle,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColors.gameTitle,
                ),
              ),
              const Spacer(),
              Icon(
                widget.icon,
                size: 38,
                color: AppColors.gameTitle.withOpacity(0.55),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ],
    );
  }
}