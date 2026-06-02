import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../main.dart';
import '../services/achievement_service.dart';
import '../services/audio_service.dart';

// ── Kích thước bảng ───────────────────────────────────────────────────────
enum BoardSize { size4x4, size5x5, size6x6 }

extension BoardSizeExt on BoardSize {
  String get label => switch (this) {
        BoardSize.size4x4 => '4×4',
        BoardSize.size5x5 => '5×5',
        BoardSize.size6x6 => '6×6',
      };
  int get size => switch (this) {
        BoardSize.size4x4 => 4,
        BoardSize.size5x5 => 5,
        BoardSize.size6x6 => 6,
      };
  int get targetTile => switch (this) {
        BoardSize.size4x4 => 2048,
        BoardSize.size5x5 => 2048,
        BoardSize.size6x6 => 4096,
      };
}

// ── Tile model cho animation ──────────────────────────────────────────────
class _Tile {
  final int value;
  final int row;
  final int col;
  final bool isNew;
  final bool isMerged;
  final String id;

  _Tile({
    required this.value,
    required this.row,
    required this.col,
    this.isNew = false,
    this.isMerged = false,
    String? id,
  }) : id = id ?? '${row}_${col}_${DateTime.now().microsecondsSinceEpoch}';
}

class Game2048Page extends StatefulWidget {
  final BoardSize boardSize;
  const Game2048Page({super.key, this.boardSize = BoardSize.size4x4});

  @override
  State<Game2048Page> createState() => _Game2048PageState();
}

