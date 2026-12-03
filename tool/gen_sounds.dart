// 合成全部音效，写入 assets/sounds/*.wav。
//
// 用法（在项目根目录）：dart run tool/gen_sounds.dart
//
// 所有声音都由正弦波、带限三角波和过滤后的噪声即时合成，
// 不依赖任何外部素材；随机数用固定种子，每次生成的文件完全相同。
// 音色、音量在这里调整后重新运行即可，和 lib/core/sound/sound_effects.dart
// 里的 Sfx 一一对应。
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const rate = 44100;

/// 五声音阶 C5 D5 E5 G5 A5 C6 D6 E6，对应 note0 … note7。
const pentatonic = [
  523.25,
  587.33,
  659.25,
  783.99,
  880.0,
  1046.5,
  1174.66,
  1318.51,
];

// 常用音高
const c5 = 523.25, e5 = 659.25, g5 = 783.99;
const c6 = 1046.5, e6 = 1318.51, g6 = 1567.98, gs6 = 1661.22, b6 = 1975.53;
const c7 = 2093.0, e7 = 2637.02;

void main() {
  final dir = Directory('assets/sounds')..createSync(recursive: true);
  final sounds = <String, Float64List>{
    'tap': tap(),
    'tick': tick(),
    'pop': pop(),
    'soft': soft(),
    'ding': ding(),
    'flip': flip(),
    'error': error(),
    'hint': hint(),
    'clear': clear(),
    'win': win(),
    'record': record(),
    for (var i = 0; i < pentatonic.length; i++)
      'note$i': finish(mallet(pentatonic[i], 0.34, decay: 0.15), peak: 0.42),
  };
  var total = 0;
  for (final MapEntry(key: name, value: samples) in sounds.entries) {
    final bytes = wav(samples);
    File('${dir.path}/$name.wav').writeAsBytesSync(bytes);
    total += bytes.length;
    stdout.writeln(
      '$name.wav  ${(samples.length / rate * 1000).round()} ms  '
      '${(bytes.length / 1024).toStringAsFixed(1)} KB',
    );
  }
  stdout.writeln('共 ${sounds.length} 个，${(total / 1024).round()} KB');
}

// ---------------------------------------------------------------------------
// 各个音效

/// 界面轻点：很短、很轻的高音“嘀”。
Float64List tap() {
  final out = buffer(0.05);
  addTone(out, from: 2100, to: 1400, seconds: 0.05, decay: 0.012);
  return finish(out, peak: 0.26);
}

/// 机械“嗒”：一小段带通噪声加一个短促的中音。
Float64List tick() {
  final out = buffer(0.05);
  addNoise(out, seconds: 0.02, decay: 0.005, low: 900, high: 5000, gain: 0.8);
  addTone(out, from: 1150, to: 980, seconds: 0.05, decay: 0.01, gain: 0.7);
  return finish(out, peak: 0.36);
}

/// 冒泡：音高快速上扬的“啵”。
Float64List pop() {
  final out = buffer(0.1);
  addTone(out, from: 380, to: 1050, seconds: 0.1, decay: 0.035, attack: 0.004);
  addTone(
    out,
    from: 760,
    to: 2100,
    seconds: 0.1,
    decay: 0.02,
    attack: 0.004,
    gain: 0.15,
  );
  return finish(out, peak: 0.48);
}

/// 下滑音：取下、撤销。
Float64List soft() {
  final out = buffer(0.12);
  addTone(out, from: 780, to: 360, seconds: 0.12, decay: 0.045, attack: 0.003);
  return finish(out, peak: 0.34);
}

/// 清脆的“叮”：两个相隔五度的木琴音一起响。
Float64List ding() {
  final out = buffer(0.5);
  mixInto(out, mallet(e6, 0.5, decay: 0.16));
  mixInto(out, mallet(b6, 0.5, decay: 0.12), gain: 0.45);
  return finish(out, peak: 0.4);
}

