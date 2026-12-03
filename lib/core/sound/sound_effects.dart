import '../data/repositories/settings_repository.dart';

/// 全部游戏共用的一套音效。音频文件由 `tool/gen_sounds.dart` 合成，
/// 放在 `assets/sounds/`，修改音色后重新运行脚本即可。
enum Sfx {
  /// 界面轻点：切换难度、打开面板、选牌
  tap(voices: 3),

  /// 机械“嗒”：旋转导线、按数字键、打 ×
  tick(voices: 3),

  /// 冒泡：放下皇冠、合成一张牌、框出矩形
  pop(voices: 3),

  /// 下滑音：取下、撤销、清除
  soft(voices: 3),

  /// 清脆的“叮”：线路接通、猜中位置、框对矩形
  ding(voices: 2),

  /// 翻牌
  flip(voices: 3),

  /// 低沉的“咚”：点错、冲突、不能这样做
  error(voices: 2),

  /// 闪亮琶音：使用提示
  hint(voices: 2),

  /// 两声上行：一局里的一小关完成（如 24点的一题）
  clear(voices: 2),

  /// 通关
  win(voices: 1),

  /// 通关并刷新最佳纪录
  record(voices: 1);

  const Sfx({required this.voices});

  /// 同时最多能叠放几次（连续快速触发时用）。
  final int voices;

  String get asset => 'sounds/$name.wav';
}

/// 实际负责播放的底层，便于测试时替换成静音或记录用的实现。
abstract class SoundPlayer {
  /// 预先加载音频。[voices] 为 资源路径 → 同时可叠放的次数。
  Future<void> preload(Map<String, int> voices);

  /// 播放一次；声音还没加载好或出错时静默忽略，绝不影响游戏本身。
  void play(String asset);
}

/// 不出声的实现：测试和不支持音频的环境使用。
class SilentSoundPlayer implements SoundPlayer {
  const SilentSoundPlayer();

  @override
  Future<void> preload(Map<String, int> voices) async {}

  @override
  void play(String asset) {}
}

/// 统一的音效入口，受设置里的「音效」开关控制。
class SoundEffects {
  SoundEffects(this._settings, this._player);

  final SettingsRepository _settings;
  final SoundPlayer _player;

  /// 五声音阶的音符数（C5 D5 E5 G5 A5 C6 D6 E6）。
  static const noteCount = 8;

  static String noteAsset(int i) => 'sounds/note$i.wav';

  /// 全部音频资源及各自的叠放次数。
  static Map<String, int> get allVoices => {
    for (final s in Sfx.values) s.asset: s.voices,
    for (var i = 0; i < noteCount; i++) noteAsset(i): 3,
  };

  Future<void> preload() => _player.preload(allVoices);

  void play(Sfx sfx) {
    if (_settings.sound) _player.play(sfx.asset);
  }

  /// 五声音阶上的第 [step] 个音，超出一个八度后从头循环。
  /// 连续的操作依次往上走，听起来像一段旋律（一笔画、舒尔特、连击）。
  void note(int step) {
    if (_settings.sound) _player.play(noteAsset(step % noteCount));
  }
}
