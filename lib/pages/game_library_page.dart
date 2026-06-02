import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../main.dart';
import 'login_page.dart';
import 'settings_page.dart';
import 'sudoku_page.dart';
import 'minesweeper_page.dart';
import 'game_2048_page.dart';
import 'tetris_page.dart';
import '../utils/sudoku_generator.dart';
import 'achievements_page.dart';
import '../services/audio_service.dart';

class GameLibraryPage extends StatefulWidget {
  final String username;
  const GameLibraryPage({super.key, required this.username});

  @override
  State<GameLibraryPage> createState() => _GameLibraryPageState();
}

class _GameLibraryPageState extends State<GameLibraryPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _gridCtrl;

  static const Map<String, IconData> _gameIcons = {
    'sudoku':      Icons.grid_4x4_rounded,
    'minesweeper': Icons.dangerous_rounded,
    'tetris':      Icons.view_comfy_rounded,
    'game_2048':   Icons.apps_rounded,
  };

  static const Map<String, String> _gameImages = {
    'sudoku':      'assets/images/sudoku.png',
    'minesweeper': 'assets/images/domin.png',
    'tetris':      'assets/images/tetris.png',
    'game_2048':   'assets/images/2048.png',
  };

  static const Map<String, BgmTrack> _gameBgm = {
    'sudoku':      BgmTrack.sudoku,
    'minesweeper': BgmTrack.minesweeper,
    'tetris':      BgmTrack.tetris,
    'game_2048':   BgmTrack.game2048,
  };

  @override
  void initState() {
    super.initState();
    _gridCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();

    // Phát nhạc menu khi vào sảnh (bao gồm cả lúc quay về từ game)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AudioService.instance.playBgm(BgmTrack.menu);
    });
  }

  @override
  void dispose() {
    _gridCtrl.dispose();
    super.dispose();
  }

  // ── Điều hướng đến game ───────────────────────────────────────────────────
  Future<void> _navigateToGame(Map<String, dynamic> game) async {
    final gameId = game['gameId'] as String? ?? '';
    if (!(game['isActive'] as bool? ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${game['title']} chưa khả dụng!'),
          duration: const Duration(seconds: 1),
        ),
      );
      return;
    }

    Widget? page;
    switch (gameId) {
      case 'sudoku':
        page = const SudokuPage(difficulty: SudokuDifficulty.easy);
        break;
      case 'minesweeper':
        page = const MinesweeperPage();
        break;
      case 'game_2048':
        page = const Game2048Page();
        break;
      case 'tetris':
        page = const TetrisPage();
        break;
      default:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${game['title']} chưa khả dụng!'),
            duration: const Duration(seconds: 1),
          ),
        );
        return;
    }

    // Phát nhạc game trước khi navigate
    final gameBgm = _gameBgm[gameId];
    if (gameBgm != null) {
      await AudioService.instance.playBgm(gameBgm);
    } else {
      await AudioService.instance.stopBgm();
    }

    if (!mounted) return;

    // Khi quay về → phát lại nhạc menu
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page!),
    );

    // Phát lại nhạc menu sau khi back về
    if (mounted) {
      await Future.delayed(const Duration(milliseconds: 1500));
      await AudioService.instance.playBgm(BgmTrack.menu);
    }
  }

  Future<void> _logout() async {
    await AudioService.instance.stopBgm();
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (_) => false,
    );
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
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('games')
            .orderBy('title')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Lỗi tải danh sách game: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('Chưa có game nào!'));
          }

          final games = snapshot.data!.docs
              .map((doc) => doc.data() as Map<String, dynamic>)
              .toList();

          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: GridView.builder(
              itemCount: games.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                childAspectRatio: 1.2,
              ),
              itemBuilder: (_, i) {
                final game = games[i];
                final gameId = game['gameId'] as String? ?? '';
                final isActive = game['isActive'] as bool? ?? false;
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
                      title: game['title'] as String? ?? 'Game',
                      icon: _gameIcons[gameId] ?? Icons.games_rounded,
                      image: _gameImages[gameId],
                      isActive: isActive,
                      onTap: () => _navigateToGame(game),
                    ),
                  ),
                );
              },
            ),
          );
        },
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

            ListTile(
              leading: const Icon(Icons.emoji_events_rounded, color: Colors.amber),
              title: Text('Thành tựu', style: TextStyle(color: textColor)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AchievementsPage()),
                );
              },
            ),

            const Divider(),

            ListTile(
              leading: const Icon(Icons.logout_rounded, color: AppColors.accent),
              title: const Text(
                'Log out',
                style: TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onTap: _logout,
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
  final bool isActive;
  final VoidCallback? onTap;

  const GameCard({
    super.key,
    required this.title,
    required this.icon,
    this.image,
    this.isActive = true,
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
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _pressCtrl, curve: Curves.easeInOut),
    );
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
        child: Stack(
          children: [
            Container(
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
                    ? Image.asset(
                        widget.image!,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _buildIconFallback(),
                      )
                    : _buildIconFallback(),
              ),
            ),
            if (!widget.isActive)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Sắp ra mắt',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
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