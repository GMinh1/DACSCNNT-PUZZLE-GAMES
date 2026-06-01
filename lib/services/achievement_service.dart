import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

// ── Định nghĩa thành tựu ──────────────────────────────────────────────────
class AchievementDef {
  final String id;
  final String title;
  final String description;
  final String icon;
  final String gameId;

  const AchievementDef({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    this.gameId = 'all',
  });
}

class AchievementService {
  static final _db = FirebaseFirestore.instance;

  // ── Danh sách tất cả thành tựu ────────────────────────────────────────────
  static const List<AchievementDef> allAchievements = [

    // ── SUDOKU ──────────────────────────────────────────────────────────────
    AchievementDef(
      id: 'sudoku_first_win',
      title: 'Tân thủ Sudoku',
      description: 'Thắng ván Sudoku đầu tiên',
      icon: '🏆',
      gameId: 'sudoku',
    ),
    AchievementDef(
      id: 'sudoku_no_hint',
      title: 'Thiên tài',
      description: 'Thắng Sudoku mà không dùng gợi ý nào',
      icon: '🧠',
      gameId: 'sudoku',
    ),
    AchievementDef(
      id: 'sudoku_no_mistake',
      title: 'Hoàn hảo',
      description: 'Thắng Sudoku mà không mắc lỗi nào',
      icon: '✨',
      gameId: 'sudoku',
    ),
    AchievementDef(
      id: 'sudoku_hard_win',
      title: 'Cao thủ Sudoku',
      description: 'Thắng Sudoku ở độ khó Hard',
      icon: '💪',
      gameId: 'sudoku',
    ),
    AchievementDef(
      id: 'sudoku_win_streak_5',
      title: 'Vô địch',
      description: 'Thắng 5 ván Sudoku liên tiếp',
      icon: '🔥',
      gameId: 'sudoku',
    ),
    AchievementDef(
      id: 'sudoku_play_10',
      title: 'Nghiện Sudoku',
      description: 'Chơi 10 ván Sudoku',
      icon: '🎮',
      gameId: 'sudoku',
    ),
    AchievementDef(
      id: 'sudoku_speed_win',
      title: 'Tốc chiến Sudoku',
      description: 'Thắng Sudoku trong vòng 3 phút',
      icon: '⚡',
      gameId: 'sudoku',
    ),

    // ── DÒ MÌN ──────────────────────────────────────────────────────────────
    AchievementDef(
      id: 'mine_first_win',
      title: 'Người dò mìn',
      description: 'Hoàn thành ván Dò Mìn đầu tiên',
      icon: '🎖️',
      gameId: 'minesweeper',
    ),
    AchievementDef(
      id: 'mine_no_wrong_flag',
      title: 'Cắm cờ chính xác',
      description: 'Hoàn thành game mà không đặt cờ sai lần nào',
      icon: '🚩',
      gameId: 'minesweeper',
    ),
    AchievementDef(
      id: 'mine_flag_10',
      title: 'Người cắm cờ',
      description: 'Đặt 10 lá cờ trong một ván',
      icon: '🏳️',
      gameId: 'minesweeper',
    ),
    AchievementDef(
      id: 'mine_play_10',
      title: 'Nghiện Dò Mìn',
      description: 'Chơi 10 ván Dò Mìn',
      icon: '💣',
      gameId: 'minesweeper',
    ),
    AchievementDef(
      id: 'mine_no_explode',
      title: 'Bàn tay vàng',
      description: '100% ô mở đều an toàn - không mở nhầm mìn',
      icon: '🤲',
      gameId: 'minesweeper',
    ),
    AchievementDef(
      id: 'mine_flag_50_streak',
      title: 'Chuyên gia cờ',
      description: 'Đặt 50 lá cờ đúng liên tục',
      icon: '🎯',
      gameId: 'minesweeper',
    ),
    AchievementDef(
      id: 'mine_clear_all',
      title: 'Dọn sạch bãi mìn',
      description: 'Mở hết tất cả ô an toàn, chỉ còn đúng số mìn',
      icon: '🧹',
      gameId: 'minesweeper',
    ),
    AchievementDef(
      id: 'mine_hard_win',
      title: 'Cao thủ Dò Mìn',
      description: 'Thắng Dò Mìn ở độ khó Hard',
      icon: '💎',
      gameId: 'minesweeper',
    ),
    AchievementDef(
      id: 'mine_hard_100',
      title: 'Huyền thoại',
      description: 'Hoàn thành 100 ván Hard',
      icon: '👑',
      gameId: 'minesweeper',
    ),
    AchievementDef(
      id: 'mine_no_death_50',
      title: 'Bất tử',
      description: '50 trận liên tiếp không chết',
      icon: '🛡️',
      gameId: 'minesweeper',
    ),

    // ── 2048 — theo ô cao nhất ───────────────────────────────────────────────
    AchievementDef(
      id: '2048_tile_256',
      title: 'Khởi đầu tốt',
      description: 'Đạt ô 256 trong 2048',
      icon: '🟨',
      gameId: 'game_2048',
    ),
    AchievementDef(
      id: '2048_tile_512',
      title: 'Đang nóng lên',
      description: 'Đạt ô 512 trong 2048',
      icon: '🟧',
      gameId: 'game_2048',
    ),
    AchievementDef(
      id: '2048_tile_1024',
      title: 'Gần đến đích',
      description: 'Đạt ô 1024 trong 2048',
      icon: '🔥',
      gameId: 'game_2048',
    ),
    AchievementDef(
      id: '2048_tile_2048',
      title: 'Chinh phục 2048!',
      description: 'Đạt ô 2048 — mục tiêu cuối cùng!',
      icon: '👑',
      gameId: 'game_2048',
    ),
    AchievementDef(
      id: '2048_tile_4096',
      title: 'Vượt giới hạn',
      description: 'Đạt ô 4096 — bạn thật sự xuất sắc!',
      icon: '💎',
      gameId: 'game_2048',
    ),
    AchievementDef(
      id: '2048_tile_8192',
      title: 'Huyền thoại 2048',
      description: 'Đạt ô 8192 trong 2048',
      icon: '🌟',
      gameId: 'game_2048',
    ),

    // ── 2048 — theo điểm số ──────────────────────────────────────────────────
    AchievementDef(
      id: '2048_score_1000',
      title: 'Điểm đầu tiên',
      description: 'Đạt 1.000 điểm trong một ván 2048',
      icon: '⭐',
      gameId: 'game_2048',
    ),
    AchievementDef(
      id: '2048_score_5000',
      title: 'Tay chơi có tâm',
      description: 'Đạt 5.000 điểm trong một ván 2048',
      icon: '🌠',
      gameId: 'game_2048',
    ),
    AchievementDef(
      id: '2048_score_10000',
      title: 'Điểm cao thủ',
      description: 'Đạt 10.000 điểm trong một ván 2048',
      icon: '💯',
      gameId: 'game_2048',
    ),
    AchievementDef(
      id: '2048_score_20000',
      title: 'Không thể ngăn cản',
      description: 'Đạt 20.000 điểm trong một ván 2048',
      icon: '🚀',
      gameId: 'game_2048',
    ),

    // ── 2048 — theo số ván & bảng đặc biệt ───────────────────────────────────
    AchievementDef(
      id: '2048_first_win',
      title: 'Bắt đầu hành trình',
      description: 'Đạt ô 2048 lần đầu tiên',
      icon: '🎯',
      gameId: 'game_2048',
    ),
    AchievementDef(
      id: '2048_play_10',
      title: 'Nghiện 2048',
      description: 'Chơi 10 ván 2048',
      icon: '🎮',
      gameId: 'game_2048',
    ),
    AchievementDef(
      id: '2048_win_6x6',
      title: 'Bậc thầy 2048',
      description: 'Đạt 4096 trên bảng 6×6',
      icon: '🏅',
      gameId: 'game_2048',
    ),

    // ── TETRIS ───────────────────────────────────────────────────────────────
    AchievementDef(
      id: 'tetris_first_clear',
      title: 'Tân thủ Tetris',
      description: 'Xóa hàng đầu tiên trong Tetris',
      icon: '🎮',
      gameId: 'tetris',
    ),
    AchievementDef(
      id: 'tetris_lines_10',
      title: 'Khởi động',
      description: 'Xóa 10 hàng trong một ván',
      icon: '🟦',
      gameId: 'tetris',
    ),
    AchievementDef(
      id: 'tetris_lines_50',
      title: 'Dọn dẹp',
      description: 'Xóa 50 hàng trong một ván',
      icon: '🧹',
      gameId: 'tetris',
    ),
    AchievementDef(
      id: 'tetris_lines_100',
      title: 'Máy xóa hàng',
      description: 'Xóa 100 hàng trong một ván',
      icon: '⚡',
      gameId: 'tetris',
    ),
    AchievementDef(
      id: 'tetris_level_5',
      title: 'Đang tăng tốc',
      description: 'Đạt level 5 trong Tetris',
      icon: '🔥',
      gameId: 'tetris',
    ),
    AchievementDef(
      id: 'tetris_level_10',
      title: 'Cao thủ Tetris',
      description: 'Đạt level 10 trong Tetris',
      icon: '👑',
      gameId: 'tetris',
    ),
    AchievementDef(
      id: 'tetris_score_5000',
      title: 'Ghi điểm tốt',
      description: 'Đạt 5.000 điểm trong một ván Tetris',
      icon: '⭐',
      gameId: 'tetris',
    ),
    AchievementDef(
      id: 'tetris_score_20000',
      title: 'Không thể ngăn cản',
      description: 'Đạt 20.000 điểm trong một ván Tetris',
      icon: '🚀',
      gameId: 'tetris',
    ),
    AchievementDef(
      id: 'tetris_score_50000',
      title: 'Huyền thoại Tetris',
      description: 'Đạt 50.000 điểm trong một ván Tetris',
      icon: '🌟',
      gameId: 'tetris',
    ),
    AchievementDef(
      id: 'tetris_play_10',
      title: 'Nghiện Tetris',
      description: 'Chơi 10 ván Tetris',
      icon: '🎯',
      gameId: 'tetris',
    ),
    AchievementDef(
      id: 'tetris_hard_drop_50',
      title: 'Thả bom',
      description: 'Hard drop 50 lần trong một ván',
      icon: '💣',
      gameId: 'tetris',
    ),

    // ── CHUNG ───────────────────────────────────────────────────────────────
    AchievementDef(
      id: 'total_score_10000',
      title: 'Triệu phú điểm',
      description: 'Đạt tổng điểm 10.000',
      icon: '💰',
      gameId: 'all',
    ),
    AchievementDef(
      id: 'total_score_50000',
      title: 'Tỷ phú điểm',
      description: 'Đạt tổng điểm 50.000',
      icon: '💵',
      gameId: 'all',
    ),
    AchievementDef(
      id: 'total_score_100000',
      title: 'Vua điểm số',
      description: 'Đạt tổng điểm 100.000',
      icon: '👸',
      gameId: 'all',
    ),
  ];

