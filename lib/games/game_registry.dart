import '../core/data/models/score_kind.dart';
import 'circuit/circuit_page.dart';
import 'codebreaker/codebreaker_page.dart';
import 'game_definition.dart';
import 'lightsout/lightsout_page.dart';
import 'memory/memory_page.dart';
import 'onestroke/onestroke_page.dart';
import 'queens/queens_page.dart';
import 'schulte/schulte_page.dart';
import 'shikaku/shikaku_page.dart';
import 'twentyfour/twentyfour_page.dart';

/// 所有已上架的小游戏。首页按此顺序展示。
final List<GameDefinition> gameRegistry = [
  GameDefinition(
    id: 'circuit',
    title: '回路',
    tagline: '转导线，接通整块电路',
    category: GameCategory.puzzle,
    scoreKind: ScoreKind.timeMs,
    modes: const [
      // 模式 ID 会作为存储键：5×5/6×6/7×7 沿用最早的 ID，保留历史纪录
      GameMode(id: 'size4', label: '4×4', description: '入门'),
      GameMode(id: 'easy', label: '5×5', description: '简单'),
      GameMode(id: 'normal', label: '6×6', description: '进阶'),
      GameMode(id: 'hard', label: '7×7', description: '困难'),
      GameMode(id: 'size8', label: '8×8', description: '烧脑'),
      GameMode(id: 'size9', label: '9×9', description: '专家'),
      GameMode(id: 'size10', label: '10×10', description: '大师'),
    ],
    rules: const [
      '点格子，导线顺时针转 90°。',
      '从中央的闪电出发，让所有导线首尾相接、全部通电（变黄）就过关。',
      '每局只有一种接法，可以完全靠推理解开。',
      '提示每局 3 次：点一块格子，把它转到正确方向并锁定。用过提示的对局不计最佳。',
    ],
    builder: (context, session) => CircuitGame(session: session),
    coverBuilder: (context) => const CircuitCover(),
  ),
  GameDefinition(
    id: 'codebreaker',
    title: '密码锁',
    tagline: '猜一次，得一条线索',
    category: GameCategory.decode,
    scoreKind: ScoreKind.attempts,
    modes: const [
      // 每档大约难 3~7 倍（按可能的密码组合数计）；easy/normal/hard6 沿用旧 ID
      GameMode(id: 'easy', label: '入门', description: '3 位 · 数字 1–6 · 不重复'),
      GameMode(id: 'lv2', label: '简单', description: '4 位 · 数字 1–6 · 不重复'),
      GameMode(id: 'lv3', label: '普通', description: '4 位 · 数字 1–8 · 不重复'),
      GameMode(id: 'normal', label: '进阶', description: '4 位 · 数字 0–9 · 不重复'),
      GameMode(id: 'lv5', label: '困难', description: '5 位 · 数字 0–9 · 不重复'),
      GameMode(id: 'lv6', label: '专家', description: '6 位 · 数字 0–9 · 不重复'),
      GameMode(id: 'hard6', label: '大师', description: '6 位 · 数字 0–9 · 可重复'),
    ],
    rules: const [
      '猜出隐藏的数字密码，次数不限，越少越好。',
      '点下方的格子选位置，输入数字后点「试开」。',
      '● 位置对：数字对、位置也对的个数。○ 数字对：数字在密码里、但位置不对的个数。',
      '例：密码 1 2 3，猜 1 3 5，得 ● 1、○ 1。线索只给个数，不说是哪一位。',
      '长按数字键可以标成「已排除」。',
    ],
    builder: (context, session) => CodeBreakerGameView(session: session),
    coverBuilder: (context) => const CodeBreakerCover(),
  ),
  GameDefinition(
    id: 'memory',
    title: '翻翻乐',
    tagline: '记住每张牌的位置',
    category: GameCategory.casual,
    scoreKind: ScoreKind.moves,
    modes: const [
      GameMode(id: 'easy', label: '12 张', description: '轻松 · 6 对卡牌'),
      GameMode(id: 'normal', label: '16 张', description: '标准 · 8 对卡牌'),
      GameMode(id: 'm20', label: '20 张', description: '进阶 · 10 对卡牌'),
      GameMode(id: 'm24', label: '24 张', description: '困难 · 12 对卡牌'),
      GameMode(id: 'hard', label: '30 张', description: '挑战 · 15 对卡牌'),
      GameMode(id: 'm36', label: '36 张', description: '大师 · 18 对卡牌'),
    ],
    rules: const ['每次翻两张，相同就留下，不同会自动盖回。', '连续配对算连击。', '全部配完过关，翻牌步数越少越好。'],
    builder: (context, session) => MemoryGameView(session: session),
    coverBuilder: (context) => const MemoryCover(),
  ),
  GameDefinition(
    id: 'schulte',
    title: '舒尔特方格',
    tagline: '从 1 点到最后一个',
    category: GameCategory.focus,
    scoreKind: ScoreKind.preciseTimeMs,
    modes: const [
      GameMode(id: 's3', label: '3×3', description: '入门'),
      GameMode(id: 's4', label: '4×4', description: '简单'),
      GameMode(id: 's5', label: '5×5', description: '标准'),
      GameMode(id: 's6', label: '6×6', description: '进阶'),
      GameMode(id: 's7', label: '7×7', description: '困难'),
      GameMode(id: 'rev', label: '倒序', description: '5×5 · 从 25 点到 1'),
      GameMode(id: 'shuf', label: '洗牌', description: '5×5 · 每点对一个就重新排列'),
    ],
    rules: const [
      '按从小到大的顺序点出所有数字，点错一次加 1 秒。',
      '「倒序」从最大点到 1；「洗牌」每点对一个，整张表重新排列。',
      '练习时盯住中央，用余光找数字。',
    ],
    builder: (context, session) => SchulteGameView(session: session),
    coverBuilder: (context) => const SchulteCover(),
  ),
  GameDefinition(
    id: 'onestroke',
    title: '一笔画',
    tagline: '不抬手，走完所有格子',
    category: GameCategory.puzzle,
    scoreKind: ScoreKind.timeMs,
    modes: const [
      GameMode(id: 'o4', label: '4×4', description: '入门'),
      GameMode(id: 'o5', label: '5×5', description: '简单'),
      GameMode(id: 'o6', label: '6×6', description: '进阶'),
      GameMode(id: 'o7', label: '7×7', description: '困难'),
      GameMode(id: 'o8', label: '8×8', description: '专家'),
      GameMode(id: 'o9', label: '9×9', description: '大师'),
    ],
    rules: const [
      '从圆点出发，拖动手指走遍所有空白格，每格只经过一次；深色格是障碍。',
      '往回拖可以退回；点路径上任意一格，从那里重画。',
      '提示每局 3 次：点一格，显示路线在这格的来去方向。答案可能不止一种，提示按其中固定的一种给出。用过提示的对局不计最佳。',
    ],
    builder: (context, session) => OneStrokeGameView(session: session),
    coverBuilder: (context) => const OneStrokeCover(),
  ),
  GameDefinition(
    id: 'twentyfour',
    title: '24点',
    tagline: '四个数，算出 24',
    category: GameCategory.math,
    scoreKind: ScoreKind.timeMs,
    modes: const [
      GameMode(id: 't1', label: '入门', description: '数字 1–9 · 3 题'),
      GameMode(id: 't2', label: '简单', description: '数字 1–10 · 5 题'),
      GameMode(id: 't3', label: '进阶', description: '数字 1–13 · 5 题'),
      GameMode(id: 't4', label: '困难', description: '数字 1–13 · 5 题 · 解法更少'),
      GameMode(id: 't5', label: '大师', description: '数字 1–13 · 3 题 · 必须用到分数'),
    ],
    rules: const [
      '四个数字各用一次，加减乘除算出 24；中间结果可以是分数。',
      '点数字、点运算符、再点另一个数字，两张合成一张。',
      '可以撤销、重置，也可以看答案，但看过答案的对局不计最佳。',
      '一局有几道题，总用时越短越好。',
    ],
    builder: (context, session) => TwentyFourGameView(session: session),
    coverBuilder: (context) => const TwentyFourCover(),
  ),
  GameDefinition(
    id: 'queens',
    title: '皇冠',
    tagline: '每行每列每色区，各放一顶',
    category: GameCategory.decode,
    scoreKind: ScoreKind.timeMs,
    modes: const [
      GameMode(id: 'q5', label: '5×5', description: '入门'),
      GameMode(id: 'q6', label: '6×6', description: '简单'),
      GameMode(id: 'q7', label: '7×7', description: '进阶'),
      GameMode(id: 'q8', label: '8×8', description: '困难'),
      GameMode(id: 'q9', label: '9×9', description: '大师'),
    ],
    rules: const [
      '每行、每列、每块色区，都恰好放一顶皇冠。',
      '任意两顶皇冠不能挨着，斜角也不行。',
      '单击或拖动标 ×，双击放皇冠，点皇冠取下。',
      '每题唯一解。提示每局 3 次，揭晓并锁定一格；用过提示的对局不计最佳。',
    ],
    builder: (context, session) => QueensGameView(session: session),
    coverBuilder: (context) => const QueensCover(),
  ),
  GameDefinition(
    id: 'shikaku',
    title: '数方',
    tagline: '数字几，矩形就占几格',
    category: GameCategory.math,
    scoreKind: ScoreKind.timeMs,
    modes: const [
      GameMode(id: 'sk5', label: '5×5', description: '入门'),
      GameMode(id: 'sk6', label: '6×6', description: '简单'),
      GameMode(id: 'sk7', label: '7×7', description: '进阶'),
      GameMode(id: 'sk8', label: '8×8', description: '困难'),
      GameMode(id: 'sk9', label: '9×9', description: '专家'),
      GameMode(id: 'sk10', label: '10×10', description: '大师'),
    ],
    rules: const [
      '把棋盘切成矩形，每块恰好含一个数字，面积等于这个数字。',
      '在空白处拖动框出矩形；点已有矩形清除。',
      '每题唯一解。提示每局 3 次，锁定某格所属的矩形；用过提示的对局不计最佳。',
    ],
    builder: (context, session) => ShikakuGameView(session: session),
    coverBuilder: (context) => const ShikakuCover(),
  ),
  GameDefinition(
    id: 'lightsout',
    title: '电灯',
    tagline: '按一下，十字一起翻',
    category: GameCategory.casual,
    scoreKind: ScoreKind.moves,
    modes: const [
      GameMode(id: 'lo3', label: '3×3', description: '入门 · 最少 2–3 步'),
      GameMode(id: 'lo4e', label: '4×4 简', description: '简单 · 最少 3–4 步'),
      GameMode(id: 'lo4', label: '4×4', description: '标准 · 最少 5–7 步'),
      GameMode(id: 'lo5e', label: '5×5 简', description: '进阶 · 最少 5–7 步'),
      GameMode(id: 'lo5', label: '5×5', description: '困难 · 最少 8–12 步'),
      GameMode(id: 'lo6', label: '6×6', description: '大师 · 最少 10–16 步'),
    ],
    rules: const [
      '点一格，它和上下左右四格一起切换亮灭。',
      '全部点亮过关，步数越少越好。',
      '每局都有解。提示每局 3 次，标出最短解法里的一步；用过提示的对局不计最佳。',
    ],
    builder: (context, session) => LightsOutGameView(session: session),
    coverBuilder: (context) => const LightsOutCover(),
  ),
];
