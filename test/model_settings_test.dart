import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/reading.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

void main() {
  final settings = find.byTooltip('模型设置');
  final modelField = find.byKey(const ValueKey('folio-model-id'));
  final remove = find.byKey(const ValueKey('remove-model-config'));
  final endpoint = find.byKey(const ValueKey('folio-endpoint'));
  final keyField = find.byKey(const ValueKey('folio-api-key'));

  Future<void> tap(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      final vertical = find.descendant(
        of: find.byType(ListView),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      await tester.scrollUntilVisible(target, 180, scrollable: vertical);
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<List<String?>> showSettings(
    WidgetTester tester, {
    String address = ReadingConfig.deepSeekEndpoint,
    String model = ReadingConfig.deepSeekModel,
    bool failSave = false,
    bool freshCast = false,
    void Function(String)? onRegister,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final writes = <String?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(localStorage, (call) async {
      switch (call.method) {
        case 'openModelRegistration':
          onRegister!(call.arguments as String);
          return null;
        case 'loadConfig':
          return ReadingConfig(
            address,
            model,
            'sample-key',
            automatic: false,
          ).encode();
        case 'saveConfig':
          if (failSave) throw PlatformException(code: 'cannot-save');
          writes.add(call.arguments as String?);
          return null;
        default:
          fail('设置页不应改动卦案');
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(localStorage, null));
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingPage(
          autoRead: freshCast,
          chart: buildChart(
            [7, 8, 6, 9, 7, 8],
            question: '本周能收到文书吗？',
            timestamp: '2026-12-08T10:00:00+08:00',
          ),
          request: (_, _) async => fail('设置时不应发起网络请求'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, settings);
    return writes;
  }

  testWidgets('启用新卦自动解读不发送已经打开的卦案', (tester) async {
    final writes = await showSettings(tester, freshCast: true);
    await tap(tester, find.byKey(const ValueKey('automatic-reading')));
    await tap(tester, find.text('保存'));
    expect(ReadingConfig.decode(writes.single!).automatic, isTrue);
    await tap(tester, find.byKey(const ValueKey('folio-tab-0')));
    await tap(tester, find.byKey(const ValueKey('folio-tab-1')));
    expect(find.text('开始批读'), findsOneWidget);
  });

  testWidgets('手工添加的模型可选为当前模型并与原模型一同保存', (tester) async {
    final writes = await showSettings(tester);
    await tap(tester, find.text('添加模型'));
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'new-model',
    );
    await tester.pump();
    await tap(tester, find.text('添加'));
    expect(tester.widget<TextField>(modelField).controller!.text, 'new-model');
    await tap(tester, find.text('保存'));
    final saved = ReadingConfig.decode(writes.single!);
    expect(saved.model, 'new-model');
    expect(
      saved.models,
      containsAll([ReadingConfig.deepSeekModel, 'new-model']),
    );
  });

  testWidgets('批读中点设置边缘可进入，连点不叠页，不切到经文或重发请求', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final messenger = tester.binding.defaultBinaryMessenger;
    final config = ReadingConfig(
      ReadingConfig.deepSeekEndpoint,
      ReadingConfig.deepSeekModel,
      'test-key',
      automatic: true,
    );
    messenger.setMockMethodCallHandler(localStorage, (call) async {
      expect(call.method, 'loadConfig');
      return config.encode();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(localStorage, null));
    final pending = Completer<ReadingAnswer>();
    var requests = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingPage(
          chart: buildChart(
            [7, 8, 6, 9, 7, 8],
            question: '文书何时到？',
            timestamp: '2026-12-08T10:00:00+08:00',
          ),
          request: (_, _) {
            requests++;
            return pending.future;
          },
        ),
      ),
    );
    await tester.pump();
    expect(requests, 1);
    final button = tester.getRect(
      find.byKey(const ValueKey('folio-model-settings')),
    );
    final tab = tester.getRect(find.byKey(const ValueKey('folio-tab-2')));
    expect(button.width, inInclusiveRange(60, 92));
    expect(button.height, greaterThanOrEqualTo(48));
    expect(tab.top - button.bottom, greaterThanOrEqualTo(6));
    final edge = button.bottomRight - const Offset(6, 6);
    await tester.tapAt(edge);
    await tester.tapAt(edge);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.textContaining('当前批读继续使用原设置'), findsOneWidget);
    expect(find.textContaining('思考已关闭'), findsOneWidget);
    pending.completeError(const FormatException('模拟中断'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('返回'));
    await tester.pumpAndSettle();
    expect(find.text('模拟中断'), findsOneWidget);
    expect(requests, 1);
  });

  testWidgets('官方服务和自定义 API 隔离密钥，基础地址自动补全', (tester) async {
    final writes = await showSettings(tester);
    expect(find.text('DeepSeek'), findsOneWidget);
    await tap(tester, find.text('自定义 API'));
    expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
    await tester.enterText(endpoint, 'https://example.invalid/v1/');
    await tester.enterText(modelField, 'custom-model');
    await tap(tester, find.text('保存'));
    expect(writes, isEmpty);
    await tester.enterText(keyField, 'test-draft');
    await tester.enterText(endpoint, 'https://other.invalid/v1');
    expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
    await tap(tester, find.text('官方服务'));
    await tap(tester, find.text('自定义 API'));
    expect(
      tester.widget<TextField>(modelField).controller!.text,
      'custom-model',
    );
    await tester.enterText(keyField, 'new-test-key');
    await tap(tester, find.text('保存'));
    final saved = ReadingConfig.decode(writes.single!);
    expect(
      saved.endpoint.toString(),
      'https://other.invalid/v1/chat/completions',
    );
    expect(saved.automatic, isFalse);
    expect(saved.key, 'new-test-key');
    expect(saved.model, 'custom-model');
  });

  testWidgets('粘贴完整接口识别协议，选协议后使用新路径', (tester) async {
    final writes = await showSettings(
      tester,
      address: 'https://test.invalid/v1/messages',
      model: 'custom-model',
    );
    await tester.enterText(endpoint, 'https://other.invalid/api/responses');
    await tester.pumpAndSettle();
    await tap(tester, find.text('OpenAI Responses'));
    await tap(tester, find.text('Anthropic Messages'));
    await tester.enterText(keyField, 'test-new');
    await tap(tester, find.text('保存'));
    expect(
      ReadingConfig.decode(writes.single!).endpoint.toString(),
      'https://other.invalid/api/messages',
    );
  });

  testWidgets('按名称或域名搜索全部厂商，注册只打开邀请页，不提交配置', (tester) async {
    String? link;
    final writes = await showSettings(tester, onRegister: (url) => link = url);
    expect(link, isNull);
    await tap(tester, find.text('注册阿里免费模型'));
    const invite = String.fromEnvironment('ANT_INVITE');
    expect(
      link,
      invite.isEmpty
          ? 'https://maas.antdigital.com/'
          : 'https://maas.antdigital.com/invite/$invite',
    );
    expect(writes, isEmpty);
    await tap(tester, find.text('DeepSeek'));
    final search = find.byKey(const ValueKey('provider-search'));
    await tester.enterText(search, 'NViDia');
    await tester.pumpAndSettle();
    expect(find.text('NVIDIA NIM'), findsOneWidget);
    await tester.enterText(search, 'maas-api.antdigital.com');
    await tester.pumpAndSettle();
    await tap(tester, find.text('蚂蚁数科 MaaS'));
    expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
    await tester.enterText(keyField, 'mock-credential');
    await tap(tester, find.text('保存'));
    final config = ReadingConfig.decode(writes.single!);
    expect(
      config.endpoint.toString(),
      'https://maas-api.antdigital.com/v1/chat/completions',
    );
    expect(config.automatic, isFalse);
    expect(config.model, 'qwen3.6-plus');
  });

  testWidgets('官方列表切换服务不会沿用已保存密钥', (tester) async {
    final writes = await showSettings(tester);
    await tap(tester, find.text('DeepSeek'));
    await tap(tester, find.text('国际厂商'));
    await tap(tester, find.text('OpenAI'));
    expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
    await tester.enterText(modelField, 'demo');
    await tester.enterText(keyField, 'new-test-only');
    await tap(tester, find.text('保存'));
    final saved = ReadingConfig.decode(writes.single!);
    expect(saved.endpoint.toString(), 'https://api.openai.com/v1/responses');
    expect(saved.key, 'new-test-only');
    expect(saved.automatic, isFalse);
  });

  testWidgets('添加一个新配置，原服务不覆盖，可切回且旧密钥不回填', (tester) async {
    final writes = await showSettings(tester);
    await tap(tester, find.byTooltip('管理配置'));
    await tap(tester, find.text('添加配置'));
    await tap(tester, find.text('自定义 API'));
    await tester.enterText(endpoint, 'https://other.invalid/v1');
    await tester.enterText(keyField, 'new-test-only');
    await tester.enterText(modelField, 'demo');
    await tap(tester, find.text('保存'));
    await tap(tester, settings);
    await tap(tester, find.byTooltip('管理配置'));
    await tap(tester, find.text('DeepSeek'));
    expect(keyField, findsNothing);
    await tap(tester, find.text('保存并启用'));
    expect(ReadingConfig.decode(writes.last!).key, 'sample-key');
  });

  test('旧配置保留接口，升级后默认关闭自动批读', () {
    for (final flag in ['', ',true', ',false']) {
      final c = ReadingConfig.decode(
        '["https://example.invalid/v1/messages","demo","mock"$flag]',
      );
      expect(c.automatic, isFalse);
      expect(c.endpoint.host, 'example.invalid');
    }
  });

  test('拒绝 URL 凭据、查询串、片段和非 HTTPS 地址', () {
    for (final url in [
      'http://example.invalid/v1',
      'https://a:b@example.invalid/v1',
      'https://example.invalid/v1?key=test',
      'https://example.invalid/v1#part',
    ]) {
      expect(
        () => ModelProtocol.chat.resolve(url, 'demo'),
        throwsFormatException,
      );
    }
  });

  testWidgets('密钥更换可以取消，未保存返回会询问，原密钥从不填进输入框', (tester) async {
    final writes = await showSettings(
      tester,
      address: ReadingConfig.deepSeekEndpoint,
      model: ReadingConfig.deepSeekModel,
    );
    expect(keyField, findsNothing);
    await tap(tester, find.text('更换'));
    expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
    await tester.enterText(keyField, 'new-test-only');
    await tester.pumpAndSettle();
    await tap(tester, find.text('返回'));
    await tap(tester, find.text('继续编辑'));
    expect(
      tester.widget<TextField>(keyField).controller!.text,
      'new-test-only',
    );
    await tap(tester, find.text('取消'));
    expect(keyField, findsNothing);
    await tap(tester, find.byKey(const ValueKey('automatic-reading')));
    await tap(tester, find.text('返回'));
    await tap(tester, find.text('放弃更改'));
    expect(writes, isEmpty);
    expect(settings, findsOneWidget);
  });

  testWidgets('移除须二次确认，取消保留配置，确认后下次进入不再回显', (tester) async {
    final writes = await showSettings(
      tester,
      address: 'https://example.invalid/v1/messages',
    );
    await tap(tester, remove);
    await tap(tester, find.text('取消'));
    expect(writes, isEmpty);
    await tap(tester, remove);
    await tap(tester, find.text('确认移除'));
    expect(writes, [null]);
    await tap(tester, settings);
    expect(find.text('DeepSeek'), findsOneWidget);
    expect(tester.widget<TextField>(keyField).controller?.text, isEmpty);
    expect(remove, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('存储失败时保留配置并可重试', (tester) async {
    final writes = await showSettings(tester, failSave: true);
    await tap(tester, remove);
    await tap(tester, find.text('确认移除'));
    expect(writes, isEmpty);
    expect(find.text('无法移除本机配置，请重试'), findsOneWidget);
    expect(tester.widget<TextButton>(remove).onPressed, isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
