import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_services.dart';
import '../../core/data/models/game_result.dart';
import '../../core/data/repositories/game_record_repository.dart';
import '../../core/data/repositories/progress_repository.dart';
import '../../games/game_definition.dart';
import '../../games/seed.dart';
import '../theme/app_theme.dart';
import '../widgets/chunky.dart';
import 'result_sheet.dart';

/// 所有小游戏共用的外壳：顶栏、难度切换、规则说明、重开与结算。
class GamePage extends StatefulWidget {
  const GamePage({super.key, required this.game});

  final GameDefinition game;

  @override
  State<GamePage> createState() => _GamePageState();
}

/// 一局游戏的存档句柄。
///
/// [active] 为 false 表示这一局已被放弃（重新开始），旧对局销毁时不再写回存档；
/// [resultJson] 是已完成对局的结算数据，之后每次保存都会一并写入。
class _RoundHandle {
  _RoundHandle({this.seed, this.customSeed = false});

  bool active = true;
  Map<String, dynamic>? resultJson;

  /// 本局种子；恢复旧版（还没有种子的）存档时为 null。
  final GameSeed? seed;

  /// 由玩家输入的指定种子开始：不计入纪录。
  final bool customSeed;
}

/// 已完成的一局：保留结算数据，供玩家收起弹窗后、或下次进入时再次查看。
class _RoundResult {
  const _RoundResult(this.finish, this.outcome);

  final GameFinish finish;
  final RecordOutcome outcome;
}

