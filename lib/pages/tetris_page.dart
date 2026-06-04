import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../main.dart';
import '../services/achievement_service.dart';
import '../services/audio_service.dart';

// ─────────────────────────────────────────────
//  Hằng số
// ─────────────────────────────────────────────
const int kCols = 10;
const int kRows = 20;

// ─────────────────────────────────────────────
//  Định nghĩa khối Tetromino
// ─────────────────────────────────────────────
enum TetrominoType { I, O, T, S, Z, J, L }

class Tetromino {
  final TetrominoType type;
  final List<List<List<int>>> rotations; // mỗi rotation là list of [row, col]
  final Color color;

  const Tetromino({
    required this.type,
    required this.rotations,
    required this.color,
  });
}

final Map<TetrominoType, Tetromino> kTetrominoes = {
  TetrominoType.I: Tetromino(
    type: TetrominoType.I,
    color: const Color(0xFF00BCD4),
    rotations: [
      [[0,0],[0,1],[0,2],[0,3]],
      [[0,2],[1,2],[2,2],[3,2]],
      [[2,0],[2,1],[2,2],[2,3]],
      [[0,1],[1,1],[2,1],[3,1]],
    ],
  ),
  TetrominoType.O: Tetromino(
    type: TetrominoType.O,
    color: const Color(0xFFFFEB3B),
    rotations: [
      [[0,0],[0,1],[1,0],[1,1]],
      [[0,0],[0,1],[1,0],[1,1]],
      [[0,0],[0,1],[1,0],[1,1]],
      [[0,0],[0,1],[1,0],[1,1]],
    ],
  ),
  TetrominoType.T: Tetromino(
    type: TetrominoType.T,
    color: const Color(0xFF9C27B0),
    rotations: [
      [[0,1],[1,0],[1,1],[1,2]],
      [[0,1],[1,1],[1,2],[2,1]],
      [[1,0],[1,1],[1,2],[2,1]],
      [[0,1],[1,0],[1,1],[2,1]],
    ],
  ),
  TetrominoType.S: Tetromino(
    type: TetrominoType.S,
    color: const Color(0xFF4CAF50),
    rotations: [
      [[0,1],[0,2],[1,0],[1,1]],
      [[0,1],[1,1],[1,2],[2,2]],
      [[1,1],[1,2],[2,0],[2,1]],
      [[0,0],[1,0],[1,1],[2,1]],
    ],
  ),
  TetrominoType.Z: Tetromino(
    type: TetrominoType.Z,
    color: const Color(0xFFF44336),
    rotations: [
      [[0,0],[0,1],[1,1],[1,2]],
      [[0,2],[1,1],[1,2],[2,1]],
      [[1,0],[1,1],[2,1],[2,2]],
      [[0,1],[1,0],[1,1],[2,0]],
    ],
  ),
  TetrominoType.J: Tetromino(
    type: TetrominoType.J,
    color: const Color(0xFF2196F3),
    rotations: [
      [[0,0],[1,0],[1,1],[1,2]],
      [[0,1],[0,2],[1,1],[2,1]],
      [[1,0],[1,1],[1,2],[2,2]],
      [[0,1],[1,1],[2,0],[2,1]],
    ],
  ),
  TetrominoType.L: Tetromino(
    type: TetrominoType.L,
    color: const Color(0xFFFF9800),
    rotations: [
      [[0,2],[1,0],[1,1],[1,2]],
      [[0,1],[1,1],[2,1],[2,2]],
      [[1,0],[1,1],[1,2],[2,0]],
      [[0,0],[0,1],[1,1],[2,1]],
    ],
  ),
};

// ─────────────────────────────────────────────
//  Piece đang rơi
// ─────────────────────────────────────────────
class ActivePiece {
  TetrominoType type;
  int rotation;
  int row; // top-left offset
  int col;

  ActivePiece({
    required this.type,
    this.rotation = 0,
    this.row = 0,
    this.col = 3,
  });

  List<List<int>> get cells {
    return kTetrominoes[type]!.rotations[rotation]
        .map((c) => [c[0] + row, c[1] + col])
        .toList();
  }

  ActivePiece copyWith({int? rotation, int? row, int? col}) => ActivePiece(
        type: type,
        rotation: rotation ?? this.rotation,
        row: row ?? this.row,
        col: col ?? this.col,
      );
}

