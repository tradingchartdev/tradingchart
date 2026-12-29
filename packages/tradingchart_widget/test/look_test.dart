import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

const _grid = 0xFF112233, _up = 0xFF00FF01, _down = 0xFFFF0002;
const _size = Size(800, 400);

/// No text on the chart, so every pixel is a line or a box.
final _theme =
    ChartTheme.dark.copyWith(grid: _grid, upColor: _up, downColor: _down);

DateTime _now(TradingChartController c) => DateTime.fromMillisecondsSinceEpoch(
    c.bars.time(c.bars.length - 1).toInt() + 15000,
    isUtc: true);

Future<ByteData> _pixels(WidgetTester tester) async {
  final box =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('all')));
  return (await tester.runAsync(() async {
    final image = await box.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!;
  }))!;
}

int _at(ByteData d, int x, int y) {
  final v = d.getUint32((y * _size.width.toInt() + x) * 4);
  return 0xFF000000 | v >> 8;
}

/// Rows with a line from edge to edge. Lines are smoothed, so one can take two.
int _lines(ByteData d) => [
      for (var y = 0; y < 400; y++)
        if ([
              for (var x = 0; x < 700; x++)
                if (_at(d, x, y) != ChartTheme.dark.background) x
            ].length >
            650)
          y
    ].length;

/// Rows of the axis in the colour of the last bar.
int _label(ByteData d) => [
      for (var y = 0; y < 400; y++)
        if (_at(d, 798, y) == _up || _at(d, 798, y) == _down) y
    ].length;

/// Fills its whole pane.
final class _Cover extends Indicator {
  _Cover(this.over);
  final bool over;
  @override
  String get id => 'cover';
  @override
  String get title => '';
  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;
  @override
  List<PlotSpec> get plots => const [];
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {}
  @override
  List<Shape> shapes(PaneSpace space, BarData bars, List<Float64List> values,
          int from, int to) =>
      [
        const Segment((x: 0, y: 200), (x: 700, y: 200),
            color: _up, width: 9, dash: LineDash.solid),
        FillShape([
          (x: 0, y: 0),
          (x: space.width, y: 0),
          (x: space.width, y: 400),
          (x: 0, y: 400)
        ], color: 0xFF445566, over: over),
      ];
  @override
  Map<String, Object?> toJson() => {'type': 'cover'};
}

/// Colours every second bar, and fades its whole pane from red to blue.
final class _Paints extends Indicator {
  _Paints(this.name, {this.color, this.fade});
  final String name;
  final int? color;
  final FillFade? fade;
  @override
  String get id => name;
  @override
  String get title => '';
  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;
  @override
  List<PlotSpec> get plots => const [];
  @override
  int get hiddenCount => 1;
  @override
  bool get colorsBars => color != null;
  @override
  int? barColor(List<Float64List> values, int i) =>
      values[0][i] == 0 ? color : null;
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    for (var i = fromIndex; i < bars.length; i++) {
      out[0][i] = i % 2;
    }
  }

  @override
  List<Shape> shapes(PaneSpace space, BarData bars, List<Float64List> values,
          int from, int to) =>
      [
        if (fade != null)
          FillShape([
            (x: 0, y: 0),
            (x: space.width, y: 0),
            (x: space.width, y: 400),
            (x: 0, y: 400)
          ], over: true, fade: fade),
      ];
  @override
  Map<String, Object?> toJson() => {'type': name};
}