class _GamePageState extends State<GamePage> with WidgetsBindingObserver {
  late GameMode _mode;
  late ProgressRepository _progress;
  int _round = 0;
  _RoundHandle _handle = _RoundHandle();
  _RoundResult? _result;
  bool _initialized = false;
  bool _inBackground = false;
  int _modalDepth = 0;
  Animation<double>? _routeAnimation;
  final ValueNotifier<bool> _paused = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    _progress = services.progress;
    final routeAnim = ModalRoute.of(context)?.animation;
    if (routeAnim != _routeAnimation) {
      _routeAnimation?.removeStatusListener(_onRouteStatus);
      _routeAnimation = routeAnim;
      _routeAnimation?.addStatusListener(_onRouteStatus);
      _syncPaused();
    }
    if (_initialized) return;
    _initialized = true;
    _mode = widget.game.modeById(services.settings.lastMode(widget.game.id));
    _loadRound();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _routeAnimation?.removeStatusListener(_onRouteStatus);
    _paused.dispose();
    _progress.flush();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inBackground =
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden;
    if (_inBackground) _progress.flush();
  }

  void _onRouteStatus(AnimationStatus _) => _syncPaused();

  void _syncPaused() {
    final anim = _routeAnimation;
    final transitioning = anim != null && !anim.isCompleted;
    _paused.value = _modalDepth > 0 || transitioning;
  }

  Future<T> _withModalPause<T>(Future<T> Function() action) async {
    _modalDepth++;
    _syncPaused();
    try {
      return await action();
    } finally {
      _modalDepth--;
      if (mounted) _syncPaused();
    }
  }

  /// 为当前模式准备一局的句柄：有存档时沿用存档里的种子，没有则随机抽一个；
  /// 若存档里是已完成的对局，同时恢复结算数据。
  void _loadRound() {
    final services = AppScope.of(context);
    _result = null;
    final saved = services.progress.load(widget.game.id, _mode.id);
    if (saved == null) {
      _handle = _RoundHandle(seed: GameSeed.random(widget.game.seedVersion));
      return;
    }
    final rawSeed = saved[ProgressRepository.seedKey];
    _handle = _RoundHandle(
      seed: rawSeed is String ? GameSeed.tryParse(rawSeed) : null,
      customSeed: saved[ProgressRepository.customSeedKey] == true,
    );
    final raw = saved[ProgressRepository.resultKey];
    if (raw is! Map) return;
    try {
      final json = raw.cast<String, dynamic>();
      final finish = GameFinish.fromJson(
        (json['finish'] as Map).cast<String, dynamic>(),
      );
      _handle.resultJson = json;
      _result = _RoundResult(
        finish,
        RecordOutcome(
          record: services.records.recordOf(
            widget.game.id,
            widget.game.scoreKind,
          ),
          isNewBest: json['newBest'] as bool? ?? false,
        ),
      );
    } catch (_) {
      // 结算数据损坏：当作没有，不影响对局本身的恢复
    }
  }

  /// 放弃当前对局（清除存档）并开始新的一局。
  ///
  /// 不传 [seed] 时随机抽一个种子；传入的是玩家指定的种子，这局不计入纪录。
  void _restart({GameSeed? seed}) {
    _handle.active = false;
    AppScope.of(context).progress.clear(widget.game.id, _mode.id);
    setState(() {
      _round++;
      _handle = _RoundHandle(
        seed: seed ?? GameSeed.random(widget.game.seedVersion),
        customSeed: seed != null,
      );
      _result = null;
    });
  }

  /// 切换难度：每个难度各有自己的存档，切回来时恢复。
  void _selectMode(GameMode mode) {
    if (mode.id == _mode.id) return;
    final services = AppScope.of(context);
    services.haptics.tap();
    services.sound.play(Sfx.tap);
    services.settings.setLastMode(widget.game.id, mode.id);
    setState(() {
      _mode = mode;
      _round++;
      _loadRound();
    });
  }

  GameSession _buildSession() {
    final progress = AppScope.of(context).progress;
    final gameId = widget.game.id;
    // 固定住本局的模式与句柄：切换难度后，旧对局销毁时仍写回它自己的存档
    final modeId = _mode.id;
    final handle = _handle;
    final seed = handle.seed;
    return GameSession(
      mode: _mode,
      seed: seed,
      paused: _paused,
      savedState: progress.load(gameId, modeId),
      saveProgress: (state) {
        if (!handle.active) return;
        progress.save(gameId, modeId, {
          ...state,
          if (seed != null) ProgressRepository.seedKey: seed.code,
          if (handle.customSeed) ProgressRepository.customSeedKey: true,
          if (handle.resultJson != null)
            ProgressRepository.resultKey: handle.resultJson,
        });
        if (_inBackground) progress.flush();
      },
      onFinish: (finish) => _handleFinish(finish, modeId, handle),
    );
  }

  Future<void> _handleFinish(
    GameFinish finish,
    String modeId,
    _RoundHandle handle,
  ) async {
    final services = AppScope.of(context);
    final gameId = widget.game.id;
    final RecordOutcome outcome;
    if (handle.customSeed) {
      // 指定种子的对局不计入纪录（局数、最佳、时长），也不上传
      outcome = RecordOutcome(
        record: services.records.recordOf(gameId, widget.game.scoreKind),
        isNewBest: false,
      );
    } else {
      final result = GameResult(
        gameId: gameId,
        modeId: modeId,
        score: finish.score,
        scoreKind: widget.game.scoreKind,
        durationMs: finish.durationMs,
        assisted: finish.assisted,
      );
      outcome = await services.records.recordResult(result);
      // 接入服务器后，这里会在后台把结果推送上去；离线模式下是空操作。
      services.sync.sync();
    }
    services.haptics.success();
    services.sound.play(outcome.isNewBest ? Sfx.record : Sfx.win);

    // 把结算数据写进这一局的存档：退出再进来仍是完成画面，奖杯可查看成绩
    if (handle.active) {
      final resultJson = {
        'finish': finish.toJson(),
        'newBest': outcome.isNewBest,
      };
      handle.resultJson = resultJson;
      services.progress.save(gameId, modeId, {
        ...?services.progress.load(gameId, modeId),
        ProgressRepository.resultKey: resultJson,
      });
    }

    if (!mounted || handle != _handle) return;
    setState(() => _result = _RoundResult(finish, outcome));
    // 留一点时间让玩家看清最后一步
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted || handle != _handle) return;
    await _showResult();
  }

  /// 打开结算页；玩家收起后停留在已完成的画面上，可随时点奖杯再打开。
  Future<void> _showResult() async {
    final result = _result;
    if (result == null) return;
    await showResultSheet(
      context,
      game: widget.game,
      mode: _mode,
      finish: result.finish,
      outcome: result.outcome,
      seed: _handle.seed,
      customSeed: _handle.customSeed,
    );
  }

  /// 种子面板：复制本局种子，或输入种子开始新的一局。
  Future<void> _showSeedSheet() async {
    AppScope.of(context).haptics.tap();
    AppScope.of(context).sound.play(Sfx.tap);
    final seed = await _withModalPause(
      () => showModalBottomSheet<GameSeed>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) =>
            _SeedSheet(game: widget.game, current: _handle.seed),
      ),
    );
    if (seed == null || !mounted) return;
    _restart(seed: seed);
  }

  Future<void> _showRules() async {
    AppScope.of(context).haptics.tap();
    AppScope.of(context).sound.play(Sfx.tap);
    await _withModalPause(
      () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => _RulesSheet(game: widget.game),
      ),
    );
  }

  Future<void> _onTapRestart() async {
    AppScope.of(context).haptics.tap();
    AppScope.of(context).sound.play(Sfx.tap);
    if (_result != null) {
      _restart();
      return;
    }
    final ok = await _withModalPause(
      () => showDialog<bool>(
        context: context,
        builder: (context) => _RestartDialog(color: widget.game.color),
      ),
    );
    if (ok == true && mounted) _restart();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  ChunkyIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: '返回',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 12),
                  // 左上角：第一行种子，第二行难度说明；点这里打开种子面板
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: '种子',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _showSeedSheet,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_handle.seed case final seed?)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '#${seed.code}',
                                  maxLines: 1,
                                  style: AppText.subtitle.copyWith(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            // 说明较长时换行显示，不截断
                            Text(
                              _mode.description,
                              style: AppText.caption,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_result != null) ...[
                    _PopIn(
                      child: ChunkyIconButton(
                        icon: Icons.emoji_events_rounded,
                        tooltip: '查看成绩',
                        color: AppColors.lemon,
                        onTap: _showResult,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  ChunkyIconButton(
                    icon: Icons.question_mark_rounded,
                    tooltip: '玩法',
                    onTap: _showRules,
                  ),
                  const SizedBox(width: 10),
                  ChunkyIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: '重新开始',
                    color: game.color,
                    onTap: _onTapRestart,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: _ModeSelector(
                modes: game.modes,
                selected: _mode,
                color: game.color,
                onSelect: _selectMode,
              ),
            ),
            Expanded(
              child: KeyedSubtree(
                key: ValueKey('${_mode.id}#$_round'),
                child: game.builder(context, _buildSession()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 出现时弹一下，吸引注意。
class _PopIn extends StatelessWidget {
  const _PopIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.elasticOut,
      builder: (context, t, child) => Transform.scale(scale: t, child: child),
      child: child,
    );
  }
}

/// 难度选择条。
///
/// 难度不多时（≤4）平分一行；更多时可左右滑动，每屏露出约 4 个半，
/// 提示右边还有更多；当前难度会自动滚动到可见位置。
class _ModeSelector extends StatefulWidget {
  const _ModeSelector({
    required this.modes,
    required this.selected,
    required this.color,
    required this.onSelect,
  });

  final List<GameMode> modes;
  final GameMode selected;
  final Color color;
  final ValueChanged<GameMode> onSelect;

  @override
  State<_ModeSelector> createState() => _ModeSelectorState();
}

class _ModeSelectorState extends State<_ModeSelector> {
  final _keys = <String, GlobalKey>{};

  GlobalKey _keyFor(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  @override
  void initState() {
    super.initState();
    _revealSelected(animate: false);
  }

  @override
  void didUpdateWidget(_ModeSelector old) {
    super.didUpdateWidget(old);
    if (old.selected.id != widget.selected.id) _revealSelected(animate: true);
  }

  void _revealSelected({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[widget.selected.id]?.currentContext;
      if (ctx == null || !mounted) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.5,
        duration: animate ? const Duration(milliseconds: 250) : Duration.zero,
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.creamDeep,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.ink, width: AppDims.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14 - AppDims.border),
        child: PeekRow(
          padding: const EdgeInsets.all(4),
          children: [for (final m in widget.modes) _chip(m)],
        ),
      ),
    );
  }

  Widget _chip(GameMode m) {
    final selected = m.id == widget.selected.id;
    return GestureDetector(
      key: _keyFor(m.id),
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.onSelect(m),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? widget.color : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.ink : Colors.transparent,
            width: 2,
          ),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            m.label,
            maxLines: 1,
            style: AppText.subtitle.copyWith(
              fontSize: 14,
              color: selected ? AppColors.ink : AppColors.inkSoft,
            ),
          ),
        ),
      ),
    );
  }
}

