import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_icon.dart';

/// 细线描边、小圆角的纸面；[borderColor] 为 null 时只填色。
BoxDecoration paperDecoration({
  Color color = AppColors.paper,
  double radius = AppDims.radius,
  Color? borderColor = AppColors.ink,
  double borderWidth = AppDims.border,
}) {
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: borderColor == null
        ? null
        : Border.all(color: borderColor, width: borderWidth),
  );
}

/// 横向细分隔线。
class Rule extends StatelessWidget {
  const Rule({super.key, this.color = AppColors.rule, this.thickness = 1});

  final Color color;
  final double thickness;

  @override
  Widget build(BuildContext context) =>
      Container(height: thickness, color: color);
}

/// 处理点击与按下态，外观由 [builder] 决定。
class PressBuilder extends StatefulWidget {
  const PressBuilder({
    super.key,
    required this.builder,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
  });

  final Widget Function(BuildContext context, bool pressed) builder;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;

  @override
  State<PressBuilder> createState() => _PressBuilderState();
}

class _PressBuilderState extends State<PressBuilder> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.onTap != null || widget.onLongPress != null;
    return Semantics(
      button: true,
      enabled: active,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: active ? (_) => _set(true) : null,
        onTapUp: active ? (_) => _set(false) : null,
        onTapCancel: active ? () => _set(false) : null,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: widget.builder(context, active && _down),
      ),
    );
  }
}

/// 可按压的纸面：按下时只改变填色（浅色压暗、深色提亮），不位移。
class Pressable extends StatelessWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.color = AppColors.paper,
    this.radius = AppDims.radiusSm,
    this.borderColor = AppColors.ink,
    this.height,
    this.padding,
    this.enabled = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color color;
  final double radius;
  final Color borderColor;

  /// 含描边的总高度；为 null 时由内容决定。
  final double? height;
  final EdgeInsetsGeometry? padding;
  final bool enabled;
  final String? semanticLabel;

  Color _fill(bool pressed) {
    if (!enabled) return Color.lerp(color, AppColors.creamDeep, 0.6)!;
    if (!pressed) return color;
    return color.computeLuminance() < 0.2
        ? Color.lerp(color, AppColors.paper, 0.18)!
        : Color.lerp(color, AppColors.ink, 0.08)!;
  }

  @override
  Widget build(BuildContext context) {
    return PressBuilder(
      onTap: enabled ? onTap : null,
      onLongPress: enabled ? onLongPress : null,
      semanticLabel: semanticLabel,
      builder: (context, pressed) => AnimatedContainer(
        duration: const Duration(milliseconds: 70),
        height: height,
        padding: padding,
        decoration: paperDecoration(
          color: _fill(pressed),
          radius: radius,
          borderColor: enabled ? borderColor : AppColors.inkFaint,
        ),
        child: child,
      ),
    );
  }
}

