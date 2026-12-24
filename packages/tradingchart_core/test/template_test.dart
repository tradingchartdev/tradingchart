import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  final registry = IndicatorRegistry();

  test('variants of one type: made by its factory, each keeps its pane', () {
    final own = IndicatorRegistry({'mine': _Mine.fromJson});
    final json = {
      ...ChartTemplate(theme: ChartTheme.dark, indicators: [
        _Mine('mine:a', 1),
        _Mine('mine:b', 1),
      ]).toJson(),
      'panes': const PaneLayout()
          .withIndicator('mine:b_0', pane: PaneLayout.mainId)
          .withIndicator('mine:a_0')
          .toJson(),
    };
    final back = ChartTemplate.fromJson(jsonDecode(jsonEncode(json)), own);
    expect([for (final i in back.indicators) i.id], ['mine:a_1', 'mine:b_1']);
    expect(back.panes.paneOf('mine:b_1')!.id, PaneLayout.mainId);
    expect(back.panes.paneOf('mine:a_1')!.id, isNot(PaneLayout.mainId));
    expect(() => own.fromJson({'type': 'other:a'}), throwsFormatException);
  });

  test('theme JSON round trip and copyWith', () {
    final t = ChartTheme.dark.copyWith(upColor: 0xFF00FF00, textSize: 13);
    expect(ChartTheme.fromJson(t.toJson()), t);
    expect(t == ChartTheme.dark, isFalse);
  });

  test('template round trip through a JSON string', () {
    final t =
        ChartTemplate(theme: ChartTheme.light, indicators: [Ema(20), Sma(50)]);
    final back =
        ChartTemplate.fromJson(jsonDecode(jsonEncode(t.toJson())), registry);
    expect(back.theme, ChartTheme.light);
    expect(back.indicators.map((i) => i.id), ['ema_20_close', 'sma_50_close']);
  });

  test('hostile JSON throws FormatException', () {
    Map<String, Object?> good() =>
        jsonDecode(jsonEncode(ChartTemplate(theme: ChartTheme.dark).toJson()))
            as Map<String, Object?>;
    expect(() => ChartTemplate.fromJson([], registry), throwsFormatException);
    expect(() => ChartTemplate.fromJson(good()..['type'] = 'layout', registry),
        throwsFormatException);
    expect(() => ChartTemplate.fromJson(good()..['version'] = 99, registry),
        throwsFormatException);
    expect(() => ChartTemplate.fromJson(good()..remove('theme'), registry),
        throwsFormatException);
    expect(
        () => ChartTemplate.fromJson(good()..['indicators'] = [42], registry),
        throwsFormatException);
    expect(
        () => ChartTemplate.fromJson(
            good()
              ..['indicators'] = [
                {'type': 'x'}
              ],
            registry),
        throwsFormatException);
    final big = good();
    (big['theme'] as Map<String, Object?>)['textSize'] = 1000;
    expect(() => ChartTemplate.fromJson(big, registry), throwsFormatException);
    final badColor = good();
    (badColor['theme'] as Map<String, Object?>)['grid'] = -1;
    expect(() => ChartTemplate.fromJson(badColor, registry),
        throwsFormatException);
  });

  test('template v2 keeps panes', () {
    final panes = const PaneLayout()
        .withIndicator('volume', pane: 'main')
        .withIndicator('ema_20_close');
    final t = ChartTemplate(
        theme: ChartTheme.dark, indicators: [Volume(), Ema(20)], panes: panes);
    final back =
        ChartTemplate.fromJson(jsonDecode(jsonEncode(t.toJson())), registry);
    expect(t.toJson()['version'], 2);
    expect([
      for (final p in back.panes.panes) p.indicatorIds
    ], [
      ['volume'],
      ['ema_20_close']
    ]);
  });

  test('template v1 gets Volume on the main pane', () {
    final v1 = {
      'type': 'template',
      'version': 1,
      'theme': ChartTheme.light.toJson(),
      'indicators': [Ema(20).toJson()],
    };
    final t = ChartTemplate.fromJson(jsonDecode(jsonEncode(v1)), registry);
    expect(t.indicators.map((i) => i.id), ['volume', 'ema_20_close']);
    expect(t.panes.main.indicatorIds, ['volume', 'ema_20_close']);
  });

  test('an indicator that got another setting since keeps its place', () {
    ChartTemplate read(List<String> panes) => ChartTemplate.fromJson(
        jsonDecode(jsonEncode({
          ...ChartTemplate(theme: ChartTheme.dark).toJson(),
          'indicators': [Ema(20).toJson(), Sma(5).toJson(), Ema(50).toJson()],
          'panes': [
            {'id': 'main', 'weight': 1, 'indicators': panes.sublist(0, 2)},
            {
              'id': 'pane_1',
              'weight': 0.5,
              'indicators': panes.sublist(2),
              'hidden': panes.sublist(2)
            },
          ],
        })),
        IndicatorRegistry());
    final a = Ema(20).id, b = Ema(50).id, sma = Sma(5).id;
    // Saved when the id of an average had no source.
    final t = read(['ema_20', sma, 'ema_50']);
    expect(t.panes.main.indicatorIds, [a, sma]);
    expect(t.panes.paneOf(b)!.hidden, {b});
    expect(() => read(['ema_20', sma, 'wma_50']), throwsFormatException);
    // Saved when the average had no settings that count.
    expect(read(['ema', sma, b]).panes.main.indicatorIds, [a, sma]);
  });

  test('template v2 with bad panes or duplicate ids throws', () {
    Map<String, Object?> good() => jsonDecode(jsonEncode(
        ChartTemplate(theme: ChartTheme.dark, indicators: [Ema(5)])
            .toJson())) as Map<String, Object?>;
    expect(() => ChartTemplate.fromJson(good()..remove('panes'), registry),
        throwsFormatException);
    expect(
        () => ChartTemplate.fromJson(
            good()..['indicators'] = [Ema(5).toJson(), Ema(5).toJson()],
            registry),
        throwsFormatException);
  });

  test('new theme keys round trip and default from light or dark', () {
    final t = ChartTheme.dark
        .copyWith(lineColor: 0xFF123456, lineWidth: 3, baselineLevel: 0.25);
    expect(ChartTheme.fromJson(t.toJson()), t);
    const added = [
      'lineColor',
      'lineWidth',
      'areaTopColor',
      'areaBottomColor',
      'baselineLevel',
      'baselineUpLineColor',
      'baselineDownLineColor',
      'baselineUpFillColor',
      'baselineDownFillColor',
      'hlcUpFillColor',
      'hlcDownFillColor',
    ];
    for (final base in [ChartTheme.light, ChartTheme.dark]) {
      final v01 = base.toJson()..removeWhere((k, _) => added.contains(k));
      expect(ChartTheme.fromJson(v01), base);
    }
    expect(ChartTheme.light.lineColor == ChartTheme.dark.lineColor, isFalse);
    for (final (key, value) in [
      ('baselineLevel', 2),
      ('lineWidth', 0),
      ('areaTopColor', -1),
    ]) {
      expect(() => ChartTheme.fromJson(ChartTheme.dark.toJson()..[key] = value),
          throwsFormatException);
    }
  });

  test('template carries chartType; old templates default to candles', () {
    final t =
        ChartTemplate(theme: ChartTheme.dark, chartType: ChartType.heikinAshi);
    final json = jsonDecode(jsonEncode(t.toJson())) as Map<String, Object?>;
    expect(
        ChartTemplate.fromJson(json, registry).chartType, ChartType.heikinAshi);
    expect(
        ChartTemplate.fromJson(json..remove('chartType'), registry).chartType,
        ChartType.candles);
    expect(
        () => ChartTemplate.fromJson(json..['chartType'] = 'renko', registry),
        throwsFormatException);
  });

  test('fitsCloses marks the line family', () {
    expect([
      for (final t in ChartType.values)
        if (t.fitsCloses) t
    ], [
      ChartType.line,
      ChartType.lineWithMarkers,
      ChartType.stepLine,
      ChartType.area,
      ChartType.baseline,
      ChartType.columns,
    ]);
  });
}

class _Mine extends Indicator {
  _Mine(this.type, this.n);
  _Mine.fromJson(Map<String, Object?> json)
      : this(json['type']! as String, json['n']! as int);

  final String type;
  final int n;

  @override
  String get id => '${type}_$n';

  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;

  @override
  List<PlotSpec> get plots => const [];

  @override
  Map<String, Object?> toJson() => {'type': type, 'n': n};

  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {}
}
