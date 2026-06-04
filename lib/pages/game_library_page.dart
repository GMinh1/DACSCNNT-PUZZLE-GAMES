import 'dart:math' show cos, sin, pi;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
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
import 'profile_page.dart';

// ── Style config cho từng game ───────────────────────────────────────────────
class _GameStyle {
  final Color bg;
  final Color titleColor;
  final Color lineColor;
  const _GameStyle({
    required this.bg,
    required this.titleColor,
    required this.lineColor,
  });
}

const Map<String, _GameStyle> _gameStyles = {
  'game_2048': _GameStyle(
    bg: Color(0xFFE8A838),
    titleColor: Color(0xFF7A4A00),
    lineColor: Color(0xFF7A4A00),
  ),
  'minesweeper': _GameStyle(
    bg: Color(0xFF2196A8),
    titleColor: Colors.white,
    lineColor: Colors.white,
  ),
  'tetris': _GameStyle(
    bg: Color(0xFF7B4FBF),
    titleColor: Colors.white,
    lineColor: Color(0xFFE0C8FF),
  ),
  'sudoku': _GameStyle(
    bg: Color(0xFF3B9EE0),
    titleColor: Colors.white,
    lineColor: Colors.white,
  ),
};

const Map<String, BgmTrack> _gameBgm = {
  'sudoku': BgmTrack.sudoku,
  'minesweeper': BgmTrack.minesweeper,
  'tetris': BgmTrack.tetris,
  'game_2048': BgmTrack.game2048,
};

// ── Page chính ───────────────────────────────────────────────────────────────
class GameLibraryPage extends StatefulWidget {
  final String username;
  const GameLibraryPage({super.key, required this.username});

  @override
  State<GameLibraryPage> createState() => _GameLibraryPageState();
}

