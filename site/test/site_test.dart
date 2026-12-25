import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:tradingchart_site/gallery.dart';
import 'package:tradingchart_site/samples.dart';
import 'package:tradingchart_site/samples/rsi_without_chart.dart';
import 'package:tradingchart_site/samples/sample_data.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  Future<void> show(WidgetTester t, Widget home) async {
    await t.pumpWidget(MaterialApp(home: home));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 600));
    }
    expect(find.byType(TradingChart), findsWidgets);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  for (final MapEntry(key: name, value: sample) in samples.entries) {
    testWidgets('$name runs', (t) async {
      t.view.physicalSize = const Size(1200, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await show(t, sample);
    });
  }

  test('samples.dart has every sample', () {
    final files = Directory('lib/samples')
        .listSync()
        .map((f) => f.uri.pathSegments.last.replaceFirst('.dart', ''))
        .where(
          (name) => !name.startsWith('sample_') && name != 'rsi_without_chart',
        );
    expect(samples.keys, unorderedEquals(files));
  });

  test('an RSI without a chart', () {
    expect(lastRsi(sampleBars()), inInclusiveRange(1, 99));
    expect(lastRsi(sampleBars(count: 5)), isNaN);
  });

  testWidgets('every picture draws', (t) async {
    for (final e in indicatorCatalog) {
      await show(t, Picture(key: UniqueKey(), indicator: e.id));
    }
    for (final family in toolFamilies) {
      for (final tool in family.tools) {
        await show(t, Picture(key: UniqueKey(), tool: tool));
      }
    }
    for (final type in ChartType.values) {
      await show(t, Picture(key: UniqueKey(), type: type.name));
    }
  });

  /// For `tool/build.dart` and `tool/shots.mjs`, which cannot use Flutter.
  test('write the lists', () {
    File('build/lists.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        jsonEncode({
          'samples': samples.keys.toList(),
          'types': [for (final t in ChartType.values) t.name],
          'tools': [
            for (final f in toolFamilies)
              {
                'family': f.name,
                'tools': {for (final t in f.tools) t: toolName(t)},
              },
          ],
          'indicators': [
            for (final e in indicatorCatalog)
              {
                'id': e.id,
                'name': e.name,
                'category': e.category,
                'class': '${e.create().runtimeType}',
                'settings': {
                  for (final MapEntry(:key, :value)
                      in e.create().toJson().entries)
                    if (key != 'type' && value is num && !_look.hasMatch(key))
                      key: value,
                },
              },
          ],
        }),
      );
  });
}

final _look = RegExp(r'(color|width)$', caseSensitive: false);
