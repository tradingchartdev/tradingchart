import 'dart:convert';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';

import 'checks.dart';

void main() {
  test('entries: unique ids equal to their type, names, categories', () {
    final ids = [for (final e in indicatorCatalog) e.id];
    expect(ids.toSet().length, ids.length);
    for (final e in indicatorCatalog) {
      final x = e.create();
      expect(x.toJson()['type'], e.id);
      expect(e.id, matches(r'^[a-z0-9]+$'));
      expect(e.name, isNotEmpty);
      expect([
        'Averages',
        'Trend',
        'Oscillators',
        'Volatility',
        'Volume'
      ], contains(e.category), reason: e.id);
      expect(registry.fromJson(x.toJson()).id, x.id);
    }
    expect(ids, containsAll(['sma', 'ema', 'volume']));
  });

  test('trend entries', () {
    expect([
      for (final e in indicatorCatalog)
        if (e.category == 'Trend') e.id
    ], [
      'boll',
      'keltner',
      'donchian',
      'envelopes',
      'sar',
      'supertrend',
      'ichimoku',
      'vwap',
      'adx',
      'alligator',
      'fractals'
    ]);
  });

  test('oscillator entries', () {
    expect([
      for (final e in indicatorCatalog)
        if (e.category == 'Oscillators') e.id
    ], [
      'rsi',
      'macd',
      'stoch',
      'stochrsi',
      'kdj',
      'cci',
      'willr',
      'roc',
      'mom',
      'ao',
      'trix',
      'ac',
      'gator',
      'bulls',
      'bears',
      'demarker',
      'rvi',
      'osma'
    ]);
  });

  test('the full catalog', () {
    expect(indicatorCatalog.length, 53);
    expect(catalogFactories.length, 50);
    expect([
      for (final e in indicatorCatalog)
        if (e.category == 'Volatility' || e.category == 'Volume') e.id
    ], [
      'atr', 'bollb', 'bollw', 'stddev', //
      'volume', 'obv', 'mfi', 'cmf', 'pvt', 'ad', 'force', 'chaikin', 'bwmfi'
    ]);
  });

  test('a template with every indicator survives JSON', () {
    final all = [for (final e in indicatorCatalog) e.create()];
    final json = jsonEncode(
        ChartTemplate(theme: ChartTheme.dark, indicators: all).toJson());
    final back = ChartTemplate.fromJson(jsonDecode(json), registry);
    expect(
        [for (final x in back.indicators) x.id], [for (final x in all) x.id]);
    expect(jsonEncode(back.toJson()), json);
  });

  test('every line has a width next to its colour, saved, not in the id', () {
    String widthKey(String color) => color == 'color'
        ? 'width'
        : color.replaceFirst(RegExp(r'Color$'), 'Width');
    List<double> widths(Indicator x) => [
          for (final p in x.plots)
            if (p is LinePlot) p.width
        ];
    for (final e in indicatorCatalog) {
      final json = e.create().toJson();
      final keys = [
        for (final k in json.keys)
          if (k == 'width' || k.endsWith('Width')) k
      ];
      final colors = [for (final k in json.keys) widthKey(k)];
      expect(colors, containsAll(keys), reason: e.id);
      final wide = registry.fromJson({...json, for (final k in keys) k: 4.0});
      expect(widths(wide), everyElement(4), reason: e.id);
      expect(wide.id, e.create().id);
      expect(registry.fromJson(wide.toJson()).toJson(), wide.toJson());
      // Charts saved before there were widths look the same.
      final old = {...json}..removeWhere((k, _) => keys.contains(k));
      expect(widths(registry.fromJson(old)), widths(e.create()));
    }
  });

  test('every line has a type next to its width, saved, not in the id', () {
    for (final e in indicatorCatalog) {
      final x = e.create(), json = x.toJson();
      final lines = [
        for (final p in x.plots)
          if (p is LinePlot && !p.dots) p
      ];
      expect([for (final p in lines) p.dash], everyElement(LineDash.solid));
      final keys = [
        for (final k in json.keys)
          if (k == 'dash' || k.endsWith('Dash')) k
      ];
      expect(keys.isEmpty, lines.isEmpty, reason: e.id);
      for (final k in keys) {
        expect(
            json,
            contains(
                k.replaceFirst('dash', 'width').replaceFirst('Dash', 'Width')));
      }
      final dotted =
          registry.fromJson({...json, for (final k in keys) k: 'dotted'});
      expect([
        for (final p in dotted.plots)
          if (p is LinePlot && !p.dots) p.dash
      ], everyElement(LineDash.dotted), reason: e.id);
      expect(dotted.id, x.id);
      expect(registry.fromJson(dotted.toJson()).toJson(), dotted.toJson());
      final old = {...json}..removeWhere((k, _) => keys.contains(k));
      expect(registry.fromJson(old).toJson(), json);
    }
  });

  test('every level has its own colour, width and type', () {
    for (final e in indicatorCatalog) {
      final x = e.create(), json = x.toJson();
      expect([for (final l in x.levels) l.dash], everyElement(LineDash.dashed));
      final names = x.levels.length == 1 ? ['zero'] : ['upper', 'lower'];
      for (final (i, l) in x.levels.indexed) {
        final name = names[i];
        final next = registry.fromJson({
          ...json,
          '${name}Color': 0xFF123456,
          '${name}Width': 3.0,
          '${name}Dash': 'dotted'
        });
        expect(next.id, x.id);
        for (final (k, m) in next.levels.indexed) {
          expect(
              (m.value, m.color, m.width, m.dash),
              k == i
                  ? (l.value, 0xFF123456, 3.0, LineDash.dotted)
                  : (m.value, x.levels[k].color, 1.0, LineDash.dashed),
              reason: '${e.id} $name $k');
        }
        expect(registry.fromJson(next.toJson()).toJson(), next.toJson());
      }
    }
  });

  test('bands and clouds: each line and the shade has its own colour', () {
    for (final id in ['boll', 'keltner', 'donchian', 'envelopes']) {
      Indicator make(Map<String, Object?> j) =>
          registry.fromJson({'type': id, ...j});
      List<Object> look(Indicator x) => [
            for (final p in x.plots.cast<LinePlot>()) p.color,
            x.fills.single.color
          ];
      final now = look(make({}));
      expect(
          look(make({
            'upperColor': 0xFF000001,
            'middleColor': 0xFF000002,
            'lowerColor': 0xFF000003,
            'fillColor': 0x10000004,
          })),
          [0xFF000001, 0xFF000002, 0xFF000003, 0x10000004]);
      expect(look(make({'lowerColor': 0xFF000003})),
          [now[0], now[1], 0xFF000003, now[3]]);
      // Saved before each band had its own.
      expect(look(make({'bandColor': 0xFF000005, 'middleColor': 0xFF000002})),
          [0xFF000005, 0xFF000002, 0xFF000005, 0x1F000005]);
    }
    final old = Ichimoku.fromJson(const {'upColor': 0xFF000001});
    expect(old.fills.single.color, 0x1F000001);
    final own = Ichimoku.fromJson(
        const {'cloudUpColor': 0x20000001, 'cloudDownColor': 0x20000002});
    expect((own.fills.single.color, own.fills.single.colorBelow),
        (0x20000001, 0x20000002));
  });

  test('the list and the factories cannot be changed', () {
    expect(() => indicatorCatalog.clear(), throwsUnsupportedError);
    expect(() => catalogFactories.clear(), throwsUnsupportedError);
  });
}