/// 翻牌：先升后降的噪声“唰”，末尾一点轻响。
Float64List flip() {
  final out = buffer(0.11);
  final rng = Lcg(7);
  var lp = 0.0;
  final n = (0.09 * rate).round();
  for (var i = 0; i < n; i++) {
    final t = i / rate;
    final env = t < 0.03 ? t / 0.03 : exp(-(t - 0.03) / 0.022);
    final cutoff = 1200 + 3000 * (t / 0.09);
    lp += onePole(cutoff) * (rng.next() - lp);
    out[i] += lp * env;
  }
  addTone(
    out,
    from: 900,
    to: 700,
    seconds: 0.03,
    decay: 0.008,
    offset: 0.075,
    gain: 0.35,
  );
  return finish(out, peak: 0.3);
}

/// 点错：两个略微走调的三角波，“咚”一声往下沉，不刺耳。
/// 基音放在 250 Hz 以上：手机扬声器几乎放不出更低的声音。
Float64List error() {
  final out = buffer(0.24);
  addTone(
    out,
    from: 330,
    to: 250,
    seconds: 0.24,
    decay: 0.075,
    attack: 0.004,
    wave: Wave.triangle,
  );
  addTone(
    out,
    from: 349,
    to: 264,
    seconds: 0.24,
    decay: 0.07,
    attack: 0.004,
    wave: Wave.triangle,
    gain: 0.6,
  );
  return finish(lowPass(out, 2600), peak: 0.46);
}

/// 提示：快速上行的高音琶音，像闪了一下光。
Float64List hint() {
  final out = buffer(0.55);
  for (final (i, f) in [e6, gs6, b6, e7].indexed) {
    mixInto(
      out,
      mallet(f, 0.4, decay: 0.11, bright: 0.12),
      at: i * 0.05,
      gain: 1 - i * 0.12,
    );
  }
  return finish(out, peak: 0.32);
}

/// 小关完成：两声上行“叮—叮”。
Float64List clear() {
  final out = buffer(0.62);
  mixInto(out, mallet(c6, 0.5, decay: 0.18));
  mixInto(out, mallet(g6, 0.5, decay: 0.2), at: 0.11);
  return finish(out, peak: 0.42);
}

/// 通关：C 大三和弦琶音上行，最后整个和弦一起响一下。
Float64List win() {
  final out = buffer(1.25);
  for (final (i, f) in [c5, e5, g5, c6].indexed) {
    mixInto(out, mallet(f, 0.5, decay: 0.16), at: i * 0.1);
  }
  for (final (i, f) in [c5, e5, g5, c6, e6].indexed) {
    mixInto(
      out,
      mallet(f, 0.8, decay: 0.32, bright: 0.18),
      at: 0.44,
      gain: i == 4 ? 0.45 : 0.75,
    );
  }
  return finish(out, peak: 0.5);
}

/// 新纪录：更高、更长的琶音，结尾加一串闪光。
Float64List record() {
  final out = buffer(1.6);
  for (final (i, f) in [g5, c6, e6, g6].indexed) {
    mixInto(out, mallet(f, 0.5, decay: 0.15), at: i * 0.085);
  }
  for (final (i, f) in [c6, e6, g6, c7].indexed) {
    mixInto(
      out,
      mallet(f, 0.9, decay: 0.36, bright: 0.18),
      at: 0.38,
      gain: i == 3 ? 0.6 : 0.75,
    );
  }
  for (final (i, f) in [c7, e7, c7 * 1.5, e7 * 1.5].indexed) {
    mixInto(
      out,
      mallet(f, 0.3, decay: 0.08, bright: 0.05),
      at: 0.62 + i * 0.06,
      gain: 0.28,
    );
  }
  return finish(out, peak: 0.5);
}

// ---------------------------------------------------------------------------
// 合成工具

enum Wave { sine, triangle }

Float64List buffer(double seconds) => Float64List((seconds * rate).round());

/// 木琴 / 马林巴式的敲击音：基音加两个衰减更快的泛音，起音 3 毫秒。
Float64List mallet(
  double freq,
  double seconds, {
  double decay = 0.15,
  double bright = 0.22,
}) {
  final out = buffer(seconds);
  final partials = [
    (1.0, 1.0, decay),
    (4.0, bright, decay / 4),
    (10.0, 0.06, 0.012),
  ];
  for (var i = 0; i < out.length; i++) {
    final t = i / rate;
    final attack = min(1.0, t / 0.003);
    var v = 0.0;
    for (final (mult, gain, tau) in partials) {
      final f = freq * mult;
      if (f > rate * 0.45) continue; // 超过奈奎斯特频率的泛音会失真，跳过
      v += gain * sin(2 * pi * f * t) * exp(-t / tau);
    }
    out[i] = v * attack;
  }
  return out;
}

