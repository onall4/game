import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'sound_effects.dart';

/// 基于 audioplayers 的音效播放。
///
/// 每个音效预先建好几个播放器轮流使用，连续快速触发时可以叠在一起；
/// 安卓上用低延迟模式（SoundPool）。音效不抢占音频焦点：
/// 用户在听音乐时，音乐不会被打断（iOS 上还会遵守静音开关）。
class AudioSoundPlayer implements SoundPlayer {
  final _rings = <String, _Ring>{};

  static final _context = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );

  static bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> preload(Map<String, int> voices) async {
    if (!kIsWeb) {
      try {
        await AudioPlayer.global.setAudioContext(_context);
      } catch (e) {
        debugPrint('音效：设置音频会话失败 $e');
      }
    }
    for (final MapEntry(key: asset, value: count) in voices.entries) {
      final players = <AudioPlayer>[];
      for (var i = 0; i < count; i++) {
        try {
          players.add(await _createPlayer(asset));
        } catch (e) {
          debugPrint('音效：加载 $asset 失败 $e');
          break;
        }
      }
      if (players.isNotEmpty) _rings[asset] = _Ring(players);
    }
  }

  static Future<AudioPlayer> _createPlayer(String asset) async {
    final player = AudioPlayer();
    await player.setPlayerMode(
      _android ? PlayerMode.lowLatency : PlayerMode.mediaPlayer,
    );
    if (!kIsWeb) await player.setAudioContext(_context);
    await player.setReleaseMode(ReleaseMode.stop);
    await player.setSource(AssetSource(asset));
    return player;
  }

  @override
  void play(String asset) => _rings[asset]?.play();
}

/// 同一个音效的几个播放器，轮流使用。
class _Ring {
  _Ring(this._players);

  final List<AudioPlayer> _players;
  var _next = 0;

  void play() {
    final player = _players[_next];
    _next = (_next + 1) % _players.length;
    unawaited(_restart(player));
  }

  static Future<void> _restart(AudioPlayer player) async {
    try {
      await player.stop();
      await player.resume();
    } catch (e) {
      // 网页在用户第一次点击之前不允许出声等情况：忽略即可
      debugPrint('音效：播放失败 $e');
    }
  }
}