  // ── Lấy danh sách ID đã mở ────────────────────────────────────────────────
  static Future<Set<String>> getUnlockedIds(String uid) async {
    try {
      final query = await _db
          .collection('achievements')
          .where('userId', isEqualTo: uid)
          .get();
      return query.docs
          .map((d) => d.data()['achievementId'] as String)
          .toSet();
    } catch (e) {
      return {};
    }
  }

  // ── Trao thành tựu chung ──────────────────────────────────────────────────
  static Future<List<AchievementDef>> _awardAchievements(
    String uid,
    Map<String, bool> toCheck,
    Set<String> existingIds,
    String gameId,
  ) async {
    final unlocked = <AchievementDef>[];
    for (final entry in toCheck.entries) {
      if (entry.value && !existingIds.contains(entry.key)) {
        try {
          final def = allAchievements.firstWhere(
            (a) => a.id == entry.key,
            orElse: () => const AchievementDef(
                id: '', title: '', description: '', icon: ''),
          );
          if (def.id.isEmpty) continue;

          await _db.collection('achievements').add({
            'userId': uid,
            'achievementId': entry.key,
            'title': def.title,
            'description': def.description,
            'icon': def.icon,
            'gameId': gameId,
            'unlockedAt': FieldValue.serverTimestamp(),
          });
          unlocked.add(def);
          existingIds.add(entry.key);
        } catch (e) {
          debugPrint('Lỗi trao thành tựu ${entry.key}: $e');
        }
      }
    }
    return unlocked;
  }

