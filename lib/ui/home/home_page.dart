import 'package:flutter/material.dart';

import '../../core/app_services.dart';
import '../../games/game_definition.dart';
import '../../games/game_registry.dart';
import '../game/game_page.dart';
import '../settings/settings_page.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icon.dart';
import '../widgets/paper.dart';
import '../widgets/seal.dart';

const _side = 20.0;

/// 首页：一本谜题小册的目录。
/// 刊头（印章、书名、一行战绩）、分类页签，下面是按编号排列的谜题。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _scroll = ScrollController();
  GameCategory? _filter;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _tapFeedback() {
    AppScope.of(context).haptics.tap();
    AppScope.of(context).sound.play(Sfx.tap);
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _select(GameCategory? category) {
    _tapFeedback();
    setState(() => _filter = category);
    _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final games = _filter == null
        ? gameRegistry
        : gameRegistry.where((g) => g.category == _filter).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            services.records,
            services.settings, // 每行显示上次选择的难度
            services.progress, // 每行显示未完成对局标识
          ]),
          builder: (context, _) => CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(_side, 12, _side, 0),
                sliver: SliverToBoxAdapter(
                  child: _Masthead(
                    services: services,
                    onSettings: () => _open(const SettingsPage()),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _CategoryTabs(selected: _filter, onSelect: _select),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: _side),
                sliver: SliverList.separated(
                  itemCount: games.length,
                  separatorBuilder: (_, _) => const Rule(),
                  itemBuilder: (context, i) => _GameRow(
                    game: games[i],
                    index: gameRegistry.indexOf(games[i]) + 1,
                    onTap: () {
                      _tapFeedback();
                      _open(GamePage(game: games[i]));
                    },
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 24 + MediaQuery.paddingOf(context).bottom,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 刊头：印章、书名、一行战绩，下面一条墨线。
class _Masthead extends StatelessWidget {
  const _Masthead({required this.services, required this.onSettings});

  final AppServices services;
  final VoidCallback onSettings;

  /// 玩过就是战绩，没玩过就是一句介绍。
  String get _tally {
    final records = services.records.all;
    final plays = records.fold(0, (s, r) => s + r.plays);
    if (plays == 0) return '${gameRegistry.length} 道谜题，挑一道开始';
    final minutes = records.fold(0, (s, r) => s + r.totalDurationMs) ~/ 60000;
    return '已解 $plays 局 · ${minutes < 1 ? '共不到 1 分钟' : '共 $minutes 分钟'}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            const Seal(AppMeta.name, size: 50, angle: -0.05),
            const SizedBox(width: 16),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppMeta.name, style: AppText.display),
                    const SizedBox(height: 4),
                    Text(_tally, style: AppText.caption),
                  ],
                ),
              ),
            ),
            PlainIconButton(
              icon: AppIcons.tune,
              tooltip: '设置',
              onTap: onSettings,
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Rule(color: AppColors.ink, thickness: 2),
      ],
    );
  }
}

/// 分类页签；放不下时可左右滑动。
class _CategoryTabs extends StatelessWidget {
  const _CategoryTabs({required this.selected, required this.onSelect});

  final GameCategory? selected;
  final ValueChanged<GameCategory?> onSelect;

  @override
  Widget build(BuildContext context) {
    const gap = 22.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 44,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: _side - gap / 2),
            child: Row(
              children: [
                for (final c in <GameCategory?>[null, ...GameCategory.values])
                  Semantics(
                    button: true,
                    selected: c == selected,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect(c),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: gap / 2,
                        ),
                        child: Center(
                          child: TabLabel(
                            label: c?.label ?? '全部',
                            active: c == selected,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: _side),
          child: Rule(),
        ),
      ],
    );
  }
}

class _GameRow extends StatelessWidget {
  const _GameRow({
    required this.game,
    required this.index,
    required this.onTap,
  });

  final GameDefinition game;
  final int index;
  final VoidCallback onTap;

  static const _coverSize = 64.0;

  /// 各游戏的封面按这个边长设计，这里整体缩放
  static const _coverArt = 88.0;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final record = services.records.recordOf(game.id, game.scoreKind);
    final mode = game.modeById(services.settings.lastMode(game.id));
    final best = record.mode(mode.id).best;
    final unfinished = services.progress.hasUnfinished(game.id, mode.id);

    return PressableRow(
      onTap: onTap,
      semanticLabel: game.title,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15.5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 28,
              child: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  '$index'.padLeft(2, '0'),
                  style: AppText.serif.copyWith(
                    fontSize: 13,
                    color: AppColors.inkFaint,
                  ),
                ),
              ),
            ),
            _cover(context),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          game.title,
                          style: AppText.title.copyWith(fontSize: 19),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (unfinished) ...[
                        const SizedBox(width: 8),
                        const TagChip(label: '未完', color: AppColors.seal),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  _fit(
                    Text(
                      game.tagline,
                      style: AppText.caption.copyWith(fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 4),
                  _fit(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${game.category.label} · ${mode.label}',
                          style: AppText.caption,
                        ),
                        if (best != null) ...[
                          const SizedBox(width: 10),
                          const Text('最佳', style: AppText.caption),
                          const SizedBox(width: 4),
                          Text(
                            game.scoreKind.format(best),
                            style: AppText.number.copyWith(fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fit(Widget child) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: child,
  );

  Widget _cover(BuildContext context) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: AppColors.ink),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox.square(
        dimension: _coverSize,
        child: MediaQuery.withNoTextScaling(
          child: FittedBox(
            child: SizedBox.square(
              dimension: _coverArt,
              child: RepaintBoundary(child: game.coverBuilder(context)),
            ),
          ),
        ),
      ),
    ),
  );
}
