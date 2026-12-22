import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/app_services.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/app_icon.dart';
import '../../ui/widgets/overlays.dart';
import '../../ui/widgets/paper.dart';
import '../../ui/widgets/seal.dart';
import '../game_clock.dart';
import '../game_definition.dart';
import 'twentyfour_logic.dart';

class TwentyFourGameView extends StatefulWidget {
  const TwentyFourGameView({super.key, required this.session});

  final GameSession session;

  static TwentyFourLevel levelFor(String modeId) => switch (modeId) {
    't1' => TwentyFourLevel.beginner,
    't2' => TwentyFourLevel.easy,
    't4' => TwentyFourLevel.hard,
    't5' => TwentyFourLevel.master,
    _ => TwentyFourLevel.medium,
  };

  @override
  State<TwentyFourGameView> createState() => _TwentyFourGameViewState();
}

class _TwentyFourGameViewState extends State<TwentyFourGameView>
    with SingleTickerProviderStateMixin {
  late final TwentyFourGame _game;
  late final GameClock _clock;

  /// 选中的第一张牌与运算符。
  int? _selected;
  Op? _op;

  /// 当前题已看过的答案。
  String? _answer;

  /// 算错时让牌晃一下。
  int _shake = 0;

  /// 刚算出 24 的牌位：短暂展示合成出的 24，再切到下一题。
  int? _solvedSlot;
  late final AnimationController _solveAnim =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 300),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _solvedSlot = null);
        }
      });

  @override
  void initState() {
    super.initState();
    final level = TwentyFourGameView.levelFor(widget.session.mode.id);
    final saved = widget.session.savedState;
    TwentyFourGame? restored;
    if (saved != null) {
      try {
        restored = TwentyFourGame.fromJson(
          level,
          (saved['game'] as Map).cast<String, dynamic>(),
        );
      } catch (_) {
        // 存档损坏或格式变化：直接开新局
      }
    }
    _game =
        restored ??
        TwentyFourGame(level, random: widget.session.createRandom());
    if (!_game.completed && _game.answerShown) {
      _answer = bestSolution(_game.puzzles[_game.index])?.expression;
    }
    _clock = widget.session.createClock(
      initialElapsedMs: restored == null ? 0 : saved!['elapsedMs'] as int? ?? 0,
      onBackground: _save,
    );
    // 用时从进入游戏开始算；已完成的对局停在最终用时
    if (!_game.completed) _clock.start();
  }

  void _save() {
    widget.session.saveProgress({
      'elapsedMs': _clock.elapsedMs,
      'game': _game.toJson(),
    });
  }

  @override
  void dispose() {
    _save();
    _solveAnim.dispose();
    _clock.dispose();
    super.dispose();
  }

  void _clearSelection() {
    _selected = null;
    _op = null;
  }

  void _tapCard(int i) {
    if (_solvedSlot != null || _game.completed || _game.slots[i] == null) {
      return;
    }
    final haptics = AppScope.of(context).haptics;
    final sound = AppScope.of(context).sound;
    final first = _selected, op = _op;
    if (first == null || op == null || first == i) {
      // 选牌 / 换一张 / 再点一次取消
      haptics.tap();
      sound.play(Sfx.tap);
      setState(() {
        _selected = first == i ? null : i;
        _op = null;
      });
      return;
    }
    switch (_game.combine(first, op, i)) {
      case CombineResult.invalid:
        return;
      case CombineResult.divideByZero:
        haptics.error();
        sound.play(Sfx.error);
        setState(() => _op = null);
        return;
      case CombineResult.combined:
        haptics.tap();
        sound.play(Sfx.pop);
        // 结果自动选中，方便接着算
        setState(() {
          _selected = i;
          _op = null;
        });
      case CombineResult.wrong:
        haptics.error();
        sound.play(Sfx.error);
        setState(() {
          _clearSelection();
          _shake++;
        });
        // 让玩家看一眼算出来的数，再自动退回上一步
        final shake = _shake;
        Future<void>.delayed(const Duration(milliseconds: 700), () {
          if (!mounted || shake != _shake) return;
          if (_game.slots.where((s) => s != null).length == 1) {
            setState(_game.undo);
            _save();
          }
        });
      case CombineResult.solved:
        haptics.success();
        // 最后一题由外壳播放通关音效
        if (!_game.completed) sound.play(Sfx.clear);
        setState(() {
          _clearSelection();
          _answer = null;
          _solvedSlot = i;
        });
        _solveAnim.forward(from: 0);
    }
    if (_game.completed) _clock.stop();
    _save();
    if (_game.completed) _finish();
  }

  void _tapOp(Op op) {
    if (_solvedSlot != null) return;
    final haptics = AppScope.of(context).haptics;
    if (_selected == null) {
      haptics.error(); // 先选一张牌
      AppScope.of(context).sound.play(Sfx.error);
      return;
    }
    haptics.tap();
    AppScope.of(context).sound.play(Sfx.tick);
    setState(() => _op = _op == op ? null : op);
  }

  void _undo() {
    if (_solvedSlot != null || !_game.undo()) return;
    AppScope.of(context).haptics.tap();
    AppScope.of(context).sound.play(Sfx.soft);
    setState(_clearSelection);
    _save();
  }

  void _reset() {
    if (_solvedSlot != null || !_game.reset()) return;
    AppScope.of(context).haptics.tap();
    AppScope.of(context).sound.play(Sfx.soft);
    setState(_clearSelection);
    _save();
  }

  Future<void> _reveal() async {
    if (_solvedSlot != null || _game.completed || _answer != null) return;
    // 第一次看答案前提醒一下：看过答案的对局不计入最佳纪录
    if (_game.answersShown == 0) {
      _clock.setPaused(true);
      final bool ok;
      try {
        ok = await showConfirm(
          context,
          title: '看答案？',
          message: '看过答案的对局不计入最佳纪录。',
          confirmLabel: '看答案',
          cancelLabel: '再想想',
        );
      } finally {
        _clock.setPaused(false);
      }
      if (!ok || !mounted) return;
    }
    AppScope.of(context).sound.play(Sfx.hint);
    setState(() => _answer = _game.revealAnswer());
    _save();
  }

  void _finish() {
    final shown = _game.answersShown;
    widget.session.onFinish(
      GameFinish(
        score: _clock.elapsedMs,
        durationMs: _clock.elapsedMs,
        assisted: shown > 0,
        details: [
          ('题数', '${_game.total} 题'),
          if (shown > 0) ('看答案', '$shown 题'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final solvedSlot = _solvedSlot;
    final displayIndex = solvedSlot != null ? _game.index - 1 : _game.index;
    final current = min(displayIndex + 1, _game.total);
    return Column(
      children: [
        StatBar(
          children: [
            StatPill(
              label: '题目',
              value: '$current/${_game.total}',
              accent: _game.completed && solvedSlot == null,
            ),
            GameClockPill(clock: _clock),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Center(
            child: LayoutBuilder(
              builder: (context, c) {
                final side = min(c.maxWidth, c.maxHeight);
                return SizedBox.square(
                  dimension: side,
                  child: solvedSlot != null
                      ? AnimatedBuilder(
                          animation: _solveAnim,
                          builder: (context, child) => Transform.scale(
                            scale: 1 + 0.06 * sin(_solveAnim.value * pi),
                            child: child,
                          ),
                          child: _CardGrid(
                            key: ValueKey('solved$displayIndex'),
                            slots: [
                              for (var k = 0; k < 4; k++)
                                k == solvedSlot ? Fraction(goal) : null,
                            ],
                            selected: null,
                            solvedSlot: solvedSlot,
                            animateEntry: false,
                            onTap: _tapCard,
                          ),
                        )
                      : _game.completed
                      ? const Center(child: Seal('好', size: 96, angle: -0.1))
                      : _Shake(
                          count: _shake,
                          child: _CardGrid(
                            key: ValueKey('puzzle${_game.index}'),
                            slots: _game.slots,
                            selected: _selected,
                            onTap: _tapCard,
                          ),
                        ),
                );
              },
            ),
          ),
        ),
        if (_answer case final answer?) ...[
          const SizedBox(height: 10),
          Container(
            height: 40,
            width: double.infinity,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: paperDecoration(
              radius: AppDims.radiusSm,
              borderColor: AppColors.rule,
              borderWidth: 1,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '答案：$answer = 24',
                maxLines: 1,
                style: AppText.subtitle,
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            for (final (i, op) in Op.values.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: Pressable(
                  semanticLabel: op.symbol,
                  color: _op == op ? AppColors.ink : AppColors.paper,
                  height: 46,
                  enabled: !_game.completed,
                  onTap: () => _tapOp(op),
                  child: Center(
                    child: Text(
                      op.symbol,
                      style: AppText.subtitle.copyWith(
                        fontSize: 24,
                        height: 1.2,
                        color: _op == op ? AppColors.paper : AppColors.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: SmallButton(
                icon: AppIcons.undo,
                label: '撤销',
                onTap: _game.canUndo ? _undo : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SmallButton(
                icon: AppIcons.restart,
                label: '重置',
                onTap: _game.canUndo ? _reset : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SmallButton(
                icon: AppIcons.bulb,
                label: '答案',
                onTap: _game.completed || _answer != null ? null : _reveal,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CardGrid extends StatelessWidget {
  const _CardGrid({
    super.key,
    required this.slots,
    required this.selected,
    required this.onTap,
    this.solvedSlot,
    this.animateEntry = true,
  });

  final List<Fraction?> slots;
  final int? selected;
  final int? solvedSlot;
  final bool animateEntry;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final grid = GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(4),
      children: [
        for (var i = 0; i < slots.length; i++)
          if (slots[i] case final value?)
            Pressable(
              key: ValueKey('card$i'),
              semanticLabel: '$value',
              color: selected == i ? AppColors.ink : AppColors.paper,
              borderColor: solvedSlot == i ? AppColors.seal : AppColors.ink,
              onTap: solvedSlot != null ? null : () => onTap(i),
              child: Center(
                child: FractionallySizedBox(
                  widthFactor: 0.7,
                  heightFactor: 0.44,
                  child: FittedBox(
                    child: Text(
                      '$value',
                      style: AppText.serif.copyWith(
                        color: solvedSlot == i
                            ? AppColors.seal
                            : selected == i
                            ? AppColors.paper
                            : AppColors.ink,
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            // 合并掉的牌位
            DecoratedBox(
              decoration: paperDecoration(
                color: AppColors.creamDeep,
                radius: AppDims.radiusSm,
                borderColor: null,
              ),
            ),
      ],
    );
    if (!animateEntry) return grid;
    // 新的一题出现时放大入场
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.94, end: 1),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, s, child) => Transform.scale(scale: s, child: child),
      child: grid,
    );
  }
}

/// [count] 每变一次，左右晃动一下（算错时）。
class _Shake extends StatefulWidget {
  const _Shake({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  State<_Shake> createState() => _ShakeState();
}

class _ShakeState extends State<_Shake> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void didUpdateWidget(_Shake old) {
    super.didUpdateWidget(old);
    if (old.count != widget.count) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        return Transform.translate(
          offset: Offset(sin(t * pi * 6) * 10 * (1 - t), 0),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// 首页卡片插图
class TwentyFourCover extends StatelessWidget {
  const TwentyFourCover({super.key});

  @override
  Widget build(BuildContext context) {
    Widget card(String n) => Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: paperDecoration(radius: 3, borderWidth: 1),
      child: Text(n, style: AppText.serif.copyWith(fontSize: 14)),
    );
    return Container(
      color: AppColors.creamDeep,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [card('3'), const SizedBox(width: 22), card('8')],
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [card('8'), const SizedBox(width: 22), card('3')],
              ),
            ],
          ),
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.seal,
              shape: BoxShape.circle,
            ),
            child: Text(
              '24',
              style: AppText.serif.copyWith(
                fontSize: 14,
                color: AppColors.paper,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