/// 可点的一整行（首页谜题、设置页资料）：不加框，按下时垫一块略宽的深色纸。
class PressableRow extends StatelessWidget {
  const PressableRow({
    super.key,
    required this.child,
    required this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return PressBuilder(
      onTap: onTap,
      semanticLabel: semanticLabel,
      builder: (context, pressed) => Stack(
        clipBehavior: Clip.none,
        children: [
          if (pressed)
            Positioned(
              left: -8,
              right: -8,
              top: 3,
              bottom: 3,
              child: DecoratedBox(
                decoration: paperDecoration(
                  color: AppColors.creamDeep,
                  radius: 6,
                  borderColor: null,
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// 图标按钮：不加框，按下时垫一个浅圆。
class PlainIconButton extends StatelessWidget {
  const PlainIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.color = AppColors.ink,
  });

  static const size = 44.0;

  final AppIcons icon;
  final VoidCallback? onTap;
  final String tooltip;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: PressBuilder(
        onTap: onTap,
        semanticLabel: tooltip,
        builder: (context, pressed) => SizedBox.square(
          dimension: size,
          child: Center(
            child: Container(
              width: size * 0.88,
              height: size * 0.88,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: pressed ? AppColors.creamDeep : null,
              ),
              child: AppIcon(icon, size: size * 0.5, color: color),
            ),
          ),
        ),
      ),
    );
  }
}

enum ButtonKind {
  primary(AppColors.ink, AppColors.paper, AppColors.ink),
  secondary(AppColors.paper, AppColors.ink, AppColors.ink),
  danger(AppColors.paper, AppColors.seal, AppColors.seal);

  const ButtonKind(this.background, this.foreground, this.border);

  final Color background;
  final Color foreground;
  final Color border;
}

/// 文字按钮
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.kind = ButtonKind.primary,
  });

  final String label;
  final AppIcons? icon;
  final VoidCallback? onTap;
  final ButtonKind kind;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      color: kind.background,
      borderColor: kind.border,
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: _IconLabel(
        label: label,
        icon: icon,
        iconSize: 18,
        gap: 8,
        color: kind.foreground,
        style: AppText.subtitle.copyWith(
          fontWeight: kind == ButtonKind.primary ? FontWeight.w700 : null,
        ),
      ),
    );
  }
}

/// 小号文字按钮（如「撤销」「重置」）；[onTap] 为 null 时置灰。
class SmallButton extends StatelessWidget {
  const SmallButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.color = AppColors.paper,
    this.foreground = AppColors.ink,
    this.semanticLabel,
  });

  final String label;
  final AppIcons icon;
  final VoidCallback? onTap;
  final Color color;
  final Color foreground;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      enabled: onTap != null,
      color: color,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      semanticLabel: semanticLabel ?? label,
      child: _IconLabel(
        label: label,
        icon: icon,
        iconSize: 16,
        gap: 6,
        color: onTap == null ? AppColors.inkFaint : foreground,
        style: AppText.subtitle.copyWith(fontSize: 14),
      ),
    );
  }
}

/// 居中的「图标 + 文字」，放不下时整体缩小。
class _IconLabel extends StatelessWidget {
  const _IconLabel({
    required this.label,
    required this.icon,
    required this.iconSize,
    required this.gap,
    required this.color,
    required this.style,
  });

  final String label;
  final AppIcons? icon;
  final double iconSize;
  final double gap;
  final Color color;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Center(
      widthFactor: 1,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon case final icon?) ...[
              AppIcon(icon, size: iconSize, color: color),
              SizedBox(width: gap),
            ],
            Text(label, maxLines: 1, style: style.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}

/// 小标签：细线方角，像印在纸上的分类签。
class TagChip extends StatelessWidget {
  const TagChip({super.key, required this.label, this.color = AppColors.ink});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: AppText.caption.copyWith(fontSize: 11, color: color),
      ),
    );
  }
}

/// 页签文字：当前项加粗并画朱红下划线。
class TabLabel extends StatelessWidget {
  const TabLabel({super.key, required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.only(bottom: 5),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: active ? AppColors.seal : Colors.transparent,
            width: 2,
          ),
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: AppText.subtitle.copyWith(
          fontSize: 14,
          fontWeight: active ? FontWeight.w700 : null,
          color: active ? AppColors.ink : AppColors.inkSoft,
        ),
      ),
    );
  }
}

/// 一块数据：小字标签在上、数字在下，如“用时 01:23”。[accent] 为真时数字用朱红。
class StatPill extends StatelessWidget {
  const StatPill({
    super.key,
    required this.label,
    required this.value,
    this.accent = false,
  });

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    // 空间不足时（窄屏/大字体）整体等比缩小，而不是换行或溢出
    return SizedBox(
      height: StatBar.height,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              maxLines: 1,
              style: AppText.caption.copyWith(fontSize: 11, height: 1.3),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              style: AppText.number.copyWith(
                fontSize: 18,
                height: 1.25,
                color: accent ? AppColors.seal : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 游戏顶部的数据条：各数据块等宽平分一行，之间用细竖线隔开。
class StatBar extends StatelessWidget {
  const StatBar({super.key, required this.children});

  static const height = 40.0;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (i, child) in children.indexed)
          Expanded(
            child: Row(
              children: [
                if (i > 0) ...[
                  Container(
                    width: 1,
                    height: height - 8,
                    color: AppColors.rule,
                  ),
                  const SizedBox(width: 13),
                ],
                Expanded(child: child),
                const SizedBox(width: 6),
              ],
            ),
          ),
      ],
    );
  }
}

