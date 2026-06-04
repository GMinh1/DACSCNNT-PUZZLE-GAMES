import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../main.dart';
import '../services/achievement_service.dart';
import '../services/audio_service.dart';

enum MineDifficulty { easy, medium, hard }

extension MineDifficultyExt on MineDifficulty {
  String get label => switch (this) {
        MineDifficulty.easy => 'Dễ',
        MineDifficulty.medium => 'Trung bình',
        MineDifficulty.hard => 'Khó',
      };
  int get rows => switch (this) {
        MineDifficulty.easy => 9,
        MineDifficulty.medium => 16,
        MineDifficulty.hard => 20,
      };
  int get cols => switch (this) {
        MineDifficulty.easy => 9,
        MineDifficulty.medium => 12,
        MineDifficulty.hard => 16,
      };
  int get mines => switch (this) {
        MineDifficulty.easy => 10,
        MineDifficulty.medium => 35,
        MineDifficulty.hard => 70,
      };
  Color get color => switch (this) {
        MineDifficulty.easy => AppColors.green,
        MineDifficulty.medium => Colors.orange,
        MineDifficulty.hard => AppColors.accent,
      };
}

class MineCell {
  bool isMine;
  bool isRevealed;
  bool isFlagged;
  int adjacentMines;

  MineCell({
    this.isMine = false,
    this.isRevealed = false,
    this.isFlagged = false,
    this.adjacentMines = 0,
  });

  MineCell copyWith({
    bool? isMine,
    bool? isRevealed,
    bool? isFlagged,
    int? adjacentMines,
  }) =>
      MineCell(
        isMine: isMine ?? this.isMine,
        isRevealed: isRevealed ?? this.isRevealed,
        isFlagged: isFlagged ?? this.isFlagged,
        adjacentMines: adjacentMines ?? this.adjacentMines,
      );

  Map<String, dynamic> toMap() => {
        'isMine': isMine,
        'isRevealed': isRevealed,
        'isFlagged': isFlagged,
        'adjacentMines': adjacentMines,
      };

  factory MineCell.fromMap(Map<String, dynamic> m) => MineCell(
        isMine: m['isMine'] as bool? ?? false,
        isRevealed: m['isRevealed'] as bool? ?? false,
        isFlagged: m['isFlagged'] as bool? ?? false,
        adjacentMines: m['adjacentMines'] as int? ?? 0,
      );
}

class MinesweeperPage extends StatefulWidget {
  final MineDifficulty difficulty;
  const MinesweeperPage({super.key, this.difficulty = MineDifficulty.easy});

  @override
  State<MinesweeperPage> createState() => _MinesweeperPageState();
}

