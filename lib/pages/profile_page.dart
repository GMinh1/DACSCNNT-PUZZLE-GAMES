import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../main.dart';
import 'achievements_page.dart'; // ✅ import để dùng showLoginRequiredDialog

const List<String> kPresetAvatars = [
  '🎮', '🕹️', '👾', '🎯', '🏆',
  '🦊', '🐱', '🐼', '🐸', '🦄',
  '🔥', '⚡', '💎', '🌟', '👑',
  '🎲', '🃏', '🎱', '🎪', '🚀',
];

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _nameCtrl = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;

  String _displayName = '';
  String _email = '';
  String? _avatarEmoji;
  int _totalScore = 0;

  final Map<String, Map<String, dynamic>> _gameStats = {
    'sudoku':      {'title': 'Sudoku',  'icon': '🧩', 'games': 0, 'bestScore': 0},
    'minesweeper': {'title': 'Dò Mìn', 'icon': '💣', 'games': 0, 'bestScore': 0},
    'tetris':      {'title': 'Tetris',  'icon': '🟦', 'games': 0, 'bestScore': 0},
    'game_2048':   {'title': '2048',    'icon': '🔢', 'games': 0, 'bestScore': 0},
  };

  @override
  void initState() {
    super.initState();
    // ✅ Check đăng nhập trước khi load
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        showLoginRequiredDialog(
          context: context,
          feature: 'Hồ sơ',
          onSkip: () => Navigator.pop(context),
        );
      } else {
        _loadProfile();
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return; // safety net
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users').doc(user.uid).get();
      final data = userDoc.data() ?? {};
      _displayName = data['displayName'] as String? ??
          user.displayName ?? user.email?.split('@').first ?? 'User';
      _email = user.email ?? '';
      _totalScore = data['totalScore'] as int? ?? 0;
      _avatarEmoji = data['avatarEmoji'] as String?;
      _nameCtrl.text = _displayName;

      final scoresSnap = await FirebaseFirestore.instance
          .collection('scores').where('userId', isEqualTo: user.uid).get();

      for (final doc in scoresSnap.docs) {
        final gameId = doc.data()['gameId'] as String? ?? '';
        final score = doc.data()['score'] as int? ?? 0;
        if (_gameStats.containsKey(gameId)) {
          _gameStats[gameId]!['games'] = (_gameStats[gameId]!['games'] as int) + 1;
          if (score > (_gameStats[gameId]!['bestScore'] as int)) {
            _gameStats[gameId]!['bestScore'] = score;
          }
        }
      }
      setState(() => _isLoading = false);
    } catch (e) {
      debugPrint('Lỗi load profile: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _saveProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final newName = _nameCtrl.text.trim();
    if (newName.isEmpty) { _showSnack('Tên không được để trống!'); return; }

    setState(() => _isSaving = true);
    try {
      await user.updateDisplayName(newName);
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        'displayName': newName,
        'avatarEmoji': _avatarEmoji ?? '',
      });
      setState(() => _displayName = newName);
      _showSnack('Đã lưu profile!');
    } catch (e) {
      _showSnack('Lưu thất bại!');
    } finally {
      setState(() => _isSaving = false);
    }
  }

  void _showEmojiPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.35,
        maxChildSize: 0.7,
        expand: false,
        builder: (_, scrollCtrl) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            children: [
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Chọn Avatar',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              Expanded(
                child: GridView.count(
                  controller: scrollCtrl,
                  crossAxisCount: 5,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  children: kPresetAvatars.map((emoji) {
                    final isSelected = _avatarEmoji == emoji;
                    return GestureDetector(
                      onTap: () {
                        setState(() => _avatarEmoji = emoji);
                        Navigator.pop(context);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.blue.withOpacity(0.2)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected ? AppColors.blue : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: Center(
                          child: Text(emoji, style: const TextStyle(fontSize: 28)),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : AppColors.darkBg;

    return Scaffold(
      body: AppGradientBackground(
        child: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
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
                            child: Text('Hồ sơ',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 22,
                                    fontWeight: FontWeight.w700, color: titleColor)),
                          ),
                          _isSaving
                              ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: SizedBox(width: 20, height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2)),
                                )
                              : IconButton(
                                  onPressed: _saveProfile,
                                  icon: const Icon(Icons.check_rounded,
                                      color: AppColors.green, size: 26),
                                ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          children: [
                            const SizedBox(height: 16),
                            _buildAvatar(isDark),
                            const SizedBox(height: 24),
                            _buildNameField(isDark),
                            const SizedBox(height: 8),
                            Text(_email, style: TextStyle(
                                color: isDark ? Colors.white38 : Colors.black38,
                                fontSize: 13)),
                            const SizedBox(height: 28),
                            _buildTotalScore(isDark),
                            const SizedBox(height: 20),
                            _buildGameStats(isDark),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildAvatar(bool isDark) {
    return Column(
      children: [
        GestureDetector(
          onTap: _showEmojiPicker,
          child: Stack(
            children: [
              Container(
                width: 100, height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark
                      ? Colors.white.withOpacity(0.1)
                      : Colors.black.withOpacity(0.08),
                  border: Border.all(color: AppColors.blue.withOpacity(0.4), width: 3),
                ),
                child: Center(
                  child: _avatarEmoji != null
                      ? Text(_avatarEmoji!, style: const TextStyle(fontSize: 48))
                      : Text(
                          _displayName.isNotEmpty ? _displayName[0].toUpperCase() : '?',
                          style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : AppColors.darkBg),
                        ),
                ),
              ),
              Positioned(
                bottom: 0, right: 0,
                child: Container(
                  width: 30, height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.blue,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
                      width: 2,
                    ),
                  ),
                  child: const Icon(Icons.emoji_emotions_rounded,
                      color: Colors.white, size: 16),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text('Nhấn để đổi avatar',
            style: TextStyle(fontSize: 12,
                color: isDark ? Colors.white38 : Colors.black38)),
      ],
    );
  }

  Widget _buildNameField(bool isDark) {
    return TextField(
      controller: _nameCtrl,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700,
          color: isDark ? Colors.white : AppColors.darkBg),
      decoration: InputDecoration(
        hintText: 'Tên hiển thị',
        hintStyle: TextStyle(color: isDark ? Colors.white38 : Colors.black38),
        border: InputBorder.none,
        suffixIcon: Icon(Icons.edit_rounded,
            color: isDark ? Colors.white38 : Colors.black38, size: 18),
      ),
    );
  }

  Widget _buildTotalScore(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.amber.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.amber.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          const Text('💰', style: TextStyle(fontSize: 32)),
          const SizedBox(height: 8),
          Text('$_totalScore', style: const TextStyle(
              fontSize: 36, fontWeight: FontWeight.w800, color: Colors.amber)),
          Text('Tổng điểm', style: TextStyle(
              fontSize: 13, color: isDark ? Colors.white54 : Colors.black45)),
        ],
      ),
    );
  }

  Widget _buildGameStats(bool isDark) {
    final totalGames = _gameStats.values
        .fold<int>(0, (sum, g) => sum + (g['games'] as int));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Thống kê', style: TextStyle(fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : AppColors.darkBg)),
            Text('$totalGames ván', style: TextStyle(fontSize: 13,
                color: isDark ? Colors.white38 : Colors.black38)),
          ],
        ),
        const SizedBox(height: 12),
        ..._gameStats.entries.map((e) => _buildGameStatCard(e.key, e.value, isDark)),
      ],
    );
  }

  Widget _buildGameStatCard(String gameId, Map<String, dynamic> stats, bool isDark) {
    final games = stats['games'] as int;
    final bestScore = stats['bestScore'] as int;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.05)
            : Colors.black.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
      ),
      child: Row(
        children: [
          Text(stats['icon'] as String, style: const TextStyle(fontSize: 28)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stats['title'] as String, style: TextStyle(fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppColors.darkBg)),
                Text('$games ván đã chơi', style: TextStyle(fontSize: 12,
                    color: isDark ? Colors.white38 : Colors.black38)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('$bestScore', style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w800, color: Colors.amber)),
              Text('Điểm cao nhất', style: TextStyle(fontSize: 10,
                  color: isDark ? Colors.white38 : Colors.black38)),
            ],
          ),
        ],
      ),
    );
  }
}