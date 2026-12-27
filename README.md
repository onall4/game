# 拾趣谜盒 · 小游戏合集

基于 Flutter 的移动端小游戏合集，同时支持 iOS 与 Android（附带 Web 预览）。
目前收录 9 款游戏，数据保存在本地，并已为后续接入服务器预留接口。

| 游戏 | 类型 | 玩法 | 成绩指标 |
| --- | --- | --- | --- |
| 回路 | 益智 | 旋转导线，让电路全部通电（随机生成，唯一解） | 用时 |
| 密码锁 | 解密 | 根据“位置对 / 数字对”线索推理密码 | 尝试次数 |
| 翻翻乐 | 休闲 | 记忆翻牌，找出所有配对 | 步数 |
| 舒尔特方格 | 专注 | 按顺序点出打乱的数字（含倒序、洗牌模式），点错加 1 秒 | 用时（0.01 秒） |
| 一笔画 | 益智 | 拖动手指一笔走遍所有格子（随机障碍，必有解） | 用时 |
| 24点 | 计算 | 四个数字加减乘除算出 24，一局多题 | 总用时 |
| 皇冠 | 解密 | 每行、每列、每个彩色区域各放一顶皇冠，彼此八方向不相邻（唯一解） | 用时 |
| 数方 | 计算 | 按数字面积把棋盘分割成互不重叠的矩形（唯一解） | 用时 |
| 电灯 | 休闲 | 点击格子翻转自身与十字相邻格，点亮全部电灯 | 步数 |

每款游戏有 5–7 个难度，支持规则说明、计时、最佳纪录、新纪录提示、音效与触感反馈（音效和触感都可在设置里关闭）。

每局都有一个种子（如 `#1K7Q2XM`，显示在左上角）：同一游戏、同一难度下，种子相同开局就相同，
可以把种子发给朋友比成绩。点种子可复制或输入种子；输入种子开始的对局不计入纪录。

## 使用方法

| 设备 | 方式 |
| --- | --- |
| 安卓手机 | 下载安装 APK：[GitHub Releases](https://github.com/onall4/game/releases/latest) |
| iPhone / iPad / 电脑等 | 浏览器打开 <https://game-9zp.pages.dev/> |

**安卓安装**（需要 Android 7.0 或更高版本）

1. 在上面的 Releases 页面下载 `.apk` 文件。
2. 在手机上点开它；如果提示“禁止安装未知来源应用”，按提示允许当前浏览器或文件管理器安装，再继续。
3. 更新时直接安装新版 APK 覆盖即可，存档会保留；不要先卸载，卸载会清空存档。

**网页版**

- 打开网址就能玩，无需安装。
- iPhone / iPad 可在 Safari 中点“分享 → 添加到主屏幕”，之后像应用一样全屏打开。
- 存档保存在当前浏览器里，清除网站数据会丢失；不同设备、网页版与安卓版之间的存档不互通。

## 运行

```bash
flutter pub get
flutter run                 # 连接手机或模拟器
flutter test                # 单元测试 + 组件测试
```

Web 预览（绑定 127.0.0.1）：

```bash
flutter build web --no-web-resources-cdn
python -m http.server 8600 --bind 127.0.0.1 --directory build/web
```

> 如果本机设置了 `HTTP_PROXY`，`flutter test` 可能因为本地回环请求被代理而失败，
> 运行前设置 `NO_PROXY=127.0.0.1,localhost` 即可。

## 打包 APK

```bash
flutter build apk --release --target-platform android-arm,android-arm64
```

生成 `build/app/outputs/flutter-apk/app-release.apk`。目前用本机的调试密钥（`~/.android/debug.keystore`）签名，
换电脑打包要带上同一个密钥，否则新包无法覆盖安装旧版。

## 更新到 Android 手机（保留存档）

用 `flutter run --release`，或把 `build/app/outputs/flutter-apk/app-release.apk` 发到手机上点开安装，都是覆盖更新、存档保留。
不要用 `flutter install`：它会先卸载旧版本，存档会被清空。

## 目录结构

```
lib/
├── main.dart / app.dart          启动、主题、依赖注入（AppScope）
├── core/
│   ├── app_services.dart         依赖容器：存储、仓库、同步、触感、音效
│   ├── sound/                    音效列表（Sfx）、开关控制与 audioplayers 播放
│   ├── storage/                  KeyValueStore 抽象 + shared_preferences 实现 + 数据迁移
│   └── data/
│       ├── models/               PlayerProfile / GameResult / GameRecord / ScoreKind
│       ├── repositories/         记录、玩家、设置仓库（接口 + 本地实现）
│       └── sync/                 待同步队列(outbox)、RemoteGameApi 接口、SyncService
├── games/
│   ├── game_definition.dart      游戏元数据、模式、结算数据
│   ├── game_registry.dart        游戏注册表（首页按此展示）
│   ├── game_clock.dart           计时器（切后台自动暂停）
│   ├── seed.dart                 种子码、跨平台一致的随机数（SeededRandom）与洗牌
│   └── circuit/ codebreaker/ memory/ schulte/ onestroke/ twentyfour/
│                                 每个游戏：*_logic.dart（纯逻辑）+ *_page.dart（界面）
└── ui/                           首页、游戏外壳、结算页、设置页、主题与通用组件
assets/sounds/                    音效文件（由 tool/gen_sounds.dart 合成）
assets/fonts/                     标题宋体（思源宋体子集，OFL 授权；标题等宋体文字有新字时用 tool/subset_font.py 重新生成）
tool/gen_sounds.dart              合成全部音效：dart run tool/gen_sounds.dart
tool/make_icons.py                由 tool/brand/avatar.png 生成各平台应用图标
```

## 新增一个小游戏

1. 在 `lib/games/<name>/` 下编写纯 Dart 逻辑（便于测试）和界面组件；
   界面在一局结束时调用 `session.onFinish(GameFinish(...))`；
   开新局时用 `session.createRandom()` 生成开局（洗牌用 `shuffleWith`），种子才能复现同一局；
   操作时用 `AppScope.of(context).sound.play(Sfx.xxx)` 播放音效（通关音效由外壳统一播放）。
2. 在 `lib/games/game_registry.dart` 中追加一个 `GameDefinition`（id、标题、分类、模式、规则、封面）。

外壳会自动处理：难度切换、规则弹窗、重开、种子、成绩记录、结算页和首页统计。

> 改动开局生成规则（算法、`SeededRandom`、图案数量等）会让同一种子对应别的开局，
> 必须把该游戏的 `seedVersion` +1；`test/seed_test.dart` 的固定开局测试会在这时失败作为提醒。

## 接入服务器（预留）

数据流：`游戏结束 → GameResult → 本地 GameRecord（标记 dirty）+ 写入 outbox → SyncService`

- 现在使用 `OfflineSyncService`（不发任何请求）。
- 接入后端时：
  1. 实现 `RemoteGameApi`（`lib/core/data/sync/remote_game_api.dart`，内附建议的 REST 接口）；
  2. 在 `AppServices.fromStore` 中把 `OfflineSyncService` 换成 `RemoteSyncService(api: ...)`。
- `RemoteSyncService` 已实现“先推后拉”：注册匿名玩家 → 上传 outbox（按 `GameResult.id` 幂等）
  → 上传脏记录 → 拉取并合并（计数取大、最佳取优），并有对应测试。
- 玩家首次启动即生成本地 `playerId`，可作为匿名账号，登录后通过 `remoteUserId` 绑定。
- 本地数据结构变更时，在 `StorageMigrator` 中递增版本并添加迁移函数。