void main() {
  const mine = 0xFF0000FE, last = 0xFFFE00FE;

  Future<ByteData> drawn(WidgetTester tester, TradingChartController c) async {
    tester.view
      ..physicalSize = _size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(
        key: const Key('all'), child: host(TradingChart(controller: c))));
    return _pixels(tester);
  }

  int count(ByteData d, int color) {
    var n = 0;
    for (var y = 0; y < 400; y++) {
      for (var x = 0; x < 700; x++) {
        // Thin lines are smoothed: the colour is at least half there.
        final seen = _at(d, x, y);
        if ([
          0,
          8,
          16
        ].every((k) => ((seen >> k & 255) - (color >> k & 255)).abs() < 110)) {
          n++;
        }
      }
    }
    return n;
  }

  testWidgets('an indicator can colour the bars; the last one wins',
      (tester) async {
    for (final type in [
      ChartType.candles,
      ChartType.hollowCandles,
      ChartType.bars
    ]) {
      final c = TradingChartController(theme: _theme)
        ..setBars(sampleBars(200))
        ..chartType = type;
      expect(count(await drawn(tester, c), mine), 0);
      c.addIndicator(_Paints('a', color: mine));
      final d = await drawn(tester, c);
      expect(count(d, mine), greaterThan(50), reason: '$type');
      expect(count(d, _up) + count(d, _down), greaterThan(50));
      c.addIndicator(_Paints('b', color: last));
      expect(count(await drawn(tester, c), mine), 0);
      c.viewport.value = c.viewport.value.zoom(0.05, 700, 700);
      expect(count(await drawn(tester, c), last), greaterThan(5),
          reason: 'many bars in one column');
    }
  });

  testWidgets('an area can fade from one colour to another', (tester) async {
    final c = TradingChartController(theme: _theme)
      ..setBars(sampleBars(200))
      ..addIndicator(_Paints('a', fade: (
        top: 100,
        topColor: 0xFFFF0000,
        bottom: 300,
        bottomColor: 0xFF0000FF
      )));
    final d = await drawn(tester, c);
    int red(int y) => _at(d, 20, y) >> 16 & 0xFF;
    int blue(int y) => _at(d, 20, y) & 0xFF;
    expect((red(90), blue(90)), (255, 0));
    expect(red(200), closeTo(128, 4));
    expect(blue(200), closeTo(128, 4));
    expect((red(310), blue(310)), (0, 255));
  });

  late TradingChartController c;

  Future<void> show(WidgetTester tester, ChartTheme theme,
      {List<Bar>? bars, DateTime Function()? clock}) async {
    c = TradingChartController(theme: theme, volume: false)
      ..setBars(bars ?? sampleBars(60));
    addTearDown(c.dispose);
    await tester.pumpWidget(host(RepaintBoundary(
        key: const Key('all'),
        child: TradingChart(controller: c, clock: clock ?? () => _now(c)))));
  }

  testWidgets('grid off: no lines, but the borders of the axes',
      (tester) async {
    final theme = _theme.copyWith(showPriceLine: false);
    await show(tester, theme);
    expect(_lines(await _pixels(tester)), greaterThan(5));
    c.theme = theme.copyWith(showGrid: false);
    await tester.pump();
    expect(_lines(await _pixels(tester)), inInclusiveRange(1, 2),
        reason: 'the border above the times');
  });

  testWidgets('an area of an indicator is behind the bars, or over them',
      (tester) async {
    for (final over in [false, true]) {
      await show(tester, _theme.copyWith(showOhlc: false, showChange: false));
      c.addIndicator(_Cover(over));
      await tester.pump();
      final d = await _pixels(tester);
      final seen = [
        for (var y = 60; y < 380; y++)
          for (var x = 0; x < 700; x++)
            if (_at(d, x, y) case _up || _down) x
      ].length;
      expect(seen, over ? 0 : greaterThan(6000), reason: 'over: $over');
    }
  });

  testWidgets('price line off: only its label on the axis', (tester) async {
    final theme = _theme.copyWith(showGrid: false);
    await show(tester, theme);
    final before = await _pixels(tester);
    c.theme = theme.copyWith(showPriceLine: false);
    await tester.pump();
    final after = await _pixels(tester);
    expect(_lines(before), greaterThan(_lines(after)));
    expect(_label(after), _label(before));
    expect(_label(after), greaterThan(10));
  });

  testWidgets('bid and ask: a line and the spread, not in a replay',
      (tester) async {
    /// Rows of the axis in the colour of the ask's label.
    Future<List<int>> asked() async {
      final d = await _pixels(tester);
      return [
        for (var y = 0; y < 370; y++)
          if (_at(d, 798, y) == 0xFFABCDEF) y
      ];
    }

    Future<int> price() async {
      final d = await _pixels(tester);
      return [
        for (var y = 0; y < 370; y++)
          if (_at(d, 798, y) case _up || _down) y
      ].first;
    }

    await show(tester, _theme.copyWith(askColor: 0xFFABCDEF, showGrid: false));
    final last = c.bars.close(c.bars.length - 1);
    expect(find.textContaining('Spread'), findsNothing);
    expect(await asked(), isEmpty);

    c.bidAsk.value = (bid: last, ask: last + 0.02);
    await tester.pump();
    expect(find.text('Spread 0.02'), findsOneWidget);
    final rows = await asked();
    expect(rows.length, greaterThan(10));
    expect(rows.last, lessThan(await price()),
        reason: 'the labels do not cover each other');
    c.pip = 0.01;
    c.bidAsk.value = (bid: last, ask: last + 0.03);
    await tester.pump();
    expect(find.text('Spread 3.0 pips'), findsOneWidget);

    c.theme = c.theme.copyWith(showSpread: false);
    await tester.pump();
    expect(find.textContaining('Spread'), findsNothing);
    expect(await asked(), isEmpty);
    c.theme = c.theme.copyWith(showSpread: true);
    await tester.pump();
    expect(await asked(), isNotEmpty);

    // Each line in its own style; the labels are never see-through.
    c.theme = c.theme.copyWith(
        askColor: 0x80ABCDEF, askWidth: 3, bidColor: 0xFF0A0B0C, bidWidth: 3);
    await tester.pump();
    expect(await asked(), isNotEmpty);
    final d = await _pixels(tester);
    expect(
        [
          for (var y = 0; y < 370; y++)
            if (_at(d, 798, y) == 0xFF0A0B0C) y
        ].length,
        greaterThan(10));

    c.setReplayTime(c.bars.time(c.bars.length - 5).toInt());
    await tester.pump();
    expect(find.textContaining('Spread'), findsNothing);
    expect(await asked(), isEmpty);
    c.setReplayTime(null);
    c.bidAsk.value = null;
    await tester.pump();
    expect(find.textContaining('Spread'), findsNothing);
  });

  testWidgets('countdown off: a smaller label and no timer', (tester) async {
    await show(tester, _theme.copyWith(showCountdown: false));
    final one = _label(await _pixels(tester));
    var asked = 0;
    final base = _now(c);
    await tester.pumpWidget(host(RepaintBoundary(
        key: const Key('all'),
        child: TradingChart(
            controller: c,
            clock: () {
              asked++;
              return base;
            }))));
    asked = 0;
    await tester.pump(const Duration(seconds: 5));
    expect(asked, 0, reason: 'nothing asks for the time');

    c.theme = _theme;
    await tester.pump();
    expect(_label(await _pixels(tester)), greaterThan(one + 8));
    asked = 0;
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(asked, greaterThan(0), reason: 'and on again');
  });

  testWidgets('crosshair and mark after the last bar', (tester) async {
    await show(
        tester,
        _theme.copyWith(
            crosshairColor: 0xFFFF00FF, grid: ChartTheme.dark.background));
    c.viewport.value =
        ChartViewport(barSpacing: 10, rightIndex: c.bars.length + 19);
    final last = c.bars.length - 1, width = c.plotWidth!;
    // Where a line stands from top to bottom.
    Future<List<int>> columns() async {
      await tester.pump();
      final d = await _pixels(tester);
      return [
        for (var x = 0; x < width - 2; x++)
          if ([
                for (var y = 0; y < 370; y++)
                  if (_at(d, x, y) != ChartTheme.dark.background) y
              ].length >
              150)
            x
      ];
    }

    final x = c.viewport.value.indexToX(last + 12, width);
    c.crosshair.value = Offset(x + 2, 100);
    expect(await columns(), contains(closeTo(x, 1)));
    c.crosshair.value = null;
    expect(await columns(), isEmpty);
    // The moment another chart shows, within a bar to come.
    c.markedTime.value = c.bars.time(last).toInt() + 12 * 60000 + 5000;
    expect(await columns(), contains(closeTo(x, 1)));
    // Far off the screen.
    c.markedTime.value = c.bars.time(last).toInt() + 5000000 * 60000;
    expect(await columns(), isEmpty);
  });

  Bar bar(int i, double open, double close) => Bar(
      time: i * 60000,
      open: open,
      high: open > close ? open : close,
      low: open > close ? close : open,
      close: close,
      volume: 1);

  testWidgets('change: from the bar before, in price and percent',
      (tester) async {
    await show(tester, _theme.copyWith(showChange: true),
        bars: [bar(0, 90, 100), bar(1, 100, 101), bar(2, 101, 99.99)]);
    expect(find.text('O 101.00  H 101.00  L 99.99  C 99.99  -1.01 (-1.00%)'),
        findsOneWidget);
    // The second bar, then the first, which has none before.
    c.crosshair.value = Offset(c.viewport.value.indexToX(1, 736), 100);
    await tester.pump();
    expect(find.text('O 100.00  H 101.00  L 100.00  C 101.00  +1.00 (+1.00%)'),
        findsOneWidget);
    c.crosshair.value = Offset(c.viewport.value.indexToX(0, 736), 100);
    await tester.pump();
    expect(find.text('O 90.00  H 100.00  L 90.00  C 100.00'), findsOneWidget);

    c.crosshair.value = null;
    c.theme = _theme.copyWith(showChange: true, showOhlc: false);
    await tester.pump();
    expect(find.text('-1.01 (-1.00%)'), findsOneWidget);
    // An unchanged price has no sign.
    c.updateLast(bar(3, 99, 99.99));
    await tester.pump();
    expect(find.text('0.00 (0.00%)'), findsOneWidget);
  });

  testWidgets('change: none from a close of zero or less', (tester) async {
    await show(tester, _theme.copyWith(showChange: true),
        bars: [bar(0, 1, 0), bar(1, 0, 1)]);
    expect(find.text('O 0.00  H 1.00  L 0.00  C 1.00'), findsOneWidget);
  });

  testWidgets('change: Heikin Ashi bars are compared with their own',
      (tester) async {
    await show(tester, _theme.copyWith(showChange: true, showOhlc: false),
        bars: [bar(0, 90, 100), bar(1, 100, 110)]);
    c.chartType = ChartType.heikinAshi;
    await tester.pump();
    // Closes: 95 and 105.
    expect(find.text('+10.00 (+10.53%)'), findsOneWidget);
  });

  testWidgets('title: before the values, above them on a narrow chart, or off',
      (tester) async {
    for (final (width, wide) in [(800.0, true), (400.0, false)]) {
      final c = TradingChartController(theme: _theme, volume: false);
      addTearDown(c.dispose);
      await tester.pumpWidget(Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
              child: SizedBox(
                  width: width,
                  height: 400,
                  child: TradingChart(
                      controller: c,
                      clock: () => DateTime.utc(2026),
                      title: Text('AAA · 1h · ${'Long name ' * 9}'))))));
      final title = find.textContaining('AAA');
      expect(title, findsOneWidget, reason: 'also without bars');

      c.setBars(sampleBars(60));
      await tester.pump();
      final t = tester.getRect(title);
      final values = tester.getRect(find.byType(DefaultLegend));
      final chart = tester.getRect(find.byType(TradingChart));
      if (wide) {
        expect(values.left, greaterThanOrEqualTo(t.right));
      } else {
        expect(values.top, greaterThanOrEqualTo(t.bottom));
        expect(values.left, t.left);
      }
      expect(t.right, lessThan(chart.right - 64));

      c.theme = _theme.copyWith(showTitle: false);
      await tester.pump();
      expect(title, findsNothing);
      expect(find.byType(DefaultLegend), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('legend parts off: the row takes no height', (tester) async {
    await show(tester, _theme.copyWith(showOhlc: false));
    expect(tester.getSize(find.byType(DefaultLegend)).height, 0);
    c.theme = _theme;
    await tester.pump();
    expect(tester.getSize(find.byType(DefaultLegend)).height, greaterThan(5));
  });

  testWidgets('indicator values off: title and buttons stay', (tester) async {
    await show(tester, _theme);
    c.addIndicator(Sma(5));
    await tester.pump();
    final row = find.byType(IndicatorLegend);
    int texts() =>
        find.descendant(of: row, matching: find.byType(Text)).evaluate().length;
    final before = texts();
    c.theme = _theme.copyWith(showIndicatorValues: false);
    await tester.pump();
    expect(texts(), before - 1);
    expect(find.text(c.indicatorAt(0).title), findsOneWidget);
    expect(find.text('✕'), findsOneWidget);
  });
}