// ─────────────────────────────────────────────
//  Page
// ─────────────────────────────────────────────
class TetrisPage extends StatefulWidget {
  const TetrisPage({super.key});

  @override
  State<TetrisPage> createState() => _TetrisPageState();
}

class _TetrisPageState extends State<TetrisPage>
    with SingleTickerProviderStateMixin {
  // Board: 0 = trống, Color value = có khối
  List<List<int>> _board = List.generate(kRows, (_) => List.filled(kCols, 0));
  ActivePiece? _current;
  TetrominoType? _nextType;

  int _score = 0;
  int _lines = 0;
  int _level = 1;
  int _hardDropCount = 0;
  bool _isGameOver = false;
  bool _isPaused = false;
  bool _isLoading = true;
  String? _savedGameId;

  Timer? _dropTimer;
  final FocusNode _focusNode = FocusNode();
  final Random _rng = Random();

  // Swipe
  Offset? _swipeStart;

  late AnimationController _gameOverCtrl;
  late Animation<double> _gameOverAnim;

  int get _dropInterval {
    // ms per drop — nhanh dần theo level
    return max(100, 800 - (_level - 1) * 70);
  }

  @override
  void initState() {
    super.initState();
    _gameOverCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _gameOverAnim =
        CurvedAnimation(parent: _gameOverCtrl, curve: Curves.easeOut);
    AudioService.instance.playBgm(BgmTrack.tetris);
    _checkSavedGame();
  }

  @override
  void dispose() {
    _dropTimer?.cancel();
    _focusNode.dispose();
    _gameOverCtrl.dispose();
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
          .where('gameId', isEqualTo: 'tetris')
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
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Tiếp tục ván cũ?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Bạn có một ván Tetris chưa hoàn thành:'),
            const SizedBox(height: 12),
            _InfoRow(label: 'Điểm', value: '${data['score'] ?? 0}'),
            _InfoRow(label: 'Level', value: '${data['level'] ?? 1}'),
            _InfoRow(label: 'Hàng đã xóa', value: '${data['lines'] ?? 0}'),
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
            child: const Text('Tiếp tục',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _loadSavedGame(String docId, Map<String, dynamic> data) {
    _savedGameId = docId;
    _score = data['score'] as int? ?? 0;
    _lines = data['lines'] as int? ?? 0;
    _level = data['level'] as int? ?? 1;

    final boardFlat = (data['board'] as List).map((e) => e as int).toList();
    _board = List.generate(
        kRows, (r) => boardFlat.sublist(r * kCols, r * kCols + kCols));

    final nextStr = data['nextType'] as String?;
    _nextType = nextStr != null
        ? TetrominoType.values.firstWhere((t) => t.name == nextStr)
        : _randomType();

    _spawnPiece();
    _isGameOver = false;
    _isPaused = false;
    _gameOverCtrl.reset();
    setState(() => _isLoading = false);
    _startDropTimer();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _focusNode.requestFocus());
  }

    Future<void> _saveGame() async {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      _dropTimer?.cancel();

      // Convert board thành List<int> tường minh
      final boardFlat = <int>[];
      for (final row in _board) {
        for (final cell in row) {
          boardFlat.add(cell);
        }
      }

      final gameData = {
        'userId': user.uid,
        'gameId': 'tetris',
        'score': _score,
        'lines': _lines,
        'level': _level,
        'board': boardFlat,
        'nextType': _nextType?.name ?? '',
        'savedAt': FieldValue.serverTimestamp(),
      };

      try {
        if (_savedGameId != null) {
          await FirebaseFirestore.instance
              .collection('saved_games')
              .doc(_savedGameId)
              .set(gameData); // dùng set thay vì update
        } else {
          final ref = await FirebaseFirestore.instance
              .collection('saved_games')
              .add(gameData);
          _savedGameId = ref.id;
        }
        if (mounted) _showSnack('Đã lưu tiến độ!');
      } catch (e) {
        debugPrint('Lỗi lưu: $e');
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
    _dropTimer?.cancel();
    _board = List.generate(kRows, (_) => List.filled(kCols, 0));
    _score = 0;
    _lines = 0;
    _level = 1;
    _hardDropCount = 0;
    _isGameOver = false;
    _isPaused = false;
    _savedGameId = null;
    _gameOverCtrl.reset();
    _nextType = _randomType();
    _spawnPiece();
    setState(() => _isLoading = false);
    _startDropTimer();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _focusNode.requestFocus());
  }

  TetrominoType _randomType() {
    return TetrominoType.values[_rng.nextInt(TetrominoType.values.length)];
  }

  void _spawnPiece() {
    _current = ActivePiece(type: _nextType ?? _randomType(), row: 0, col: 3);
    _nextType = _randomType();
    // Kiểm tra game over ngay khi spawn
    if (!_isValidPosition(_current!)) {
      _current = null;
      _triggerGameOver();
    }
  }

  void _startDropTimer() {
    _dropTimer?.cancel();
    _dropTimer =
        Timer.periodic(Duration(milliseconds: _dropInterval), (_) {
      if (!_isPaused && !_isGameOver) _dropPiece();
    });
  }

  bool _isValidPosition(ActivePiece piece) {
    for (final c in piece.cells) {
      final r = c[0], col = c[1];
      if (r < 0 || r >= kRows || col < 0 || col >= kCols) return false;
      if (_board[r][col] != 0) return false;
    }
    return true;
  }

  void _dropPiece() {
    if (_current == null || _isGameOver) return;
    final moved = _current!.copyWith(row: _current!.row + 1);
    if (_isValidPosition(moved)) {
      setState(() => _current = moved);
    } else {
      _lockPiece();
    }
  }

  void _lockPiece() {
    if (_current == null) return;
    final color = kTetrominoes[_current!.type]!.color.value;
    for (final c in _current!.cells) {
      if (c[0] >= 0 && c[0] < kRows) {
        _board[c[0]][c[1]] = color;
      }
    }
    final cleared = _clearLines();
    _updateScore(cleared);
    _spawnPiece();
    // Restart timer với interval mới (level thay đổi)
    _startDropTimer();
    setState(() {});
  }

  int _clearLines() {
    int cleared = 0;
    for (int r = kRows - 1; r >= 0; r--) {
      if (_board[r].every((c) => c != 0)) {
        _board.removeAt(r);
        _board.insert(0, List.filled(kCols, 0));
        cleared++;
        r++; // kiểm tra lại cùng row
      }
    }
    return cleared;
  }

  void _updateScore(int cleared) {
    if (cleared == 0) return;
    // Điểm theo số hàng xóa cùng lúc
    final points = switch (cleared) {
      1 => 100,
      2 => 300,
      3 => 500,
      4 => 800, // Tetris!
      _ => 1000,
    } * _level;
    _score += points;
    _lines += cleared;
    _level = (_lines ~/ 10) + 1;
  }

  void _moveLeft() {
    if (_current == null || _isPaused || _isGameOver) return;
    final moved = _current!.copyWith(col: _current!.col - 1);
    if (_isValidPosition(moved)) setState(() => _current = moved);
  }

  void _moveRight() {
    if (_current == null || _isPaused || _isGameOver) return;
    final moved = _current!.copyWith(col: _current!.col + 1);
    if (_isValidPosition(moved)) setState(() => _current = moved);
  }

  void _rotate() {
    if (_current == null || _isPaused || _isGameOver) return;
    final newRot =
        (_current!.rotation + 1) % kTetrominoes[_current!.type]!.rotations.length;
    // Wall kick: thử offset nếu không hợp lệ
    for (final offset in [0, 1, -1, 2, -2]) {
      final rotated =
          _current!.copyWith(rotation: newRot, col: _current!.col + offset);
      if (_isValidPosition(rotated)) {
        setState(() => _current = rotated);
        HapticFeedback.lightImpact();
        return;
      }
    }
  }

  void _softDrop() {
    if (_current == null || _isPaused || _isGameOver) return;
    final moved = _current!.copyWith(row: _current!.row + 1);
    if (_isValidPosition(moved)) {
      setState(() {
        _current = moved;
        _score += 1; // soft drop bonus
      });
    } else {
      _lockPiece();
    }
  }

  void _hardDrop() {
    if (_current == null || _isPaused || _isGameOver) return;
    int dropped = 0;
    while (true) {
      final moved = _current!.copyWith(row: _current!.row + 1);
      if (_isValidPosition(moved)) {
        _current = moved;
        dropped++;
      } else {
        break;
      }
    }
    _score += dropped * 2; // hard drop bonus
    _hardDropCount++;
    HapticFeedback.mediumImpact();
    _lockPiece();
  }

  // Ghost piece — vị trí mà khối sẽ rơi xuống
  ActivePiece? get _ghostPiece {
    if (_current == null) return null;
    var ghost = _current!.copyWith();
    while (true) {
      final below = ghost.copyWith(row: ghost.row + 1);
      if (_isValidPosition(below)) {
        ghost = below;
      } else {
        break;
      }
    }
    return ghost;
  }

  void _triggerGameOver() {
    _isGameOver = true;
    _dropTimer?.cancel();
    _gameOverCtrl.forward();
    _deleteSavedGame(_savedGameId);
    _saveScore();
    Future.delayed(const Duration(milliseconds: 500), () {
      AudioService.instance.pauseBgm();
      AudioService.instance.playSfx(SfxType.lose);
    });
  }

  Future<void> _saveScore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('scores').add({
        'userId': user.uid,
        'gameId': 'tetris',
        'score': _score,
        'duration': 0,
        'level': _level,
        'lines': _lines,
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

      final newAchievements =
          await AchievementService.checkTetrisAchievements(
        score: _score,
        lines: _lines,
        level: _level,
        //difficulty: 0,
        totalScore: totalScore,
        hardDropCount: _hardDropCount,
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
                    leading:
                        Text(a.icon, style: const TextStyle(fontSize: 28)),
                    title: Text(a.title,
                        style:
                            const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(a.description),
                  ))
              .toList(),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style:
                ElevatedButton.styleFrom(backgroundColor: Colors.amber),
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
    setState(() => _isPaused = true);
    _dropTimer?.cancel();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Thoát game?'),
        content: const Text('Bạn muốn lưu tiến độ trước khi thoát không?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child:
                const Text('Không lưu', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _saveAndExit();
            },
            icon: const Icon(Icons.save_rounded, size: 16),
            label: const Text('Lưu & Thoát'),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white),
          ),
        ],
      ),
    ).then((_) {
      if (mounted && !_isGameOver) {
        setState(() => _isPaused = false);
        _startDropTimer();
      }
    });
  }

  // ── Keyboard ──────────────────────────────────────────────────────────────
  void _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft  || key == LogicalKeyboardKey.keyA) _moveLeft();
    if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.keyD) _moveRight();
    if (key == LogicalKeyboardKey.arrowDown  || key == LogicalKeyboardKey.keyS) _softDrop();
    if (key == LogicalKeyboardKey.arrowUp    || key == LogicalKeyboardKey.keyW) _rotate();
    if (key == LogicalKeyboardKey.space) _hardDrop();
    if (key == LogicalKeyboardKey.keyP || key == LogicalKeyboardKey.escape) {
      setState(() => _isPaused = !_isPaused);
      if (_isPaused) _dropTimer?.cancel(); else _startDropTimer();
    }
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
      onKeyEvent: _handleKey,
      child: Scaffold(
        body: AppGradientBackground(
          child: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    _buildTopBar(isDark),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Board
                            Expanded(child: _buildBoard(isDark)),
                            const SizedBox(width: 10),
                            // Side panel
                            _buildSidePanel(isDark),
                          ],
                        ),
                      ),
                    ),
                    _buildControls(isDark),
                    const SizedBox(height: 8),
                  ],
                ),
                if (_isGameOver) _buildGameOverOverlay(),
                if (_isPaused && !_isGameOver) _buildPauseOverlay(),
              ],
            ),
          ),
        ),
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
            child: Text('Tetris',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w700, color: color)),
          ),
          IconButton(
            icon: Icon(
              _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              color: color, size: 22,
            ),
            onPressed: () {
              setState(() => _isPaused = !_isPaused);
              if (_isPaused) _dropTimer?.cancel(); else _startDropTimer();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBoard(bool isDark) {
    return GestureDetector(
      onPanStart: (d) => _swipeStart = d.localPosition,
      onPanEnd: (d) {
        if (_swipeStart == null) return;
        final v = d.velocity.pixelsPerSecond;
        const min = 300.0;
        if (v.dx.abs() > v.dy.abs()) {
          if (v.dx > min) _moveRight();
          if (v.dx < -min) _moveLeft();
        } else {
          if (v.dy > min) _softDrop();
          if (v.dy < -min) _rotate();
        }
        _swipeStart = null;
      },
      onTap: _rotate,
      child: LayoutBuilder(
        builder: (ctx, constraints) {
          final cellSize = min(
            constraints.maxWidth / kCols,
            constraints.maxHeight / kRows,
          );
          final boardW = cellSize * kCols;
          final boardH = cellSize * kRows;

          final ghost = _ghostPiece;
          final currentCells = _current?.cells ?? [];
          final ghostCells = ghost?.cells ?? [];
          final currentColor =
              _current != null ? kTetrominoes[_current!.type]!.color : null;

          return Center(
            child: Container(
              width: boardW,
              height: boardH,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1A1A2E)
                    : const Color(0xFFF5F5F5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isDark ? Colors.white24 : Colors.black26,
                  width: 2,
                ),
              ),
              child: Stack(
                children: [
                  // Grid lines
                  CustomPaint(
                    size: Size(boardW, boardH),
                    painter: _GridPainter(
                        cellSize: cellSize, isDark: isDark),
                  ),
                  // Board cells
                  ...List.generate(kRows, (r) {
                    return List.generate(kCols, (c) {
                      final colorVal = _board[r][c];
                      if (colorVal == 0) return const SizedBox.shrink();
                      return Positioned(
                        left: c * cellSize + 1,
                        top: r * cellSize + 1,
                        width: cellSize - 2,
                        height: cellSize - 2,
                        child: _buildCell(Color(colorVal), cellSize),
                      );
                    });
                  }).expand((e) => e),
                  // Ghost piece
                  ...ghostCells.map((c) {
                    if (c[0] < 0) return const SizedBox.shrink();
                    return Positioned(
                      left: c[1] * cellSize + 1,
                      top: c[0] * cellSize + 1,
                      width: cellSize - 2,
                      height: cellSize - 2,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: (currentColor ?? Colors.white)
                                .withOpacity(0.35),
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    );
                  }),
                  // Active piece
                  ...currentCells.map((c) {
                    if (c[0] < 0) return const SizedBox.shrink();
                    return Positioned(
                      left: c[1] * cellSize + 1,
                      top: c[0] * cellSize + 1,
                      width: cellSize - 2,
                      height: cellSize - 2,
                      child: _buildCell(
                          currentColor ?? Colors.white, cellSize),
                    );
                  }),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCell(Color color, double size) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withOpacity(0.9),
            color,
            color.withOpacity(0.7),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.5),
            blurRadius: 4,
            offset: const Offset(1, 1),
          ),
        ],
      ),
    );
  }

  Widget _buildSidePanel(bool isDark) {
    //final textColor = isDark ? Colors.white : AppColors.darkBg;
    //final subColor = isDark ? Colors.white60 : Colors.black54;

    return SizedBox(
      width: 90,
      child: Column(
        children: [
          // Điểm
          _SideBox(
            label: 'ĐIỂM',
            isDark: isDark,
            child: Text('$_score',
                style: TextStyle(
                    color: Colors.amber,
                    fontWeight: FontWeight.w800,
                    fontSize: 16)),
          ),
          const SizedBox(height: 8),
          _SideBox(
            label: 'LEVEL',
            isDark: isDark,
            child: Text('$_level',
                style: TextStyle(
                    color: AppColors.blue,
                    fontWeight: FontWeight.w800,
                    fontSize: 18)),
          ),
          const SizedBox(height: 8),
          _SideBox(
            label: 'HÀNG',
            isDark: isDark,
            child: Text('$_lines',
                style: TextStyle(
                    color: AppColors.green,
                    fontWeight: FontWeight.w800,
                    fontSize: 18)),
          ),
          const SizedBox(height: 12),
          // Khối tiếp theo
          _SideBox(
            label: 'TIẾP THEO',
            isDark: isDark,
            child: _buildNextPiece(isDark),
          ),
          const SizedBox(height: 12),
          // Hint phím tắt
          _buildKeyHints(isDark),
        ],
      ),
    );
  }

  Widget _buildNextPiece(bool isDark) {
    if (_nextType == null) return const SizedBox(height: 50);
    final tetromino = kTetrominoes[_nextType!]!;
    final cells = tetromino.rotations[0];
    // Tính bounding box
    final maxRow = cells.map((c) => c[0]).reduce(max) + 1;
    final maxCol = cells.map((c) => c[1]).reduce(max) + 1;
    const previewCell = 16.0;

    return SizedBox(
      height: 4 * previewCell,
      width: 4 * previewCell,
      child: Stack(
        children: cells.map((c) {
          // Căn giữa preview
          final offsetRow = (4 - maxRow) ~/ 2;
          final offsetCol = (4 - maxCol) ~/ 2;
          return Positioned(
            left: (c[1] + offsetCol) * previewCell + 1,
            top: (c[0] + offsetRow) * previewCell + 1,
            width: previewCell - 2,
            height: previewCell - 2,
            child: _buildCell(tetromino.color, previewCell),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildKeyHints(bool isDark) {
    final isDesktop =
        Theme.of(context).platform == TargetPlatform.windows ||
        Theme.of(context).platform == TargetPlatform.macOS ||
        Theme.of(context).platform == TargetPlatform.linux;
    if (!isDesktop) return const SizedBox.shrink();

    final hints = [
      ('← →', 'Di chuyển'),
      ('↑ / W', 'Xoay'),
      ('↓ / S', 'Rơi chậm'),
      ('Space', 'Rơi ngay'),
      ('P / Esc', 'Tạm dừng'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: hints.map((h) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(h.$1,
                style: TextStyle(
                    fontSize: 10,
                    color: isDark ? Colors.white70 : AppColors.darkBg,
                    fontWeight: FontWeight.w700)),
            Text(h.$2,
                style: TextStyle(
                    fontSize: 9,
                    color: isDark ? Colors.white38 : Colors.black38)),
          ],
        ),
      )).toList(),
    );
  }

  Widget _buildControls(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _CtrlBtn(icon: Icons.arrow_back_rounded, onTap: _moveLeft, color: AppColors.blue),
          _CtrlBtn(icon: Icons.rotate_right_rounded, onTap: _rotate, color: Colors.purple),
          _CtrlBtn(icon: Icons.arrow_downward_rounded, onTap: _softDrop, color: AppColors.green),
          _CtrlBtn(icon: Icons.vertical_align_bottom_rounded, onTap: _hardDrop, color: Colors.amber, label: 'Drop'),
          _CtrlBtn(icon: Icons.arrow_forward_rounded, onTap: _moveRight, color: AppColors.blue),
        ],
      ),
    );
  }

  Widget _buildGameOverOverlay() {
    return _Overlay(
      child: FadeTransition(
        opacity: _gameOverAnim,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('😵', style: TextStyle(fontSize: 56)),
            const SizedBox(height: 12),
            const Text('Game Over!',
                style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
            const SizedBox(height: 16),
            _ScoreRow(label: 'Điểm', value: '$_score'),
            _ScoreRow(label: 'Level', value: '$_level'),
            _ScoreRow(label: 'Hàng xóa', value: '$_lines'),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: () => setState(() => _startNewGame()),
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
      ),
    );
  }

  Widget _buildPauseOverlay() {
    return _Overlay(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('⏸️', style: TextStyle(fontSize: 56)),
          const SizedBox(height: 12),
          const Text('Tạm dừng',
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: () {
                  setState(() => _isPaused = false);
                  _startDropTimer();
                },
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
                onPressed: _saveAndExit,
                icon: const Icon(Icons.save_rounded),
                label: const Text('Lưu & Thoát'),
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
}

// ── Grid painter ──────────────────────────────────────────────────────────────
class _GridPainter extends CustomPainter {
  final double cellSize;
  final bool isDark;
  _GridPainter({required this.cellSize, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.05)
      ..strokeWidth = 0.5;
    for (int r = 0; r <= kRows; r++) {
      canvas.drawLine(
          Offset(0, r * cellSize), Offset(size.width, r * cellSize), paint);
    }
    for (int c = 0; c <= kCols; c++) {
      canvas.drawLine(
          Offset(c * cellSize, 0), Offset(c * cellSize, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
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

class _SideBox extends StatelessWidget {
  final String label;
  final bool isDark;
  final Widget child;
  const _SideBox(
      {required this.label, required this.isDark, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.06)
            : Colors.black.withOpacity(0.05),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: isDark ? Colors.white12 : Colors.black12),
      ),
      child: Column(
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white38 : Colors.black38,
                  letterSpacing: 0.5)),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}

class _CtrlBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final String? label;
  const _CtrlBtn(
      {required this.icon,
      required this.onTap,
      required this.color,
      this.label});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.4)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            if (label != null) ...[
              const SizedBox(height: 2),
              Text(label!,
                  style: TextStyle(
                      fontSize: 9,
                      color: color,
                      fontWeight: FontWeight.w700)),
            ],
          ],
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

class _ScoreRow extends StatelessWidget {
  final String label;
  final String value;
  const _ScoreRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(color: Colors.white60, fontSize: 14)),
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}