class _Game2048PageState extends State<Game2048Page>
    with TickerProviderStateMixin {
  late BoardSize _boardSize;
  List<List<int>> _board = List.generate(4, (_) => List.filled(4, 0));
  List<_Tile> _animTiles = [];

  int _score = 0;
  int _bestScore = 0;
  bool _isGameOver = false;
  bool _isWon = false;
  bool _continueAfterWin = false;
  bool _isLoading = true;
  bool _isAnimating = false;
  String? _savedGameId;

  // Swipe
  Offset? _dragStart;
  bool _isDragging = false;

  // Animation controllers
  late AnimationController _winCtrl;
  late Animation<double> _winAnim;
  late AnimationController _moveCtrl;
  late AnimationController _newTileCtrl;

  // Keyboard focus
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _boardSize = widget.boardSize;

    _winCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _winAnim = CurvedAnimation(parent: _winCtrl, curve: Curves.elasticOut);

    _moveCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 100));

    _newTileCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 180));
    AudioService.instance.playBgm(BgmTrack.game2048);
    _checkSavedGame();
  }

  @override
  void dispose() {
    _winCtrl.dispose();
    _moveCtrl.dispose();
    _newTileCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  // ── Saved game ────────────────────────────────────────────────────────────
  Future<void> _checkSavedGame() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) { _startNewGame(); return; }
    try {
      final query = await FirebaseFirestore.instance
          .collection('saved_games')
          .where('userId', isEqualTo: user.uid)
          .where('gameId', isEqualTo: 'game_2048')
          .orderBy('savedAt', descending: true)
          .limit(1)
          .get();
      if (query.docs.isNotEmpty && mounted) {
        final doc = query.docs.first;
        setState(() => _isLoading = false);
        _showContinueDialog(doc.id, doc.data());
      } else {
        _startNewGame();
      }
    } catch (e) {
      debugPrint('Lỗi load saved game: $e');
      _startNewGame();
    }
  }

  void _showContinueDialog(String docId, Map<String, dynamic> data) {
    final size = BoardSize.values[data['boardSizeIndex'] as int? ?? 0];
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Tiếp tục ván cũ?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Bạn có một ván chơi chưa hoàn thành:'),
            const SizedBox(height: 12),
            _InfoRow(label: 'Kích thước', value: size.label),
            _InfoRow(label: 'Điểm', value: '${data['score'] ?? 0}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteSavedGame(docId);
              _startNewGame();
            },
            child: const Text('Ván mới', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _loadSavedGame(docId, data);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.blue),
            child: const Text('Tiếp tục', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _loadSavedGame(String docId, Map<String, dynamic> data) {
    _savedGameId = docId;
    _boardSize = BoardSize.values[data['boardSizeIndex'] as int? ?? 0];
    _score = data['score'] as int? ?? 0;
    _bestScore = data['bestScore'] as int? ?? 0;
    _isGameOver = false;
    _isWon = false;
    _continueAfterWin = data['continueAfterWin'] as bool? ?? false;
    final boardFlat = (data['board'] as List).map((e) => e as int).toList();
    final n = _boardSize.size;
    _board = List.generate(n, (r) => boardFlat.sublist(r * n, r * n + n));
    _syncAnimTiles();
    _winCtrl.reset();
    setState(() => _isLoading = false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusNode.requestFocus());
  }

  Future<void> _saveGame() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final boardFlat = _board.expand((row) => row).toList();
    final gameData = {
      'userId': user.uid,
      'gameId': 'game_2048',
      'boardSizeIndex': _boardSize.index,
      'score': _score,
      'bestScore': _bestScore,
      'board': boardFlat,
      'continueAfterWin': _continueAfterWin,
      'savedAt': FieldValue.serverTimestamp(),
    };
    try {
      if (_savedGameId != null) {
        await FirebaseFirestore.instance
            .collection('saved_games')
            .doc(_savedGameId)
            .update(gameData);
      } else {
        final doc = await FirebaseFirestore.instance
            .collection('saved_games')
            .add(gameData);
        _savedGameId = doc.id;
      }
      if (mounted) _showSnack('Đã lưu tiến độ!');
    } catch (e) {
      if (mounted) _showSnack('Lưu thất bại!');
    }
  }

  Future<void> _deleteSavedGame(String? docId) async {
    if (docId == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('saved_games')
          .doc(docId)
          .delete();
      _savedGameId = null;
    } catch (_) {}
  }

  Future<void> _saveAndExit() async {
    await _saveGame();
    if (mounted) Navigator.pop(context);
  }

  // ── Game logic ────────────────────────────────────────────────────────────
  void _startNewGame() {
    final n = _boardSize.size;
    _board = List.generate(n, (_) => List.filled(n, 0));
    _score = 0;
    _isGameOver = false;
    _isWon = false;
    _continueAfterWin = false;
    _savedGameId = null;
    _isAnimating = false;
    _winCtrl.reset();
    _addRandomTile();
    _addRandomTile();
    _syncAnimTiles();
    setState(() => _isLoading = false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusNode.requestFocus());
  }

  void _syncAnimTiles() {
    _animTiles = [];
    for (int r = 0; r < _boardSize.size; r++) {
      for (int c = 0; c < _boardSize.size; c++) {
        if (_board[r][c] != 0) {
          _animTiles.add(_Tile(value: _board[r][c], row: r, col: c));
        }
      }
    }
  }

  void _addRandomTile() {
    final empty = <List<int>>[];
    for (int r = 0; r < _boardSize.size; r++) {
      for (int c = 0; c < _boardSize.size; c++) {
        if (_board[r][c] == 0) empty.add([r, c]);
      }
    }
    if (empty.isEmpty) return;
    final pos = empty[Random().nextInt(empty.length)];
    _board[pos[0]][pos[1]] = Random().nextInt(10) < 9 ? 2 : 4;
  }

  // ── Keyboard handler ──────────────────────────────────────────────────────
  void _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    if (_isGameOver || (_isWon && !_continueAfterWin) || _isAnimating) return;

    final key = event.logicalKey;
    String? dir;

    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      dir = 'left';
    } else if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.keyD) {
      dir = 'right';
    } else if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      dir = 'up';
    } else if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.keyS) {
      dir = 'down';
    }

    if (dir != null) {
      HapticFeedback.lightImpact();
      _moveWithAnimation(dir);
    }
  }

  // ── Swipe handler ─────────────────────────────────────────────────────────
  void _handleSwipe(DragEndDetails details) {
    if (_isGameOver || (_isWon && !_continueAfterWin) || _isAnimating) return;
    if (_dragStart == null) return;

    final velocity = details.velocity.pixelsPerSecond;
    const minVelocity = 200.0;
    if (velocity.dx.abs() < minVelocity && velocity.dy.abs() < minVelocity) return;

    String dir;
    if (velocity.dx.abs() > velocity.dy.abs()) {
      dir = velocity.dx > 0 ? 'right' : 'left';
    } else {
      dir = velocity.dy > 0 ? 'down' : 'up';
    }

    HapticFeedback.lightImpact();
    _moveWithAnimation(dir);
    _dragStart = null;
  }

  // ── Move với animation ────────────────────────────────────────────────────
  Future<void> _moveWithAnimation(String direction) async {
    if (_isAnimating) return;
    _isAnimating = true;

    // Chạy animation di chuyển
    _moveCtrl.reset();
    await _moveCtrl.forward();

    final moved = _move(direction);

    if (moved) {
      // Animation tile mới xuất hiện
      _newTileCtrl.reset();
      _newTileCtrl.forward();
    }

    _isAnimating = false;
  }

  bool _move(String direction) {
    final n = _boardSize.size;
    bool moved = false;
    List<List<int>> newBoard =
        List.generate(n, (r) => List<int>.from(_board[r]));

    for (int i = 0; i < n; i++) {
      List<int> line = [];
      for (int j = 0; j < n; j++) {
        int val = switch (direction) {
          'left'  => newBoard[i][j],
          'right' => newBoard[i][n - 1 - j],
          'up'    => newBoard[j][i],
          'down'  => newBoard[n - 1 - j][i],
          _       => 0,
        };
        if (val != 0) line.add(val);
      }

      List<int> merged = [];
      int k = 0;
      while (k < line.length) {
        if (k + 1 < line.length && line[k] == line[k + 1]) {
          final val = line[k] * 2;
          merged.add(val);
          _score += val;
          if (_score > _bestScore) _bestScore = _score;
          if (val >= _boardSize.targetTile && !_continueAfterWin) _isWon = true;
          k += 2;
        } else {
          merged.add(line[k]);
          k++;
        }
      }
      while (merged.length < n) merged.add(0);

      for (int j = 0; j < n; j++) {
        int oldVal = switch (direction) {
          'left'  => _board[i][j],
          'right' => _board[i][n - 1 - j],
          'up'    => _board[j][i],
          'down'  => _board[n - 1 - j][i],
          _       => 0,
        };
        if (oldVal != merged[j]) moved = true;
        switch (direction) {
          case 'left':  newBoard[i][j]           = merged[j];
          case 'right': newBoard[i][n - 1 - j]   = merged[j];
          case 'up':    newBoard[j][i]            = merged[j];
          case 'down':  newBoard[n - 1 - j][i]   = merged[j];
        }
      }
    }

    if (moved) {
      _board = newBoard;
      _addRandomTile();
      _syncAnimTiles();
      if (_isWon) {
        _winCtrl.forward();
        _saveScore();
        _deleteSavedGame(_savedGameId);
        Future.delayed(const Duration(milliseconds: 500), () {
          AudioService.instance.pauseBgm();
          AudioService.instance.playSfx(SfxType.win);
        });
      } else if (_checkGameOver()) {
        setState(() => _isGameOver = true);
        _saveScore();
        _deleteSavedGame(_savedGameId);
        Future.delayed(const Duration(milliseconds: 500), () {
          AudioService.instance.pauseBgm();
          AudioService.instance.playSfx(SfxType.lose);
        });
      } else {
        setState(() {});
      }
    }

    return moved;
  }

  bool _checkGameOver() {
    final n = _boardSize.size;
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        if (_board[r][c] == 0) return false;
        if (c + 1 < n && _board[r][c] == _board[r][c + 1]) return false;
        if (r + 1 < n && _board[r][c] == _board[r + 1][c]) return false;
      }
    }
    return true;
  }

  int _getMaxTile() {
    int maxVal = 0;
    for (final row in _board) {
      for (final val in row) {
        if (val > maxVal) maxVal = val;
      }
    }
    return maxVal;
  }

  // ── Lưu điểm + thành tựu ─────────────────────────────────────────────────
  Future<void> _saveScore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('scores').add({
        'userId': user.uid,
        'gameId': 'game_2048',
        'score': _score,
        'duration': 0,
        'level': _boardSize.index + 1,
        'maxTile': _getMaxTile(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({'totalScore': FieldValue.increment(_score)});

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final totalScore = userDoc.data()?['totalScore'] as int? ?? 0;

      final newAchievements = await AchievementService.check2048Achievements(
        boardSize: _boardSize.index,
        score: _score,
        totalScore: totalScore,
        maxTile: _getMaxTile(),
      );

      if (mounted && newAchievements.isNotEmpty) {
        _showAchievementPopup(newAchievements);
      }
    } catch (e) {
      debugPrint('Lỗi lưu điểm: $e');
    }
  }

  void _showAchievementPopup(List<AchievementDef> achievements) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('🏆 Thành tựu mới!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: achievements
              .map((a) => ListTile(
                    leading: Text(a.icon, style: const TextStyle(fontSize: 28)),
                    title: Text(a.title,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(a.description),
                  ))
              .toList(),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber),
            child: const Text('Tuyệt vời!',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 1)),
    );
  }

  void _showExitDialog() {
    if (_isGameOver) { Navigator.pop(context); return; }
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Thoát game?'),
        content: const Text('Bạn muốn lưu tiến độ trước khi thoát không?'),
        actions: [
          TextButton(
            onPressed: () { Navigator.pop(context); Navigator.pop(context); },
            child: const Text('Không lưu', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton.icon(
            onPressed: () { Navigator.pop(context); _saveAndExit(); },
            icon: const Icon(Icons.save_rounded, size: 16),
            label: const Text('Lưu & Thoát'),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.blue, foregroundColor: Colors.white),
          ),
        ],
      ),
    );
  }

  void _showSizeDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Kích thước bảng'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: BoardSize.values
              .map((s) => ListTile(
                    title: Text(s.label),
                    subtitle: Text('Mục tiêu: ${s.targetTile}'),
                    trailing: _boardSize == s
                        ? const Icon(Icons.check_rounded, color: AppColors.blue)
                        : null,
                    onTap: () {
                      Navigator.pop(context);
                      _deleteSavedGame(_savedGameId);
                      setState(() { _boardSize = s; _startNewGame(); });
                    },
                  ))
              .toList(),
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        body: AppGradientBackground(
          child: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    _buildTopBar(isDark),
                    _buildScoreRow(isDark),
                    const SizedBox(height: 8),
                    // Hint phím tắt trên desktop
                    _buildKeyboardHint(isDark),
                    const SizedBox(height: 4),
                    Expanded(
                      child: GestureDetector(
                        onPanStart: (d) {
                          _dragStart = d.localPosition;
                          _isDragging = true;
                          _focusNode.requestFocus();
                        },
                        onPanUpdate: (_) {},
                        onPanEnd: (d) {
                          if (!_isDragging) return;
                          _isDragging = false;
                          _handleSwipe(d);
                        },
                        onPanCancel: () {
                          _isDragging = false;
                          _dragStart = null;
                        },
                        child: _buildBoardArea(isDark),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildActionButtons(isDark),
                    const SizedBox(height: 12),
                  ],
                ),
                if (_isGameOver) _buildGameOverOverlay(),
                if (_isWon && !_continueAfterWin) _buildWinOverlay(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKeyboardHint(bool isDark) {
    // Chỉ hiện trên desktop (không phải mobile)
    final isDesktop = Theme.of(context).platform == TargetPlatform.windows ||
        Theme.of(context).platform == TargetPlatform.macOS ||
        Theme.of(context).platform == TargetPlatform.linux;
    if (!isDesktop) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.keyboard_rounded,
              size: 14,
              color: isDark ? Colors.white38 : Colors.black26),
          const SizedBox(width: 6),
          Text(
            '← → ↑ ↓  hoặc  W A S D',
            style: TextStyle(
              fontSize: 11,
              color: isDark ? Colors.white38 : Colors.black38,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(bool isDark) {
    final color = isDark ? Colors.white : AppColors.darkBg;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: color, size: 20),
            onPressed: _showExitDialog,
          ),
          Expanded(
            child: Text('2048',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w800, color: color)),
          ),
          GestureDetector(
            onTap: _showSizeDialog,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.blue.withOpacity(0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.blue.withOpacity(0.4)),
              ),
              child: Text(_boardSize.label,
                  style: const TextStyle(
                      color: AppColors.blue,
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreRow(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _ScoreBox(label: 'ĐIỂM', value: _score, isDark: isDark),
          _ScoreBox(label: 'CAO NHẤT', value: _bestScore, isDark: isDark),
          _ScoreBox(
              label: 'MỤC TIÊU',
              value: _boardSize.targetTile,
              isDark: isDark,
              highlight: true),
        ],
      ),
    );
  }

  Widget _buildBoardArea(bool isDark) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = min(constraints.maxWidth, constraints.maxHeight) - 24;
        final n = _boardSize.size;
        final gap = 6.0;
        final cellSize = (size - gap * (n + 1)) / n;

        return Center(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF2A2A3E)
                  : const Color(0xFFBBADA0),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              children: [
                // Background cells (ô trống)
                Padding(
                  padding: EdgeInsets.all(gap),
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: n,
                      crossAxisSpacing: gap,
                      mainAxisSpacing: gap,
                    ),
                    itemCount: n * n,
                    itemBuilder: (_, __) => Container(
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF3A3A5C)
                            : const Color(0xFFCDC1B4),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                // Tiles với animation
                ..._animTiles.map((tile) {
                  final left = gap + tile.col * (cellSize + gap);
                  final top = gap + tile.row * (cellSize + gap);

                  return AnimatedPositioned(
                    key: ValueKey(tile.id),
                    duration: const Duration(milliseconds: 100),
                    curve: Curves.easeOut,
                    left: left,
                    top: top,
                    width: cellSize,
                    height: cellSize,
                    child: tile.isNew
                        ? ScaleTransition(
                            scale: Tween<double>(begin: 0.0, end: 1.0)
                                .animate(CurvedAnimation(
                                    parent: _newTileCtrl,
                                    curve: Curves.elasticOut)),
                            child: _buildTileWidget(tile.value, cellSize, isDark),
                          )
                        : tile.isMerged
                            ? TweenAnimationBuilder<double>(
                                tween: Tween(begin: 1.1, end: 1.0),
                                duration: const Duration(milliseconds: 150),
                                curve: Curves.easeOut,
                                builder: (_, scale, child) => Transform.scale(
                                  scale: scale,
                                  child: child,
                                ),
                                child: _buildTileWidget(tile.value, cellSize, isDark),
                              )
                            : _buildTileWidget(tile.value, cellSize, isDark),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTileWidget(int value, double size, bool isDark) {
    final bg = _tileColor(value, isDark);
    final textColor = value <= 4
        ? (isDark ? Colors.white70 : const Color(0xFF776E65))
        : Colors.white;
    final fontSize = value >= 10000
        ? size * 0.22
        : value >= 1000
            ? size * 0.28
            : value >= 100
                ? size * 0.34
                : size * 0.42;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        boxShadow: value > 0
            ? [
                BoxShadow(
                  color: bg.withOpacity(0.5),
                  blurRadius: value >= 128 ? 12 : 6,
                  offset: const Offset(0, 3),
                )
              ]
            : null,
      ),
      child: Center(
        child: Text(
          '$value',
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            color: textColor,
            shadows: value >= 128
                ? const [Shadow(color: Colors.black26, blurRadius: 4)]
                : null,
          ),
        ),
      ),
    );
  }

  Color _tileColor(int value, bool isDark) {
    if (value == 0)
      return isDark ? const Color(0xFF3A3A5C) : const Color(0xFFCDC1B4);
    return switch (value) {
      2    => isDark ? const Color(0xFF4A4A6C) : const Color(0xFFEEE4DA),
      4    => isDark ? const Color(0xFF5A4A5C) : const Color(0xFFEDE0C8),
      8    => const Color(0xFFF2B179),
      16   => const Color(0xFFF59563),
      32   => const Color(0xFFF67C5F),
      64   => const Color(0xFFF65E3B),
      128  => const Color(0xFFEDCF72),
      256  => const Color(0xFFEDCC61),
      512  => const Color(0xFFEDC850),
      1024 => const Color(0xFFEDC53F),
      2048 => const Color(0xFFEDC22E),
      4096 => const Color(0xFF5A3E28),
      8192 => const Color(0xFF3C2A1E),
      _    => const Color(0xFF1A1A2E),
    };
  }

  Widget _buildActionButtons(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: _ActionButton(
              icon: Icons.save_rounded,
              label: 'Lưu & Thoát',
              color: AppColors.green,
              isDark: isDark,
              onTap: _isGameOver ? null : _saveAndExit,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _ActionButton(
              icon: Icons.refresh_rounded,
              label: 'Ván mới',
              color: AppColors.blue,
              isDark: isDark,
              onTap: () {
                _deleteSavedGame(_savedGameId);
                setState(() => _startNewGame());
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _ActionButton(
              icon: Icons.grid_view_rounded,
              label: _boardSize.label,
              color: Colors.amber,
              isDark: isDark,
              onTap: _showSizeDialog,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGameOverOverlay() {
    return _Overlay(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('😢', style: TextStyle(fontSize: 56)),
          const SizedBox(height: 12),
          const Text('Game Over!',
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
          const SizedBox(height: 8),
          Text('Điểm: $_score',
              style: const TextStyle(color: Colors.white70, fontSize: 16)),
          const SizedBox(height: 4),
          Text('Ô cao nhất: ${_getMaxTile()}',
              style: TextStyle(
                  color: Colors.amber.withOpacity(0.8), fontSize: 14)),
          const SizedBox(height: 28),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: () => setState(() {
                  _deleteSavedGame(_savedGameId);
                  _startNewGame();
                }),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Chơi lại'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.blue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30)),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.home_rounded),
                label: const Text('Thoát'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white24,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWinOverlay() {
    return _Overlay(
      child: ScaleTransition(
        scale: _winAnim,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎉', style: TextStyle(fontSize: 56)),
            const SizedBox(height: 12),
            Text('Đạt ${_boardSize.targetTile}!',
                style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: Colors.amber)),
            const SizedBox(height: 8),
            Text('Điểm: $_score',
                style: const TextStyle(color: Colors.white70, fontSize: 16)),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: () => setState(() {
                    _continueAfterWin = true;
                    _winCtrl.reset();
                  }),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Tiếp tục'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30)),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.home_rounded),
                  label: const Text('Thoát'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white24,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Widget phụ ────────────────────────────────────────────────────────────────

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(value),
        ],
      ),
    );
  }
}

class _ScoreBox extends StatelessWidget {
  final String label;
  final int value;
  final bool isDark;
  final bool highlight;
  const _ScoreBox({
    required this.label,
    required this.value,
    required this.isDark,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: highlight
            ? Colors.amber.withOpacity(0.15)
            : (isDark
                ? Colors.white.withOpacity(0.08)
                : Colors.black.withOpacity(0.06)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlight ? Colors.amber.withOpacity(0.4) : Colors.transparent,
        ),
      ),
      child: Column(
        children: [
          Text(label,
              style: TextStyle(
                fontSize: 10,
                color: highlight
                    ? Colors.amber
                    : (isDark ? Colors.white54 : Colors.black45),
                fontWeight: FontWeight.w600,
              )),
          const SizedBox(height: 2),
          Text('$value',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: highlight
                    ? Colors.amber
                    : (isDark ? Colors.white : AppColors.darkBg),
              )),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isDark;
  final VoidCallback? onTap;
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.isDark,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        opacity: onTap == null ? 0.4 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(
                      fontSize: 11,
                      color: color,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Overlay extends StatelessWidget {
  final Widget child;
  const _Overlay({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withOpacity(0.75),
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 32),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E30),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white12),
          ),
          child: child,
        ),
      ),
    );
  }
}