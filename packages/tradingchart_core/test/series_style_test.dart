import 'dart:convert';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  const white = SeriesStyle(upColor: 0xFFFFFFFF, downColor: 0xFFFFFFFE);
  final t = ChartTheme.dark.withStyle(ChartType.bars, white);

  test('a style is for its own chart type', () {
    expect(t.forType(ChartType.bars).upColor, 0xFFFFFFFF);
    expect(t.forType(ChartType.bars).downColor, 0xFFFFFFFE);
    expect(t.forType(ChartType.candles), t);
    expect(t.upColor, ChartTheme.dark.upColor);
    expect(t.styleOf(ChartType.candles), const SeriesStyle());
    expect(t, isNot(ChartTheme.dark));
    expect(t.withStyle(ChartType.bars, const SeriesStyle()), ChartTheme.dark);
  });

  test('fills follow their lines, with their own opacity', () {
    final area = ChartTheme.dark
        .withStyle(ChartType.area, const SeriesStyle(lineColor: 0xFF00FF00))
        .forType(ChartType.area);
    expect(area.areaTopColor, 0x6600FF00);
    expect(area.areaBottomColor, 0x0000FF00);
    final base = ChartTheme.dark
        .withStyle(ChartType.baseline,
            const SeriesStyle(upColor: 0xFF0000FF, downColor: 0xFFFF00FF))
        .forType(ChartType.baseline);
    expect(base.baselineUpLineColor, 0xFF0000FF);
    expect(base.baselineUpFillColor, 0x330000FF);
    expect(base.hlcDownFillColor, 0x33FF00FF);
  });

  test('saved and read', () {
    const all = SeriesStyle(
        upColor: 1,
        downColor: 2,
        upWickColor: 3,
        downWickColor: 4,
        upBorderColor: 5,
        downBorderColor: 6,
        lineColor: 7,
        lineWidth: 3,
        body: false,
        borders: true,
        wick: false,
        byPreviousClose: true,
        hlc: true,
        thin: false);
    final x = t.withStyle(ChartType.candles, all);
    ChartTheme back(ChartTheme t) => ChartTheme.fromJson(
        jsonDecode(jsonEncode(t.toJson())) as Map<String, Object?>);
    expect(back(x), x);
    expect(back(x).styleOf(ChartType.candles), all);
    expect(all.copyWith(body: true).body, true);
    expect(all.copyWith(body: true).upBorderColor, 5);
    expect(ChartTheme.dark.toJson().containsKey('styles'), false);
    // Of a newer version.
    final json = x.toJson();
    (json['styles'] as Map)['spirals'] = {'upColor': 1};
    expect(ChartTheme.fromJson(json), x);
    for (final bad in [
      {'upColor': -1},
      {'lineWidth': 99},
      {'body': 3},
      7,
    ]) {
      expect(
          () => ChartTheme.fromJson({
                ...ChartTheme.dark.toJson(),
                'styles': {'bars': bad}
              }),
          throwsFormatException);
    }
  });

  test('which bars rise', () {
    final bars = BarSeries()
      ..setAll([
        for (final (i, (o, c)) in [(5.0, 6.0), (7.0, 6.5)].indexed)
          Bar(time: i * 60000, open: o, high: 9, low: 1, close: c)
      ]);
    expect(const SeriesStyle().rises(bars, 1), false);
    expect(const SeriesStyle(byPreviousClose: true).rises(bars, 1), true);
    expect(const SeriesStyle(byPreviousClose: true).rises(bars, 0), true);
  });
}