  // ── Kiểm tra thành tựu Sudoku ─────────────────────────────────────────────
  static Future<List<AchievementDef>> checkSudokuAchievements({
    required int hintsUsed,
    required int mistakes,
    required int timeSeconds,
    required int difficulty,
    required int totalScore,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return [];
    final uid = user.uid;
    try {
      final existingIds = await getUnlockedIds(uid);
      final scoresQuery = await _db
          .collection('scores')
          .where('userId', isEqualTo: uid)
          .where('gameId', isEqualTo: 'sudoku')
          .orderBy('createdAt', descending: true)
          .get();
      final totalGames = scoresQuery.docs.length;
      int winStreak = 0;
      for (final doc in scoresQuery.docs) {
        if ((doc.data()['score'] as int? ?? 0) > 0) {
          winStreak++;
        } else {
          break;
        }
      }
      final toCheck = <String, bool>{
        'sudoku_first_win':    totalGames >= 1,
        'sudoku_no_hint':      hintsUsed == 0,
        'sudoku_no_mistake':   mistakes == 0,
        'sudoku_hard_win':     difficulty == 2,
        'sudoku_win_streak_5': winStreak >= 5,
        'sudoku_play_10':      totalGames >= 10,
        'sudoku_speed_win':    timeSeconds <= 180,
        'total_score_10000':   totalScore >= 10000,
        'total_score_50000':   totalScore >= 50000,
        'total_score_100000':  totalScore >= 100000,
      };
      return await _awardAchievements(uid, toCheck, existingIds, 'sudoku');
    } catch (e) {
      debugPrint('Lỗi kiểm tra thành tựu Sudoku: $e');
      return [];
    }
  }

  // ── Tương thích ngược ─────────────────────────────────────────────────────
  static Future<List<AchievementDef>> checkAndUnlock({
    required int hintsUsed,
    required int mistakes,
    required int timeSeconds,
    required int difficulty,
    required int totalScore,
  }) =>
      checkSudokuAchievements(
        hintsUsed: hintsUsed,
        mistakes: mistakes,
        timeSeconds: timeSeconds,
        difficulty: difficulty,
        totalScore: totalScore,
      );

  // ── Kiểm tra thành tựu Dò Mìn ────────────────────────────────────────────
  static Future<List<AchievementDef>> checkMinesweeperAchievements({
    required int difficulty,
    required int totalScore,
    required int flagsPlaced,
    required int wrongFlags,
    required bool clearedAll,
    required int consecutiveFlags,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return [];
    final uid = user.uid;
    try {
      final existingIds = await getUnlockedIds(uid);
      final scoresQuery = await _db
          .collection('scores')
          .where('userId', isEqualTo: uid)
          .where('gameId', isEqualTo: 'minesweeper')
          .orderBy('createdAt', descending: true)
          .get();
      final totalGames = scoresQuery.docs.length;
      final hardWins = scoresQuery.docs
          .where((d) =>
              (d.data()['level'] as int? ?? 0) == 3 &&
              (d.data()['score'] as int? ?? 0) > 0)
          .length;
      int noDeathStreak = 0;
      for (final doc in scoresQuery.docs) {
        if ((doc.data()['score'] as int? ?? 0) > 0) {
          noDeathStreak++;
        } else {
          break;
        }
      }
      final toCheck = <String, bool>{
        'mine_first_win':      totalGames >= 1,
        'mine_no_wrong_flag':  wrongFlags == 0,
        'mine_flag_10':        flagsPlaced >= 10,
        'mine_play_10':        totalGames >= 10,
        'mine_no_explode':     wrongFlags == 0 && clearedAll,
        'mine_flag_50_streak': consecutiveFlags >= 50,
        'mine_clear_all':      clearedAll,
        'mine_hard_win':       difficulty == 2,
        'mine_hard_100':       hardWins >= 100,
        'mine_no_death_50':    noDeathStreak >= 50,
        'total_score_10000':   totalScore >= 10000,
        'total_score_50000':   totalScore >= 50000,
        'total_score_100000':  totalScore >= 100000,
      };
      return await _awardAchievements(uid, toCheck, existingIds, 'minesweeper');
    } catch (e) {
      debugPrint('Lỗi kiểm tra thành tựu Dò Mìn: $e');
      return [];
    }
  }

  // ── Kiểm tra thành tựu 2048 ──────────────────────────────────────────────
  static Future<List<AchievementDef>> check2048Achievements({
    required int boardSize,
    required int score,
    required int totalScore,
    required int maxTile,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return [];
    final uid = user.uid;
    try {
      final existingIds = await getUnlockedIds(uid);
      final scoresQuery = await _db
          .collection('scores')
          .where('userId', isEqualTo: uid)
          .where('gameId', isEqualTo: 'game_2048')
          .get();
      final totalGames = scoresQuery.docs.length;
      final toCheck = <String, bool>{
        '2048_tile_256':     maxTile >= 256,
        '2048_tile_512':     maxTile >= 512,
        '2048_tile_1024':    maxTile >= 1024,
        '2048_tile_2048':    maxTile >= 2048,
        '2048_tile_4096':    maxTile >= 4096,
        '2048_tile_8192':    maxTile >= 8192,
        '2048_score_1000':   score >= 1000,
        '2048_score_5000':   score >= 5000,
        '2048_score_10000':  score >= 10000,
        '2048_score_20000':  score >= 20000,
        '2048_first_win':    maxTile >= 2048,
        '2048_play_10':      totalGames >= 10,
        '2048_win_6x6':      boardSize == 2 && maxTile >= 4096,
        'total_score_10000': totalScore >= 10000,
        'total_score_50000': totalScore >= 50000,
        'total_score_100000': totalScore >= 100000,
      };
      return await _awardAchievements(uid, toCheck, existingIds, 'game_2048');
    } catch (e) {
      debugPrint('Lỗi kiểm tra thành tựu 2048: $e');
      return [];
    }
  }

  // ── Kiểm tra thành tựu Tetris ─────────────────────────────────────────────
  static Future<List<AchievementDef>> checkTetrisAchievements({
    required int score,
    required int lines,
    required int level,
    required int totalScore,
    int hardDropCount = 0,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return [];
    final uid = user.uid;
    try {
      final existingIds = await getUnlockedIds(uid);
      final scoresQuery = await _db
          .collection('scores')
          .where('userId', isEqualTo: uid)
          .where('gameId', isEqualTo: 'tetris')
          .get();
      final totalGames = scoresQuery.docs.length;
      final toCheck = <String, bool>{
        'tetris_first_clear':  lines >= 1,
        'tetris_lines_10':     lines >= 10,
        'tetris_lines_50':     lines >= 50,
        'tetris_lines_100':    lines >= 100,
        'tetris_level_5':      level >= 5,
        'tetris_level_10':     level >= 10,
        'tetris_score_5000':   score >= 5000,
        'tetris_score_20000':  score >= 20000,
        'tetris_score_50000':  score >= 50000,
        'tetris_play_10':      totalGames >= 10,
        'tetris_hard_drop_50': hardDropCount >= 50,
        'total_score_10000':   totalScore >= 10000,
        'total_score_50000':   totalScore >= 50000,
        'total_score_100000':  totalScore >= 100000,
      };
      return await _awardAchievements(uid, toCheck, existingIds, 'tetris');
    } catch (e) {
      debugPrint('Lỗi kiểm tra thành tựu Tetris: $e');
      return [];
    }
  }

  // ── Lấy thành tựu theo game ───────────────────────────────────────────────
  static List<AchievementDef> getAchievementsByGame(String gameId) {
    return allAchievements
        .where((a) => a.gameId == gameId || a.gameId == 'all')
        .toList();
  }
}