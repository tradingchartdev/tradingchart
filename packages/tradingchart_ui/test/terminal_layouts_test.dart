import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/terminal/replay_bar.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'split_helpers.dart';
import 'terminal_helpers.dart';

/// Fails to write what has [bad] in its key.
class _NoWrite extends MemoryStorage {
  String? bad;

  @override
  Future<void> write(String key, String value) async =>
      bad != null && key.contains(bad!)
          ? throw StateError('full')
          : super.write(key, value);
}

void main() {
  late SplitTester t;
  setUp(() => t = SplitTester());

  Drawing line(String id) =>
      Drawing(id: id, tool: 'trendLine', paneId: 'main', anchors: [
        (time: t0.toDouble(), price: 200),
        (time: t0 + 9.0 * minute, price: 201)
      ]);

  Future<void> menu(WidgetTester tester, String item) async {
    await fromBar(tester, 'Saved layouts');
    await tester.tap(find.text(item).last);
    await tester.pumpAndSettle();
  }

  Future<void> named(WidgetTester tester, String item, String? name) async {
    await menu(tester, item);
    if (name != null) await tester.enterText(find.byType(EditableText), name);
    await tester.pump();
    await tester.tap(button('OK'));
    await tester.pumpAndSettle();
    await settle(tester);
  }

  /// Opens the layout whose row says [name] and more.
  Future<void> open(WidgetTester tester, String name) async {
    await fromBar(tester, 'Saved layouts');
    await tester.tap(find.textContaining('$name\n').last);
    await tester.pumpAndSettle();
    await settle(tester);
  }

  String bar(WidgetTester tester) => tester
      .widget<Text>(find.descendant(
          of: button('Saved layouts'), matching: find.byType(Text)))
      .data!;

  testDesktop('what is saved without names becomes the first layout',
      (tester) async {
    t.save('c1,1', five);
    await t.open(tester, null);
    expect(bar(tester), 'My chart');
    expect(t.titles(tester), ['AAA', 'BBB']);
  });

  testDesktop('a new layout is clean, and the old one comes back whole',
      (tester) async {
    t.save('c1,1', five);
    await t.open(tester, null);
    t.chart(tester, 0)
      ..addIndicator(Rsi(14))
      ..addDrawing(line('a'));
    await tester.pumpAndSettle();

    await named(tester, 'New layout', 'Scalping');
    expect(bar(tester), 'Scalping');
    expect(find.byType(TradingChart), findsOneWidget);
    expect(t.scaffold(tester).title, 'AAA', reason: 'the same symbol');
    final c = t.controllerOf(tester);
    expect(c.bars.isEmpty, isFalse);
    expect(c.template.indicators.whereType<Rsi>(), isEmpty);
    expect(t.drawn(tester, 0), isEmpty);
    expect(c.canUndo, isFalse, reason: 'it would bring the other drawing');

    c.addDrawing(line('b'));
    await tester.pumpAndSettle();
    await open(tester, 'My chart');
    expect(t.titles(tester), ['AAA', 'BBB']);
    expect(t.drawn(tester, 0), ['a']);
    expect(
        t.chart(tester, 0).template.indicators.whereType<Rsi>(), hasLength(1));

    // Also after a restart, and with both sets of drawings.
    await tester.pump(const Duration(seconds: 1));
    await t.restart(tester);
    expect(bar(tester), 'My chart');
    expect(t.drawn(tester, 0), ['a']);
    await open(tester, 'Scalping');
    expect(t.drawn(tester, 0), ['b']);
    expect(t.errors, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testDesktop('a copy takes the drawings along and is then on its own',
      (tester) async {
    t.save('c1,1', ['AAA', 'AAA']);
    await t.open(tester, null);
    t.chart(tester, 1)
      ..addIndicator(Rsi(14))
      ..addDrawing(line('a'))
      ..addDrawing(Drawing(
          id: 'p',
          tool: 'horizontalLine',
          paneId: t.chart(tester, 1).panes.panes.last.id,
          anchors: [(time: t0.toDouble(), price: 50)]));
    await tester.pumpAndSettle();
    expect(t.drawn(tester, 1), ['a', 'p']);

    await named(tester, 'Make a copy', null);
    expect(bar(tester), 'My chart 2');
    expect(t.titles(tester), ['AAA', 'AAA']);
    expect(t.drawn(tester, 0), ['a']);
    expect(t.drawn(tester, 1), ['a', 'p']);
    t.chart(tester, 0).removeDrawing('a');
    await tester.pumpAndSettle();
    await open(tester, 'My chart');
    expect(t.drawn(tester, 0), ['a']);
    await open(tester, 'My chart 2');
    expect(t.drawn(tester, 0), isEmpty);
  });

  testDesktop('a copy is not made without its drawings', (tester) async {
    final full = _NoWrite();
    t.storage = full;
    t.save('r1', ['AAA']);
    await t.open(tester, null);
    t.chart(tester, 0).addDrawing(line('a'));
    await tester.pumpAndSettle();
    full.bad = 'layouts/';
    await named(tester, 'Make a copy', null);
    expect(find.text('The drawings could not be copied'), findsOneWidget);
    await tester.tap(button('Close').last);
    await tester.pumpAndSettle();
    expect(bar(tester), 'My chart');
    expect(t.errors, isNotEmpty);
  });

  testDesktop('rename and delete', (tester) async {
    t.save('r1', ['AAA']);
    await t.open(tester, null);
    await fromBar(tester, 'Saved layouts');
    expect(
        tester
            .widget<UiRow>(find
                .byWidgetPredicate((w) => w is UiRow && w.label == 'Delete'))
            .onTap,
        isNull,
        reason: 'the only one');
    await tester.tapAt(const Offset(5, 400));
    await tester.pumpAndSettle();

    await named(tester, 'New layout', 'B');
    t.controllerOf(tester).addDrawing(line('b'));
    await tester.pumpAndSettle();
    await named(tester, 'Rename', 'Gold');
    expect(bar(tester), 'Gold');
    await menu(tester, 'Rename');
    await tester.enterText(find.byType(EditableText), 'My chart');
    await tester.pump();
    expect(find.text('This name is taken'), findsOneWidget);
    await tester.tap(button('Cancel'));
    await tester.pumpAndSettle();

    await menu(tester, 'Delete');
    await tester.tap(button('Delete'));
    await tester.pumpAndSettle();
    await settle(tester);
    expect(bar(tester), 'My chart');
    await tester.pump(const Duration(seconds: 1));
    expect(t.state().layouts, isEmpty);
    expect(t.storage.values['layouts/1/drawings/AAA'], isNot(contains('"b"')));

    // Its number is not used again.
    await named(tester, 'New layout', 'C');
    await tester.pump(const Duration(seconds: 1));
    expect(t.state().layoutId, '2');
  });

  testDesktop('the list of all: search, open, delete', (tester) async {
    t.save('r1', ['AAA']);
    await t.open(tester, null);
    await named(tester, 'New layout', 'Gold');
    await named(tester, 'New layout', 'Silver');
    await menu(tester, 'Open layout');
    await tester.enterText(find.byType(EditableText), 'gol');
    await tester.pumpAndSettle();
    expect(find.textContaining('Silver\n'), findsNothing);
    await tester.tap(find.textContaining('Gold\n'));
    await tester.pumpAndSettle();
    expect(bar(tester), 'Gold');
    await menu(tester, 'Open layout');
    await tester.tap(button('Delete Silver'));
    await tester.pumpAndSettle();
    await tester.tap(button('Delete'));
    await tester.pumpAndSettle();
    expect(bar(tester), 'Gold');
    await tester.pump(const Duration(seconds: 1));
    expect([for (final l in t.state().layouts) l.name], ['My chart']);
  });

  testDesktop('light or dark stays, each layout has its colours',
      (tester) async {
    t.save('r1', ['AAA']);
    await t.open(tester, null);
    ChartTheme look() => t.controllerOf(tester).theme;
    await named(tester, 'New layout', 'B');
    t.controllerOf(tester).theme = look().copyWith(upColor: 0xFF112233);
    await fromBar(tester, 'Light');
    final light = look();
    expect(t.scaffold(tester).dark, isFalse);
    await open(tester, 'My chart'); // it was dark when it was left
    expect(t.scaffold(tester).dark, isFalse);
    expect(look().background, light.background);
    await fromBar(tester, 'Dark');
    expect(look().upColor, ChartTheme.dark.upColor);
    await open(tester, 'B');
    expect(t.scaffold(tester).dark, isTrue);
    expect(look().upColor, 0xFF112233);
  });

  testDesktop('a layout that cannot be read stays', (tester) async {
    t.save('r1', ['AAA']);
    await t.open(tester, null);
    await named(tester, 'New layout', 'B');
    await tester.pump(const Duration(seconds: 1));
    t.storage.values['terminal'] = t.storage.values['terminal']!
        .replaceFirst('"setup":{"charts":[', '"setup":{"charts":[7,');
    await t.restart(tester);
    await fromBar(tester, 'Saved layouts');
    await tester.tap(find.text('My chart').last);
    await tester.pumpAndSettle();
    expect(find.text('This layout cannot be read'), findsOneWidget);
    await tester.tap(button('Close').last);
    await tester.pumpAndSettle();
    expect(bar(tester), 'B');
    await tester.pump(const Duration(seconds: 1));
    expect(t.state().layouts.single.name, 'My chart');
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('phones: in the menu ($platform)', (tester) async {
      t.save('r1', ['AAA']);
      await t.open(tester, null, size: phone);
      await tester.tap(button('More'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Saved layouts'));
      await tester.tap(find.text('Saved layouts'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New layout'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'On the go');
      await tester.pump();
      await tester.tap(button('OK'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(t.state().layoutName, 'On the go');
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('5 charts from a computer, on a tablet: they stay 5',
      (tester) async {
    t.save('r2,3', five);
    await t.open(tester, null);
    expect(find.byType(TradingChart), findsNWidgets(3));
    await named(tester, 'New layout', 'B');
    await tester.pump(const Duration(seconds: 1));
    expect(t.state().layouts.single.setup['layout'],
        ChartLayout.parse('r2,3').toJson());
    await open(tester, 'My chart');
    expect(find.byType(TradingChart), findsNWidgets(3));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testDesktop('a replay ends when another layout opens', (tester) async {
    t.save('r1', ['AAA']);
    await t.open(tester, null);
    await named(tester, 'New layout', 'B');
    await fromBar(tester, 'Replay');
    await open(tester, 'My chart');
    expect(find.byType(ReplayBar), findsNothing);
    expect(t.controllerOf(tester).bars.isEmpty, isFalse);
  });

  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('golden: the menu of layouts $name', (tester) async {
      t.save('r1', ['AAA']);
      await t.open(tester, null, size: size);
      await named(tester, 'New layout', 'Scalping');
      await fromBar(tester, 'Saved layouts');
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/saved_layouts_$name.png'));
    });
  }
}
