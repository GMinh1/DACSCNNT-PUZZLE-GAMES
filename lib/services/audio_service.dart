import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum BgmTrack {
  menu,
  sudoku,
  minesweeper,
  tetris,
  game2048,
}

extension BgmTrackExt on BgmTrack {
  String get file => switch (this) {
        BgmTrack.menu        => 'audio/bgm_menu.mp3',
        BgmTrack.sudoku      => 'audio/bgm_sudoku.mp3',
        BgmTrack.minesweeper => 'audio/bgm_mine.mp3',
        BgmTrack.tetris      => 'audio/bgm_tetris.mp3',
        BgmTrack.game2048    => 'audio/bgm_2048.mp3',
      };
}

enum SfxType {
  tap,
  win,
  lose,
  clear,
  tetris,
  flag,
  explode,
  merge,
  achievement,
}

extension SfxTypeExt on SfxType {
  String get file => switch (this) {
        SfxType.tap         => 'audio/sfx_tap.mp3',
        SfxType.win         => 'audio/sfx_win.mp3',
        SfxType.lose        => 'audio/sfx_lose.mp3',
        SfxType.clear       => 'audio/sfx_clear.mp3',
        SfxType.tetris      => 'audio/sfx_tetris.mp3',
        SfxType.flag        => 'audio/sfx_flag.mp3',
        SfxType.explode     => 'audio/sfx_explode.mp3',
        SfxType.merge       => 'audio/sfx_merge.mp3',
        SfxType.achievement => 'audio/sfx_achievement.mp3',
      };
}

