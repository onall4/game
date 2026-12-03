import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;

import '../../core/app_services.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/chunky.dart';
import '../game_clock.dart';
import '../game_definition.dart';
import 'queens_logic.dart';

/// 9 种柔和区域底色，彼此区分明显且衬托深墨色皇冠与描边。
const _regionPalette = <Color>[
  Color(0xFFFFE57F),
  Color(0xFF9BE7C8),
  Color(0xFF9AD9FF),
  Color(0xFFCBB9FF),
  Color(0xFFFFB8D2),
  Color(0xFFFFAB94),
  Color(0xFFC4EA8C),
  Color(0xFFA6EBE8),
  Color(0xFFFFCF96),
  Color(0xFFE7C6FF),
];

class QueensGameView extends StatefulWidget {
  const QueensGameView({super.key, required this.session});

  final GameSession session;

  static int sizeFor(String modeId) => switch (modeId) {
    'q5' => 5,
    'q6' => 6,
    'q7' => 7,
    'q8' => 8,
    'q9' => 9,
    _ => 6,
  };

  @override
  State<QueensGameView> createState() => _QueensGameViewState();
}

class _QueensGameViewState extends State<QueensGameView>
    with SingleTickerProviderStateMixin {
  static const _doubleTapWindow = Duration(milliseconds: 320);

  late final QueensPuzzle _puzzle;
  late final GameClock _clock;

  /// 棋盘动画的时间线。只在有动画进行时驱动重绘，平时不占用帧。
  final _anim = _BoardAnimations();
  late final Ticker _ticker = createTicker(_onTick);

  /// 动画时间 = 之前累计的时间 + 本轮 ticker 的时长（ticker 每次重启从 0 计）。
  Duration _timeBase = Duration.zero;

  bool _picking = false;

  /// 手势跟踪：停留在按下格内抬起算点击；滑入其他格子转为批量切换 × / 空白。
  int? _downCell;
  bool _sweeping = false;
  bool _sweepCross = true;
  int? _lastSweepCell;

  /// 双击检测：单击立即切换 × / 空白，窗口期内再次点击同一格则升级为放置皇冠。
  int? _lastTapCell;
  Timer? _doubleTapTimer;

  @override
  void initState() {
    super.initState();
    final size = QueensGameView.sizeFor(widget.session.mode.id);
    final saved = widget.session.savedState;
    QueensPuzzle? restored;
    if (saved != null) {
      try {
        final p = QueensPuzzle.fromJson(
          (saved['puzzle'] as Map).cast<String, dynamic>(),
        );
        if (p.size == size) restored = p;
      } catch (_) {
        // 存档损坏或格式变化：直接开新局
      }
    }
    _puzzle =
        restored ??
        QueensPuzzle.generate(size, random: widget.session.createRandom());
    _clock = widget.session.createClock(
      initialElapsedMs: restored == null ? 0 : saved!['elapsedMs'] as int? ?? 0,
      onBackground: _save,
    );
    if (!_puzzle.solved) _clock.start();
  }

  void _save() {
    widget.session.saveProgress({
      'elapsedMs': _clock.elapsedMs,
      'puzzle': _puzzle.toJson(),
    });
  }

  @override
  void dispose() {
    _save();
    _doubleTapTimer?.cancel();
    _clock.dispose();
    _ticker.dispose();
    _anim.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    _anim.tick(_timeBase + elapsed);
    if (!_anim.isAnimating(_puzzle.size)) {
      _ticker.stop();
      _timeBase = _anim.now;
      _anim.prune(_puzzle.size);
    }
  }

  /// 修改棋盘：对比前后标记，为变化的格子、新出现的冲突和通关安排动画。
  void _mutate(VoidCallback change) {
    final before = [
      for (var i = 0; i < _puzzle.cellCount; i++) _puzzle.markAt(i),
    ];
    final conflictsBefore = Set.of(_puzzle.conflicts);
    final wasSolved = _puzzle.solved;
    setState(change);
    final now = _anim.now;
    var any = false;
    for (var i = 0; i < _puzzle.cellCount; i++) {
      final to = _puzzle.markAt(i);
      if (to != before[i]) {
        _anim.marks[i] = (from: before[i], to: to, start: now);
        any = true;
      }
    }
    for (final i in _puzzle.conflicts) {
      if (!conflictsBefore.contains(i)) {
        _anim.shakes[i] = now;
        any = true;
      }
    }
    if (!wasSolved && _puzzle.solved) {
      _anim.winStart = now;
      any = true;
    }
    if (any && !_ticker.isActive) _ticker.start();
  }

  void _clearDoubleTap() {
    _doubleTapTimer?.cancel();
    _doubleTapTimer = null;
    _lastTapCell = null;
  }

  int? _cellAt(Offset pos, double cell) {
    final c = (pos.dx / cell).floor(), r = (pos.dy / cell).floor();
    if (c < 0 || r < 0 || c >= _puzzle.size || r >= _puzzle.size) return null;
    return r * _puzzle.size + c;
  }

  void _toggleHintMode() {
    if (_puzzle.solved) return;
    final haptics = AppScope.of(context).haptics;
    final sound = AppScope.of(context).sound;
    if (!_picking && _puzzle.hintsLeft <= 0) {
      haptics.error();
      sound.play(Sfx.error);
      return;
    }
    haptics.tap();
    sound.play(Sfx.tap);
    setState(() => _picking = !_picking);
  }

  void _useHint(int i) {
    final haptics = AppScope.of(context).haptics;
    var applied = false;
    _mutate(() => applied = _puzzle.applyHint(i));
    if (!applied) {
      haptics.error();
      AppScope.of(context).sound.play(Sfx.error);
      return;
    }
    _anim.flashes[i] = _anim.now; // 揭晓的格子闪一下
    haptics.success();
    AppScope.of(context).sound.play(Sfx.hint);
    setState(() => _picking = false);
    _afterChange();
  }

  void _tapCell(int i) {
    if (_puzzle.solved) return;
    if (_picking) {
      _clearDoubleTap();
      _useHint(i);
      return;
    }
    final haptics = AppScope.of(context).haptics;
    final sound = AppScope.of(context).sound;
    if (_puzzle.isHinted(i)) {
      _clearDoubleTap();
      haptics.error();
      sound.play(Sfx.error);
      return;
    }

    if (_lastTapCell == i && (_doubleTapTimer?.isActive ?? false)) {
      _clearDoubleTap();
      final beforeConflicts = _puzzle.conflicts.length;
      _mutate(() => _puzzle.placeCrown(i));
      final conflict = _puzzle.conflicts.length > beforeConflicts;
      conflict ? haptics.error() : haptics.light();
      sound.play(conflict ? Sfx.error : Sfx.pop);
      _afterChange();
      return;
    }

    // 已有皇冠：单击直接取下变回空白，且不作为下一次双击的起点
    if (_puzzle.markAt(i) == QueenMark.crown) {
      _clearDoubleTap();
      _mutate(() => _puzzle.toggleCross(i));
      haptics.tap();
      sound.play(Sfx.soft);
      _afterChange();
      return;
    }

    // 空白 ↔ × 立即切换，并开启短暂窗口等待可能的第二次点击（双击放皇冠）
    _doubleTapTimer?.cancel();
    _lastTapCell = i;
    _doubleTapTimer = Timer(_doubleTapWindow, () => _lastTapCell = null);
    _mutate(() => _puzzle.toggleCross(i));
    haptics.tap();
    sound.play(_puzzle.markAt(i) == QueenMark.cross ? Sfx.tick : Sfx.soft);
    _save();
  }

  void _onPanDown(DragDownDetails d, double cell) {
    if (_picking || _puzzle.solved) return;
    final i = _cellAt(d.localPosition, cell);
    _downCell = i;
    _sweeping = false;
    _lastSweepCell = i;
    if (i != null) {
      _sweepCross = _puzzle.markAt(i) != QueenMark.cross;
    }
  }

  void _onPanUpdate(DragUpdateDetails d, double cell) {
    if (_picking || _puzzle.solved) return;
    final i = _cellAt(d.localPosition, cell);
    if (i == null) return;
    if (!_sweeping && i == _downCell) return;
    var changed = false;
    _mutate(() {
      if (!_sweeping) {
        _sweeping = true;
        _clearDoubleTap();
        final first = _downCell;
        if (first != null && _puzzle.setCross(first, cross: _sweepCross)) {
          changed = true;
        }
      }
      if (i != _lastSweepCell) {
        _lastSweepCell = i;
        if (_puzzle.setCross(i, cross: _sweepCross)) changed = true;
      }
    });
    if (changed) {
      AppScope.of(context).haptics.tap();
      AppScope.of(context).sound.play(_sweepCross ? Sfx.tick : Sfx.soft);
    }
  }

  void _onPanEnd() {
    if (_sweeping) {
      _sweeping = false;
      _downCell = null;
      _lastSweepCell = null;
      _save();
      return;
    }
    final tapped = _downCell;
    _downCell = null;
    _lastSweepCell = null;
    if (tapped != null) _tapCell(tapped);
  }

  void _onPanCancel() {
    final wasSweeping = _sweeping;
    _sweeping = false;
    _downCell = null;
    _lastSweepCell = null;
    if (wasSweeping) _save();
  }

  void _onTapUp(TapUpDetails d, double cell) {
    if (_sweeping) return;
    final i = _downCell ?? _cellAt(d.localPosition, cell);
    _downCell = null;
    _lastSweepCell = null;
    if (i != null) _tapCell(i);
  }

  void _afterChange() {
    final solved = _puzzle.solved;
    if (solved) {
      _clock.stop();
      _picking = false;
    }
    _save();
    if (!solved) return;
    final hints = _puzzle.hintsUsed;
    widget.session.onFinish(
      GameFinish(
        score: _clock.elapsedMs,
        durationMs: _clock.elapsedMs,
        assisted: hints > 0,
        details: [
          ('棋盘', '${_puzzle.size}×${_puzzle.size}'),
          if (hints > 0) ('使用提示', '$hints 次'),
        ],
      ),
    );
  }

  String get _status {
    if (_puzzle.solved) return '全部就位！';
    if (_picking) return '点一格，揭晓并锁定它是皇冠还是 ×';
    if (_puzzle.conflicts.isNotEmpty) return '红框皇冠存在同行、同列、同区或相邻冲突';
    return '单击或滑动切换 ×，双击放置皇冠';
  }

  @override
  Widget build(BuildContext context) {
    final p = _puzzle;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          StatBar(
            children: [
              GameClockPill(clock: _clock),
              StatPill(
                icon: Icons.workspace_premium_rounded,
                label: '皇冠',
                value: '${p.crownCount}/${p.size}',
                color: p.solved
                    ? AppColors.lemon
                    : p.conflicts.isNotEmpty
                    ? AppColors.coral
                    : AppColors.paper,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Center(
              child: LayoutBuilder(
                builder: (context, c) {
                  const pad = 6.0;
                  final side = min(c.maxWidth, c.maxHeight);
                  final inner = side - pad * 2;
                  final cell = inner / p.size;
                  return RepaintBoundary(
                    child: Container(
                      width: side,
                      height: side,
                      padding: const EdgeInsets.all(pad - AppDims.border),
                      decoration: chunkyDecoration(
                        color: AppColors.ink,
                        radius: 20,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: GestureDetector(
                          key: const ValueKey('queens-board'),
                          behavior: HitTestBehavior.opaque,
                          dragStartBehavior: DragStartBehavior.down,
                          onPanDown: (d) => _onPanDown(d, cell),
                          onPanUpdate: (d) => _onPanUpdate(d, cell),
                          onPanEnd: (_) => _onPanEnd(),
                          onPanCancel: _onPanCancel,
                          onTapUp: (d) => _onTapUp(d, cell),
                          child: CustomPaint(
                            size: Size.square(inner),
                            painter: _QueensBoardPainter(
                              puzzle: p,
                              picking: _picking,
                              anim: _anim,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              HintButton(
                left: p.hintsLeft,
                picking: _picking,
                enabled: !p.solved && (_picking || p.hintsLeft > 0),
                onTap: _toggleHintMode,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _status,
                  style: AppText.caption.copyWith(
                    color: _picking || p.conflicts.isNotEmpty
                        ? AppColors.ink
                        : AppColors.inkSoft,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 棋盘动画的时间线：每格标记的变化、冲突抖动、提示闪光与通关庆祝。
///
/// 只记录开始时间，具体画面由 [_QueensBoardPainter] 按当前时间 [now] 算出；
/// [now] 变化时通知画笔重绘，不会重建整个页面。
class _BoardAnimations extends ChangeNotifier {
  static const crownIn = Duration(milliseconds: 420);
  static const crossIn = Duration(milliseconds: 220);
  static const markOut = Duration(milliseconds: 180);
  static const shake = Duration(milliseconds: 520);
  static const flash = Duration(milliseconds: 600);
  static const crossFadeOut = Duration(milliseconds: 420);

  /// 通关时皇冠逐行跳一下：每行错开的时间与单次跳动时长。
  static const winStagger = Duration(milliseconds: 60);
  static const winBounce = Duration(milliseconds: 480);

  Duration now = Duration.zero;
  final Map<int, ({QueenMark from, QueenMark to, Duration start})> marks = {};
  final Map<int, Duration> shakes = {};
  final Map<int, Duration> flashes = {};
  Duration? winStart;

  static Duration lengthFor(QueenMark to) => switch (to) {
    QueenMark.crown => crownIn,
    QueenMark.cross => crossIn,
    QueenMark.empty => markOut,
  };

  static Duration winLength(int size) => winStagger * (size - 1) + winBounce;

  double progress(Duration start, Duration length) =>
      ((now - start).inMicroseconds / length.inMicroseconds).clamp(0.0, 1.0);

  void tick(Duration time) {
    now = time;
    notifyListeners();
  }

  bool isAnimating(int size) =>
      marks.values.any((m) => progress(m.start, lengthFor(m.to)) < 1) ||
      shakes.values.any((t) => progress(t, shake) < 1) ||
      flashes.values.any((t) => progress(t, flash) < 1) ||
      (winStart != null && progress(winStart!, winLength(size)) < 1);

  /// 清掉已经播完的动画（通关时间保留：用来隐藏终局的 ×）。
  void prune(int size) {
    marks.removeWhere((_, m) => progress(m.start, lengthFor(m.to)) >= 1);
    shakes.removeWhere((_, t) => progress(t, shake) >= 1);
    flashes.removeWhere((_, t) => progress(t, flash) >= 1);
  }
}

class _QueensBoardPainter extends CustomPainter {
  _QueensBoardPainter({required this.puzzle, required this.picking, this.anim})
    : _marks = [for (var i = 0; i < puzzle.cellCount; i++) puzzle.markAt(i)],
      _conflicts = Set.of(puzzle.conflicts),
      _hinted = {
        for (var i = 0; i < puzzle.cellCount; i++)
          if (puzzle.isHinted(i)) i,
      },
      _solved = puzzle.solved,
      super(repaint: anim);

  final QueensPuzzle puzzle;
  final bool picking;

  /// 动画时间线；首页插图等静态场景为 null。
  final _BoardAnimations? anim;
  final List<QueenMark> _marks;
  final Set<int> _conflicts;
  final Set<int> _hinted;
  final bool _solved;

  @override
  void paint(Canvas canvas, Size size) {
    final n = puzzle.size;
    final cell = size.width / n;
    final a = anim;
    double prog(Duration? start, Duration length) =>
        a == null || start == null ? 1 : a.progress(start, length);

    // 通关进度：已通关但没有动画记录（如从存档恢复）时直接视为播完
    final win = !_solved
        ? 0.0
        : prog(a?.winStart, _BoardAnimations.winLength(n));
    final crossAlpha = !_solved
        ? 1.0
        : 1 - prog(a?.winStart, _BoardAnimations.crossFadeOut);

    // 1. 区域底色、冲突高亮、提示闪光、选提示时的可选框
    final fill = Paint();
    for (var i = 0; i < n * n; i++) {
      final r = i ~/ n, c = i % n;
      final rect = Rect.fromLTWH(c * cell, r * cell, cell, cell);
      fill.color = _regionPalette[puzzle.regions[i] % _regionPalette.length];
      canvas.drawRect(rect, fill);
      if (_conflicts.contains(i)) {
        // 新出现的冲突淡入
        final t = Curves.easeOut.transform(
          prog(a?.shakes[i], const Duration(milliseconds: 200)),
        );
        // 浅色底 + 深红描边：红色皇冠放上去仍然醒目
        final box = RRect.fromRectAndRadius(
          rect.deflate(cell * 0.08),
          Radius.circular(cell * 0.16),
        );
        canvas.drawRRect(
          box,
          Paint()..color = AppColors.coral.withValues(alpha: 0.3 * t),
        );
        canvas.drawRRect(
          box,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = max(1.6, cell * 0.06)
            ..color = _coralDeep.withValues(alpha: t),
        );
      }
      if (_solved && _marks[i] == QueenMark.crown) {
        // 通关后皇冠所在格提亮
        canvas.drawRect(
          rect,
          Paint()..color = Colors.white.withValues(alpha: 0.32 * win),
        );
      }
      final flashT = prog(a?.flashes[i], _BoardAnimations.flash);
      if (flashT < 1) {
        canvas.drawRect(
          rect,
          Paint()
            ..color = Colors.white.withValues(
              alpha: 0.8 * (1 - Curves.easeOut.transform(flashT)),
            ),
        );
      }
      if (picking && !_hinted.contains(i)) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(cell * 0.09),
            Radius.circular(cell * 0.14),
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = AppColors.ink.withValues(alpha: 0.45),
        );
      }
    }

    // 2. 同区域内部细网格线 + 跨区域粗分界线
    final thin = Paint()
      ..color = AppColors.ink.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    final thick = Paint()
      ..color = AppColors.ink
      ..strokeWidth = max(2.4, cell * 0.065)
      ..strokeCap = StrokeCap.square;
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final i = r * n + c;
        if (c < n - 1) {
          final x = (c + 1) * cell;
          final same = puzzle.regions[i] == puzzle.regions[i + 1];
          canvas.drawLine(
            Offset(x, r * cell),
            Offset(x, (r + 1) * cell),
            same ? thin : thick,
          );
        }
        if (r < n - 1) {
          final y = (r + 1) * cell;
          final same = puzzle.regions[i] == puzzle.regions[i + n];
          canvas.drawLine(
            Offset(c * cell, y),
            Offset((c + 1) * cell, y),
            same ? thin : thick,
          );
        }
      }
    }

    // 3. 标记：先画正在退场的旧标记，再画当前标记（带入场动画）
    for (var i = 0; i < n * n; i++) {
      final r = i ~/ n;
      final center = Offset((i % n + 0.5) * cell, (r + 0.5) * cell);
      final to = _marks[i];
      final change = a?.marks[i];
      final t = change == null
          ? 1.0
          : prog(change.start, _BoardAnimations.lengthFor(change.to));

      if (change != null && t < 1 && change.from != to) {
        final k = 1 - Curves.easeIn.transform((t * 1.8).clamp(0.0, 1.0));
        switch (change.from) {
          case QueenMark.cross:
            _drawCross(canvas, center, cell, scale: k, alpha: k);
          case QueenMark.crown:
            _drawCrown(canvas, center, cell, scale: k);
          case QueenMark.empty:
            break;
        }
      }

      switch (to) {
        case QueenMark.empty:
          break;
        case QueenMark.cross:
          _drawCross(
            canvas,
            center,
            cell,
            scale: 0.45 + 0.55 * Curves.easeOutBack.transform(t),
            alpha: t * crossAlpha,
            locked: _hinted.contains(i),
          );
        case QueenMark.crown:
          // 冲突：左右摇晃几下
          final s = prog(a?.shakes[i], _BoardAnimations.shake);
          final rotation = s < 1 ? sin(s * pi * 6) * 0.28 * (1 - s) : 0.0;
          // 通关：按行错开，向上跳一下并荡开一圈光环
          var lift = 0.0;
          if (_solved && a?.winStart != null) {
            final u = prog(
              a!.winStart! + _BoardAnimations.winStagger * r,
              _BoardAnimations.winBounce,
            );
            if (u > 0 && u < 1) {
              lift = -sin(u * pi) * cell * 0.16;
              canvas.drawCircle(
                center,
                cell * (0.26 + 0.3 * Curves.easeOut.transform(u)),
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = max(1.5, cell * 0.06 * (1 - u))
                  ..color = Colors.white.withValues(alpha: 0.9 * (1 - u)),
              );
            }
          }
          // 入场：从小弹大（略微过冲）并轻轻落下
          final drop = (1 - Curves.easeOut.transform(t)) * -cell * 0.14;
          _drawCrown(
            canvas,
            center + Offset(0, drop + lift),
            cell,
            scale: Curves.easeOutBack.transform(t),
            rotation: rotation,
            conflict: _conflicts.contains(i),
          );
      }

      if (_hinted.contains(i)) {
        // 提示锁定：右上角小圆点
        final dot = Offset((i % n + 0.84) * cell, (r + 0.16) * cell);
        final rad = max(2.5, cell * 0.06);
        canvas.drawCircle(dot, rad, Paint()..color = AppColors.ink);
        canvas.drawCircle(dot, rad * 0.42, Paint()..color = AppColors.paper);
      }
    }
  }

  /// ×：圆头短粗线，颜色偏淡，不和皇冠抢眼；提示锁定的 × 颜色加深。
  static void _drawCross(
    Canvas canvas,
    Offset c,
    double cell, {
    double scale = 1,
    double alpha = 1,
    bool locked = false,
  }) {
    if (scale <= 0.01 || alpha <= 0.01) return;
    final d = cell * 0.12 * scale;
    final paint = Paint()
      ..strokeWidth = max(2.0, cell * 0.075) * scale.clamp(0.6, 1.0)
      ..strokeCap = StrokeCap.round
      ..color = AppColors.ink.withValues(alpha: (locked ? 0.82 : 0.4) * alpha);
    canvas.drawLine(c + Offset(-d, -d), c + Offset(d, d), paint);
    canvas.drawLine(c + Offset(d, -d), c + Offset(-d, d), paint);
  }

  static const _gold = Color(0xFFFFD23F);
  static const _goldDeep = Color(0xFFFFA928);
  static const _coralDeep = Color(0xFFE8664D);

  /// 皇冠：金色冠身 + 深一号的冠带，三个尖顶各一颗珍珠，冠带中间一颗红宝石；
  /// 墨色描边和下方的实色投影与整体的粗描边风格一致。冲突时变成珊瑚红。
  static void _drawCrown(
    Canvas canvas,
    Offset c,
    double cell, {
    double scale = 1,
    double rotation = 0,
    bool conflict = false,
  }) {
    if (scale <= 0.01) return;
    final s = cell * 0.66;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    if (rotation != 0) canvas.rotate(rotation);
    canvas.scale(scale);

    final body = Path()
      ..moveTo(-0.40 * s, 0.14 * s)
      ..lineTo(-0.47 * s, -0.19 * s)
      ..lineTo(-0.19 * s, 0.01 * s)
      ..lineTo(0, -0.29 * s)
      ..lineTo(0.19 * s, 0.01 * s)
      ..lineTo(0.47 * s, -0.19 * s)
      ..lineTo(0.40 * s, 0.14 * s)
      ..close();
    final band = RRect.fromLTRBR(
      -0.43 * s,
      0.09 * s,
      0.43 * s,
      0.31 * s,
      Radius.circular(0.08 * s),
    );
    final pearls = [
      Offset(-0.47 * s, -0.23 * s),
      Offset(0, -0.34 * s),
      Offset(0.47 * s, -0.23 * s),
    ];
    final pearlR = 0.08 * s;
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.3, 0.075 * s)
      ..strokeJoin = StrokeJoin.round
      ..color = AppColors.ink;

    // 实色投影
    final shadow = Paint()..color = AppColors.ink;
    final drop = Offset(0, 0.08 * s);
    canvas.drawPath(body.shift(drop), shadow);
    canvas.drawRRect(band.shift(drop), shadow);
    for (final pearl in pearls) {
      canvas.drawCircle(pearl + drop, pearlR, shadow);
    }

    canvas.drawPath(body, Paint()..color = conflict ? AppColors.coral : _gold);
    canvas.drawPath(body, outline);
    // 冠身高光
    canvas.drawLine(
      Offset(-0.33 * s, -0.04 * s),
      Offset(-0.37 * s, -0.12 * s),
      Paint()
        ..strokeWidth = max(1.0, 0.06 * s)
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.85),
    );
    canvas.drawRRect(band, Paint()..color = conflict ? _coralDeep : _goldDeep);
    canvas.drawRRect(band, outline);
    for (final pearl in pearls) {
      canvas.drawCircle(pearl, pearlR, Paint()..color = AppColors.paper);
      canvas.drawCircle(pearl, pearlR, outline);
    }
    // 冠带上的宝石（菱形）
    final g = 0.065 * s;
    final gem = Path()
      ..moveTo(0, 0.20 * s - g)
      ..lineTo(g, 0.20 * s)
      ..lineTo(0, 0.20 * s + g)
      ..lineTo(-g, 0.20 * s)
      ..close();
    canvas.drawPath(
      gem,
      Paint()..color = conflict ? AppColors.paper : AppColors.coral,
    );
    canvas.drawPath(gem, outline..strokeWidth = max(1.0, 0.05 * s));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_QueensBoardPainter old) =>
      old.picking != picking ||
      old.anim != anim ||
      old.puzzle.size != puzzle.size ||
      old._solved != _solved ||
      !listEquals(old.puzzle.regions, puzzle.regions) ||
      !listEquals(old._marks, _marks) ||
      !setEquals(old._conflicts, _conflicts) ||
      !setEquals(old._hinted, _hinted);
}

/// 首页卡片插图
class QueensCover extends StatelessWidget {
  const QueensCover({super.key});

  @override
  Widget build(BuildContext context) {
    final puzzle =
        QueensPuzzle.fromRegions(
            size: 4,
            regions: const [
              0, 0, 1, 1, //
              0, 2, 1, 1,
              2, 2, 3, 1,
              2, 3, 3, 3,
            ],
            solution: const [1, 3, 0, 2],
          )
          ..placeCrown(1)
          ..placeCrown(7)
          ..placeCrown(8)
          ..toggleCross(5);
    return Container(
      color: AppColors.ink,
      padding: const EdgeInsets.all(6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: CustomPaint(
          painter: _QueensBoardPainter(puzzle: puzzle, picking: false),
        ),
      ),
    );
  }
}
