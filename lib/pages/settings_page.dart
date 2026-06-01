import 'package:flutter/material.dart';
import '../main.dart';
import '../services/audio_service.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with SingleTickerProviderStateMixin {
  double _volume = 0.75;
  bool _music = true;
  bool _vibration = true;

  // Dark mode lấy từ themeNotifier toàn cục
  bool get _darkMode => themeNotifier.value == ThemeMode.dark;

  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();

    // ── Lấy giá trị âm lượng & trạng thái music từ AudioService ──
    _volume = AudioService.instance.bgmVolume;
    _music  = AudioService.instance.bgmEnabled;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _toggleDarkMode(bool value) {
    themeNotifier.value = value ? ThemeMode.dark : ThemeMode.light;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = isDark ? Colors.white : AppColors.darkBg;
    final dividerColor = isDark ? Colors.white10 : Colors.black12;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left_rounded, size: 32),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            children: [
              // ── Volume ──
              _FadeSlide(
                delay: 0.0,
                controller: _ctrl,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SettingsLabel('Volume', labelColor),
                    const SizedBox(height: 10),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 6,
                        activeTrackColor: AppColors.accent,
                        inactiveTrackColor: isDark
                            ? const Color(0xFF3A3A4A)
                            : Colors.black12,
                        thumbColor: AppColors.accent,
                        overlayColor: AppColors.accent.withOpacity(0.18),
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 11,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 22,
                        ),
                      ),
                      child: Slider(
                        value: _volume,
                        min: 0,
                        max: 1,
                        onChanged: (v) {
                          setState(() => _volume = v);
                          // ── Áp dụng ngay vào AudioService ──
                          AudioService.instance.setBgmVolume(v);
                          AudioService.instance.setSfxVolume(v);
                        },
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),
              Divider(color: dividerColor, height: 1),
              const SizedBox(height: 10),

              // ── Music ──
              _FadeSlide(
                delay: 0.15,
                controller: _ctrl,
                child: _ToggleRow(
                  label: 'Music',
                  labelColor: labelColor,
                  value: _music,
                  onChanged: (v) {
                    setState(() => _music = v);
                    // ── Bật/tắt nhạc nền qua AudioService ──
                    AudioService.instance.toggleBgm();
                  },
                ),
              ),

              Divider(color: dividerColor, height: 32),

              // ── Dark mode ──
              _FadeSlide(
                delay: 0.25,
                controller: _ctrl,
                child: _ToggleRow(
                  label: 'Dark mode',
                  labelColor: labelColor,
                  value: _darkMode,
                  onChanged: _toggleDarkMode,
                ),
              ),

              Divider(color: dividerColor, height: 32),

              // ── Vibration ──
              _FadeSlide(
                delay: 0.35,
                controller: _ctrl,
                child: _ToggleRow(
                  label: 'Vibration',
                  labelColor: labelColor,
                  value: _vibration,
                  onChanged: (v) => setState(() => _vibration = v),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Local widgets
// ─────────────────────────────────────────────
class _SettingsLabel extends StatelessWidget {
  final String text;
  final Color color;
  const _SettingsLabel(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String label;
  final Color labelColor;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleRow({
    required this.label,
    required this.labelColor,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _SettingsLabel(label, labelColor),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}

class _FadeSlide extends StatelessWidget {
  final double delay;
  final AnimationController controller;
  final Widget child;

  const _FadeSlide({
    required this.delay,
    required this.controller,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final anim = CurvedAnimation(
      parent: controller,
      curve: Interval(delay, delay + 0.5, curve: Curves.easeOut),
    );
    return FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.05, 0),
          end: Offset.zero,
        ).animate(anim),
        child: child,
      ),
    );
  }
}