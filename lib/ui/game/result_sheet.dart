import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_services.dart';
import '../../core/data/repositories/game_record_repository.dart';
import '../../games/game_definition.dart';
import '../../games/seed.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icon.dart';
import '../widgets/overlays.dart';
import '../widgets/paper.dart';
import '../widgets/seal.dart';

/// 弹出结算页。弹窗只展示成绩、不含按钮：下滑或点空白处即可收起，
/// 方便玩家回看自己的棋盘 / 解法；之后可通过游戏页右上角的奖杯再次打开。
Future<void> showResultSheet(
  BuildContext context, {
  required GameDefinition game,
  required GameMode mode,
  required GameFinish finish,
  required RecordOutcome outcome,
  GameSeed? seed,
  bool customSeed = false,
}) {
  return showPaperSheet<void>(
    context,
    builder: (_) => _ResultSheet(
      game: game,
      mode: mode,
      finish: finish,
      outcome: outcome,
      seed: seed,
      customSeed: customSeed,
    ),
  );
}

class _ResultSheet extends StatefulWidget {
  const _ResultSheet({
    required this.game,
    required this.mode,
    required this.finish,
    required this.outcome,
    required this.seed,
    required this.customSeed,
  });

  final GameDefinition game;
  final GameMode mode;
  final GameFinish finish;
  final RecordOutcome outcome;
  final GameSeed? seed;
  final bool customSeed;

  @override
  State<_ResultSheet> createState() => _ResultSheetState();
}

class _ResultSheetState extends State<_ResultSheet> {
  bool _copied = false;

  void _copySeed(GameSeed seed) {
    Clipboard.setData(ClipboardData(text: seed.code));
    AppScope.of(context).haptics.tap();
    AppScope.of(context).sound.play(Sfx.pop);
    setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final mode = widget.mode;
    final finish = widget.finish;
    final outcome = widget.outcome;
    final kind = game.scoreKind;
    final best = outcome.record.mode(mode.id).best;
    final counted = !widget.customSeed && !finish.assisted;
    // 像老师批作业：好；破纪录：优；不计入纪录的（用了提示或指定种子）：阅
    final stamp = !counted
        ? '阅'
        : outcome.isNewBest
        ? '优'
        : '好';
    final note = widget.customSeed
        ? '指定种子的对局不计入纪录'
        : finish.assisted
        ? '用了提示，不计入最佳纪录'
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 拖动条：提示这个弹窗可以下滑收起
        Transform.translate(
          offset: const Offset(0, -9),
          child: Container(
            width: 36,
            height: 4,
            decoration: paperDecoration(
              color: AppColors.inkFaint,
              radius: 2,
              borderColor: null,
            ),
          ),
        ),
        const SizedBox(height: 4),
        _Stamp(stamp),
        const SizedBox(height: 14),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            kind.format(finish.score),
            maxLines: 1,
            style: AppText.serif.copyWith(fontSize: 40, height: 1.1),
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              Text(
                finish.message ??
                    '${game.title} · ${mode.label} · ${kind.label}',
                style: AppText.caption,
              ),
              if (outcome.isNewBest) ...[
                const SizedBox(width: 8),
                const TagChip(label: '新纪录', color: AppColors.seal),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Rule(color: AppColors.ink),
        for (final (label, value) in finish.details)
          _row(label, Text(value, style: _valueStyle)),
        _row(
          '最佳纪录',
          Text(best == null ? '—' : kind.format(best), style: _valueStyle),
        ),
        if (widget.seed case final seed?) _seedRow(seed),
        if (note != null) ...[
          const SizedBox(height: 10),
          Text(note, style: AppText.caption, textAlign: TextAlign.center),
        ],
        const SizedBox(height: 16),
        const Wrap(
          alignment: WrapAlignment.center,
          spacing: 14,
          runSpacing: 4,
          children: [
            _Hint(icon: AppIcons.swipeDown, text: '下滑收起'),
            _Hint(icon: AppIcons.trophyOutline, text: '奖杯：再看成绩'),
            _Hint(icon: AppIcons.refresh, text: '刷新：新的一局'),
          ],
        ),
      ],
    );
  }

  static final _valueStyle = AppText.number.copyWith(fontSize: 16);

  Widget _row(String label, Widget value) => Column(
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          children: [
            Text(label, style: AppText.body),
            const Spacer(),
            value,
          ],
        ),
      ),
      const Rule(),
    ],
  );

  Widget _seedRow(GameSeed seed) => Semantics(
    button: true,
    label: '复制种子',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _copySeed(seed),
      child: _row(
        _copied ? '种子已复制' : '种子',
        Row(
          children: [
            AppIcon(
              _copied ? AppIcons.check : AppIcons.copy,
              size: 15,
              color: AppColors.inkSoft,
            ),
            const SizedBox(width: 5),
            Text('#${seed.code}', style: _valueStyle),
          ],
        ),
      ),
    ),
  );
}

/// 盖章：全游戏唯一的回弹，印章落在纸上。
class _Stamp extends StatelessWidget {
  const _Stamp(this.text);

  final String text;

  static const _delay = 140;
  static const _length = 280;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: _delay + _length),
      curve: const Interval(_delay / (_delay + _length), 1),
      builder: (context, t, child) => Opacity(
        opacity: (t * 3).clamp(0, 1),
        child: Transform.scale(
          scale: 1.5 - 0.5 * Curves.easeOutBack.transform(t),
          child: child,
        ),
      ),
      child: SizedBox(
        height: 84,
        child: Center(child: Seal(text, size: 76, angle: -0.1)),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text});

  final AppIcons icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon(icon, size: 14, color: AppColors.inkSoft),
        const SizedBox(width: 3),
        Text(text, style: AppText.caption),
      ],
    );
  }
}
