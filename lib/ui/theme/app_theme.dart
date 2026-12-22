import 'package:flutter/material.dart';

/// 设计令牌：「谜题小册」——纸、墨，和一枚朱红印章（与微信小游戏版一致）。
///
/// 朱红 [seal] 是唯一的强调色，只留给「当前」「完成」「新纪录」这类需要一眼看到的东西。
abstract final class AppColors {
  /// 页面底色（纸）
  static const cream = Color(0xFFF3EEE4);

  /// 凹下去的纸：空位、槽、未选中
  static const creamDeep = Color(0xFFE7DFCF);

  /// 浮起来的纸：可点的面
  static const paper = Color(0xFFFBF8F2);
  static const ink = Color(0xFF1F1C19);
  static const inkSoft = Color(0xFF6B645B);
  static const inkFaint = Color(0xFFB4AB9D);

  /// 分隔线
  static const rule = Color(0xFFD6CDBC);
  static const seal = Color(0xFFC23B22);

  // 棋盘功能色：降了饱和度的印刷油墨，只在棋盘里区分状态，不给按钮或页面上色
  static const mint = Color(0xFF8DBFA3);
  static const lemon = Color(0xFFE5B53A);
  static const coral = Color(0xFFD9734E);
  static const sky = Color(0xFF7FA9C9);

  /// 深色棋盘
  static const board = Color(0xFF28241F);
  static const boardCell = Color(0xFF38332C);

  /// 深色棋盘上的未激活描边与图形
  static const boardEdge = Color(0xFF524A40);
  static const boardMute = Color(0xFF7D7366);

  /// 色区底色：皇冠的色区、数方的矩形共用；彼此要分得清，又不抢棋子的戏。
  static const tints = [
    Color(0xFFF1DC9C),
    Color(0xFFBFD8C4),
    Color(0xFFBCD2E3),
    Color(0xFFD3CBE3),
    Color(0xFFEBC6CC),
    Color(0xFFEDC1A9),
    Color(0xFFD2DDA9),
    Color(0xFFB9D9D6),
    Color(0xFFEED2A8),
    Color(0xFFDCC5DE),
  ];
}

abstract final class AppMeta {
  static const name = '拾趣谜盒';
  static const version = String.fromEnvironment(
    'FLUTTER_BUILD_NAME',
    defaultValue: '0.1.0',
  );
}

abstract final class AppDims {
  static const border = 1.5;
  static const radius = 10.0;
  static const radiusSm = 8.0;
  static const radiusSheet = 14.0;
}

abstract final class AppTheme {
  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: AppColors.ink,
      onPrimary: AppColors.paper,
      secondary: AppColors.seal,
      error: AppColors.seal,
      surface: AppColors.cream,
      onSurface: AppColors.ink,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.cream,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
      ),
    );
  }
}

/// 常用文字样式。标题用宋体，正文与标签用常规体；粗体只给标题和数字。
abstract final class AppText {
  static const _tabular = [FontFeature.tabularFigures()];

  /// 宋体的基础样式。字库是子集，只含界面里用到的字（见 tool/subset_font.py）。
  static const serif = TextStyle(
    fontFamily: 'ShiquSerif',
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
    height: 1.2,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static final display = serif.copyWith(fontSize: 28);
  static final title = serif.copyWith(fontSize: 20);
  static const subtitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.ink,
  );
  static const body = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.inkSoft,
    height: 1.5,
  );
  static const caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.inkSoft,
  );
  static const number = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
    fontFeatures: _tabular,
  );
}
