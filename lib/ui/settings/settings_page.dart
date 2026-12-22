import 'package:flutter/material.dart';

import '../../core/app_services.dart';
import '../../games/game_definition.dart';
import '../../games/game_registry.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icon.dart';
import '../widgets/overlays.dart';
import '../widgets/paper.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final settings = services.settings;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([
            settings,
            services.player,
            services.records,
          ]),
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Transform.translate(
                offset: const Offset(-10, 0),
                child: Row(
                  children: [
                    PlainIconButton(
                      icon: AppIcons.back,
                      tooltip: '返回',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 6),
                    Text('设置', style: AppText.title),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Rule(color: AppColors.ink, thickness: 2),
              _ProfileRow(services: services),
              const _SectionTitle('偏好'),
              _SwitchRow(
                icon: AppIcons.volume,
                label: '音效',
                value: settings.sound,
                onChanged: (on) async {
                  await settings.setSound(on);
                  if (on) services.sound.play(Sfx.pop);
                },
              ),
              const Rule(),
              _SwitchRow(
                icon: AppIcons.vibration,
                label: '触感反馈',
                value: settings.haptics,
                onChanged: settings.setHaptics,
              ),
              const _SectionTitle('纪录'),
              for (final (i, game) in gameRegistry.indexed) ...[
                if (i > 0) const Rule(),
                _GameStats(
                  key: ValueKey('stats-${game.id}'),
                  game: game,
                  services: services,
                ),
              ],
              const _SectionTitle('数据'),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('纪录和存档只保存在这台设备上。', style: AppText.body),
              ),
              const SizedBox(height: 4),
              AppButton(
                label: '清空游戏纪录',
                icon: AppIcons.trash,
                kind: ButtonKind.danger,
                onTap: () => _confirmReset(context, services),
              ),
              const SizedBox(height: 24),
              Center(
                child: Text(
                  '${AppMeta.name} · v${AppMeta.version}',
                  style: AppText.caption.copyWith(color: AppColors.inkFaint),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, AppServices services) async {
    final ok = await showConfirm(
      context,
      title: '清空纪录？',
      message: '所有游戏的对局数、最佳纪录和未完的存档都会删除，不能恢复。',
      confirmLabel: '清空',
      danger: true,
    );
    if (ok) await services.resetProgress();
  }
}

/// 分节标题：宋体小字，下面一条墨线。
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 32),
      Text(
        text,
        style: AppText.serif.copyWith(fontSize: 13, color: AppColors.inkSoft),
      ),
      const SizedBox(height: 5),
      const Rule(color: AppColors.ink),
    ],
  );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final AppIcons icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(!value),
          child: SizedBox(
            height: 54,
            child: Row(
              children: [
                AppIcon(icon, size: 20, color: AppColors.ink),
                const SizedBox(width: 12),
                Expanded(child: Text(label, style: AppText.subtitle)),
                InkSwitch(value: value),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final profile = services.player.profile;
    return PressableRow(
      onTap: () => _rename(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.ink, width: AppDims.border),
              ),
              child: Text(
                profile.nickname.characters.firstOrNull ?? '玩',
                style: AppText.title,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.nickname,
                    style: AppText.title.copyWith(fontSize: 18),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'ID ${profile.playerId.substring(0, 8)} · 点击改名',
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            const AppIcon(AppIcons.edit, size: 20, color: AppColors.inkSoft),
          ],
        ),
      ),
    );
  }

  Future<void> _rename(BuildContext context) async {
    final controller = TextEditingController(
      text: services.player.profile.nickname,
    );
    final name = await showPaperDialog<String>(
      context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('修改昵称', style: AppText.title),
          const SizedBox(height: 14),
          TextField(
            controller: controller,
            autofocus: true,
            maxLength: 12,
            style: AppText.subtitle,
            decoration: paperInputDecoration(),
            onSubmitted: (v) => Navigator.of(context).pop(v),
          ),
          const SizedBox(height: 16),
          AppButton(
            label: '保存',
            onTap: () => Navigator.of(context).pop(controller.text),
          ),
        ],
      ),
    );
    controller.dispose();
    final trimmed = name?.trim() ?? '';
    if (trimmed.isNotEmpty) {
      await services.player.update(
        services.player.profile.copyWith(nickname: trimmed),
      );
    }
  }
}

class _GameStats extends StatelessWidget {
  const _GameStats({super.key, required this.game, required this.services});

  final GameDefinition game;
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final record = services.records.recordOf(game.id, game.scoreKind);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(game.title, style: AppText.serif.copyWith(fontSize: 15)),
              const Spacer(),
              Text('${record.plays} 局', style: AppText.caption),
            ],
          ),
          const SizedBox(height: 9),
          // 难度多时可左右滑动，与游戏内的难度选择一致
          PeekRow(
            gap: 6,
            children: [
              for (final m in game.modes)
                _bestCell(m.label, record.mode(m.id).best),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bestCell(String label, int? best) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      decoration: paperDecoration(
        color: AppColors.creamDeep,
        radius: 6,
        borderColor: null,
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppText.caption.copyWith(fontSize: 11),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              best == null ? '—' : game.scoreKind.format(best),
              maxLines: 1,
              style: best == null
                  ? AppText.caption.copyWith(
                      fontSize: 14,
                      color: AppColors.inkFaint,
                    )
                  : AppText.number.copyWith(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}