/// 一行等宽的格子（如难度选择、各难度纪录）。
///
/// 不超过 [maxVisible] 个时平分整行；更多时可左右滑动，
/// 每屏露出约 [maxVisible] 个半，提示右边还有更多。
class PeekRow extends StatelessWidget {
  const PeekRow({
    super.key,
    required this.children,
    this.gap = 0,
    this.maxVisible = 4,
  });

  final List<Widget> children;
  final double gap;
  final int maxVisible;

  @override
  Widget build(BuildContext context) {
    final scrolls = children.length > maxVisible;
    return LayoutBuilder(
      builder: (context, constraints) {
        final visible = scrolls ? maxVisible + 0.5 : children.length.toDouble();
        final width =
            (constraints.maxWidth - gap * (visible.ceil() - 1)) / visible;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: scrolls
              ? const BouncingScrollPhysics()
              : const NeverScrollableScrollPhysics(),
          child: Row(
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0) SizedBox(width: gap),
                SizedBox(width: width, child: child),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// 游戏底部：提示按钮（显示剩余次数，选格子期间变成「取消」）+ 状态文字。
class HintRow extends StatelessWidget {
  const HintRow({
    super.key,
    required this.left,
    required this.picking,
    required this.enabled,
    required this.onTap,
    required this.status,
    this.strong = false,
  });

  final int left;
  final bool picking;
  final bool enabled;
  final VoidCallback onTap;
  final String status;

  /// 状态文字是否用深色强调；选格子期间总是强调。
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SmallButton(
          label: picking ? '取消' : '提示 $left',
          icon: picking ? AppIcons.close : AppIcons.bulb,
          color: picking ? AppColors.ink : AppColors.paper,
          foreground: picking ? AppColors.paper : AppColors.ink,
          semanticLabel: picking ? '取消提示' : '提示，剩余 $left 次',
          onTap: enabled ? onTap : null,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            status,
            style: AppText.caption.copyWith(
              color: picking || strong ? AppColors.ink : AppColors.inkSoft,
            ),
          ),
        ),
      ],
    );
  }
}

/// 开关（只负责显示，点击由所在的行处理）。
class InkSwitch extends StatelessWidget {
  const InkSwitch({super.key, required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: 46,
      height: 26,
      padding: const EdgeInsets.all(2.5),
      alignment: value ? Alignment.centerRight : Alignment.centerLeft,
      decoration: paperDecoration(
        color: value ? AppColors.ink : AppColors.creamDeep,
        radius: 13,
        borderColor: value ? AppColors.ink : AppColors.inkFaint,
      ),
      child: Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: value ? AppColors.paper : AppColors.inkSoft,
        ),
      ),
    );
  }
}

/// 输入框的外观。
InputDecoration paperInputDecoration({String? hintText, String? errorText}) {
  OutlineInputBorder border(double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppDims.radiusSm),
    borderSide: BorderSide(color: AppColors.ink, width: width),
  );
  return InputDecoration(
    hintText: hintText,
    hintStyle: AppText.subtitle.copyWith(color: AppColors.inkFaint),
    errorText: errorText,
    filled: true,
    fillColor: AppColors.paper,
    counterText: '',
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: border(AppDims.border),
    enabledBorder: border(AppDims.border),
    focusedBorder: border(2),
    errorBorder: border(AppDims.border),
    focusedErrorBorder: border(2),
  );
}
