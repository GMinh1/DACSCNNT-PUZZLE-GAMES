import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

// ── Định nghĩa thành tựu ──────────────────────────────────────────────────
class AchievementDef {
  final String id;
  final String title;
  final String description;
  final String icon;
  final String gameId; // 'sudoku', 'minesweeper', 'all'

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

    // ── CHUNG ───────────────────────────────────────────────────────────────
    AchievementDef(
      id: 'total_score_10000',
      title: 'Triệu phú điểm',
      description: 'Đạt tổng điểm 10.000',
      icon: '💰',
      gameId: 'all',
    ),
  ];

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
    final unlocked = <AchievementDef>[];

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
        'sudoku_first_win': totalGames >= 1,
        'sudoku_no_hint': hintsUsed == 0,
        'sudoku_no_mistake': mistakes == 0,
        'sudoku_hard_win': difficulty == 2,
        'sudoku_win_streak_5': winStreak >= 5,
        'sudoku_play_10': totalGames >= 10,
        'sudoku_speed_win': timeSeconds <= 180,
        'total_score_10000': totalScore >= 10000,
      };

      unlocked.addAll(await _awardAchievements(uid, toCheck, existingIds, 'sudoku'));
    } catch (e) {
      debugPrint('Lỗi kiểm tra thành tựu Sudoku: $e');
    }

    return unlocked;
  }

  // ── Kiểm tra thành tựu Dò Mìn ────────────────────────────────────────────
  static Future<List<AchievementDef>> checkMinesweeperAchievements({
    required int difficulty,
    required int totalScore,
    required int flagsPlaced,      // tổng cờ đã đặt trong ván
    required int wrongFlags,       // cờ đặt sai
    required bool clearedAll,      // mở hết ô an toàn
    required int consecutiveFlags, // cờ đúng liên tiếp
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return [];

    final uid = user.uid;
    final unlocked = <AchievementDef>[];

    try {
      final existingIds = await getUnlockedIds(uid);

      // Lấy lịch sử ván Dò Mìn
      final scoresQuery = await _db
          .collection('scores')
          .where('userId', isEqualTo: uid)
          .where('gameId', isEqualTo: 'minesweeper')
          .orderBy('createdAt', descending: true)
          .get();

      final totalGames = scoresQuery.docs.length;

      // Tính ván Hard đã thắng
      final hardWins = scoresQuery.docs
          .where((d) =>
              (d.data()['level'] as int? ?? 0) == 3 &&
              (d.data()['score'] as int? ?? 0) > 0)
          .length;

      // Tính chuỗi không chết (score > 0 liên tiếp)
      int noDeathStreak = 0;
      for (final doc in scoresQuery.docs) {
        if ((doc.data()['score'] as int? ?? 0) > 0) {
          noDeathStreak++;
        } else {
          break;
        }
      }

      final toCheck = <String, bool>{
        'mine_first_win': totalGames >= 1,
        'mine_no_wrong_flag': wrongFlags == 0,
        'mine_flag_10': flagsPlaced >= 10,
        'mine_play_10': totalGames >= 10,
        'mine_no_explode': wrongFlags == 0 && clearedAll,
        'mine_flag_50_streak': consecutiveFlags >= 50,
        'mine_clear_all': clearedAll,
        'mine_hard_win': difficulty == 2,
        'mine_hard_100': hardWins >= 100,
        'mine_no_death_50': noDeathStreak >= 50,
        'total_score_10000': totalScore >= 10000,
      };

      unlocked.addAll(await _awardAchievements(uid, toCheck, existingIds, 'minesweeper'));
    } catch (e) {
      debugPrint('Lỗi kiểm tra thành tựu Dò Mìn: $e');
    }

    return unlocked;
  }

  // ── Hàm checkAndUnlock giữ lại để tương thích ngược ──────────────────────
  static Future<List<AchievementDef>> checkAndUnlock({
    required int hintsUsed,
    required int mistakes,
    required int timeSeconds,
    required int difficulty,
    required int totalScore,
  }) async {
    return checkSudokuAchievements(
      hintsUsed: hintsUsed,
      mistakes: mistakes,
      timeSeconds: timeSeconds,
      difficulty: difficulty,
      totalScore: totalScore,
    );
  }

  // ── Hàm trao thành tựu chung ──────────────────────────────────────────────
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
          final def = allAchievements.firstWhere((a) => a.id == entry.key);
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
          existingIds.add(entry.key); // tránh trao 2 lần trong cùng lần check
        } catch (e) {
          debugPrint('Lỗi trao thành tựu ${entry.key}: $e');
        }
      }
    }

    return unlocked;
  }

  // ── Lấy danh sách thành tựu đã mở ────────────────────────────────────────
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

  // ── Lấy thành tựu theo game ───────────────────────────────────────────────
  static List<AchievementDef> getAchievementsByGame(String gameId) {
    return allAchievements
        .where((a) => a.gameId == gameId || a.gameId == 'all')
        .toList();
  }
}