class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  late AudioPlayer _bgmPlayer = AudioPlayer();
  late AudioPlayer _sfxPlayer = AudioPlayer();

  bool _bgmEnabled = true;
  bool _sfxEnabled = true;
  double _bgmVolume = 0.5;
  double _sfxVolume = 0.8;
  BgmTrack? _currentTrack;
  bool _initialized = false;

  // Đánh dấu user đã interact → cho phép autoplay
  bool _userInteracted = false;

  bool get bgmEnabled => _bgmEnabled;
  bool get sfxEnabled => _sfxEnabled;
  double get bgmVolume => _bgmVolume;
  double get sfxVolume => _sfxVolume;

  static const Set<BgmTrack> _availableTracks = {
    BgmTrack.menu,
    BgmTrack.sudoku,
    BgmTrack.minesweeper,
    BgmTrack.tetris,
    BgmTrack.game2048,
  };

  static const Set<SfxType> _availableSfx = {
    SfxType.win,
    SfxType.lose,
  };

  // ── Gọi khi user nhấn lần đầu (tap, click, v.v.) ─────────────────────────
  Future<void> onUserInteraction() async {
    if (_userInteracted) return;
    _userInteracted = true;
    debugPrint('AudioService: user interaction detected, enabling audio');
    // Nếu đang có track chờ → phát ngay
    if (_currentTrack != null && _bgmEnabled) {
      await playBgm(_currentTrack!);
    }
  }

  // ── Khởi tạo ─────────────────────────────────────────────────────────────
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await _loadSettings();
    await _setupBgmPlayer();
    await _sfxPlayer.setReleaseMode(ReleaseMode.stop);
    await _sfxPlayer.setVolume(_sfxVolume);
  }

  Future<void> _setupBgmPlayer() async {
    await _bgmPlayer.setReleaseMode(ReleaseMode.loop);
    await _bgmPlayer.setVolume(_bgmVolume);
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _bgmEnabled = prefs.getBool('bgm_enabled') ?? true;
      _sfxEnabled = prefs.getBool('sfx_enabled') ?? true;
      _bgmVolume  = prefs.getDouble('bgm_volume') ?? 0.5;
      _sfxVolume  = prefs.getDouble('sfx_volume') ?? 0.8;
    } catch (e) {
      debugPrint('Lỗi load audio settings: $e');
    }
  }

  Future<void> _saveSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('bgm_enabled', _bgmEnabled);
      await prefs.setBool('sfx_enabled', _sfxEnabled);
      await prefs.setDouble('bgm_volume', _bgmVolume);
      await prefs.setDouble('sfx_volume', _sfxVolume);
    } catch (e) {
      debugPrint('Lỗi save audio settings: $e');
    }
  }

  // ── Build source đúng cho từng platform ──────────────────────────────────
  Source _buildSource(String filePath) {
    if (kIsWeb) {
      // Flutter Web: assets được build vào thư mục gốc, KHÔNG có prefix 'assets/'
      // Netlify serve tại: https://domain.com/assets/audio/...
      return UrlSource('assets/assets/$filePath');
    } else {
      return AssetSource(filePath);
    }
  }

  Future<void> _recreateBgmPlayer() async {
    try { await _bgmPlayer.dispose(); } catch (_) {}
    _bgmPlayer = AudioPlayer();
    await _setupBgmPlayer();
  }

  // ── Nhạc nền ─────────────────────────────────────────────────────────────
  Future<void> playBgm(BgmTrack track) async {
    _currentTrack = track;
    if (!_bgmEnabled) return;

    if (!_availableTracks.contains(track)) {
      debugPrint('BGM chưa có file: ${track.file}');
      await stopBgm();
      return;
    }

    // Trên web: chờ user interaction mới được autoplay
    if (kIsWeb && !_userInteracted) {
      debugPrint('AudioService: chờ user interaction để phát ${track.file}');
      return;
    }

    try {
      final state = _bgmPlayer.state;
      if (state == PlayerState.playing || state == PlayerState.paused) {
        await _bgmPlayer.stop();
      }
      await _bgmPlayer.play(_buildSource(track.file));
      await _bgmPlayer.setVolume(_bgmVolume);
    } catch (e) {
      debugPrint('Lỗi play BGM (${track.file}): $e — thử tạo lại player...');
      try {
        await _recreateBgmPlayer();
        await _bgmPlayer.play(_buildSource(track.file));
        await _bgmPlayer.setVolume(_bgmVolume);
      } catch (e2) {
        debugPrint('Không thể phát BGM: $e2');
      }
    }
  }

  Future<void> stopBgm() async {
    try {
      final state = _bgmPlayer.state;
      if (state == PlayerState.playing || state == PlayerState.paused) {
        await _bgmPlayer.stop();
        await Future.delayed(const Duration(milliseconds: 100));
      }
    } catch (e) {
      debugPrint('Lỗi stop BGM: $e');
    }
  }

  Future<void> pauseBgm() async {
    try {
      if (_bgmPlayer.state == PlayerState.playing) {
        await _bgmPlayer.pause();
      }
    } catch (e) {
      debugPrint('Lỗi pause BGM: $e');
    }
  }

  Future<void> resumeBgm() async {
    if (!_bgmEnabled) return;
    try {
      if (_bgmPlayer.state == PlayerState.paused) {
        await _bgmPlayer.resume();
      } else if (_currentTrack != null) {
        await playBgm(_currentTrack!);
      }
    } catch (e) {
      debugPrint('Lỗi resume BGM: $e');
    }
  }

  Future<void> playSfx(SfxType sfx) async {
    if (!_sfxEnabled) return;
    if (!_availableSfx.contains(sfx)) {
      debugPrint('SFX chưa có file: ${sfx.file}');
      return;
    }
    if (kIsWeb && !_userInteracted) return;
    try {
      await _sfxPlayer.stop();
      await _sfxPlayer.play(_buildSource(sfx.file));
      await _sfxPlayer.setVolume(_sfxVolume);
    } catch (e) {
      debugPrint('Lỗi play SFX (${sfx.file}): $e');
    }
  }

  Future<void> toggleBgm() async {
    _bgmEnabled = !_bgmEnabled;
    if (!_bgmEnabled) {
      await stopBgm();
    } else if (_currentTrack != null) {
      await playBgm(_currentTrack!);
    }
    await _saveSettings();
  }

  Future<void> toggleSfx() async {
    _sfxEnabled = !_sfxEnabled;
    await _saveSettings();
  }

  Future<void> setBgmVolume(double volume) async {
    _bgmVolume = volume.clamp(0.0, 1.0);
    await _bgmPlayer.setVolume(_bgmVolume);
    await _saveSettings();
  }

  Future<void> setSfxVolume(double volume) async {
    _sfxVolume = volume.clamp(0.0, 1.0);
    await _sfxPlayer.setVolume(_sfxVolume);
    await _saveSettings();
  }

  Future<void> dispose() async {
    try {
      await _bgmPlayer.dispose();
      await _sfxPlayer.dispose();
    } catch (e) {
      debugPrint('Lỗi dispose AudioService: $e');
    }
  }
}