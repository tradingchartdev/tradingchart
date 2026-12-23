import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/src/fields.dart';
import 'package:tradingchart_ui/src/terminal/compare.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'split_helpers.dart';
import 'terminal_helpers.dart';

/// Lookups fail while [offline].
class OfflineSource extends TestSource {
  OfflineSource(TestSource s) : super(ids: five, data: s.data);

  bool offline = true;

  @override
  Future<List<SymbolInfo>> lookup(List<String> ids) =>
      offline ? Future.error('offline') : super.lookup(ids);
}

void main() {
  late SplitTester t;
  setUp(() => t = SplitTester());

  Comparison comparing(String ids, [ScaleMode? before]) => Comparison(series: [
        for (final (i, id) in ids.split(' ').indexed)
          ComparedSeries(id: id, color: compareColors[i])
      ], scaleBefore: before);

  String on(TradingChartController c) =>
      c.comparison.series.map((s) => s.id).join(' ');
  String shown(WidgetTester tester, [int i = 0]) => on(t.chart(tester, i));
  ScaleMode scale(WidgetTester tester, [int i = 0]) =>
      t.chart(tester, i).panes.main.scale.mode;
  List<String> saved() => [
        for (final c in t.state().charts)
          c.compare.series.map((s) => s.id).join(' ')
      ];
  Finder result(String id) => find.byKey(ValueKey('symbol $id'));
  bool ticked(WidgetTester tester, String id) =>
      tester.widget<SymbolRow>(result(id)).checked!;
  Finder legend(String glyph, [int i = 0]) => find.descendant(
      of: find.byType(CompareLegend).at(i), matching: find.text(glyph));

  Future<void> openSearch(WidgetTester tester) async {
    await tester.tap(button('Compare'));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.tap(button('Close').last);
    await tester.pumpAndSettle();
  }

  Future<void> toggle(WidgetTester tester, String id) async {
    await tester.tap(result(id));
    await settle(tester);
  }

  /// Types BBB, taps it and presses the keyboard's Done.
  Future<void> done(WidgetTester tester) async {
    tester.testTextInput.enterText('BBB');
    await wait(tester, 300);
    await toggle(tester, 'BBB');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(shown(tester), 'BBB');
    expect(tester.testTextInput.isVisible, isFalse);
  }

  testDesktop('add, hide, remove', (tester) async {
    await t.open(tester, null, symbol: 'AAA');
    await openSearch(tester);
    expect(find.text('Compare'), findsOneWidget);
    expect(ticked(tester, 'BBB'), isFalse);
    await toggle(tester, 'BBB');
    await toggle(tester, 'CCC');
    expect((ticked(tester, 'BBB'), ticked(tester, 'CCC')), (true, true));
    await close(tester);
    final c = t.chart(tester, 0);
    expect(on(c), 'BBB CCC');
    expect([for (final s in c.comparison.series) s.color],
        [0xFFE8710A, 0xFFA45EE5]);
    expect(c.comparedBars('CCC').length, 100);
    expect(c.comparedBars('CCC').close(0), closeTo(400, 2));
    expect(scale(tester), ScaleMode.percent);
    expect(t.scaffold(tester).title, 'AAA');

    await tester.tap(legend('◉'));
    await wait(tester, 600);
    expect(t.state().charts.single.compare.series.first.hidden, isTrue);
    await tester.tap(legend('✕'));
    await settle(tester);
    expect(shown(tester), 'CCC');
    expect(t.source.live.where((l) => l.$2.hasListener).map((l) => l.$1),
        ['AAA', 'CCC']);
    await openSearch(tester);
    await toggle(tester, 'CCC');
    expect(ticked(tester, 'CCC'), isFalse);
    await close(tester);
    expect((shown(tester), scale(tester)), ('', ScaleMode.linear));
    await wait(tester, 600);
    expect(saved(), ['']);
    expect(t.errors, isEmpty);
  });

  testDesktop('Enter adds and the keyboard stays in the field', (tester) async {
    await t.open(tester, null, symbol: 'AAA');
    await openSearch(tester);
    for (final id in ['BBB', 'CCC']) {
      tester.testTextInput.enterText(id); // only into the focused field
      await wait(tester, 300);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
    }
    expect(shown(tester), 'BBB CCC');
  });

  testDesktop('the sixth', (tester) async {
    t.source = live(['AAA', 'BBB', 'CCC', 'DDD', 'EEE', 'FFF', 'GGG']);
    await t.open(tester, null, symbol: 'AAA');
    await openSearch(tester);
    for (final id in ['BBB', 'CCC', 'DDD', 'EEE', 'FFF']) {
      await toggle(tester, id);
    }
    const text = 'Up to 5 symbols can be compared';
    expect(find.text(text), findsNothing);
    await toggle(tester, 'GGG');
    expect(find.text(text), findsOneWidget);
    expect(
        (shown(tester), ticked(tester, 'GGG')), ('BBB CCC DDD EEE FFF', false));
    await toggle(tester, 'BBB');
    expect(find.text(text), findsNothing);
    await toggle(tester, 'GGG');
    expect(shown(tester), 'CCC DDD EEE FFF GGG');
    // The free colour again.
    expect(t.chart(tester, 0).comparison.series.last.color, 0xFFE8710A);
    await tester.enterText(find.byType(EditableText), 'bb');
    await wait(tester, 400);
    expect(result('BBB'), findsOneWidget);
    expect(result('CCC'), findsNothing);
    await close(tester);
  });

  testDesktop('settings', (tester) async {
    t.save('r1', ['AAA'], compare: [comparing('BBB')]);
    await t.open(tester, null);
    await tester.tap(legend('⚙'));
    await tester.pumpAndSettle();
    expect(find.text('BBB'), findsWidgets);
    final field = find.descendant(
        of: find.byType(UiNumberField), matching: find.byType(EditableText));
    await tester.enterText(field, '3.5');
    await tester.enterText(field, '9');
    await tester.pump();
    ComparedSeries line() => t.chart(tester, 0).comparison.series.single;
    expect(line().width, 3.5);
    await tester.tap(find.byType(UiColorButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, '112233');
    await tester.pumpAndSettle();
    expect(line().color, 0xFF112233);
    await wait(tester, 600);
    final kept = t.state().charts.single.compare.series.single;
    expect((kept.color, kept.width), (0xFF112233, 3.5));
    // What the panels are about goes: they close.
    t.chart(tester, 0).removeCompared('BBB');
    await tester.pumpAndSettle();
    expect(find.byType(UiPanelBody), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone, and big letters', (tester) async {
    await t.open(tester, null, symbol: 'AAA', size: phone);
    expect(button('Compare'), findsNothing);
    await tester.tap(button('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compare'));
    await tester.pumpAndSettle();
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await toggle(tester, 'BBB');
    expect(tester.getSize(result('BBB')).height, greaterThanOrEqualTo(44));
    await close(tester);
    expect(shown(tester), 'BBB');
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone: Done only puts the keyboard away', (tester) async {
    await t.open(tester, null, symbol: 'AAA', size: phone);
    await tester.tap(button('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compare'));
    await tester.pumpAndSettle();
    await done(tester);
  });

  testWidgets('tablet: Done only puts the keyboard away', (tester) async {
    await t.open(tester, null, symbol: 'AAA');
    await openSearch(tester);
    await done(tester);
  });

  testWidgets('a phone on its side: the settings can be closed',
      (tester) async {
    t.save('r1', ['AAA'], compare: [comparing('BBB')]);
    await t.open(tester, null, size: const Size(740, 360));
    await tester.tap(legend('⚙'));
    await tester.pumpAndSettle();
    expect(
        (button('Hide').evaluate().length, button('Remove').evaluate().length),
        (1, 1));
    // The keyboard for the line width.
    tester.view.viewInsets = const FakeViewPadding(bottom: 180);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(button('Close').last);
    await tester.pumpAndSettle();
    expect(find.byType(UiColorButton), findsNothing);
    expect(shown(tester), 'BBB');
  });

  testWidgets('phone: a row opens its settings, with all there is to do',
      (tester) async {
    t.save('r1', ['AAA'], compare: [comparing('BBB CCC')]);
    await t.open(tester, null, size: phone);
    expect(legend('✕'), findsNothing);
    await tester.tap(legend('CCC', 1));
    await tester.pumpAndSettle();
    expect(find.byType(UiColorButton), findsOneWidget);
    await tester.tap(button('Hide'));
    await tester.pumpAndSettle();
    expect([for (final s in t.chart(tester, 0).comparison.series) s.hidden],
        [false, true]);
    await tester.tap(button('Show'));
    await tester.pumpAndSettle();
    expect(tester.getSize(button('Remove')).height, greaterThanOrEqualTo(44));
    await tester.tap(button('Remove'));
    await tester.pumpAndSettle();
    expect(shown(tester), 'BBB');
    expect(find.byType(UiColorButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('after a restart', () {
    testDesktop('the old scale comes back', (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      final c = t.chart(tester, 0)
        ..setScale('main', const PriceScaleSettings(mode: ScaleMode.log))
        ..addCompared(const ComparedSeries(id: 'BBB', color: 5, width: 3));
      await wait(tester, 600);
      final was = jsonEncode(c.comparison.toJson());
      await t.restart(tester);
      final again = t.chart(tester, 0);
      expect(jsonEncode(again.comparison.toJson()), was);
      expect(again.comparedBars('BBB').length, 100);
      expect(scale(tester), ScaleMode.percent);
      await tester.tap(legend('✕'));
      await wait(tester, 600);
      expect(scale(tester), ScaleMode.log);
      await t.restart(tester);
      expect((shown(tester), scale(tester)), ('', ScaleMode.log));
    });

    testDesktop("the user's choice stays", (tester) async {
      await t.open(tester, null, symbol: 'AAA');
      t.chart(tester, 0)
        ..setScale('main', const PriceScaleSettings(mode: ScaleMode.log))
        ..addCompared(const ComparedSeries(id: 'BBB', color: 5))
        ..setScale('main', const PriceScaleSettings());
      await wait(tester, 600);
      await t.restart(tester);
      expect((shown(tester), scale(tester)), ('BBB', ScaleMode.linear));
      await tester.tap(legend('✕'));
      await settle(tester);
      expect(scale(tester), ScaleMode.linear);
    });
  });

  group('nothing is lost', () {
    final all = [comparing('DDD'), comparing('EEE DDD'), comparing('BBB')];

    testDesktop('charts that were never shown', (tester) async {
      t.save('r2,2', ['AAA', 'BBB', 'CCC', 'AAA'],
          compare: [...all, const Comparison()]);
      await t.open(tester, null, size: phone);
      expect(t.source.calls.map((k) => k.id), ['AAA', 'DDD']);
      t.chart(tester, 0).chartType = ChartType.line;
      await wait(tester, 600);
      expect(saved(), ['DDD', 'EEE DDD', 'BBB', '']);
      await tester.tap(find.byKey(const ValueKey('chart 2')));
      await settle(tester);
      expect(shown(tester), 'EEE DDD');
      expect(t.chart(tester, 0).comparedBars('EEE').length, 100);
    });

    testDesktop('a lookup that fails', (tester) async {
      final source = OfflineSource(t.source);
      t
        ..source = source
        ..save('c1,1,1', ['AAA', 'BBB', 'CCC'], compare: all);
      await t.open(tester, null);
      expect(t.errors, everyElement('offline'));
      t.chart(tester, 0).chartType = ChartType.line;
      await wait(tester, 600);
      expect(saved(), ['DDD', 'EEE DDD', 'BBB']);
      source.offline = false;
      await tester.tap(button('Retry').first);
      await settle(tester);
      expect(t.chart(tester, 0).comparedBars('DDD').length, 100);
    });

    testDesktop('closed before anything came', (tester) async {
      t
        ..source = TestSource(ids: five)
        ..save('c1,1,1', ['AAA', 'BBB', 'CCC'], compare: all);
      await t.open(tester, null);
      t.chart(tester, 1).chartType = ChartType.line;
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      expect(saved(), ['DDD', 'EEE DDD', 'BBB']);
      expect(tester.takeException(), isNull);
    });

    testDesktop('a broken one is reported', (tester) async {
      t.save('r1', ['AAA'], compare: [comparing('BBB CCC')]);
      t.storage.values['terminal'] =
          t.storage.values['terminal']!.replaceFirst('4293423370', '"red"');
      await t.open(tester, null);
      expect(shown(tester), 'CCC');
      expect(t.errors, hasLength(1));
      expect(t.titles(tester), isEmpty);
      expect(t.scaffold(tester).title, 'AAA');
    });
  });

  group('several charts', () {
    testDesktop('five with five each', (tester) async {
      final ids = five.join(' ');
      t.save('r2,3', five,
          compare: [for (var i = 0; i < 5; i++) comparing(ids)]);
      await t.open(tester, null);
      await settle(tester);
      for (var i = 0; i < 5; i++) {
        for (final id in five) {
          expect(t.chart(tester, i).comparedBars(id).length, 100);
        }
      }
      expect(t.errors, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('maximize')));
      await settle(tester);
      expect(shown(tester), ids);
    });

    testDesktop('each its own; the button is about the active one',
        (tester) async {
      t.save('c1,1', ['AAA', 'BBB'],
          compare: [comparing('CCC'), comparing('DDD')]);
      await t.open(tester, null);
      await t.press(tester, 1);
      await openSearch(tester);
      expect((ticked(tester, 'CCC'), ticked(tester, 'DDD')), (false, true));
      await toggle(tester, 'EEE');
      await close(tester);
      expect((shown(tester), shown(tester, 1)), ('CCC', 'DDD EEE'));
      // A new chart is a copy of the active one; those that go come back.
      await t.layout(tester, 'c1,1,1');
      expect(shown(tester, 2), 'DDD EEE');
      expect(scale(tester, 2), scale(tester, 1));
      await t.layout(tester, 'r1');
      await t.layout(tester, 'c1,1');
      expect((shown(tester), shown(tester, 1)), ('CCC', 'DDD EEE'));
      expect(t.chart(tester, 1).comparedBars('EEE').length, 100);
    });

    testDesktop('sync', (tester) async {
      t.save('c1,1', ['AAA', 'BBB'],
          compare: [comparing('CCC'), comparing('DDD')],
          sync: const SyncSwitches(symbol: true, interval: true));
      await t.open(tester, null);
      final asked = t.source.calls.length;
      await tester.tap(find.byKey(const ValueKey('watch CCC')));
      await settle(tester);
      expect(t.titles(tester), ['CCC', 'CCC']);
      expect((shown(tester), shown(tester, 1)), ('CCC', 'DDD'));
      expect(t.source.calls.length, asked + 2, reason: 'only the main ones');
      await tester.tap(button('1D'));
      await settle(tester);
      for (final (i, id) in ['CCC', 'DDD'].indexed) {
        final bars = t.chart(tester, i).comparedBars(id);
        expect(bars.time(1) - bars.time(0), day);
      }
    });

    testDesktop('another source while things load', (tester) async {
      final old = TestSource(ids: five);
      t
        ..source = old
        ..save('c1,1', ['AAA', 'BBB'],
            compare: [comparing('CCC'), comparing('DDD EEE')]);
      await t.open(tester, null);
      t.rebuild(() => t.source = live(['AAA', 'BBB', 'CCC', 'DDD']));
      await settle(tester);
      for (final k in old.calls) {
        k.answer.complete(run(7));
      }
      await settle(tester);
      expect(old.live.where((l) => l.$2.hasListener), isEmpty);
      final c = t.chart(tester, 1);
      expect((on(c), c.comparedBars('DDD').length), ('DDD EEE', 100));
      expect(find.text('Unknown symbol'), findsOneWidget);
      expect(t.errors, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });

  testDesktop('retry and an app in the background', (tester) async {
    t
      ..source = TestSource(ids: five)
      ..save('r1', ['AAA'], compare: [comparing('BBB')]);
    await t.open(tester, null);
    t.source.calls[0].answer.complete(run(50));
    t.source.calls[1].answer.completeError('down');
    await settle(tester);
    expect(find.text('Could not load'), findsOneWidget);
    await tester.tap(legend('↻'));
    await settle(tester);
    t.source.calls[2].answer.complete(run(50));
    await settle(tester);
    expect(t.chart(tester, 0).comparedBars('BBB').length, 50);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await settle(tester);
    expect(t.source.calls.skip(3).map((k) => k.id), ['AAA', 'BBB']);
  });

  testDesktop('goldens', (tester) async {
    for (final (name, size) in [('wide', wide), ('phone', phone)]) {
      t = SplitTester()
        ..source = live([...five, 'FFF'])
        ..save('r1', ['AAA'], compare: [comparing('BBB CCC DDD EEE AAA')]);
      await t.open(tester, null, size: size);
      Future<void> shoot(String what) => expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/compare_${what}_$name.png'));
      await shoot('chart');
      await tester.tap(legend(size == wide ? '⚙' : 'BBB'));
      await tester.pumpAndSettle();
      await shoot('settings');
      await close(tester);
      if (size == wide) {
        await openSearch(tester);
      } else {
        await tester.tap(button('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Compare'));
        await tester.pumpAndSettle();
      }
      await toggle(tester, 'FFF');
      await shoot('search');
    }
  });
}
