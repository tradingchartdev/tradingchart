import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';

/// An app's own indicator with every kind of setting.
final class Mine extends Indicator {
  Mine({this.mult = 2, this.fast = true, this.bandColor = 0xFF112233}) {
    if (mult <= 0) throw ArgumentError.value(mult, 'mult', 'must be > 0');
  }
  factory Mine.fromJson(Map<String, Object?> j) => Mine(
      mult: readNum(j, 'mult'),
      fast: j['fast']! as bool,
      bandColor: readInt(j, 'bandColor'));

  final double mult;
  final bool fast;
  final int bandColor;

  @override
  String get id => 'mine';
  @override
  IndicatorPlacement get placement => IndicatorPlacement.pane;
  @override
  List<PlotSpec> get plots => [LinePlot(name: 'Mine', color: bandColor)];
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    for (var i = fromIndex; i < bars.length; i++) {
      out[0][i] = bars.close(i) * mult;
    }
  }

  @override
  Map<String, Object?> toJson() =>
      {'type': 'mine', 'mult': mult, 'fast': fast, 'bandColor': bandColor};
}

void main() {
  late TradingChartController c;
  late ValueNotifier<ChartUiPrefs> prefs;
  setUp(() {
    c = TradingChartController(volume: false)..setBars(sampleBars(300));
    prefs = ValueNotifier(const ChartUiPrefs());
  });

  late BuildContext page;
  Future<void> pump(WidgetTester tester, {Size size = wide}) =>
      pumpUi(tester, Builder(builder: (context) {
        page = context;
        return TradingChart(controller: c);
      }), size: size);

  final List<IndicatorEntry> entries = [
    ...builtInIndicators,
    (id: 'mine', name: 'My band', category: 'Bands', create: Mine.new),
  ];
  Future<void> openPicker(WidgetTester tester, {Size size = wide}) async {
    await pump(tester, size: size);
    showIndicatorPicker(page, controller: c, prefs: prefs, entries: entries);
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.descendant(
      of: find.byWidgetPredicate((w) => w is UiTextField && w.label == label),
      matching: find.byType(EditableText));
  Finder row(String label) =>
      find.byWidgetPredicate((w) => w is UiRow && w.label == label);
  Iterable<String> rows(WidgetTester tester) => tester
      .widgetList<UiRow>(find.descendant(
          of: find.byKey(const ValueKey('indicators')),
          matching: find.byType(UiRow)))
      .map((r) => r.label);

  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('picker: search, categories, stars, add ($name)',
        (tester) async {
      await openPicker(tester, size: size);
      expect(rows(tester).length, 4);
      await tester.enterText(field('Search'), 'MOV');
      await tester.pump();
      expect(rows(tester),
          ['Simple moving average', 'Exponential moving average']);
      await tester.enterText(field('Search'), 'zzz');
      await tester.pump();
      expect(find.text('Nothing found'), findsOneWidget);
      await tester.enterText(field('Search'), '');
      await tester.pump();
      await tester.ensureVisible(find.text('Bands'));
      await tester.tap(find.text('Bands'));
      await tester.pump();
      expect(rows(tester), ['My band']);
      await tester.tap(button('Add to favourites'));
      await tester.pump();
      expect(prefs.value.favoriteIndicators, ['mine']);
      await tester.ensureVisible(find.text('Favourites'));
      await tester.tap(find.text('Favourites'));
      await tester.pump();
      expect(rows(tester), ['My band']);
      // Adds once, in its own pane, and the picker stays open.
      await tester.tap(row('My band'));
      await tester.pump();
      expect(c.panes.panes.length, 2);
      expect(tester.widget<UiRow>(row('My band')).checked, isTrue);
      await tester.tap(row('My band'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(c.indicatorCount, 1);
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/indicators_$name.png'));
    });
  }

  testWidgets('ticks keep the search and the list', (tester) async {
    await openPicker(tester);
    await tester.enterText(field('Search'), 'vol');
    for (var i = 0; i < 5; i++) {
      c.updateLast(c.bars[299]);
      await tester.pump();
    }
    expect(rows(tester), ['Volume']);
  });

  Future<void> openSettings(WidgetTester tester, String id,
      {IndicatorRegistry? registry, Size size = wide}) async {
    await pump(tester, size: size);
    showIndicatorSettings(page, controller: c, id: id, registry: registry);
    await tester.pumpAndSettle();
  }

  testWidgets('settings: period, source, colour keep the place',
      (tester) async {
    c
      ..addIndicator(Ema(20), newPane: true)
      ..addIndicator(Sma(9), pane: c.panes.panes.last.id)
      ..setIndicatorHidden('ema_20_close', true);
    await openSettings(tester, 'ema_20_close');
    await tester.enterText(field('Period'), '50');
    await tester.pump();
    final pane = c.panes.panes.last;
    expect(pane.indicatorIds, ['ema_50_close', 'sma_9_close']);
    expect(pane.hidden, {'ema_50_close'});
    await tester.tap(button('hl2'));
    await tester.pump();
    expect(c.indexOfIndicator('ema_50_hl2'), isNonNegative);
    await tester.enterText(field('Period'), '0');
    await tester.pump();
    expect(find.textContaining('must be >= 1'), findsOneWidget);
    expect(c.indexOfIndicator('ema_50_hl2'), isNonNegative);
    await tester.enterText(field('Period'), '30');
    await tester.pump();
    expect(find.textContaining('must be >= 1'), findsNothing);
    await tester.tap(button('Colour'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('swatch 8')));
    await tester.pump();
    final ema = c.indicatorAt(c.indexOfIndicator('ema_30_hl2')) as Ema;
    expect(ema.color, uiSwatches[8]);
  });

  testWidgets('settings: a taken id is refused', (tester) async {
    c
      ..addIndicator(Ema(20))
      ..addIndicator(Ema(50));
    await openSettings(tester, 'ema_20_close');
    await tester.enterText(field('Period'), '50');
    await tester.pump();
    expect(find.textContaining('already on the chart'), findsOneWidget);
    expect(c.panes.main.indicatorIds, ['ema_20_close', 'ema_50_close']);
  });

  testWidgets('settings: an own indicator through its registry',
      (tester) async {
    c.addIndicator(Mine());
    await openSettings(tester, 'mine',
        registry: IndicatorRegistry({'mine': Mine.fromJson}));
    await tester.enterText(field('Mult'), '1.5');
    await tester.tap(find.byType(UiToggle));
    await tester.pump();
    var mine = c.indicatorAt(0) as Mine;
    expect((mine.mult, mine.fast), (1.5, false));
    expect(button('Band color'), findsOneWidget);
    await tester.enterText(field('Mult'), '-1');
    await tester.pump();
    expect(find.textContaining('must be > 0'), findsOneWidget);
    mine = c.indicatorAt(0) as Mine;
    expect(mine.mult, 1.5);
  });

  testWidgets('settings: volume colours', (tester) async {
    c.addIndicator(Volume());
    await openSettings(tester, 'volume');
    await tester.tap(button('Up'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('swatch 8')));
    await tester.pump();
    final v = c.indicatorAt(0) as Volume;
    expect(v.up! & 0xFFFFFF, uiSwatches[8] & 0xFFFFFF);
    expect(v.down, isNull);
  });

  testWidgets('settings close when the indicator is gone', (tester) async {
    c.addIndicator(Ema(20));
    await openSettings(tester, 'ema_20_close');
    await tester.tap(button('Colour'));
    await tester.pumpAndSettle();
    c.removeIndicator('ema_20_close');
    await tester.pumpAndSettle();
    expect(find.byType(UiPanelBody), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('golden: indicator settings $name', (tester) async {
      c.addIndicator(Ema(20));
      await openSettings(tester, 'ema_20_close', size: size);
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/indicator_settings_$name.png'));
    });
  }
}