class _RulesSheet extends StatelessWidget {
  const _RulesSheet({required this.game});

  final GameDefinition game;

  /// 所有游戏共有的一条：种子。
  static const _seedRule =
      '点左上角的 # 种子可以复制；输入朋友的种子并选同一难度，'
      '就能玩到同一局（指定种子的对局不计入纪录）。';

  @override
  Widget build(BuildContext context) {
    final rules = [...game.rules, _seedRule];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: ChunkyBox(
          color: AppColors.cream,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  TagChip(label: '玩法', color: game.color),
                  const SizedBox(width: 10),
                  Text(game.title, style: AppText.title),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, rule) in rules.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppColors.ink,
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    color: AppColors.cream,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  rule,
                                  style: AppText.body.copyWith(
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              ChunkyButton(
                label: '明白了',
                color: game.color,
                expand: true,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 种子面板：显示并复制本局种子；输入种子后开始新的一局（不计入纪录）。
class _SeedSheet extends StatefulWidget {
  const _SeedSheet({required this.game, required this.current});

  final GameDefinition game;
  final GameSeed? current;

  @override
  State<_SeedSheet> createState() => _SeedSheetState();
}

class _SeedSheetState extends State<_SeedSheet> {
  final _controller = TextEditingController();
  String? _error;
  bool _copied = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _copy(GameSeed seed) {
    Clipboard.setData(ClipboardData(text: seed.code));
    AppScope.of(context).haptics.tap();
    AppScope.of(context).sound.play(Sfx.pop);
    setState(() => _copied = true);
  }

  void _start() {
    final seed = GameSeed.tryParse(_controller.text);
    final current = widget.game.seedVersion;
    final error = switch (seed) {
      null => '种子格式不对',
      GameSeed(:final version) when version > current => '这个种子来自更新的版本，请先更新 app',
      GameSeed(:final version) when version < current => '这个种子来自旧版本，已不再支持',
      _ => null,
    };
    if (error != null) {
      AppScope.of(context).haptics.error();
      AppScope.of(context).sound.play(Sfx.error);
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(seed);
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final current = widget.current;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.ink, width: 2),
    );
    return Padding(
      // 键盘弹出时整体上移
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: ChunkyBox(
            color: AppColors.cream,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    TagChip(label: '种子', color: game.color),
                    const SizedBox(width: 10),
                    Text(game.title, style: AppText.title),
                  ],
                ),
                if (current != null) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text('#${current.code}', style: AppText.number),
                      ),
                      ChunkyButton(
                        label: _copied ? '已复制' : '复制',
                        icon: _copied
                            ? Icons.check_rounded
                            : Icons.copy_rounded,
                        color: AppColors.paper,
                        onTap: () => _copy(current),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: _controller,
                  maxLength: 12,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: AppText.subtitle,
                  decoration: InputDecoration(
                    hintText: '输入种子',
                    filled: true,
                    fillColor: AppColors.paper,
                    counterText: '',
                    errorText: _error,
                    border: border,
                    enabledBorder: border,
                    focusedBorder: border.copyWith(
                      borderSide: const BorderSide(
                        color: AppColors.ink,
                        width: 2.5,
                      ),
                    ),
                  ),
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  onSubmitted: (_) => _start(),
                ),
                const SizedBox(height: 14),
                ChunkyButton(
                  label: '用这个种子开始',
                  color: game.color,
                  expand: true,
                  onTap: _start,
                ),
                const SizedBox(height: 10),
                const Text(
                  '指定种子的对局不计入纪录',
                  style: AppText.caption,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RestartDialog extends StatelessWidget {
  const _RestartDialog({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: ChunkyBox(
        color: AppColors.cream,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('重新开始？', style: AppText.title),
            const SizedBox(height: 8),
            const Text(
              '放弃当前这一局，换一局新的？',
              style: AppText.body,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: ChunkyButton(
                    label: '取消',
                    color: AppColors.paper,
                    expand: true,
                    onTap: () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ChunkyButton(
                    label: '重新开始',
                    color: color,
                    expand: true,
                    onTap: () => Navigator.of(context).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
