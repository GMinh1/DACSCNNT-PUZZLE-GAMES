import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

// ── Định nghĩa tất cả thành tựu ───────────────────────────────────────────
class AchievementDef {
  final String id;
  final String title;
  final String description;
  final String icon;

  const AchievementDef({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
  });
}

class AchievementService {
  static final _db = FirebaseFirestore.instance;

  // Danh sách tất cả thành tựu
  static const List<AchievementDef> allAchievements = [
    AchievementDef(
      id: 'first_win',
      title: 'Tân thủ',
      description: 'Thắng ván Sudoku đầu tiên',
      icon: '🏆',
    ),
    AchievementDef(
      id: 'no_hint',
      title: 'Thiên tài',
      description: 'Thắng mà không dùng bất kỳ gợi ý nào',
      icon: '🧠',
    ),
    AchievementDef(
      id: 'no_mistake',
      title: 'Hoàn hảo',
      description: 'Thắng mà không mắc lỗi nào',
      icon: '✨',
    ),
    AchievementDef(
      id: 'hard_win',
      title: 'Cao thủ',
      description: 'Thắng ở độ khó Hard',
      icon: '💪',
    ),
    AchievementDef(
      id: 'win_streak_5',
      title: 'Vô địch',
      description: 'Thắng 5 ván liên tiếp',
      icon: '🔥',
    ),
    AchievementDef(
      id: 'total_score_10000',
      title: 'Triệu phú điểm',
      description: 'Đạt tổng điểm 10.000',
      icon: '💎',
    ),
    AchievementDef(
      id: 'play_10',
      title: 'Nghiện Sudoku',
      description: 'Chơi 10 ván Sudoku',
      icon: '🎮',
    ),
    AchievementDef(
      id: 'speed_win',
      title: 'Tốc chiến',
      description: 'Thắng trong vòng 3 phút',
      icon: '⚡',
    ),
  ];

  // ── Kiểm tra và trao thành tựu sau mỗi ván thắng ─────────────────────────
  static Future<List<AchievementDef>> checkAndUnlock({
    required int hintsUsed,
    required int mistakes,
    required int timeSeconds,
    required int difficulty, // 0=easy, 1=medium, 2=hard
    required int totalScore,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return [];

    final uid = user.uid;
    final unlocked = <AchievementDef>[];

    try {
      // Lấy danh sách thành tựu đã có
      final existingQuery = await _db
          .collection('achievements')
          .where('userId', isEqualTo: uid)
          .get();
      final existingIds = existingQuery.docs
          .map((d) => d.data()['achievementId'] as String)
          .toSet();

      // Lấy tổng số ván đã chơi và chuỗi thắng
      final scoresQuery = await _db
          .collection('scores')
          .where('userId', isEqualTo: uid)
          .where('gameId', isEqualTo: 'sudoku')
          .orderBy('createdAt', descending: true)
          .get();

      final totalGames = scoresQuery.docs.length;

      // Tính chuỗi thắng liên tiếp (dựa trên score > 0)
      int winStreak = 0;
      for (final doc in scoresQuery.docs) {
        if ((doc.data()['score'] as int? ?? 0) > 0) {
          winStreak++;
        } else {
          break;
        }
      }

      // Danh sách thành tựu cần kiểm tra
      final toCheck = <String, bool>{
        'first_win': totalGames >= 1,
        'no_hint': hintsUsed == 0,
        'no_mistake': mistakes == 0,
        'hard_win': difficulty == 2,
        'win_streak_5': winStreak >= 5,
        'total_score_10000': totalScore >= 10000,
        'play_10': totalGames >= 10,
        'speed_win': timeSeconds <= 180,
      };

      // Trao thành tựu chưa có
      for (final entry in toCheck.entries) {
        if (entry.value && !existingIds.contains(entry.key)) {
          final def = allAchievements.firstWhere((a) => a.id == entry.key);
          await _db.collection('achievements').add({
            'userId': uid,
            'achievementId': entry.key,
            'title': def.title,
            'description': def.description,
            'icon': def.icon,
            'gameId': 'sudoku',
            'unlockedAt': FieldValue.serverTimestamp(),
          });
          unlocked.add(def);
        }
      }
    } catch (e) {
      debugPrint('Lỗi kiểm tra thành tựu: $e');
    }

    return unlocked;
  }

  // ── Lấy danh sách thành tựu của user ─────────────────────────────────────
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
}
