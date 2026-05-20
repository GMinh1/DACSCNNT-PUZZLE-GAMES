import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../main.dart';
import '../utils/sudoku_generator.dart';
import 'package:flutter/services.dart';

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
  late List<List<int>> _puzzle;
  late List<List<int>> _solution;
  late List<List<int>> _board;
  late List<List<bool>> _isFixed;
  late List<List<bool>> _isWrong;

  int _selectedRow = -1;
  int _selectedCol = -1;
  int _selectedNum = 0;

  int _hintsLeft = 3;
  int _mistakes = 0;
  int _timeSeconds = 0;
  bool _isGameOver = false;
  bool _isWon = false;
  bool _isPaused = false;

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
    _startNewGame();
  }

  @override
  void dispose() {
    _timer.cancel();
    _focusNode.dispose();
    _winController.dispose();
    super.dispose();
  }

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

    _winController.reset();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isPaused && !_isGameOver && !_isWon && mounted) {
        setState(() => _timeSeconds++);
      }
    });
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
    _saveScore();
  }

  void _triggerGameOver() {
    setState(() => _isGameOver = true);
    _timer.cancel();
  }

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
      await FirebaseFirestore.instance.collection('users').doc(user.uid)
          .update({'totalScore': FieldValue.increment(score)});
    } catch (e) {
      debugPrint('Lỗi lưu điểm: $e');
    }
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

  return KeyboardListener(
    focusNode: _focusNode,
    autofocus: true,
onKeyEvent: (event) {
  if (event is KeyDownEvent) {
    final key = event.logicalKey;
    final numMap = {
      LogicalKeyboardKey.digit1: 1,
      LogicalKeyboardKey.digit2: 2,
      LogicalKeyboardKey.digit3: 3,
      LogicalKeyboardKey.digit4: 4,
      LogicalKeyboardKey.digit5: 5,
      LogicalKeyboardKey.digit6: 6,
      LogicalKeyboardKey.digit7: 7,
      LogicalKeyboardKey.digit8: 8,
      LogicalKeyboardKey.digit9: 9,
      LogicalKeyboardKey.numpad1: 1,
      LogicalKeyboardKey.numpad2: 2,
      LogicalKeyboardKey.numpad3: 3,
      LogicalKeyboardKey.numpad4: 4,
      LogicalKeyboardKey.numpad5: 5,
      LogicalKeyboardKey.numpad6: 6,
      LogicalKeyboardKey.numpad7: 7,
      LogicalKeyboardKey.numpad8: 8,
      LogicalKeyboardKey.numpad9: 9,
    };

    if (numMap.containsKey(key)) {
      _inputNumber(numMap[key]!);
    } else if (key == LogicalKeyboardKey.delete ||
               key == LogicalKeyboardKey.backspace) {
      _inputNumber(0);
    }
  }
},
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
            onPressed: () => Navigator.pop(context),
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
              width: size,
              height: size,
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
            onTap: () { setState(() => _selectedNum = num); _inputNumber(num); },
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
          const SizedBox(width: 12),
          Expanded(child: _ActionButton(
            icon: Icons.refresh_rounded, label: 'Ván mới',
            color: AppColors.blue, isDark: isDark,
            onTap: _showNewGameDialog,
          )),
          const SizedBox(width: 12),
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
            onPressed: () { Navigator.pop(context); setState(() => _startNewGame()); },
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