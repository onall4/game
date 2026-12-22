import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/app_services.dart';
import '../../core/data/models/score_kind.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/paper.dart';
import '../game_clock.dart';
import '../game_definition.dart';
import 'memory_logic.dart';

/// 牌面：宋体字，各配一种印刷油墨色。数量必须 >= [MemoryGame.symbolPool]。
const _faces = <(String, Color)>[
  ('日', Color(0xFFC8553D)),
  ('月', Color(0xFF5E7FA6)),
  ('山', Color(0xFF5F7F68)),
  ('水', Color(0xFF3F7391)),
  ('火', Color(0xFFD06A3A)),
  ('木', Color(0xFF6F8F4E)),
  ('金', Color(0xFFB08A2E)),
  ('土', Color(0xFF8A6A4A)),
  ('风', Color(0xFF6E7F8C)),
  ('云', Color(0xFF7D8FB3)),
  ('雨', Color(0xFF4E8A8A)),
  ('雪', Color(0xFF8C9AAE)),
  ('花', Color(0xFFB85C78)),
  ('鸟', Color(0xFF9A6B3F)),
  ('鱼', Color(0xFF3F6F9E)),
  ('竹', Color(0xFF4F7F5A)),
  ('石', Color(0xFF6B645B)),
  ('星', Color(0xFFA07CB0)),
];

class MemoryGameView extends StatefulWidget {
  const MemoryGameView({super.key, required this.session});

  final GameSession session;

  /// (列数, 行数)
  static (int, int) gridFor(String modeId) => switch (modeId) {
    'easy' => (3, 4),
    'm20' => (4, 5),
    'm24' => (4, 6),
    'hard' => (5, 6),
    'm36' => (6, 6),
    _ => (4, 4),
  };

  @override
  State<MemoryGameView> createState() => _MemoryGameViewState();
}

class _MemoryGameViewState extends State<MemoryGameView> {
  late final (int, int) _grid;
  late final MemoryGame _game;
  late final GameClock _clock;

  @override
  void initState() {
    super.initState();
    _grid = MemoryGameView.gridFor(widget.session.mode.id);
    final pairs = _grid.$1 * _grid.$2 ~/ 2;
    final saved = widget.session.savedState;
    MemoryGame? restored;
    if (saved != null) {
      try {
        final g = MemoryGame.fromJson(
          (saved['game'] as Map).cast<String, dynamic>(),
        );
        if (g.pairs == pairs) restored = g;
      } catch (_) {
        // 存档损坏或格式变化：直接开新局
      }
    }
    _game =
        restored ??
        MemoryGame(pairs: pairs, random: widget.session.createRandom());
    final initialElapsed = restored == null
        ? 0
        : saved!['elapsedMs'] as int? ?? 0;
    _clock = widget.session.createClock(
      initialElapsedMs: initialElapsed,
      onBackground: _save,
    );
    // 翻翻乐牌面全盖住：首次翻牌才开始计时；恢复已开局的对局则接着计
    final hasStarted =
        restored != null &&
        (initialElapsed > 0 ||
            _game.moves > 0 ||
            _game.cards.any((c) => c.faceUp));
    if (hasStarted && !_game.completed) _clock.start();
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
    _clock.dispose();
    super.dispose();
  }

  void _flip(int i) {
    final haptics = AppScope.of(context).haptics;
    final outcome = _game.flip(i);
    if (outcome == FlipOutcome.ignored) return;
    if (!_game.completed) _clock.start();
    setState(() {});

    final sound = AppScope.of(context).sound;
    switch (outcome) {
      case FlipOutcome.first:
        haptics.tap();
        sound.play(Sfx.flip);
      case FlipOutcome.match:
        haptics.light();
        // 连击越多音越高
        sound.note(min(_game.combo + 1, SoundEffects.noteCount - 1));
      case FlipOutcome.mismatch:
        haptics.tap();
        sound.play(Sfx.flip);
        Future<void>.delayed(const Duration(milliseconds: 750), () {
          if (!mounted) return;
          setState(_game.hideMismatch);
          sound.play(Sfx.soft);
        });
      case FlipOutcome.ignored:
        break;
    }
    if (_game.completed) _clock.stop();
    _save();
    if (_game.completed) _finish();
  }

