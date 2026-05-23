import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../main.dart';
import '../services/achievement_service.dart';

class AchievementsPage extends StatefulWidget {
  const AchievementsPage({super.key});

  @override
  State<AchievementsPage> createState() => _AchievementsPageState();
}

class _AchievementsPageState extends State<AchievementsPage> {
  Set<String> _unlockedIds = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAchievements();
  }

  Future<void> _loadAchievements() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final ids = await AchievementService.getUnlockedIds(user.uid);
    if (mounted) {
      setState(() {
        _unlockedIds = ids;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : AppColors.darkBg;
    final unlockedCount = _unlockedIds.length;
    final totalCount = AchievementService.allAchievements.length;

    return Scaffold(
      body: AppGradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              // ── Top bar ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: titleColor.withOpacity(0.7),
                        size: 20,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Thành tựu',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),

              // ── Progress tổng ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Đã mở khóa',
                          style: TextStyle(
                            color: titleColor.withOpacity(0.6),
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          '$unlockedCount / $totalCount',
                          style: TextStyle(
                            color: Colors.amber,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: totalCount > 0 ? unlockedCount / totalCount : 0,
                        backgroundColor: isDark
                            ? Colors.white.withOpacity(0.1)
                            : Colors.black.withOpacity(0.1),
                        valueColor: const AlwaysStoppedAnimation(Colors.amber),
                        minHeight: 8,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // ── Danh sách thành tựu ──
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: AchievementService.allAchievements.length,
                        itemBuilder: (_, i) {
                          final achievement =
                              AchievementService.allAchievements[i];
                          final isUnlocked =
                              _unlockedIds.contains(achievement.id);
                          return _AchievementCard(
                            achievement: achievement,
                            isUnlocked: isUnlocked,
                            isDark: isDark,
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AchievementCard extends StatelessWidget {
  final AchievementDef achievement;
  final bool isUnlocked;
  final bool isDark;

  const _AchievementCard({
    required this.achievement,
    required this.isUnlocked,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isUnlocked
        ? Colors.amber.withOpacity(0.1)
        : (isDark
            ? Colors.white.withOpacity(0.04)
            : Colors.black.withOpacity(0.04));
    final borderColor = isUnlocked
        ? Colors.amber.withOpacity(0.4)
        : (isDark ? Colors.white12 : Colors.black12);
    final textColor = isUnlocked
        ? (isDark ? Colors.white : AppColors.darkBg)
        : (isDark ? Colors.white38 : Colors.black38);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          // ── Icon ──
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isUnlocked
                  ? Colors.amber.withOpacity(0.15)
                  : (isDark
                      ? Colors.white.withOpacity(0.06)
                      : Colors.black.withOpacity(0.06)),
            ),
            child: Center(
              child: isUnlocked
                  ? Text(
                      achievement.icon,
                      style: const TextStyle(fontSize: 28),
                    )
                  : Icon(
                      Icons.lock_rounded,
                      color: isDark ? Colors.white24 : Colors.black26,
                      size: 24,
                    ),
            ),
          ),

          const SizedBox(width: 16),

          // ── Nội dung ──
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isUnlocked ? achievement.title : '???',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: isUnlocked ? Colors.amber : textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isUnlocked ? achievement.description : 'Chưa mở khóa',
                  style: TextStyle(
                    fontSize: 13,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),

          // ── Badge trạng thái ──
          if (isUnlocked)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.amber.withOpacity(0.4)),
              ),
              child: const Text(
                '✓',
                style: TextStyle(
                  color: Colors.amber,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
        ],
      ),
    );
  }
}