class _MinesweeperPageState extends State<MinesweeperPage>
    with SingleTickerProviderStateMixin {
  late MineDifficulty _difficulty;
  late List<List<MineCell>> _board;
  bool _isFirstTap = true;
  bool _isGameOver = false;
  bool _isWon = false;
  bool _isPaused = false;
  bool _isLoading = true;
  bool _isFlagMode = false;
  int _timeSeconds = 0;
  int _flagsLeft = 0;
  String? _savedGameId;

  Timer _timer = Timer(Duration.zero, () {});
  late AnimationController _winCtrl;
  late Animation<double> _winAnim;

  int get _rows => _difficulty.rows;
  int get _cols => _difficulty.cols;
  int get _totalMines => _difficulty.mines;

  @override
  void initState() {
    super.initState();
    _difficulty = widget.difficulty;
    // Khởi tạo board rỗng trước để tránh LateInitializationError khi dialog hiện
    _board = List.generate(_difficulty.rows, (_) => List.generate(_difficulty.cols, (_) => MineCell()));
    _winCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _winAnim = CurvedAnimation(parent: _winCtrl, curve: Curves.elasticOut);
    AudioService.instance.playBgm(BgmTrack.minesweeper);
    _checkSavedGame();
  }

  @override
  void dispose() {
    _timer.cancel();
    _winCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkSavedGame() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) { _startNewGame(); return; }
    try {
      final query = await FirebaseFirestore.instance
          .collection('saved_games')
          .where('userId', isEqualTo: user.uid)
          .where('gameId', isEqualTo: 'minesweeper')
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
    final diff = MineDifficulty.values[data['level'] as int? ?? 0];
    final t = data['timeSeconds'] as int? ?? 0;
    final timeStr =
        '${(t ~/ 60).toString().padLeft(2, '0')}:${(t % 60).toString().padLeft(2, '0')}';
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
            const Text('Bạn có một ván chơi chưa hoàn thành:'),
            const SizedBox(height: 12),
            _InfoRow(label: 'Độ khó', value: diff.label),
            _InfoRow(label: 'Thời gian', value: timeStr),
            _InfoRow(label: 'Cờ còn lại', value: '${data['flagsLeft'] ?? 0}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () { Navigator.pop(context); _deleteSavedGame(docId); _startNewGame(); },
            child: const Text('Ván mới', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () { Navigator.pop(context); _loadSavedGame(docId, data); },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.blue),
            child: const Text('Tiếp tục', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _loadSavedGame(String docId, Map<String, dynamic> data) {
    _savedGameId = docId;
    _difficulty = MineDifficulty.values[data['level'] as int? ?? 0];
    _timeSeconds = data['timeSeconds'] as int? ?? 0;
    _flagsLeft = data['flagsLeft'] as int? ?? _totalMines;
    _isFirstTap = false;
    _isGameOver = false;
    _isWon = false;
    _isPaused = false;
    _isFlagMode = false;
    // Board lưu dạng flat List<Map>, cần reshape lại thành List<List>
    final boardFlat = (data['board'] as List<dynamic>)
        .map((cell) => MineCell.fromMap(Map<String, dynamic>.from(cell as Map)))
        .toList();
    final cols = _difficulty.cols;
    _board = List.generate(
      _difficulty.rows,
      (r) => boardFlat.sublist(r * cols, r * cols + cols),
    );
    _winCtrl.reset();
    setState(() => _isLoading = false);
    _startTimer();
  }

  Future<void> _saveGame() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    _timer.cancel();
    // Flatten thành List<Map> vì Firestore không hỗ trợ nested arrays
    final boardData = _board.expand((row) => row.map((cell) => cell.toMap())).toList();
    final gameData = {
      'userId': user.uid,
      'gameId': 'minesweeper',
      'level': _difficulty.index,
      'timeSeconds': _timeSeconds,
      'flagsLeft': _flagsLeft,
      'board': boardData,
      'savedAt': FieldValue.serverTimestamp(),
    };
    try {
      if (_savedGameId != null) {
        await FirebaseFirestore.instance.collection('saved_games').doc(_savedGameId).update(gameData);
      } else {
        final ref = await FirebaseFirestore.instance.collection('saved_games').add(gameData);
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
      await FirebaseFirestore.instance.collection('saved_games').doc(docId).delete();
      _savedGameId = null;
    } catch (e) { debugPrint('Lỗi xóa saved game: $e'); }
  }

  Future<void> _saveAndExit() async {
    await _saveGame();
    if (mounted) Navigator.pop(context);
  }

  void _startNewGame() {
    _timer.cancel();
    _isFirstTap = true;
    _isGameOver = false;
    _isWon = false;
    _isPaused = false;
    _isFlagMode = false;
    _timeSeconds = 0;
    _flagsLeft = _totalMines;
    _savedGameId = null;
    _board = List.generate(_rows, (_) => List.generate(_cols, (_) => MineCell()));
    _winCtrl.reset();
    setState(() => _isLoading = false);
  }

  void _startTimer() {
    _timer.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isPaused && !_isGameOver && !_isWon && mounted) {
        setState(() => _timeSeconds++);
      }
    });
  }

  void _placeMines(int safeRow, int safeCol) {
    final rng = Random();
    int placed = 0;
    while (placed < _totalMines) {
      final r = rng.nextInt(_rows);
      final c = rng.nextInt(_cols);
      if (_board[r][c].isMine) continue;
      if ((r - safeRow).abs() <= 1 && (c - safeCol).abs() <= 1) continue;
      _board[r][c] = _board[r][c].copyWith(isMine: true);
      placed++;
    }
    for (int r = 0; r < _rows; r++) {
      for (int c = 0; c < _cols; c++) {
        if (!_board[r][c].isMine) {
          _board[r][c] = _board[r][c].copyWith(adjacentMines: _countAdjacentMines(r, c));
        }
      }
    }
  }

  int _countAdjacentMines(int row, int col) {
    int count = 0;
    for (int dr = -1; dr <= 1; dr++) {
      for (int dc = -1; dc <= 1; dc++) {
        final r = row + dr; final c = col + dc;
        if (r >= 0 && r < _rows && c >= 0 && c < _cols && _board[r][c].isMine) count++;
      }
    }
    return count;
  }

  void _onCellTap(int row, int col) {
    if (_isPaused || _isGameOver || _isWon) return;
    if (_isFlagMode) { _toggleFlag(row, col); } else { _revealCell(row, col); }
  }

  void _revealCell(int row, int col) {
    final cell = _board[row][col];
    if (cell.isRevealed || cell.isFlagged) return;
    if (_isFirstTap) {
      _isFirstTap = false;
      _placeMines(row, col);
      _startTimer();
    }
    setState(() {
      if (_board[row][col].isMine) {
        _revealAllMines();
        _isGameOver = true;
        _timer.cancel();
        _deleteSavedGame(_savedGameId);
        Future.delayed(const Duration(milliseconds: 500), () {
          AudioService.instance.pauseBgm();
          AudioService.instance.playSfx(SfxType.lose);
        });
      } else {
        _floodReveal(row, col);
        if (_checkWin()) _triggerWin();
      }
    });
  }

  void _floodReveal(int row, int col) {
    if (row < 0 || row >= _rows || col < 0 || col >= _cols) return;
    final cell = _board[row][col];
    if (cell.isRevealed || cell.isFlagged || cell.isMine) return;
    _board[row][col] = cell.copyWith(isRevealed: true);
    if (cell.adjacentMines == 0) {
      for (int dr = -1; dr <= 1; dr++) {
        for (int dc = -1; dc <= 1; dc++) {
          if (dr == 0 && dc == 0) continue;
          _floodReveal(row + dr, col + dc);
        }
      }
    }
  }

  void _revealAllMines() {
    for (int r = 0; r < _rows; r++) {
      for (int c = 0; c < _cols; c++) {
        if (_board[r][c].isMine) _board[r][c] = _board[r][c].copyWith(isRevealed: true);
      }
    }
  }

  void _toggleFlag(int row, int col) {
    if (_isFirstTap) return;
    final cell = _board[row][col];
    if (cell.isRevealed) return;
    setState(() {
      if (cell.isFlagged) {
        _board[row][col] = cell.copyWith(isFlagged: false);
        _flagsLeft++;
      } else if (_flagsLeft > 0) {
        _board[row][col] = cell.copyWith(isFlagged: true);
        _flagsLeft--;
      }
    });
  }

  bool _checkWin() {
    for (int r = 0; r < _rows; r++) {
      for (int c = 0; c < _cols; c++) {
        if (!_board[r][c].isMine && !_board[r][c].isRevealed) return false;
      }
    }
    return true;
  }

  void _triggerWin() {
    _isWon = true;
    _timer.cancel();
    _winCtrl.forward();
    Future.delayed(const Duration(milliseconds: 500), () {
      AudioService.instance.pauseBgm();
      AudioService.instance.playSfx(SfxType.win);
    });
    _deleteSavedGame(_savedGameId);
    _saveScore();
  }

  Future<void> _saveScore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final score = _calcScore();
    try {
      await FirebaseFirestore.instance.collection('scores').add({
        'userId': user.uid, 'gameId': 'minesweeper', 'score': score,
        'duration': _timeSeconds, 'level': _difficulty.index + 1,
        'mistakes': 0, 'hintsUsed': 0, 'createdAt': FieldValue.serverTimestamp(),
      });
      await FirebaseFirestore.instance.collection('users').doc(user.uid)
          .update({'totalScore': FieldValue.increment(score)});
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final totalScore = userDoc.data()?['totalScore'] as int? ?? 0;
      int wrongFlags = 0, correctFlags = 0;
      for (int r = 0; r < _rows; r++) {
        for (int c = 0; c < _cols; c++) {
          if (_board[r][c].isFlagged && !_board[r][c].isMine) wrongFlags++;
          if (_board[r][c].isFlagged && _board[r][c].isMine) correctFlags++;
        }
      }
      final newAchievements = await AchievementService.checkMinesweeperAchievements(
        difficulty: _difficulty.index, totalScore: totalScore,
        flagsPlaced: _totalMines - _flagsLeft, wrongFlags: wrongFlags,
        clearedAll: true, consecutiveFlags: correctFlags,
      );
      if (mounted && newAchievements.isNotEmpty) _showAchievementPopup(newAchievements);
    } catch (e) { debugPrint('Lỗi lưu điểm: $e'); }
  }

  int _calcScore() {
    final base = switch (_difficulty) {
      MineDifficulty.easy => 500,
      MineDifficulty.medium => 1500,
      MineDifficulty.hard => 3000,
    };
    final timeBonus = max(0, 300 - _timeSeconds) * 2;
    return base + timeBonus;
  }

  void _showAchievementPopup(List<AchievementDef> achievements) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('🏆 Thành tựu mới!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: achievements.map((a) => ListTile(
            leading: Text(a.icon, style: const TextStyle(fontSize: 28)),
            title: Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(a.description),
          )).toList(),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber),
            child: const Text('Tuyệt vời!', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  String get _formattedTime {
    final m = _timeSeconds ~/ 60;
    final s = _timeSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 1)),
    );
  }

  void _togglePause() {
    if (_isGameOver || _isWon) return;
    setState(() => _isPaused = !_isPaused);
    // Chỉ restart timer nếu game đã bắt đầu
    if (!_isPaused && !_isFirstTap) _startTimer();
  }

  void _showExitDialog() {
    if (_isGameOver || _isWon) { Navigator.pop(context); return; }
    // Dừng timer nhưng KHÔNG set _isPaused để tránh hiện pause overlay
    _timer.cancel();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
              backgroundColor: AppColors.blue, foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    ).then((_) {
      if (mounted && !_isGameOver && !_isWon && !_isPaused && !_isFirstTap) {
        _startTimer();
      }
    });
  }

  void _showNewGameDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Ván mới?'),
        content: const Text('Tiến độ hiện tại sẽ bị mất.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Huỷ')),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteSavedGame(_savedGameId);
              setState(() => _startNewGame());
            },
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
  }

  void _showDifficultyDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Chọn độ khó'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: MineDifficulty.values.map((d) => ListTile(
            title: Text(d.label, style: TextStyle(color: d.color, fontWeight: FontWeight.w700)),
            subtitle: Text('${d.rows}×${d.cols} — ${d.mines} mìn',
                style: TextStyle(fontSize: 12, color: d.color.withOpacity(0.7))),
            trailing: _difficulty == d ? Icon(Icons.check_rounded, color: d.color) : null,
            onTap: () {
              Navigator.pop(context);
              _deleteSavedGame(_savedGameId);
              setState(() { _difficulty = d; _startNewGame(); });
            },
          )).toList(),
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

    return Scaffold(
      body: AppGradientBackground(
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  _buildTopBar(isDark),
                  const SizedBox(height: 4),
                  _buildStatsRow(isDark),
                  if (_isFlagMode) _buildFlagModeBanner(),
                  const SizedBox(height: 6),
                  Expanded(child: _buildBoardArea(isDark)),
                  const SizedBox(height: 6),
                  _buildActionButtons(isDark),
                  const SizedBox(height: 10),
                ],
              ),
              if (_isPaused && !_isGameOver && !_isWon) _buildPauseOverlay(),
              if (_isGameOver) _buildGameOverOverlay(),
              if (_isWon) _buildWinOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(bool isDark) {
    final color = isDark ? Colors.white : AppColors.darkBg;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: color, size: 20),
            onPressed: _showExitDialog,
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('💣', style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Text('Dò Mìn',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: color,
                      letterSpacing: 0.3,
                    )),
              ],
            ),
          ),
          // Pause button
          Container(
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withOpacity(0.08)
                  : Colors.black.withOpacity(0.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? Colors.white24 : Colors.black12,
              ),
            ),
            child: IconButton(
              icon: Icon(
                _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                color: color,
                size: 22,
              ),
              onPressed: _togglePause,
              tooltip: _isPaused ? 'Tiếp tục' : 'Tạm dừng',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withOpacity(0.05)
              : Colors.black.withOpacity(0.04),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? Colors.white12 : Colors.black12,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _StatChip(
              icon: Icons.bar_chart_rounded,
              label: _difficulty.label,
              color: _difficulty.color,
            ),
            _Divider(),
            _StatChip(
              icon: Icons.timer_outlined,
              label: _formattedTime,
              color: AppColors.blue,
            ),
            _Divider(),
            _StatChip(
              icon: Icons.flag_rounded,
              label: '$_flagsLeft',
              color: AppColors.accent,
            ),
            _Divider(),
            _StatChip(
              icon: Icons.grid_on_rounded,
              label: '${_rows}×${_cols}',
              color: Colors.amber,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFlagModeBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.accent.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.accent.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.flag_rounded, color: AppColors.accent, size: 14),
          const SizedBox(width: 6),
          Text(
            'Chế độ cắm cờ — Nhấn ô để cắm / bỏ cờ',
            style: TextStyle(
              color: AppColors.accent,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBoardArea(bool isDark) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = constraints.maxWidth - 15;
        final availH = constraints.maxHeight - 15;
        final cellByW = (availW - _cols) / _cols;
        final cellByH = (availH - _rows) / _rows;
        final cellSize = min(cellByW, cellByH).clamp(16.0, 40.0);

        return InteractiveViewer(
          minScale: 0.8,
          maxScale: 3.0,
          child: Center(
            child: Container(
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF12122A).withOpacity(0.8)
                    : Colors.black.withOpacity(0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? Colors.white12 : Colors.black12,
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(isDark ? 0.4 : 0.12),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(
                  _rows,
                  (r) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      _cols,
                      (c) => _buildCell(r, c, isDark, cellSize),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCell(int row, int col, bool isDark, double cellSize) {
    final cell = _board[row][col];
    final fontSize = (cellSize * 0.45).clamp(8.0, 18.0);

    Color bgColor;
    Widget content;
    List<BoxShadow>? shadow;

    if (!cell.isRevealed) {
      if (_isFlagMode) {
        bgColor = isDark ? const Color(0xFF4A2A4A) : const Color(0xFFD8B0D0);
      } else {
        bgColor = isDark ? const Color(0xFF3C3C60) : const Color(0xFFC8C8D8);
      }
      shadow = [
        BoxShadow(
          color: Colors.black.withOpacity(0.3),
          blurRadius: 2,
          offset: const Offset(1, 2),
        ),
        BoxShadow(
          color: Colors.white.withOpacity(isDark ? 0.06 : 0.6),
          blurRadius: 1,
          offset: const Offset(-1, -1),
        ),
      ];
      content = cell.isFlagged
          ? Text('🚩', style: TextStyle(fontSize: fontSize))
          : const SizedBox.shrink();
    } else if (cell.isMine) {
      bgColor = AppColors.accent.withOpacity(0.85);
      content = Text('💣', style: TextStyle(fontSize: fontSize));
    } else {
      bgColor = isDark
          ? const Color(0xFF1A1A2E)
          : const Color(0xFFDDDDE8);
      content = cell.adjacentMines > 0
          ? Text(
              '${cell.adjacentMines}',
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                color: _numberColor(cell.adjacentMines),
              ),
            )
          : const SizedBox.shrink();
    }

    return GestureDetector(
      onTap: () => _onCellTap(row, col),
      onLongPress: () => _toggleFlag(row, col),
      child: Container(
        width: cellSize,
        height: cellSize,
        margin: const EdgeInsets.all(0.5),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(4),
          boxShadow: shadow,
        ),
        child: Center(child: content),
      ),
    );
  }

  Color _numberColor(int n) => switch (n) {
        1 => AppColors.blue,
        2 => AppColors.green,
        3 => AppColors.accent,
        4 => Colors.purple,
        5 => Colors.red,
        6 => Colors.teal,
        7 => Colors.black87,
        _ => Colors.grey,
      };

  Widget _buildActionButtons(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          // Flag mode toggle — wider
          Expanded(
            flex: 3,
            child: GestureDetector(
              onTap: () => setState(() => _isFlagMode = !_isFlagMode),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  gradient: _isFlagMode
                      ? LinearGradient(
                          colors: [
                            AppColors.accent.withOpacity(0.4),
                            AppColors.accent.withOpacity(0.2),
                          ],
                        )
                      : null,
                  color: _isFlagMode ? null : AppColors.accent.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _isFlagMode
                        ? AppColors.accent
                        : AppColors.accent.withOpacity(0.3),
                    width: _isFlagMode ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _isFlagMode ? Icons.flag_rounded : Icons.flag_outlined,
                      color: AppColors.accent,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _isFlagMode ? 'Bỏ cờ' : 'Cắm cờ',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: _ActionButton(
              icon: Icons.save_rounded,
              label: 'Lưu',
              color: AppColors.green,
              isDark: isDark,
              onTap: (_isGameOver || _isWon) ? null : _saveAndExit,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: _ActionButton(
              icon: Icons.refresh_rounded,
              label: 'Mới',
              color: AppColors.blue,
              isDark: isDark,
              onTap: _showNewGameDialog,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: _ActionButton(
              icon: Icons.tune_rounded,
              label: 'Độ khó',
              color: _difficulty.color,
              isDark: isDark,
              onTap: _showDifficultyDialog,
            ),
          ),
        ],
      ),
    );
  }

  // ── Pause overlay ──────────────────────────────────────────────────────────
  Widget _buildPauseOverlay() {
    return _Overlay(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('⏸️', style: TextStyle(fontSize: 52)),
          const SizedBox(height: 12),
          const Text(
            'Tạm dừng',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Game đang chờ bạn...',
            style: TextStyle(color: Colors.white54, fontSize: 14),
          ),
          const SizedBox(height: 28),
          // Stats mini
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _MiniStat(icon: '⏱️', value: _formattedTime, label: 'Thời gian'),
                const SizedBox(width: 24),
                _MiniStat(icon: '🚩', value: '$_flagsLeft', label: 'Cờ còn'),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: _togglePause,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Tiếp tục'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30)),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _showExitDialog,
                icon: const Icon(Icons.save_rounded),
                label: const Text('Lưu & Thoát'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white24,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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

  Widget _buildGameOverOverlay() {
    return _Overlay(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('💣', style: TextStyle(fontSize: 56)),
          const SizedBox(height: 12),
          const Text('Bùm!',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              )),
          const SizedBox(height: 6),
          const Text('Bạn đã đạp phải mìn!',
              style: TextStyle(color: Colors.white60, fontSize: 14)),
          const SizedBox(height: 8),
          Text(
            'Thời gian: $_formattedTime',
            style: const TextStyle(color: Colors.white38, fontSize: 13),
          ),
          const SizedBox(height: 28),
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
    );
  }

  Widget _buildWinOverlay() {
    final score = _calcScore();
    return _Overlay(
      child: ScaleTransition(
        scale: _winAnim,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎉', style: TextStyle(fontSize: 56)),
            const SizedBox(height: 12),
            const Text('Xuất sắc!',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                )),
            const SizedBox(height: 16),
            _ScoreRow(label: 'Thời gian', value: _formattedTime),
            _ScoreRow(label: 'Độ khó', value: _difficulty.label),
            _ScoreRow(label: 'Điểm', value: '$score', highlight: true),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: () => setState(() => _startNewGame()),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Chơi lại'),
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

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _StatChip({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      color: Colors.white.withOpacity(0.08),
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
        opacity: onTap == null ? 0.35 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String icon;
  final String value;
  final String label;
  const _MiniStat({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(icon, style: const TextStyle(fontSize: 20)),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            )),
        Text(label,
            style: const TextStyle(color: Colors.white38, fontSize: 11)),
      ],
    );
  }
}

class _Overlay extends StatelessWidget {
  final Widget child;
  const _Overlay({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withOpacity(0.78),
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 28),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A2E),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.5),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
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
  final bool highlight;
  const _ScoreRow({required this.label, required this.value, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                color: Colors.white60,
                fontSize: highlight ? 16 : 14,
              )),
          Text(value,
              style: TextStyle(
                color: highlight ? Colors.amber : Colors.white,
                fontSize: highlight ? 24 : 14,
                fontWeight: highlight ? FontWeight.w800 : FontWeight.w500,
              )),
        ],
      ),
    );
  }
}