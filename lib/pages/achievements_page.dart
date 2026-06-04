import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../main.dart';
import '../services/achievement_service.dart';
import 'login_page.dart';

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
    // ✅ Kiểm tra đăng nhập trước khi load
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        _showLoginRequired();
      } else {
        _loadAchievements();
      }
    });
  }

  void _showLoginRequired() {
    showLoginRequiredDialog(
      context: context,
      feature: 'Thành tựu',
      onSkip: () => Navigator.pop(context), // đóng trang luôn nếu bỏ qua
    );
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
                      icon: Icon(Icons.arrow_back_ios_new_rounded,
                          color: titleColor.withOpacity(0.7), size: 20),
                    ),
                    Expanded(
                      child: Text('Thành tựu',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: titleColor),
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
                        Text('Đã mở khóa',
                          style: TextStyle(color: titleColor.withOpacity(0.6), fontSize: 14)),
                        Text('$unlockedCount / $totalCount',
                          style: const TextStyle(color: Colors.amber, fontSize: 14, fontWeight: FontWeight.w700)),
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
                          final achievement = AchievementService.allAchievements[i];
                          final isUnlocked = _unlockedIds.contains(achievement.id);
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

// ── Achievement Card (giữ nguyên) ─────────────────────────────────────────────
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
        : (isDark ? Colors.white.withOpacity(0.04) : Colors.black.withOpacity(0.04));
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
          Container(
            width: 56, height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isUnlocked
                  ? Colors.amber.withOpacity(0.15)
                  : (isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06)),
            ),
            child: Center(
              child: isUnlocked
                  ? Text(achievement.icon, style: const TextStyle(fontSize: 28))
                  : Icon(Icons.lock_rounded,
                      color: isDark ? Colors.white24 : Colors.black26, size: 24),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isUnlocked ? achievement.title : '???',
                  style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700,
                    color: isUnlocked ? Colors.amber : textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isUnlocked ? achievement.description : 'Chưa mở khóa',
                  style: TextStyle(fontSize: 13, color: textColor),
                ),
              ],
            ),
          ),
          if (isUnlocked)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.amber.withOpacity(0.4)),
              ),
              child: const Text('✓',
                style: TextStyle(color: Colors.amber, fontWeight: FontWeight.w800, fontSize: 14)),
            ),
        ],
      ),
    );
  }
}

// ── Shared: dialog yêu cầu đăng nhập ─────────────────────────────────────────
// Dùng chung cho cả AchievementsPage và ProfilePage
void showLoginRequiredDialog({
  required BuildContext context,
  required String feature,
  VoidCallback? onSkip,
}) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: isDark ? const Color(0xFF1E1E30) : Colors.white,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon
              Container(
                width: 64, height: 64,
                decoration: BoxDecoration(
                  color: AppColors.accent.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock_person_rounded,
                    color: AppColors.accent, size: 32),
              ),
              const SizedBox(height: 16),

              // Tiêu đề
              Text(
                'Cần đăng nhập',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : AppColors.darkBg,
                ),
              ),
              const SizedBox(height: 8),

              // Mô tả
              Text(
                'Bạn cần đăng nhập để xem $feature.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.white54 : Colors.black54,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),

              // Nút Đăng nhập
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx); // đóng dialog
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const LoginPage()),
                      (_) => false,
                    );
                  },
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: const Text('Đăng nhập ngay',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Nút Bỏ qua
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () {
                    Navigator.pop(ctx); // đóng dialog
                    onSkip?.call();
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(
                    'Bỏ qua',
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? Colors.white38 : Colors.black38,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}