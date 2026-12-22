import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

Bar at(int i, double v) =>
    Bar(time: i * 60000, open: v, high: v, low: v, close: v, volume: 1);

void main() {
  /// The compared symbol goes up by 1 with every bar, from 100 at bar 0.
  TradingChartController chart({int from = 0}) => TradingChartController()
    ..setBars([for (var i = 0; i < 300; i++) at(i, 10)])
    ..addCompared(
        const ComparedSeries(id: 'x', name: 'Other', color: 0xFFE8710A))
    ..setComparedBars('x', [for (var i = from; i < 300; i++) at(i, 100.0 + i)]);

  Future<void> show(WidgetTester tester, TradingChartController c,
          {Size size = const Size(800, 400),
          double textScale = 1,
          double screen = 800,
          void Function(String)? onSettings,
          void Function(String)? onRetry}) =>
      tester.pumpWidget(MediaQuery(
        data: MediaQueryData(
            size: Size(screen, 600), textScaler: TextScaler.linear(textScale)),
        child: host(
            TradingChart(
                controller: c,
                onComparedSettings: onSettings,
                onComparedRetry: onRetry),
            size: size),
      ));

  Finder row = find.byType(CompareLegend);
  Finder tap(String glyph) =>
      find.descendant(of: row, matching: find.text(glyph));

  String? change(WidgetTester tester) => tester
      .widgetList<Text>(find.descendant(of: row, matching: find.byType(Text)))
      .map((t) => t.data!)
      .where((t) => t.endsWith('%'))
      .firstOrNull;

  /// The first bar on a plot of 736 px.
  int firstOf(TradingChartController c) =>
      c.viewport.value.xToIndex(0, 736).ceil();
  String expected(TradingChartController c, int i) =>
      changeText(((100.0 + i) / (100 + firstOf(c)) - 1) * 100);

  testWidgets('last bar, hovered bar, live price', (tester) async {
    final c = chart();
    await show(tester, c);
    expect(find.text('Other'), findsOneWidget);
    expect(change(tester), expected(c, 299));
    c.crosshair.value = Offset(c.viewport.value.indexToX(250, 736), 100);
    await tester.pump();
    expect(change(tester), expected(c, 250));
    c.crosshair.value = null;
    c.updateCompared('x', at(299, 500));
    await tester.pump();
    expect(change(tester), changeText((500 / (100 + firstOf(c)) - 1) * 100));
  });

  testWidgets('narrow screens: the row is the settings button', (tester) async {
    final c = chart(), asked = <String>[];
    c.changeCompared(c.comparison.series.single.noted('Oh', canRetry: true));
    await show(tester, c,
        screen: 400,
        onSettings: asked.add,
        onRetry: (id) => asked.add('retry $id'));
    for (final glyph in ['✕', '◉', '⚙']) {
      expect(tap(glyph), findsNothing);
    }
    expect(tester.getSize(row).height, greaterThanOrEqualTo(24));
    final view = c.viewport.value;
    await tester.tap(tap('Other'));
    await tester.tap(tap('↻'));
    expect(asked, ['x', 'retry x']);
    expect(c.viewport.value, view);
    await show(tester, c, screen: 400); // nothing else could remove it
    expect(tap('✕'), findsOneWidget);
  });

  testWidgets('scrolling without a pointer', (tester) async {
    final c = chart();
    await show(tester, c);
    final before = change(tester);
    c.viewport.value = c.viewport.value.pan(400);
    await tester.pump();
    expect(change(tester), isNot(before));
    expect(change(tester), expected(c, 299));
    // Inside one bar nothing is built.
    final widget = tester.widget(row);
    final first = firstOf(c);
    c.viewport.value = c.viewport.value.pan(0.01);
    if (firstOf(c) != first) c.viewport.value = c.viewport.value.pan(-0.01);
    await tester.pump();
    expect(identical(tester.widget(row), widget), isTrue);
  });

  testWidgets('no value: only name and buttons', (tester) async {
    final c = chart(from: 280);
    await show(tester, c);
    expect(change(tester), isNotNull);
    c.crosshair.value = Offset(c.viewport.value.indexToX(270, 736), 100);
    await tester.pump();
    expect(change(tester), isNull);
    c
      ..crosshair.value = null
      ..viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 200);
    await tester.pump();
    expect(change(tester), isNull);
    expect(tap('✕'), findsOneWidget);
    c.setComparedBars('x', const []);
    await tester.pump();
    expect(change(tester), isNull);
    expect(tap('◉'), findsOneWidget);
  });

  testWidgets('the buttons, and the chart stays where it is', (tester) async {
    final c = chart(), did = <String>[];
    c.changeCompared(
        c.comparison.series.single.noted('Could not load', canRetry: true));
    await show(tester, c,
        onSettings: (id) => did.add('set $id'),
        onRetry: (id) => did.add('again $id'));
    final view = c.viewport.value;
    expect(tap('Could not load'), findsOneWidget);
    expect(change(tester), isNull);
    await tester.tap(tap('⚙'));
    await tester.tap(tap('↻'));
    expect(did, ['set x', 'again x']);
    await tester.tap(tap('◉'));
    await tester.pump();
    expect(c.comparison.series.single.hidden, isTrue);
    await tester.tap(tap('○'));
    await tester.pump();
    expect(c.comparison.series.single.hidden, isFalse);
    await tester.drag(tap('✕'), const Offset(60, 0),
        kind: PointerDeviceKind.touch);
    expect(c.viewport.value, view);
    await tester.tap(tap('✕'));
    await tester.pump();
    expect(row, findsNothing);
    expect(c.panes.main.scale.mode, ScaleMode.linear);
    expect(c.viewport.value, view);
  });

  testWidgets('buttons that have no use are not there', (tester) async {
    final c = chart();
    final s = c.comparison.series.single;
    c.changeCompared(s.noted('Could not load', canRetry: true));
    await show(tester, c);
    expect(tap('⚙'), findsNothing);
    expect(tap('↻'), findsNothing);
    c.changeCompared(s.noted('No data'));
    await show(tester, c, onRetry: (_) {});
    expect(tap('No data'), findsOneWidget);
    expect(tap('↻'), findsNothing);
  });

  testWidgets('small charts, long names, big letters', (tester) async {
    final c = chart()..removeCompared('x');
    for (var i = 0; i < 5; i++) {
      c.addCompared(ComparedSeries(
          id: '$i',
          name: 'Name $i ' * 9,
          color: 1,
          note: 'Could not load',
          canRetry: true));
    }
    for (final (size, rows) in const [
      (Size(160, 100), 5),
      (Size(320, 200), 5),
      (Size(159, 100), 0)
    ]) {
      await show(tester, c,
          size: size, textScale: 2, onSettings: (_) {}, onRetry: (_) {});
      expect(tester.takeException(), isNull);
      expect(row, findsNWidgets(rows));
      for (final e in row.evaluate()) {
        expect(tester.getRect(find.byWidget(e.widget)).right,
            lessThanOrEqualTo(size.width - 64 + 0.01));
      }
    }
  });
}
