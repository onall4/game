import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game/app.dart';
import 'package:game/core/app_services.dart';
import 'package:game/core/data/repositories/settings_repository.dart';
import 'package:game/core/sound/sound_effects.dart';
import 'package:game/core/storage/key_value_store.dart';
import 'package:game/ui/widgets/paper.dart';

/// 记录播放了哪些音效，代替真实的音频播放。
class _Recorder implements SoundPlayer {
  final played = <String>[];
  Map<String, int>? preloaded;

  List<String> get names => [
    for (final p in played) p.split('/').last.replaceAll('.wav', ''),
  ];

  @override
  Future<void> preload(Map<String, int> voices) async => preloaded = voices;

  @override
  void play(String asset) => played.add(asset);
}

Future<(AppServices, _Recorder)> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final recorder = _Recorder();
  final services = await AppServices.fromStore(
    MemoryStore(),
    soundPlayer: recorder,
  );
  await tester.pumpWidget(ShiquApp(services: services));
  await tester.pumpAndSettle();
  return (services, recorder);
}

void main() {
  test('每个音效都有对应的 WAV 文件，并已打包进应用', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final asset in SoundEffects.allVoices.keys) {
      final data = await rootBundle.load('assets/$asset');
      final bytes = data.buffer.asUint8List();
      String tag(int at) => String.fromCharCodes(bytes.sublist(at, at + 4));
      expect(tag(0), 'RIFF', reason: asset);
      expect(tag(8), 'WAVE', reason: asset);
      final header = ByteData.sublistView(bytes);
      expect(header.getUint16(20, Endian.little), 1, reason: '$asset 应为 PCM');
      expect(bytes.length, greaterThan(1000), reason: '$asset 不应为空');
    }
  });

  group('SoundEffects', () {
    test('受「音效」开关控制，开关状态会保存', () async {
      final store = MemoryStore();
      final settings = SettingsRepository(store);
      final recorder = _Recorder();
      final sound = SoundEffects(settings, recorder);

      expect(settings.sound, isTrue, reason: '默认开启');
      sound.play(Sfx.pop);
      expect(recorder.names, ['pop']);

      await settings.setSound(false);
      sound
        ..play(Sfx.pop)
        ..note(3);
      expect(recorder.names, ['pop'], reason: '关闭后不再出声');
      expect(SettingsRepository(store).sound, isFalse, reason: '重新打开应用仍是关闭');
      expect(SettingsRepository(store).haptics, isTrue, reason: '不影响触感设置');
    });

    test('音阶超过一个八度后循环；预加载全部音效', () async {
      final recorder = _Recorder();
      final sound = SoundEffects(SettingsRepository(MemoryStore()), recorder);
      for (var i = 0; i < 10; i++) {
        sound.note(i);
      }
      expect(recorder.names, [
        for (var i = 0; i < 10; i++) 'note${i % SoundEffects.noteCount}',
      ]);

      await sound.preload();
      expect(recorder.preloaded, SoundEffects.allVoices);
      expect(recorder.preloaded!.length, Sfx.values.length + 8);
    });
  });

  testWidgets('舒尔特：点错“咚”，点对音阶上行，首次通关播放新纪录音效', (tester) async {
    final (_, recorder) = await _pumpApp(tester);
    await tester.scrollUntilVisible(
      find.text('舒尔特方格'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('舒尔特方格'));
    await tester.pumpAndSettle();
    expect(recorder.names, ['tap'], reason: '打开游戏时轻点一声');
    recorder.played.clear();

    Finder number(int n) => find.descendant(
      of: find.byKey(const ValueKey('schulte-board')),
      matching: find.text('$n'),
    );
    await tester.tap(number(9));
    await tester.pump(const Duration(milliseconds: 300));
    expect(recorder.names, ['error']);
    recorder.played.clear();

    for (var n = 1; n <= 9; n++) {
      await tester.tap(number(n));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('下滑收起'), findsOneWidget);
    expect(recorder.names, [
      for (var n = 0; n < 9; n++) 'note${n % 8}',
      'record',
    ]);
  });

  testWidgets('设置页：可以关掉音效；重新打开时放一声提示', (tester) async {
    final (services, recorder) = await _pumpApp(tester);
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();

    Finder soundSwitch() => find.descendant(
      of: find.ancestor(of: find.text('音效'), matching: find.byType(Row)).first,
      matching: find.byType(InkSwitch),
    );
    expect(tester.widget<InkSwitch>(soundSwitch()).value, isTrue);

    await tester.tap(soundSwitch());
    await tester.pumpAndSettle();
    expect(services.settings.sound, isFalse);
    expect(recorder.played, isEmpty);

    await tester.tap(soundSwitch());
    await tester.pumpAndSettle();
    expect(services.settings.sound, isTrue);
    expect(recorder.names, ['pop']);
  });
}
