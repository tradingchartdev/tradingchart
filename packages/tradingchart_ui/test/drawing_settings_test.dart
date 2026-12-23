import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'drawing_helpers.dart';
import 'helpers.dart';

void main() {
  late TradingChartController c;
  setUp(() => c = TradingChartController()..setBars(sampleBars(300)));

  Drawing a() => c.drawings.value.byId('a')!;

  /// Shows the chart with one [type] drawing and opens its settings.
  Future<void> open(WidgetTester tester, String type,
      {Size size = wide, DrawingSettingsTab? tab}) async {
    c.setDrawings(DrawingSet([sample(c, type)]));
    late BuildContext page;
    await pumpUi(tester, Builder(builder: (context) {
      page = context;
      return TradingChart(controller: c);
    }), size: size);
    showDrawingSettings(page, controller: c, id: 'a', tab: tab);
    await tester.pumpAndSettle();
  }

  Finder field(String label) =>
      find.byWidgetPredicate((w) => w is UiTextField && w.label == label);
  Future<void> type(WidgetTester tester, String label, String text) async {
    await tester.enterText(
        find.descendant(
            of: field(label).first, matching: find.byType(EditableText)),
        text);
    await tester.pump();
  }

  testWidgets('changes show at once; OK is one undo step', (tester) async {
    await open(tester, 'trendLine');
    await tester.tap(button('Dashed'));
    await tester.pump();
    expect(a().style.dash, LineDash.dashed);
    await tester.tap(find.byWidgetPredicate(
        (w) => w is UiToggle && w.label == 'Extend the end'));
    await tester.pump();
    expect(a().style.extendEnd, isTrue);
    expect(c.canUndo, isFalse);
    await tester.tap(button('OK'));
    await tester.pumpAndSettle();
    expect(a().style.dash, LineDash.dashed);
    c.undo();
    expect((a().style.dash, a().style.extendEnd), (LineDash.solid, false));
    expect(c.canUndo, isFalse);
  });

  for (final (name, close) in <(String, Future<void> Function(WidgetTester))>[
    ('Cancel', (t) => t.tap(button('Cancel'))),
    ('the close button', (t) => t.tap(button('Close'))),
    ('Esc', (t) => t.sendKeyEvent(LogicalKeyboardKey.escape)),
    ('the barrier', (t) => t.tapAt(const Offset(3, 3))),
    ('back', (t) => t.binding.handlePopRoute()),
  ]) {
    testWidgets('$name puts everything back', (tester) async {
      await open(tester, 'trendLine');
      final before = c.drawings.value;
      await tester.tap(button('Dotted'));
      await tester.pump();
      expect(c.drawings.value, isNot(same(before)));
      await close(tester);
      await tester.pumpAndSettle();
      expect(find.byType(UiPanelBody), findsNothing);
      expect(c.drawings.value, same(before));
      expect(c.canUndo, isFalse);
    });
  }

  testWidgets('another symbol closes it and stays untouched', (tester) async {
    await open(tester, 'trendLine');
    await tester.tap(button('Dotted'));
    await tester.tap(button('Line colour'));
    await tester.pumpAndSettle();
    final next = DrawingSet([sample(c, 'trendLine')]); // same id
    c.setDrawings(next);
    await tester.pumpAndSettle();
    expect(find.byType(UiPanelBody), findsNothing);
    expect(c.drawings.value, same(next));
    expect(c.canUndo, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('levels', (tester) async {
    await open(tester, 'fibRetracement', tab: DrawingSettingsTab.levels);
    List<Object?> rows() => a().props['levels']! as List<Object?>;
    final n = rows().length;
    await type(tester, 'Level 2', '0.3');
    expect((rows()[1]! as List)[0], 0.3);
    await type(tester, 'Level 2', 'abc');
    expect((rows()[1]! as List)[0], 0.3);
    await tester.tap(button('Hide level 2'));
    await tester.pump();
    expect((rows()[1]! as List)[2], isFalse);
    await tester.tap(button('Delete level 1'));
    await tester.pump();
    expect(rows().length, n - 1);
    for (var i = n - 1; i < 35; i++) {
      if (tester.widget<UiButton>(button('Add level')).onTap == null) break;
      await tester.ensureVisible(button('Add level'));
      await tester.tap(button('Add level'));
      await tester.pump();
    }
    expect(rows().length, 30);
    expect(levelsProp(a(), const []), isNotEmpty);
  });

  testWidgets('coordinates', (tester) async {
    await open(tester, 'trendLine', tab: DrawingSettingsTab.coordinates);
    await type(tester, 'Price 1', '123.5');
    expect(a().anchors[0].price, 123.5);
    await type(tester, 'Price 1', '1e999');
    await type(tester, 'Price 1', '12x');
    expect(a().anchors[0].price, 123.5);
    await type(tester, 'Time 2', '2026-12-01 02:30');
    expect(a().anchors[1].time,
        DateTime.utc(2026, 12, 1, 2, 30).millisecondsSinceEpoch);
    await type(tester, 'Time 2', '2026-13-45');
    expect(a().anchors[1].time,
        DateTime.utc(2026, 12, 1, 2, 30).millisecondsSinceEpoch);
  });

  testWidgets('visibility', (tester) async {
    await open(tester, 'trendLine', tab: DrawingSettingsTab.visibility);
    Finder toggle(String l) =>
        find.byWidgetPredicate((w) => w is UiToggle && w.label == l);
    await tester.tap(toggle('All timeframes'));
    await tester.pump();
    expect(a().visibleOn.length, 6);
    for (final u in ['Seconds', 'Minutes', 'Days', 'Weeks', 'Months']) {
      await tester.tap(toggle(u));
      await tester.pump();
    }
    await type(tester, 'Hours to', '4');
    expect(a().visibleOn.single.toJson(), {'unit': 'h', 'from': 1, 'to': 4});
    await type(tester, 'Hours from', '9'); // over "to"
    expect(a().visibleOn.single.from, 1);
    await tester.tap(toggle('Hours')); // the last one stays on
    await tester.pump();
    expect(a().visibleOn, hasLength(1));
    await tester.tap(toggle('All timeframes'));
    await tester.pump();
    expect(a().visibleOn, isEmpty);
  });

  testWidgets('text: typed text shows, Delete edits the text only',
      (tester) async {
    await open(tester, 'text', tab: DrawingSettingsTab.text);
    final edit = tester.state<EditableTextState>(find.byType(EditableText));
    expect(edit.textEditingValue.selection.textInside('Text'), 'Text');
    await type(tester, 'Text', 'Hello');
    expect(a().props['text'], 'Hello');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pump();
    expect(c.drawings.value.byId('a'), isNotNull);
  });

  testWidgets('options: account, switches, icon', (tester) async {
    await open(tester, 'longPosition', tab: DrawingSettingsTab.options);
    await type(tester, 'Account size', '5000');
    await type(tester, 'Risk (%)', '-3');
    expect((a().props['account'], a().props['risk']), (5000, 0));
    await open(tester, 'fibArcs', tab: DrawingSettingsTab.options);
    await tester.tap(find.byType(UiToggle));
    expect(a().props['fullCircles'], isTrue);
    await open(tester, 'trendLine', tab: DrawingSettingsTab.options);
    expect(find.text('Always show price, pips and bars'), findsOneWidget);
    await tester.tap(find.byType(UiToggle));
    expect(a().props['info'], isTrue);
    await open(tester, 'icon', tab: DrawingSettingsTab.options);
    await tester.tap(button('heart'));
    expect(a().props['name'], 'heart');
  });

  for (final (name, size) in [
    ('wide', wide),
    ('phone', const Size(320, 560))
  ]) {
    testWidgets('every tool, every tab, $name', (tester) async {
      for (final t in c.drawingTools.types) {
        await open(tester, t, size: size);
        final tabs = tester.widget<UiTabs>(find.byType(UiTabs));
        for (var i = 0; i < tabs.labels.length; i++) {
          tester.widget<UiTabs>(find.byType(UiTabs)).onChanged(i);
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$t tab $i');
        }
      }
    });
  }

  for (final (tool, tab) in [
    ('trendLine', DrawingSettingsTab.style),
    ('fibRetracement', DrawingSettingsTab.levels),
    ('text', DrawingSettingsTab.text),
    ('trendLine', DrawingSettingsTab.visibility),
  ]) {
    for (final (name, size) in [('wide', wide), ('phone', phone)]) {
      testWidgets('golden: $tool ${tab.name} $name', (tester) async {
        await open(tester, tool, size: size, tab: tab);
        if (tab == DrawingSettingsTab.visibility) {
          await tester.tap(find.byType(UiToggle).first);
          await tester.pumpAndSettle();
        }
        await tester.pump(const Duration(milliseconds: 300));
        await expectLater(
            find.byType(WidgetsApp),
            matchesGoldenFile(
                'goldens/settings_${tool}_${tab.name}_$name.png'));
      });
    }
  }
}
