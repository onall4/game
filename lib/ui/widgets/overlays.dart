import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'paper.dart';

final _barrierColor = AppColors.ink.withValues(alpha: 0.45);

/// 底部面板：点遮罩或下滑收起；内容放不下时可滚动。
Future<T?> showPaperSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: _barrierColor,
    builder: (context) => Padding(
      // 键盘弹出时整体上移
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Container(
          width: double.infinity,
          decoration: paperDecoration(
            color: AppColors.cream,
            radius: AppDims.radiusSheet,
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            primary: false,
            padding: const EdgeInsets.all(18),
            child: builder(context),
          ),
        ),
      ),
    ),
  );
}

/// 居中对话框。
Future<T?> showPaperDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showDialog<T>(
    context: context,
    barrierColor: _barrierColor,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.all(18),
        decoration: paperDecoration(
          color: AppColors.cream,
          radius: AppDims.radiusSheet,
        ),
        child: SingleChildScrollView(primary: false, child: builder(context)),
      ),
    ),
  );
}

/// 确认框；[danger] 为真时确认按钮用朱红描边。确认时返回 true。
Future<bool> showConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = '取消',
  bool danger = false,
}) async {
  final ok = await showPaperDialog<bool>(
    context,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: AppText.title),
        const SizedBox(height: 8),
        Text(message, style: AppText.body, textAlign: TextAlign.center),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: cancelLabel,
                kind: ButtonKind.secondary,
                onTap: () => Navigator.of(context).pop(false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppButton(
                label: confirmLabel,
                kind: danger ? ButtonKind.danger : ButtonKind.primary,
                onTap: () => Navigator.of(context).pop(true),
              ),
            ),
          ],
        ),
      ],
    ),
  );
  return ok ?? false;
}