class _GameLibraryPageState extends State<GameLibraryPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _gridCtrl;

  String get _currentUsername {
    final user = FirebaseAuth.instance.currentUser;
    return user?.displayName ?? widget.username;
  }

  @override
  void initState() {
    super.initState();
    _gridCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AudioService.instance.playBgm(BgmTrack.menu);
    });
  }

  @override
  void dispose() {
    _gridCtrl.dispose();
    super.dispose();
  }

  Future<void> _navigateToGame(Map<String, dynamic> game) async {
    final gameId = game['gameId'] as String? ?? '';
    if (!(game['isActive'] as bool? ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${game['title']} chưa khả dụng!'),
        duration: const Duration(seconds: 1),
      ));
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${game['title']} chưa khả dụng!'),
          duration: const Duration(seconds: 1),
        ));
        return;
    }

    await AudioService.instance.onUserInteraction();

    final gameBgm = _gameBgm[gameId];
    if (gameBgm != null) {
      await AudioService.instance.playBgm(gameBgm);
    } else {
      await AudioService.instance.stopBgm();
    }

    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page!));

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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: const Icon(Icons.menu_rounded, size: 28),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
        title: Text(
          'Library',
          style: TextStyle(
            color: isDark ? const Color(0xFF9E9E9E) : const Color(0xFF757575),
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          Row(
            children: [
              Text(
                _currentUsername,
                style: TextStyle(
                  color: isDark ? Colors.white : AppColors.darkBg,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 10),
              UserAvatar(name: _currentUsername),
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
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            child: GridView.builder(
              itemCount: games.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.82,
              ),
              itemBuilder: (_, i) {
                final game = games[i];
                final delay = i * 0.15;
                final anim = CurvedAnimation(
                  parent: _gridCtrl,
                  curve: Interval(delay, delay + 0.5, curve: Curves.easeOut),
                );
                return FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.18),
                      end: Offset.zero,
                    ).animate(anim),
                    child: GameCard(
                      game: game,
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
    final iconColor =
        isDark ? Colors.white70 : AppColors.darkBg.withOpacity(0.6);

    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  UserAvatar(name: _currentUsername),
                  const SizedBox(width: 12),
                  Text(
                    _currentUsername,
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
              leading: const Icon(Icons.person_rounded, color: AppColors.blue),
              title: Text('Hồ sơ', style: TextStyle(color: textColor)),
              onTap: () {
                Navigator.pop(context);
                final user = FirebaseAuth.instance.currentUser;
                if (user == null) {
                  showLoginRequiredDialog(
                    context: context,
                    feature: 'Hồ sơ',
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ProfilePage()),
                  ).then((_) { if (mounted) setState(() {}); });
                }
              },
            ),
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
              leading:
                  const Icon(Icons.emoji_events_rounded, color: Colors.amber),
              title: Text('Thành tựu', style: TextStyle(color: textColor)),
              onTap: () {
                Navigator.pop(context);
                final user = FirebaseAuth.instance.currentUser;
                if (user == null) {
                  showLoginRequiredDialog(
                    context: context,
                    feature: 'Thành tựu',
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AchievementsPage()),
                  );
                }
              },
            ),
            const Divider(),
            ListTile(
              leading:
                  const Icon(Icons.logout_rounded, color: AppColors.accent),
              title: const Text(
                'Log out',
                style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700),
              ),
              onTap: _logout,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Game Card ────────────────────────────────────────────────────────────────
class GameCard extends StatefulWidget {
  final Map<String, dynamic> game;
  final VoidCallback? onTap;
  const GameCard({super.key, required this.game, this.onTap});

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
      duration: const Duration(milliseconds: 120),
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
    final gameId  = widget.game['gameId'] as String? ?? '';
    final title   = widget.game['title']  as String? ?? 'Game';
    final isActive= widget.game['isActive'] as bool? ?? false;
    final style   = _gameStyles[gameId] ??
        const _GameStyle(
          bg: Color(0xFF888888),
          titleColor: Colors.white,
          lineColor: Colors.white54,
        );

    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => _pressCtrl.forward(),
      onTapUp: (_) => _pressCtrl.reverse(),
      onTapCancel: () => _pressCtrl.reverse(),
      child: ScaleTransition(
        scale: _scaleAnim,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              // Nền màu solid
              Container(color: style.bg),

              // Illustration dùng Widget thay vì CustomPainter
              // → tránh lỗi font trên web
              Positioned.fill(
                child: _GameIllustration(gameId: gameId),
              ),

              // Tên game + gạch chân (dùng GoogleFonts bình thường trong Widget)
              Positioned(
                top: 14,
                left: 14,
                right: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.toUpperCase(),
                      style: GoogleFonts.nunito(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: style.titleColor,
                        letterSpacing: 0.5,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      width: 36,
                      height: 2.5,
                      decoration: BoxDecoration(
                        color: style.lineColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              ),

              // Badge "Sắp ra mắt"
              if (!isActive)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Sắp ra mắt',
                      style: GoogleFonts.nunito(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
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

// ── Illustration dùng Widget (không phải CustomPainter) ──────────────────────
// Lý do: GoogleFonts không hoạt động trong CustomPainter trên Flutter Web.
// Dùng Stack + Positioned + Text widget thay thế.
class _GameIllustration extends StatelessWidget {
  final String gameId;
  const _GameIllustration({required this.gameId});

  @override
  Widget build(BuildContext context) {
    switch (gameId) {
      case 'game_2048':   return const _Illus2048();
      case 'minesweeper': return const _IllusMinesweeper();
      case 'tetris':      return const _IllusTetris();
      case 'sudoku':      return const _IllusSudoku();
      default:            return const SizedBox.shrink();
    }
  }
}

// ── Shared tile widget ───────────────────────────────────────────────────────
class _Tile extends StatelessWidget {
  final Color color;
  final String label;
  final Color textColor;
  final double fontSize;
  final double opacity;

  const _Tile({
    required this.color,
    required this.label,
    required this.textColor,
    this.fontSize = 14,
    this.opacity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(opacity),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Center(
        child: Text(
          label,
          style: GoogleFonts.nunito(
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            color: textColor,
          ),
        ),
      ),
    );
  }
}

// ── 2048 Illustration ────────────────────────────────────────────────────────
class _Illus2048 extends StatelessWidget {
  const _Illus2048();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, constraints) {
      final w = constraints.maxWidth;
      final h = constraints.maxHeight;
      final bW = w * 0.74;
      final bH = h * 0.58;
      final bL = w * 0.13;
      final bT = h * 0.34;
      final gap = bW * 0.04;
      final tW = (bW - gap * 3) / 2;
      final tH = (bH - gap * 3) / 2;

      return Stack(
        children: [
          // Board bg
          Positioned(
            left: bL, top: bT, width: bW, height: bH,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFD4891A),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          // Tile 0,0 — 64
          Positioned(
            left: bL + gap, top: bT + gap, width: tW, height: tH,
            child: const _Tile(color: Color(0xFFF5C842), label: '64', textColor: Color(0xFF7A4A00)),
          ),
          // Tile 1,0 — 128
          Positioned(
            left: bL + gap + tW + gap, top: bT + gap, width: tW, height: tH,
            child: const _Tile(color: Color(0xFFEF9A23), label: '128', textColor: Colors.white),
          ),
          // Tile 0,1 — 16 (dim)
          Positioned(
            left: bL + gap, top: bT + gap + tH + gap, width: tW, height: tH,
            child: const _Tile(color: Color(0xFFFFFFFF), label: '16', textColor: Color(0xFF7A4A00), opacity: 0.3),
          ),
          // Tile 1,1 — 2048
          Positioned(
            left: bL + gap + tW + gap, top: bT + gap + tH + gap, width: tW, height: tH,
            child: _Tile(
              color: const Color(0xFFFBBF24),
              label: '2048',
              textColor: Colors.white,
              fontSize: tH * 0.26,
            ),
          ),
        ],
      );
    });
  }
}

// ── Minesweeper Illustration ─────────────────────────────────────────────────
class _IllusMinesweeper extends StatelessWidget {
  const _IllusMinesweeper();

  static const _grid = [
    ['1', '2', 'B'],
    ['3', '1', 'F'],
    ['2', 'B', '1'],
  ];

  static const _numColors = {
    '1': Colors.white,
    '2': Color(0xFFBBF7D0),
    '3': Color(0xFFFCA5A5),
  };

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, constraints) {
      final w = constraints.maxWidth;
      final h = constraints.maxHeight;
      final gap = w * 0.025;
      final sX = w * 0.10;
      final sY = h * 0.34;
      final cW = (w * 0.80 - gap * 2) / 3;
      final cH = cW;

      final cells = <Widget>[];
      for (int row = 0; row < 3; row++) {
        for (int col = 0; col < 3; col++) {
          final val = _grid[row][col];
          final tx = sX + col * (cW + gap);
          final ty = sY + row * (cH + gap);
          final isBomb = val == 'B' || val == 'F';

          cells.add(Positioned(
            left: tx, top: ty, width: cW, height: cH,
            child: Container(
              decoration: BoxDecoration(
                color: isBomb
                    ? const Color(0xFFE05A5A)
                    : const Color(0xFF5BB8C4),
                borderRadius: BorderRadius.circular(cW * 0.18),
              ),
              child: Center(
                child: val == 'B'
                    ? _buildBomb(cW)
                    : val == 'F'
                        ? _buildFlag(cW)
                        : Text(
                            val,
                            style: GoogleFonts.nunito(
                              fontSize: cH * 0.38,
                              fontWeight: FontWeight.w900,
                              color: _numColors[val] ?? Colors.white,
                            ),
                          ),
              ),
            ),
          ));
        }
      }

      return Stack(children: cells);
    });
  }

  Widget _buildBomb(double size) {
    return CustomPaint(
      size: Size(size * 0.6, size * 0.6),
      painter: _BombPainter(),
    );
  }

  Widget _buildFlag(double size) {
    return CustomPaint(
      size: Size(size * 0.5, size * 0.55),
      painter: _FlagPainter(),
    );
  }
}

// Bomb painter nhỏ — không dùng text nên không bị lỗi font
class _BombPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r  = size.width * 0.38;

    canvas.drawCircle(Offset(cx, cy), r,
        Paint()..color = const Color(0xFF222222));

    final sp = Paint()
      ..color = const Color(0xFF444444)
      ..strokeWidth = size.width * 0.09
      ..strokeCap = StrokeCap.round;

    for (int d = 0; d < 8; d++) {
      final a = d * pi / 4;
      canvas.drawLine(
        Offset(cx + r * cos(a), cy + r * sin(a)),
        Offset(cx + (r * 1.45) * cos(a), cy + (r * 1.45) * sin(a)),
        sp,
      );
    }

    canvas.drawCircle(
      Offset(cx - r * 0.3, cy - r * 0.3),
      r * 0.18,
      Paint()..color = Colors.white.withOpacity(0.55),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// Flag painter — không dùng text
class _FlagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final poleX = size.width * 0.30;
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = size.width * 0.12
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(poleX, size.height * 0.05),
      Offset(poleX, size.height * 0.95),
      paint,
    );

    final path = Path()
      ..moveTo(poleX, size.height * 0.05)
      ..lineTo(size.width * 0.95, size.height * 0.30)
      ..lineTo(poleX, size.height * 0.55)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// ── Tetris Illustration ──────────────────────────────────────────────────────
class _IllusTetris extends StatelessWidget {
  const _IllusTetris();

  static const _colors = [
    Color(0xFFF472B6),
    Color(0xFF34D399),
    Color(0xFF60A5FA),
    Color(0xFFFBBF24),
  ];

  static const _layout = [
    [ 0,  1,  2,  3],
    [ 0,  1,  2,  3],
    [ 0,  1, -1,  3],
    [ 0,  1,  2,  3],
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, constraints) {
      final w = constraints.maxWidth;
      final h = constraints.maxHeight;
      final gap = w * 0.022;
      final sX = w * 0.10;
      final sY = h * 0.28;
      final cW = (w * 0.80 - gap * 3) / 4;
      final cH = cW;

      final boardW = w * 0.80 + gap;
      final boardH = cH * 4 + gap * 5;

      final blocks = <Widget>[
        // Board bg
        Positioned(
          left: sX - gap, top: sY - gap,
          width: boardW, height: boardH,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF2A1A5E),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ];

      for (int row = 0; row < 4; row++) {
        for (int col = 0; col < 4; col++) {
          final idx = _layout[row][col];
          if (idx < 0) continue;
          final tx = sX + col * (cW + gap);
          final ty = sY + row * (cH + gap);
          blocks.add(Positioned(
            left: tx, top: ty, width: cW, height: cH,
            child: Stack(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: _colors[idx],
                    borderRadius: BorderRadius.circular(cW * 0.16),
                  ),
                ),
                // Shine
                Positioned(
                  left: 2, top: 2,
                  right: 2,
                  height: cH * 0.35,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(cW * 0.16),
                    ),
                  ),
                ),
              ],
            ),
          ));
        }
      }

      return Stack(children: blocks);
    });
  }
}

