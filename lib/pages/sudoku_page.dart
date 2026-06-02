import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../main.dart';
import '../utils/sudoku_generator.dart';
import '../services/achievement_service.dart';
import '../services/audio_service.dart';

class SudokuPage extends StatefulWidget {
  final SudokuDifficulty difficulty;

  const SudokuPage({
    super.key,
    this.difficulty = SudokuDifficulty.easy,
  });

  @override
  State<SudokuPage> createState() => _SudokuPageState();
}

class _SudokuPageState extends State<SudokuPage>
    with SingleTickerProviderStateMixin {
  List<List<int>> _puzzle = List.generate(9, (_) => List.filled(9, 0));
  List<List<int>> _solution = List.generate(9, (_) => List.filled(9, 0));
  List<List<int>> _board = List.generate(9, (_) => List.filled(9, 0));
  List<List<bool>> _isFixed = List.generate(9, (_) => List.filled(9, false));
  List<List<bool>> _isWrong = List.generate(9, (_) => List.filled(9, false));

  int _selectedRow = -1;
  int _selectedCol = -1;
  int _selectedNum = 0;

  int _hintsLeft = 3;
  int _mistakes = 0;
  int _timeSeconds = 0;
  bool _isGameOver = false;
  bool _isWon = false;
  bool _isPaused = false;
  bool _isLoading = true;

  String? _savedGameId;

  Timer _timer = Timer(Duration.zero, () {});
  final FocusNode _focusNode = FocusNode();
  late SudokuDifficulty _difficulty;

  late AnimationController _winController;
  late Animation<double> _winAnim;

  @override
  void initState() {
    super.initState();
    _difficulty = widget.difficulty;
    _winController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _winAnim = CurvedAnimation(parent: _winController, curve: Curves.elasticOut);
    AudioService.instance.playBgm(BgmTrack.sudoku);
    _checkSavedGame();
  }

  @override
  void dispose() {
    _timer.cancel();
    //AudioService.instance.stopBgm();
    _focusNode.dispose();
    _winController.dispose();
    super.dispose();
  }

  // ── Kiểm tra ván chơi đã lưu ─────────────────────────────────────────────
  Future<void> _checkSavedGame() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) { _startNewGame(); return; }

    try {
      final query = await FirebaseFirestore.instance
          .collection('saved_games')
          .where('userId', isEqualTo: user.uid)
          .where('gameId', isEqualTo: 'sudoku')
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
      debugPrint('Lỗi kiểm tra saved game: $e');
      _startNewGame();
    }
  }

  // ── Dialog tiếp tục ───────────────────────────────────────────────────────
  void _showContinueDialog(String docId, Map<String, dynamic> data) {
    final difficulty = SudokuDifficulty.values[data['level'] as int? ?? 0];
    final diffLabel = switch (difficulty) {
      SudokuDifficulty.easy => 'Dễ',
      SudokuDifficulty.medium => 'Trung bình',
      SudokuDifficulty.hard => 'Khó',
    };
    final savedTime = data['timeSeconds'] as int? ?? 0;
    final m = savedTime ~/ 60;
    final s = savedTime % 60;
    final timeStr = '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';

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
            _InfoRow(label: 'Độ khó', value: diffLabel),
            _InfoRow(label: 'Thời gian', value: timeStr),
            _InfoRow(label: 'Lỗi', value: '${data['mistakes'] ?? 0}'),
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

  // ── Load ván đã lưu ───────────────────────────────────────────────────────
  void _loadSavedGame(String docId, Map<String, dynamic> data) {
    _savedGameId = docId;
    _difficulty = SudokuDifficulty.values[data['level'] as int? ?? 0];

    final puzzleFlat = (data['puzzle'] as List).map((e) => e as int).toList();
    final solutionFlat = (data['solution'] as List).map((e) => e as int).toList();
    final boardFlat = (data['board'] as List).map((e) => e as int).toList();

    _puzzle = List.generate(9, (r) => puzzleFlat.sublist(r * 9, r * 9 + 9));
    _solution = List.generate(9, (r) => solutionFlat.sublist(r * 9, r * 9 + 9));
    _board = List.generate(9, (r) => boardFlat.sublist(r * 9, r * 9 + 9));

    _isFixed = List.generate(9, (r) => List.generate(9, (c) => _puzzle[r][c] != 0));
    _isWrong = List.generate(9, (_) => List.filled(9, false));

    _hintsLeft = data['hintsLeft'] as int? ?? 3;
    _mistakes = data['mistakes'] as int? ?? 0;
    _timeSeconds = data['timeSeconds'] as int? ?? 0;
    _isGameOver = false;
    _isWon = false;
    _isPaused = false;
    _selectedRow = -1;
    _selectedCol = -1;
    _selectedNum = 0;

    _winController.reset();
    setState(() {});
    _startTimer();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  // ── Lưu ván chơi ──────────────────────────────────────────────────────────
  Future<void> _saveGame() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _timer.cancel();

    final puzzleFlat = _puzzle.expand((row) => row).toList();
    final solutionFlat = _solution.expand((row) => row).toList();
    final boardFlat = _board.expand((row) => row).toList();

    final gameData = {
      'userId': user.uid,
      'gameId': 'sudoku',
      'level': _difficulty.index,
      'puzzle': puzzleFlat,
      'solution': solutionFlat,
      'board': boardFlat,
      'hintsLeft': _hintsLeft,
      'mistakes': _mistakes,
      'timeSeconds': _timeSeconds,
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
      debugPrint('Lỗi lưu game: $e');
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
    } catch (e) {
      debugPrint('Lỗi xóa saved game: $e');
    }
  }

  Future<void> _saveAndExit() async {
    await _saveGame();
    if (mounted) Navigator.pop(context);
  }

  // ── Khởi tạo game mới ─────────────────────────────────────────────────────
  void _startNewGame() {
    _timer.cancel();
    final result = SudokuGenerator.generate(_difficulty);
    _puzzle = result.puzzle;
    _solution = result.solution;
    _board = List.generate(9, (r) => List<int>.from(_puzzle[r]));
    _isFixed = List.generate(9, (r) => List.generate(9, (c) => _puzzle[r][c] != 0));
    _isWrong = List.generate(9, (_) => List.filled(9, false));

    _selectedRow = -1;
    _selectedCol = -1;
    _selectedNum = 0;
    _hintsLeft = 3;
    _mistakes = 0;
    _timeSeconds = 0;
    _isGameOver = false;
    _isWon = false;
    _isPaused = false;
    _isLoading = false;
    _savedGameId = null;

    _winController.reset();
    setState(() {});
    _startTimer();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isPaused && !_isGameOver && !_isWon && mounted) {
        setState(() => _timeSeconds++);
      }
    });
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final key = event.logicalKey;
    final numMap = {
      LogicalKeyboardKey.digit1: 1, LogicalKeyboardKey.digit2: 2,
      LogicalKeyboardKey.digit3: 3, LogicalKeyboardKey.digit4: 4,
      LogicalKeyboardKey.digit5: 5, LogicalKeyboardKey.digit6: 6,
      LogicalKeyboardKey.digit7: 7, LogicalKeyboardKey.digit8: 8,
      LogicalKeyboardKey.digit9: 9, LogicalKeyboardKey.numpad1: 1,
      LogicalKeyboardKey.numpad2: 2, LogicalKeyboardKey.numpad3: 3,
      LogicalKeyboardKey.numpad4: 4, LogicalKeyboardKey.numpad5: 5,
      LogicalKeyboardKey.numpad6: 6, LogicalKeyboardKey.numpad7: 7,
      LogicalKeyboardKey.numpad8: 8, LogicalKeyboardKey.numpad9: 9,
    };

    if (numMap.containsKey(key)) {
      setState(() => _selectedNum = numMap[key]!);
      _inputNumber(numMap[key]!);
    } else if (key == LogicalKeyboardKey.delete ||
               key == LogicalKeyboardKey.backspace) {
      _inputNumber(0);
    }
  }

  void _inputNumber(int num) {
    if (_selectedRow < 0 || _selectedCol < 0) return;
    if (_isFixed[_selectedRow][_selectedCol]) return;
    if (_isGameOver || _isWon) return;

    setState(() {
      _board[_selectedRow][_selectedCol] = num;
      _isWrong[_selectedRow][_selectedCol] = false;

      if (num != 0 && num != _solution[_selectedRow][_selectedCol]) {
        _isWrong[_selectedRow][_selectedCol] = true;
        _mistakes++;
        if (_mistakes >= 3) _triggerGameOver();
      }

      if (SudokuGenerator.isBoardComplete(_board, _solution)) _triggerWin();
    });
  }

  void _useHint() {
    if (_hintsLeft <= 0 || _isGameOver || _isWon) return;
    if (_selectedRow < 0 || _selectedCol < 0) { _showSnack('Hãy chọn một ô trước!'); return; }
    if (_isFixed[_selectedRow][_selectedCol]) { _showSnack('Ô này đã có sẵn!'); return; }
    if (_board[_selectedRow][_selectedCol] == _solution[_selectedRow][_selectedCol]) {
      _showSnack('Ô này đã đúng rồi!'); return;
    }

    setState(() {
      _hintsLeft--;
      _board[_selectedRow][_selectedCol] = _solution[_selectedRow][_selectedCol];
      _isWrong[_selectedRow][_selectedCol] = false;
      _isFixed[_selectedRow][_selectedCol] = true;
      if (SudokuGenerator.isBoardComplete(_board, _solution)) _triggerWin();
    });
  }

  void _triggerWin() {
    _isWon = true;
    _timer.cancel();
    _winController.forward();
    AudioService.instance.pauseBgm();
    AudioService.instance.playSfx(SfxType.win);
    _deleteSavedGame(_savedGameId);
    _saveScore();
  }

  void _triggerGameOver() {
    setState(() => _isGameOver = true);
    _timer.cancel();
    AudioService.instance.pauseBgm();
    AudioService.instance.playSfx(SfxType.lose);
    _deleteSavedGame(_savedGameId);
  }

  // ── Lưu điểm + kiểm tra thành tựu ────────────────────────────────────────
  Future<void> _saveScore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final score = SudokuGenerator.calculateScore(
      difficulty: _difficulty,
      timeSeconds: _timeSeconds,
      hintsUsed: 3 - _hintsLeft,
      mistakes: _mistakes,
    );

    try {
      // 1. Lưu điểm
      await FirebaseFirestore.instance.collection('scores').add({
        'userId': user.uid,
        'gameId': 'sudoku',
        'score': score,
        'duration': _timeSeconds,
        'level': _difficulty.index + 1,
        'mistakes': _mistakes,
        'hintsUsed': 3 - _hintsLeft,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // 2. Cập nhật tổng điểm
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({'totalScore': FieldValue.increment(score)});

      // 3. Lấy tổng điểm mới nhất
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final totalScore = userDoc.data()?['totalScore'] as int? ?? 0;

      // 4. Kiểm tra thành tựu
      final newAchievements = await AchievementService.checkAndUnlock(
        hintsUsed: 3 - _hintsLeft,
        mistakes: _mistakes,
        timeSeconds: _timeSeconds,
        difficulty: _difficulty.index,
        totalScore: totalScore,
      );

      // 5. Hiện popup nếu có thành tựu mới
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

  String get _difficultyLabel => switch (_difficulty) {
    SudokuDifficulty.easy => 'Dễ',
    SudokuDifficulty.medium => 'Trung bình',
    SudokuDifficulty.hard => 'Khó',
  };

  Color get _difficultyColor => switch (_difficulty) {
    SudokuDifficulty.easy => AppColors.green,
    SudokuDifficulty.medium => Colors.orange,
    SudokuDifficulty.hard => AppColors.accent,
  };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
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
                    _buildStatsRow(isDark),
                    const SizedBox(height: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            _buildBoard(isDark),
                            const SizedBox(height: 14),
                            _buildNumberPad(isDark),
                            const SizedBox(height: 14),
                            _buildActionButtons(isDark),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (_isGameOver) _buildGameOverOverlay(),
                if (_isWon) _buildWinOverlay(),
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
            child: Text('Sudoku',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color),
            ),
          ),
          IconButton(
            icon: Icon(
              _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              color: color, size: 22,
            ),
            onPressed: () => setState(() => _isPaused = !_isPaused),
          ),
        ],
      ),
    );
  }

  void _showExitDialog() {
    if (_isGameOver || _isWon) { Navigator.pop(context); return; }
    setState(() => _isPaused = true);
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
            child: const Text('Không lưu', style: TextStyle(color: Colors.grey)),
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
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    ).then((_) => setState(() => _isPaused = false));
  }

  Widget _buildStatsRow(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _StatChip(icon: Icons.bar_chart_rounded, label: _difficultyLabel, color: _difficultyColor),
          _StatChip(icon: Icons.timer_outlined, label: _formattedTime, color: AppColors.blue),
          _StatChip(icon: Icons.favorite_rounded, label: '${3 - _mistakes}/3', color: AppColors.accent),
          _StatChip(icon: Icons.lightbulb_outline_rounded, label: '$_hintsLeft', color: Colors.amber),
        ],
      ),
    );
  }

  Widget _buildBoard(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.maxWidth < 460 ? constraints.maxWidth : 460.0;
          return Center(
            child: SizedBox(
              width: size, height: size,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? Colors.white30 : Colors.black38,
                    width: 2,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 9),
                    itemCount: 81,
                    itemBuilder: (_, index) => _buildCell(index ~/ 9, index % 9, isDark),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCell(int row, int col, bool isDark) {
    final isSelected = row == _selectedRow && col == _selectedCol;
    final isHighlighted = _selectedRow >= 0 && (
      row == _selectedRow || col == _selectedCol ||
      (row ~/ 3 == _selectedRow ~/ 3 && col ~/ 3 == _selectedCol ~/ 3)
    );
    final isSameNumber = _selectedNum > 0 && _board[row][col] == _selectedNum && _board[row][col] != 0;
    final value = _board[row][col];
    final isFixed = _isFixed[row][col];
    final isWrong = _isWrong[row][col];

    Color bgColor;
    if (isSelected) bgColor = AppColors.blue.withOpacity(0.4);
    else if (isSameNumber) bgColor = AppColors.blue.withOpacity(0.2);
    else if (isHighlighted) bgColor = isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.04);
    else bgColor = Colors.transparent;

    final borderRight = (col + 1) % 3 == 0 && col != 8;
    final borderBottom = (row + 1) % 3 == 0 && row != 8;

    return GestureDetector(
      onTap: () {
        if (_isPaused || _isGameOver || _isWon) return;
        _focusNode.requestFocus();
        setState(() { _selectedRow = row; _selectedCol = col; _selectedNum = _board[row][col]; });
      },
      child: Container(
        decoration: BoxDecoration(
          color: bgColor,
          border: Border(
            right: BorderSide(
              color: borderRight ? (isDark ? Colors.white38 : Colors.black38) : (isDark ? Colors.white12 : Colors.black12),
              width: borderRight ? 1.5 : 0.5,
            ),
            bottom: BorderSide(
              color: borderBottom ? (isDark ? Colors.white38 : Colors.black38) : (isDark ? Colors.white12 : Colors.black12),
              width: borderBottom ? 1.5 : 0.5,
            ),
          ),
        ),
        child: Center(
          child: value == 0 ? const SizedBox() : Text(
            '$value',
            style: TextStyle(
              fontSize: 16,
              fontWeight: isFixed ? FontWeight.w700 : FontWeight.w500,
              color: isWrong ? AppColors.accent : isFixed ? (isDark ? Colors.white : AppColors.darkBg) : AppColors.blue,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNumberPad(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _NumButton(label: '⌫', isDark: isDark, onTap: () => _inputNumber(0)),
          ...List.generate(9, (i) => i + 1).map((num) => _NumButton(
            label: '$num',
            isDark: isDark,
            isSelected: _selectedNum == num,
            onTap: () {
              _focusNode.requestFocus();
              setState(() => _selectedNum = num);
              _inputNumber(num);
            },
          )),
        ],
      ),
    );
  }

  Widget _buildActionButtons(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(child: _ActionButton(
            icon: Icons.lightbulb_outline_rounded,
            label: 'Gợi ý ($_hintsLeft)',
            color: Colors.amber, isDark: isDark,
            onTap: _hintsLeft > 0 ? _useHint : null,
          )),
          const SizedBox(width: 8),
          Expanded(child: _ActionButton(
            icon: Icons.save_rounded,
            label: 'Lưu & Thoát',
            color: AppColors.green, isDark: isDark,
            onTap: _saveAndExit,
          )),
          const SizedBox(width: 8),
          Expanded(child: _ActionButton(
            icon: Icons.refresh_rounded, label: 'Ván mới',
            color: AppColors.blue, isDark: isDark,
            onTap: _showNewGameDialog,
          )),
          const SizedBox(width: 8),
          Expanded(child: _ActionButton(
            icon: Icons.tune_rounded, label: 'Độ khó',
            color: _difficultyColor, isDark: isDark,
            onTap: _showDifficultyDialog,
          )),
        ],
      ),
    );
  }

  void _showNewGameDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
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
        title: const Text('Chọn độ khó'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: SudokuDifficulty.values.map((d) {
            final label = switch (d) {
              SudokuDifficulty.easy => 'Dễ',
              SudokuDifficulty.medium => 'Trung bình',
              SudokuDifficulty.hard => 'Khó',
            };
            final color = switch (d) {
              SudokuDifficulty.easy => AppColors.green,
              SudokuDifficulty.medium => Colors.orange,
              SudokuDifficulty.hard => AppColors.accent,
            };
            return ListTile(
              title: Text(label, style: TextStyle(color: color)),
              trailing: _difficulty == d ? Icon(Icons.check_rounded, color: color) : null,
              onTap: () {
                Navigator.pop(context);
                _deleteSavedGame(_savedGameId);
                setState(() { _difficulty = d; _startNewGame(); });
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildGameOverOverlay() {
    return _Overlay(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('😵', style: TextStyle(fontSize: 56)),
          const SizedBox(height: 12),
          const Text('Game Over!', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Colors.white)),
          const SizedBox(height: 8),
          Text('Bạn đã mắc $_mistakes lỗi', style: const TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 28),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: () => setState(() => _startNewGame()),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Chơi lại'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.blue, foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.home_rounded),
                label: const Text('Thoát'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white24, foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWinOverlay() {
    final score = SudokuGenerator.calculateScore(
      difficulty: _difficulty, timeSeconds: _timeSeconds,
      hintsUsed: 3 - _hintsLeft, mistakes: _mistakes,
    );
    return _Overlay(
      child: ScaleTransition(
        scale: _winAnim,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎉', style: TextStyle(fontSize: 56)),
            const SizedBox(height: 12),
            const Text('Xuất sắc!', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Colors.white)),
            const SizedBox(height: 16),
            _ScoreRow(label: 'Thời gian', value: _formattedTime),
            _ScoreRow(label: 'Lỗi', value: '$_mistakes'),
            _ScoreRow(label: 'Hint đã dùng', value: '${3 - _hintsLeft}'),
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
                    backgroundColor: AppColors.green, foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.home_rounded),
                  label: const Text('Thoát'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white24, foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

class _NumButton extends StatelessWidget {
  final String label;
  final bool isDark;
  final bool isSelected;
  final VoidCallback onTap;
  const _NumButton({required this.label, required this.isDark, required this.onTap, this.isSelected = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 34, height: 46,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.blue : (isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isSelected ? AppColors.blue : (isDark ? Colors.white12 : Colors.black12)),
        ),
        child: Center(
          child: Text(label, style: TextStyle(
            fontSize: label == '⌫' ? 15 : 17,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : (isDark ? Colors.white70 : AppColors.darkBg),
          )),
        ),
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
  const _ActionButton({required this.icon, required this.label, required this.color, required this.isDark, this.onTap});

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
              Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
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
          Text(label, style: TextStyle(color: Colors.white60, fontSize: highlight ? 16 : 14)),
          Text(value, style: TextStyle(
            color: highlight ? Colors.amber : Colors.white,
            fontSize: highlight ? 22 : 14,
            fontWeight: highlight ? FontWeight.w800 : FontWeight.w500,
          )),
        ],
      ),
    );
  }
}