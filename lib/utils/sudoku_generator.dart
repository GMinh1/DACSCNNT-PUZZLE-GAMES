import 'dart:math';

enum SudokuDifficulty { easy, medium, hard }

class SudokuGenerator {
  static final Random _random = Random();

  /// Tạo một bảng Sudoku hoàn chỉnh đã giải
  static List<List<int>> _generateSolvedBoard() {
    final board = List.generate(9, (_) => List.filled(9, 0));
    _solveSudoku(board);
    return board;
  }

  /// Tạo bảng Sudoku cho người chơi (có ô trống)
  static ({
    List<List<int>> puzzle,
    List<List<int>> solution,
  }) generate(SudokuDifficulty difficulty) {
    final solution = _generateSolvedBoard();
    final puzzle = List.generate(9, (r) => List<int>.from(solution[r]));

    // Số ô cần xóa theo độ khó
    final int cellsToRemove = switch (difficulty) {
      SudokuDifficulty.easy => 35,
      SudokuDifficulty.medium => 45,
      SudokuDifficulty.hard => 55,
    };

    int removed = 0;
    final positions = List.generate(81, (i) => i)..shuffle(_random);

    for (final pos in positions) {
      if (removed >= cellsToRemove) break;
      final row = pos ~/ 9;
      final col = pos % 9;
      final backup = puzzle[row][col];
      puzzle[row][col] = 0;

      // Kiểm tra vẫn có nghiệm duy nhất
      final testBoard = List.generate(9, (r) => List<int>.from(puzzle[r]));
      if (_countSolutions(testBoard) == 1) {
        removed++;
      } else {
        puzzle[row][col] = backup;
      }
    }

    return (puzzle: puzzle, solution: solution);
  }

  /// Giải Sudoku bằng backtracking
  static bool _solveSudoku(List<List<int>> board) {
    for (int row = 0; row < 9; row++) {
      for (int col = 0; col < 9; col++) {
        if (board[row][col] == 0) {
          final nums = List.generate(9, (i) => i + 1)..shuffle(_random);
          for (final num in nums) {
            if (_isValid(board, row, col, num)) {
              board[row][col] = num;
              if (_solveSudoku(board)) return true;
              board[row][col] = 0;
            }
          }
          return false;
        }
      }
    }
    return true;
  }

  /// Đếm số nghiệm (dùng để kiểm tra nghiệm duy nhất)
  static int _countSolutions(List<List<int>> board, {int limit = 2}) {
    for (int row = 0; row < 9; row++) {
      for (int col = 0; col < 9; col++) {
        if (board[row][col] == 0) {
          int count = 0;
          for (int num = 1; num <= 9; num++) {
            if (_isValid(board, row, col, num)) {
              board[row][col] = num;
              count += _countSolutions(board, limit: limit - count);
              board[row][col] = 0;
              if (count >= limit) return count;
            }
          }
          return count;
        }
      }
    }
    return 1;
  }

  /// Kiểm tra số có hợp lệ không
  static bool _isValid(List<List<int>> board, int row, int col, int num) {
    // Kiểm tra hàng
    if (board[row].contains(num)) return false;

    // Kiểm tra cột
    for (int r = 0; r < 9; r++) {
      if (board[r][col] == num) return false;
    }

    // Kiểm tra ô 3x3
    final startRow = (row ~/ 3) * 3;
    final startCol = (col ~/ 3) * 3;
    for (int r = startRow; r < startRow + 3; r++) {
      for (int c = startCol; c < startCol + 3; c++) {
        if (board[r][c] == num) return false;
      }
    }

    return true;
  }

  /// Kiểm tra xem bảng đã hoàn thành và đúng chưa
  static bool isBoardComplete(List<List<int>> board, List<List<int>> solution) {
    for (int r = 0; r < 9; r++) {
      for (int c = 0; c < 9; c++) {
        if (board[r][c] != solution[r][c]) return false;
      }
    }
    return true;
  }

  /// Tính điểm dựa trên độ khó và thời gian
  static int calculateScore({
    required SudokuDifficulty difficulty,
    required int timeSeconds,
    required int hintsUsed,
    required int mistakes,
  }) {
    final baseScore = switch (difficulty) {
      SudokuDifficulty.easy => 1000,
      SudokuDifficulty.medium => 2000,
      SudokuDifficulty.hard => 3000,
    };

    // Trừ điểm theo thời gian (mỗi 10 giây trừ 5 điểm)
    final timePenalty = (timeSeconds ~/ 10) * 5;

    // Trừ điểm theo hint (mỗi hint trừ 50 điểm)
    final hintPenalty = hintsUsed * 50;

    // Trừ điểm theo lỗi (mỗi lỗi trừ 30 điểm)
    final mistakePenalty = mistakes * 30;

    final score = baseScore - timePenalty - hintPenalty - mistakePenalty;
    return score < 0 ? 0 : score;
  }
}