  void _finish() {
    widget.session.onFinish(
      GameFinish(
        score: _game.moves,
        durationMs: _clock.elapsedMs,
        details: [
          ('用时', formatDuration(_clock.elapsedMs)),
          ('最高连击', '×${_game.bestCombo}'),
          ('评价', '★' * _game.stars + '☆' * (3 - _game.stars)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (cols, rows) = _grid;
    return Column(
      children: [
        StatBar(
          children: [
            StatPill(label: '步数', value: '${_game.moves}'),
            GameClockPill(clock: _clock),
            StatPill(
              label: '配对',
              value: '${_game.matchedPairs}/${_game.pairs}',
              accent: _game.completed,
            ),
          ],
        ),
        SizedBox(
          height: 36,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _game.combo >= 2
                  ? TagChip(
                      key: ValueKey(_game.combo),
                      label: '连击 ×${_game.combo}',
                      color: AppColors.seal,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              const gap = 10.0;
              const aspect = 0.78; // 宽 / 高
              final byWidth = (c.maxWidth - gap * (cols - 1)) / cols;
              final byHeight =
                  ((c.maxHeight - gap * (rows - 1)) / rows) * aspect;
              final w = min(byWidth, byHeight);
              final h = w / aspect;
              return Center(
                child: RepaintBoundary(
                  child: SizedBox(
                    width: w * cols + gap * (cols - 1),
                    height: h * rows + gap * (rows - 1),
                    child: Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (var i = 0; i < _game.cards.length; i++)
                          SizedBox(
                            width: w,
                            height: h,
                            child: _FlipCard(
                              card: _game.cards[i],
                              onTap: () => _flip(i),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FlipCard extends StatelessWidget {
  const _FlipCard({required this.card, required this.onTap});

  final MemoryCard card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final showFront = card.faceUp || card.matched;
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: showFront ? pi : 0),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOutCubic,
        builder: (context, angle, _) {
          final front = angle > pi / 2;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0015)
              ..rotateY(angle),
            child: front
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.rotationY(pi),
                    child: _Front(card: card),
                  )
                : const _Back(),
          );
        },
      ),
    );
  }
}

/// 牌背：深色纸，细内框，正中一个淡淡的「拾」。
class _Back extends StatelessWidget {
  const _Back();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => Container(
        padding: EdgeInsets.all(max(3, c.maxWidth * 0.07)),
        decoration: paperDecoration(
          color: AppColors.board,
          radius: 6,
          borderColor: null,
        ),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.boardEdge),
          ),
          child: _Glyph(
            '拾',
            size: c.maxWidth * 0.26,
            color: AppColors.boardEdge,
          ),
        ),
      ),
    );
  }
}

/// 牌面：亮纸上一个彩色宋体字；配对成功后退到底色里。
class _Front extends StatelessWidget {
  const _Front({required this.card});

  final MemoryCard card;

  @override
  Widget build(BuildContext context) {
    final (glyph, color) = _faces[card.symbol % _faces.length];
    return LayoutBuilder(
      builder: (context, c) => AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        alignment: Alignment.center,
        decoration: card.matched
            ? paperDecoration(
                color: AppColors.creamDeep,
                radius: 6,
                borderColor: AppColors.rule,
                borderWidth: 1,
              )
            : paperDecoration(radius: 6),
        child: _Glyph(glyph, size: c.maxWidth * 0.52, color: color),
      ),
    );
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph(this.text, {required this.size, required this.color});

  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textScaler: TextScaler.noScaling,
    style: AppText.serif.copyWith(fontSize: size, color: color),
  );
}

/// 首页卡片插图
class MemoryCover extends StatelessWidget {
  const MemoryCover({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.creamDeep,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.translate(
            offset: const Offset(-12, 2),
            child: Transform.rotate(
              angle: -0.2,
              child: const SizedBox(width: 40, height: 52, child: _Back()),
            ),
          ),
          Transform.translate(
            offset: const Offset(13, -2),
            child: Transform.rotate(
              angle: 0.16,
              child: SizedBox(
                width: 40,
                height: 52,
                child: _Front(card: MemoryCard(1)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