/// 叠加一段音高从 [from] 滑到 [to] 的音，指数衰减。
void addTone(
  Float64List out, {
  required double from,
  required double to,
  required double seconds,
  required double decay,
  double attack = 0.002,
  double offset = 0,
  double gain = 1,
  Wave wave = Wave.sine,
}) {
  final start = (offset * rate).round();
  final n = min((seconds * rate).round(), out.length - start);
  var phase = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / rate;
    final f = from * pow(to / from, t / seconds);
    phase += 2 * pi * f / rate;
    final s = switch (wave) {
      Wave.sine => sin(phase),
      // 带限三角波：只取前三个奇次谐波，听起来柔和
      Wave.triangle =>
        (sin(phase) - sin(3 * phase) / 9 + sin(5 * phase) / 25) * 0.81,
    };
    out[start + i] += gain * s * min(1.0, t / attack) * exp(-t / decay);
  }
}

/// 叠加一段带通噪声。
void addNoise(
  Float64List out, {
  required double seconds,
  required double decay,
  required double low,
  required double high,
  double gain = 1,
  int seed = 1,
}) {
  final rng = Lcg(seed);
  final n = min((seconds * rate).round(), out.length);
  var lpHigh = 0.0, lpLow = 0.0;
  for (var i = 0; i < n; i++) {
    final x = rng.next();
    lpHigh += onePole(high) * (x - lpHigh);
    lpLow += onePole(low) * (lpHigh - lpLow);
    out[i] += gain * (lpHigh - lpLow) * exp(-(i / rate) / decay);
  }
}

void mixInto(
  Float64List out,
  Float64List src, {
  double at = 0,
  double gain = 1,
}) {
  final start = (at * rate).round();
  for (var i = 0; i < src.length && start + i < out.length; i++) {
    out[start + i] += src[i] * gain;
  }
}

/// 一阶低通滤波的系数。
double onePole(double cutoff) => 1 - exp(-2 * pi * cutoff / rate);

Float64List lowPass(Float64List x, double cutoff) {
  final a = onePole(cutoff);
  var y = 0.0;
  return Float64List.fromList([for (final v in x) y += a * (v - y)]);
}

/// 归一化到 [peak]，并在首尾加极短的淡入淡出，避免爆音。
Float64List finish(Float64List x, {required double peak}) {
  var maxAbs = 0.0;
  for (final v in x) {
    maxAbs = max(maxAbs, v.abs());
  }
  final scale = maxAbs == 0 ? 0.0 : peak / maxAbs;
  final fadeIn = (0.001 * rate).round(), fadeOut = (0.012 * rate).round();
  for (var i = 0; i < x.length; i++) {
    var g = scale;
    if (i < fadeIn) g *= i / fadeIn;
    final tail = x.length - 1 - i;
    if (tail < fadeOut) g *= tail / fadeOut;
    x[i] *= g;
  }
  return x;
}

/// 16 位单声道 PCM WAV。
Uint8List wav(Float64List samples) {
  final data = ByteData(44 + samples.length * 2);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  data.setUint32(4, 36 + samples.length * 2, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  data.setUint32(16, 16, Endian.little); // fmt 块长度
  data.setUint16(20, 1, Endian.little); // PCM
  data.setUint16(22, 1, Endian.little); // 单声道
  data.setUint32(24, rate, Endian.little);
  data.setUint32(28, rate * 2, Endian.little); // 每秒字节数
  data.setUint16(32, 2, Endian.little); // 每帧字节数
  data.setUint16(34, 16, Endian.little); // 位深
  ascii(36, 'data');
  data.setUint32(40, samples.length * 2, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    final v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
    data.setInt16(44 + i * 2, v, Endian.little);
  }
  return data.buffer.asUint8List();
}

/// 固定种子的线性同余随机数，输出 -1..1。
class Lcg {
  Lcg(this._state);

  int _state;

  double next() {
    _state = (_state * 1103515245 + 12345) & 0x7FFFFFFF;
    return _state / 0x3FFFFFFF - 1;
  }
}