// ── Sudoku Illustration ──────────────────────────────────────────────────────
class _IllusSudoku extends StatelessWidget {
  const _IllusSudoku();

  static const _numbers = [
    ['5', '',  '8'],
    ['',  '7', '6'],
    ['9', '',  '2'],
  ];
  static const _given = [
    [true,  false, true],
    [false, true,  true],
    [true,  false, true],
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, constraints) {
      final w = constraints.maxWidth;
      final h = constraints.maxHeight;

      return Transform.rotate(
        angle: -0.10,
        child: Align(
          alignment: const Alignment(0, 0.3),
          child: SizedBox(
            width: w * 0.76,
            height: h * 0.52,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1E7FC0),
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x401E7FC0),
                    blurRadius: 6,
                    offset: Offset(4, 6),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(4),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F4FF),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Column(
                  children: List.generate(3, (row) => Expanded(
                    child: Row(
                      children: List.generate(3, (col) {
                        final num = _numbers[row][col];
                        final isGiven = _given[row][col];
                        return Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border(
                                right: col < 2
                                    ? const BorderSide(
                                        color: Color(0xFF70A8CC),
                                        width: 1.0)
                                    : BorderSide.none,
                                bottom: row < 2
                                    ? const BorderSide(
                                        color: Color(0xFF70A8CC),
                                        width: 1.0)
                                    : BorderSide.none,
                              ),
                            ),
                            child: Center(
                              child: num.isEmpty
                                  ? null
                                  : Text(
                                      num,
                                      style: GoogleFonts.nunito(
                                        fontWeight: FontWeight.w900,
                                        color: isGiven
                                            ? const Color(0xFF1E7FC0)
                                            : const Color(0xFF1E4A6E),
                                      ),
                                    ),
                            ),
                          ),
                        );
                      }),
                    ),
                  )),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}