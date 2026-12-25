import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';

/// Its settings have names that are written for the user.
final class Named extends Mine {
  Named(this.length);

  final int length;

  @override
  Map<String, Object?> toJson() => {'type': 'named', 'RSI Length': length};
}

/// With a text that the user types.
final class Worded extends Mine {
  Worded(this.word);
  final String word;

  @override
  Map<String, List<String>> get choices => const {'Word': []};
  @override
  Map<String, Object?> toJson() => {'type': 'worded', 'Word': word};
}

/// An app's own indicator with every kind of setting.
class Mine extends Indicator {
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
      }), size: size, prefs: prefs);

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
      expect(rows(tester).first, 'Simple moving average');
      await tester.enterText(field('Search'), 'MOV');
      await tester.pump();
      expect(
          rows(tester),
          containsAllInOrder(
              ['Simple moving average', 'Exponential moving average']));
      expect(rows(tester), isNot(contains('Volume')));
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

  final mine =
      (id: 'mine', name: 'My band', category: 'Bands', create: Mine.new);
  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('picker: more tabs and badges ($name)', (tester) async {
      await pump(tester, size: size);
      showIndicatorPicker(page, controller: c, prefs: prefs, tabs: [
        (name: 'Mine', entries: [mine])
      ], badges: {
        'sma': 'BETA',
        'mine': 'NEW'
      });
      await tester.pumpAndSettle();
      expect(rows(tester).first, 'Simple moving average');
      expect(rows(tester), isNot(contains('My band')));
      expect(find.text('BETA'), findsOneWidget);
      // The search goes over all tabs.
      await tester.enterText(field('Search'), 'my b');
      await tester.pump();
      expect(rows(tester), ['My band']);
      await tester.enterText(field('Search'), '');
      await tester.pump();
      await tester.tap(button('Mine'));
      await tester.pump();
      expect(rows(tester), ['My band']);
      expect(find.text('Favourites'), findsNothing);
      expect(find.bySemanticsLabel('My band, NEW'), findsOneWidget);
      await tester.tap(button('Add to favourites'));
      await tester.tap(row('My band'));
      await tester.pump();
      expect(c.indicatorAt(0), isA<Mine>());
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/indicators_tabs_$name.png'));
      // So do the favourites.
      await tester.tap(button('Indicators'));
      await tester.pump();
      await tester.ensureVisible(find.text('Favourites'));
      await tester.tap(find.text('Favourites'));
      await tester.pump();
      expect(rows(tester), ['My band']);
    });
  }

  testWidgets('an indicator of a tab gets its last look', (tester) async {
    prefs.value = const ChartUiPrefs(indicatorStyles: {
      'mine': {'bandColor': 0xFF445566},
    });
    final registry = IndicatorRegistry({'mine': Mine.fromJson});
    await pump(tester);
    showIndicatorPicker(page,
        controller: c,
        prefs: prefs,
        registry: registry,
        tabs: [
          (name: 'Mine', entries: [mine])
        ]);
    await tester.pumpAndSettle();
    await tester.tap(button('Mine'));
    await tester.pump();
    await tester.tap(row('My band'));
    await tester.pump();
    expect((c.indicatorAt(0) as Mine).bandColor, 0xFF445566);
  });

  testWidgets('ticks keep the search and the list', (tester) async {
    await openPicker(tester);
    await tester.enterText(field('Search'), 'vol');
    for (var i = 0; i < 5; i++) {
      c.updateLast(c.bars[299]);
      await tester.pump();
    }
    expect(rows(tester).toSet(), {
      'Volume weighted moving average',
      'Volume',
      'On balance volume (OBV)',
      'Price volume trend',
    });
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
    await tester.tap(button('Line'));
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
    await tester
        .tap(find.byWidgetPredicate((w) => w is UiToggle && w.label == 'Fast'));
    await tester.pump();
    var mine = c.indicatorAt(0) as Mine;
    expect((mine.mult, mine.fast), (1.5, false));
    expect(button('Band colour'), findsOneWidget);
    await tester.enterText(field('Mult'), '-1');
    await tester.pump();
    expect(find.textContaining('must be > 0'), findsOneWidget);
    mine = c.indicatorAt(0) as Mine;
    expect(mine.mult, 1.5);
  });

  testWidgets('settings: the thickness of each line is with its colour',
      (tester) async {
    c.addIndicator(Macd());
    final id = c.indicatorAt(0).id;
    await openSettings(tester, id);
    expect(find.text('Macd width'), findsNothing);
    await tester.tap(button('Signal line'));
    await tester.pumpAndSettle();
    await tester.tap(button('Line width 4'));
    await tester.pump();
    final macd = c.indicatorAt(0) as Macd;
    expect((macd.id, macd.signalWidth, macd.macdWidth), (id, 4, 1.5));
    UiColorButton shown() => tester.widget(find.byWidgetPredicate(
        (w) => w is UiColorButton && w.label == 'Signal line'));
    expect(shown().width, 4);
    await tester.tap(button('Dashed'));
    await tester.pump();
    expect((c.indicatorAt(0) as Macd).signalDash, LineDash.dashed);
    expect((c.indicatorAt(0) as Macd).macdDash, LineDash.solid);
    expect(shown().dash, LineDash.dashed);
    expect(c.indicatorAt(0).id, id);
    await tester.tap(find.byKey(const ValueKey('swatch 8')));
    await tester.pump();
    expect(shown().color, uiSwatches[8]);
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    // The bars of the histogram have no line.
    await tester.tap(button('Up colour'));
    await tester.pumpAndSettle();
    expect(find.text('Thickness'), findsNothing);
  });

  testWidgets('settings: RSI, its line and each level', (tester) async {
    c.addIndicator(Rsi(14));
    await openSettings(tester, c.indicatorAt(0).id);
    Rsi rsi() => c.indicatorAt(0) as Rsi;
    Future<void> choose(String line, String what) async {
      await tester.tap(button(line));
      await tester.pumpAndSettle();
      await tester.tap(button(what));
      await tester.pump();
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
    }

    await choose('Line', 'Dashed');
    await choose('Upper line', 'Solid');
    await choose('Lower line', 'Line width 3');
    expect(rsi().dash, LineDash.dashed);
    expect((rsi().upperLine.dash, rsi().upperLine.width), (LineDash.solid, 1));
    expect((rsi().lowerLine.dash, rsi().lowerLine.width), (LineDash.dashed, 3));
    await tester.enterText(field('Upper'), '60');
    await tester.pump();
    expect((rsi().upper, rsi().upperLine.dash), (60, LineDash.solid));
    expect(find.text('Upper line'), findsNothing, reason: 'in the same row');
  });

  Future<void> add(WidgetTester tester, String name,
      {IndicatorRegistry? registry}) async {
    showIndicatorPicker(page,
        controller: c, prefs: prefs, entries: entries, registry: registry);
    await tester.pumpAndSettle();
    await tester.enterText(field('Search'), name);
    await tester.pump();
    await tester.tap(row(name));
    await tester.pump();
    Navigator.of(page).pop();
    await tester.pumpAndSettle();
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  const rsiName = 'Relative strength index (RSI)';
  Rsi rsi() => c.indicatorAt(0) as Rsi;

  testWidgets('a new indicator has the last look, not the last period',
      (tester) async {
    c.addIndicator(Rsi(14));
    await openSettings(tester, Rsi(14).id);
    await tapAndSettle(tester, button('Upper line'));
    await tester.tap(find.byKey(const ValueKey('swatch 8')));
    await tapAndSettle(tester, button('Line width 3'));
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    await tester.enterText(field('Period'), '21');
    await tester.enterText(field('Upper'), '80');
    await tester.pump();
    Navigator.of(page).pop();
    await tester.pumpAndSettle();
    // Another chart.
    c = TradingChartController(volume: false)..setBars(sampleBars(300));
    await pump(tester);
    await add(tester, rsiName);
    expect((rsi().period, rsi().upper), (14, 70));
    expect(rsi().upperLine.color & 0xFFFFFF, uiSwatches[8] & 0xFFFFFF);
    expect(rsi().upperLine.width, 3);
    expect(rsi().lowerLine.color, Rsi(14).lowerLine.color);
  });

  testWidgets('a period alone is not a look', (tester) async {
    c.addIndicator(Rsi(14));
    await openSettings(tester, Rsi(14).id);
    await tester.enterText(field('Period'), '21');
    await tester.pump();
    expect(prefs.value.indicatorStyles, isEmpty);
  });

  testWidgets('a saved look that does not fit any more is left out',
      (tester) async {
    prefs.value = const ChartUiPrefs(indicatorStyles: {
      'rsi': {'width': -1},
      'mine': {'bandColor': 'red'},
    });
    await pump(tester);
    await add(tester, rsiName);
    await add(tester, 'My band',
        registry: IndicatorRegistry({'mine': Mine.fromJson}));
    expect(tester.takeException(), isNull);
    expect(rsi().width, Rsi(14).width);
    expect((c.indicatorAt(1) as Mine).bandColor, Mine().bandColor);
  });

  testWidgets('templates: save, load on another chart, delete', (tester) async {
    c.addIndicator(Rsi(7, upper: 80, color: 0xFF00FF00));
    await openSettings(tester, c.indicatorAt(0).id);
    await tapAndSettle(tester, button('Templates'));
    await tapAndSettle(tester, row('Save as template'));
    await tester.enterText(field('Name'), 'Fast');
    await tester.pump();
    await tapAndSettle(tester, button('OK'));
    Navigator.of(page).pop();
    await tester.pumpAndSettle();
    expect(prefs.value.indicatorTemplates.single.name, 'Fast');

    c = TradingChartController(volume: false)
      ..setBars(sampleBars(300))
      ..addIndicator(Rsi(14))
      ..addIndicator(Ema(20));
    await openSettings(tester, Ema(20).id);
    await tapAndSettle(tester, button('Templates'));
    expect(row('Fast'), findsNothing, reason: 'of another indicator');
    Navigator.of(page)
      ..pop()
      ..pop();
    await tester.pumpAndSettle();
    showIndicatorSettings(page, controller: c, id: Rsi(14).id);
    await tester.pumpAndSettle();
    await tapAndSettle(tester, button('Templates'));
    await tapAndSettle(tester, row('Fast'));
    expect((rsi().period, rsi().upper, rsi().color), (7, 80, 0xFF00FF00));
    expect(tester.widget<EditableText>(field('Period')).controller.text, '7');
    expect(prefs.value.indicatorStyles['rsi']!['color'], 0xFF00FF00);
    await tapAndSettle(tester, button('Templates'));
    await tapAndSettle(tester, button('Delete Fast'));
    await tapAndSettle(tester, button('Delete'));
    expect(prefs.value.indicatorTemplates, isEmpty);
  });

  testWidgets('reset style: every indicator, and its values stay',
      (tester) async {
    await pump(tester);
    for (final e in indicatorCatalog) {
      final plain = e.create().toJson();
      final style = {
        for (final MapEntry(:key, :value) in plain.entries)
          if (RegExp(r'(^c|C)olor$').hasMatch(key))
            key: 0xFF010203
          else if (RegExp(r'(^d|D)ash$').hasMatch(key))
            key: 'dotted'
          else if (value is double && RegExp(r'(^w|W)idth$').hasMatch(key))
            key: 4.0,
        if (e.id == 'volume') ...{'up': 0xFF010203, 'down': 0xFF010203},
      };
      expect(style, isNotEmpty, reason: e.id);
      c.addIndicator(
          IndicatorRegistry(catalogFactories).fromJson({...plain, ...style}));
      showIndicatorSettings(page, controller: c, id: c.indicatorAt(0).id);
      await tester.pumpAndSettle();
      await tapAndSettle(tester, button('Reset style'));
      expect(c.indicatorAt(0).toJson(), plain, reason: e.id);
      Navigator.of(page).pop();
      await tester.pumpAndSettle();
      c.removeIndicator(c.indicatorAt(0).id);
    }
    c.addIndicator(Rsi(7, upper: 80, color: 0xFF00FF00));
    prefs.value = const ChartUiPrefs(indicatorStyles: {
      'rsi': {'color': 0xFF00FF00}
    });
    showIndicatorSettings(page, controller: c, id: c.indicatorAt(0).id);
    await tester.pumpAndSettle();
    await tapAndSettle(tester, button('Reset style'));
    expect((rsi().period, rsi().upper), (7, 80));
    expect(rsi().color, Rsi(14).color);
    expect(prefs.value.indicatorStyles, isEmpty);
  });

  testWidgets('settings: the scale of its pane, locked from 10 to 90',
      (tester) async {
    c
      ..addIndicator(Rsi(14))
      ..addIndicator(Ema(20));
    await openSettings(tester, Rsi(14).id);
    PriceScaleSettings scale() => c.panes.panes.last.scale;
    expect(field('Scale max'), findsNothing);
    await tapAndSettle(tester, find.byType(UiToggle));
    expect(scale().locked, isTrue);
    expect(
        tester.widget<EditableText>(field('Scale max')).controller.text.length,
        lessThan(9),
        reason: 'no tail of decimals');
    await tester.enterText(field('Scale max'), '90');
    await tester.enterText(field('Scale min'), '95');
    await tester.pump();
    expect(scale().max, 90);
    expect(scale().min, isNot(95), reason: 'above the maximum');
    await tester.enterText(field('Scale min'), '10');
    await tester.pump();
    expect((scale().min, scale().max, scale().locked), (10, 90, true));
    // Another period is the same pane.
    await tester.enterText(field('Period'), '21');
    await tester.pump();
    expect((scale().min, scale().locked), (10, true));
    await tapAndSettle(tester, find.byType(UiToggle));
    expect(scale().locked, isFalse);
    Navigator.of(page).pop();
    await tester.pumpAndSettle();
    showIndicatorSettings(page, controller: c, id: Ema(20).id);
    await tester.pumpAndSettle();
    expect(find.byType(UiToggle), findsNothing, reason: 'over the prices');
  });

  testWidgets('Undo in the top bar brings a removed indicator back',
      (tester) async {
    c.addIndicator(Rsi(7));
    await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(size: wide),
        child: WidgetsApp(
            color: const Color(0xFF000000),
            pageRouteBuilder: <T>(RouteSettings s, WidgetBuilder b) =>
                PageRouteBuilder<T>(
                    settings: s, pageBuilder: (x, _, __) => b(x)),
            home: TradingChartScaffold(controller: c))));
    await tester.pumpAndSettle();
    c.removeIndicator(Rsi(7).id);
    await tester.pumpAndSettle();
    await tapAndSettle(tester, button('Undo'));
    expect((c.indicatorAt(c.indicatorCount - 1) as Rsi).period, 7);
    await tapAndSettle(tester, button('Redo'));
    expect(c.indexOfIndicator(Rsi(7).id), -1);
  });

  testWidgets('settings: a key that is a name already stays as it is',
      (tester) async {
    c.addIndicator(Named(14));
    await openSettings(tester, c.indicatorAt(0).id);
    expect(find.text('RSI Length'), findsOneWidget);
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
    await tester.tap(button('Line'));
    await tester.pumpAndSettle();
    c.removeIndicator('ema_20_close');
    await tester.pumpAndSettle();
    expect(find.byType(UiPanelBody), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (name, size) in [
    ('wide', wide),
    ('phone', phone),
    ('320 px', const Size(320, 568)),
  ]) {
    testWidgets('every indicator can be added and its settings opened ($name)',
        (tester) async {
      await pump(tester, size: size);
      for (final e in indicatorCatalog) {
        showIndicatorPicker(page, controller: c, prefs: prefs);
        await tester.pumpAndSettle();
        await tester.enterText(field('Search'), e.name);
        await tester.pump();
        await tester.tap(find.descendant(
            of: find.byKey(const ValueKey('indicators')),
            matching: row(e.name)));
        await tester.pump();
        Navigator.of(page).pop();
        await tester.pumpAndSettle();
        expect(c.indicatorCount, 1, reason: e.id);
        final id = c.indicatorAt(0).id;
        expect(id, e.create().id);
        showIndicatorSettings(page, controller: c, id: id);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: e.id);
        expect(find.byType(UiPanelBody), findsOneWidget, reason: e.id);
        Navigator.of(page).pop();
        await tester.pumpAndSettle();
        c.removeIndicator(id);
      }
    });
  }

  testWidgets('settings of the catalog need no registry', (tester) async {
    c
      ..addIndicator(Rsi(14))
      ..setIndicatorHidden('rsi_14_close_70_30', true);
    await openSettings(tester, 'rsi_14_close_70_30');
    await tester.enterText(field('Period'), '21');
    await tester.pump();
    final pane = c.panes.panes.last;
    expect(pane.indicatorIds, ['rsi_21_close_70_30']);
    expect(pane.hidden, {'rsi_21_close_70_30'});
    await tester.enterText(field('Period'), '6000');
    await tester.pump();
    expect(find.textContaining('must be 1 to 5000'), findsOneWidget);
    expect((c.indicatorAt(0) as Rsi).period, 21);
  });

  testWidgets('settings: a text to type', (tester) async {
    await pump(tester);
    c.addIndicator(Worded('one'));
    showIndicatorSettings(page,
        controller: c,
        id: 'mine',
        registry: IndicatorRegistry({
          'worded': (j) => j['Word'] == 'no'
              ? throw const FormatException('Word: this does not fit')
              : Worded('${j['Word']}')
        }));
    await tester.pumpAndSettle();
    await tester.enterText(field('Word'), ' two words ');
    await tester.pump();
    expect((c.indicatorAt(0) as Worded).word, 'two words');
    await tester.enterText(field('Word'), 'no');
    await tester.pump();
    expect(find.text('Word: this does not fit'), findsOneWidget);
    expect((c.indicatorAt(0) as Worded).word, 'two words');
  });

  testWidgets('settings: decimals and choices', (tester) async {
    c
      ..addIndicator(Bollinger(20))
      ..addIndicator(Vwap());
    await openSettings(tester, Bollinger(20).id);
    await tester.enterText(field('Multiplier'), '2.5');
    await tester.pump();
    expect((c.indicatorAt(0) as Bollinger).multiplier, 2.5);
    expect(button('ohlc4'), findsOneWidget);
    Navigator.of(page).pop();
    await tester.pumpAndSettle();
    showIndicatorSettings(page, controller: c, id: Vwap().id);
    await tester.pumpAndSettle();
    expect(tester.widget<UiButton>(button('day')).selected, isTrue);
    await tester.tap(button('week'));
    await tester.pump();
    expect((c.indicatorAt(1) as Vwap).anchor, VwapAnchor.week);
    expect(tester.widget<UiButton>(button('week')).selected, isTrue);
  });

  testWidgets('the whole catalog: other instruments, ticks, templates',
      (tester) async {
    await pump(tester);
    for (final e in indicatorCatalog) {
      c.addIndicator(e.create());
    }
    await tester.pump();
    final all = sampleBars(500);
    for (final n in [5, 0, 500]) {
      c.setBars(all.sublist(0, n));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '$n bars');
    }
    final last = all.last;
    c
      ..updateLast(Bar(
          time: last.time,
          open: last.open,
          high: last.high + 5,
          low: last.low,
          close: last.high + 4,
          volume: 9))
      ..updateLast(last);
    final fresh = TradingChartController(volume: false)
      ..applyTemplate(ChartTemplate.fromJson(
          jsonDecode(jsonEncode(c.template.toJson())),
          IndicatorRegistry(catalogFactories)))
      ..setBars(all);
    expect(fresh.indicatorCount, indicatorCatalog.length);
    for (var k = 0; k < indicatorCatalog.length; k++) {
      final a = c.plotValues(k), b = fresh.plotValues(k);
      for (var p = 0; p < a.length; p++) {
        final (x, y) = (a[p].last, b[p].last);
        expect(
            x.isNaN ? y.isNaN : (x - y).abs() <= 1e-6 * (1 + y.abs()), isTrue,
            reason: '${c.indicatorAt(k).id} plot $p: $x, $y');
      }
    }
  });

  testWidgets('a period changed while ticks come in', (tester) async {
    c.addIndicator(Rsi(14));
    await openSettings(tester, Rsi(14).id);
    final last = c.bars[299];
    for (final text in ['2', '21']) {
      c.updateLast(Bar(
          time: last.time,
          open: last.open,
          high: last.high + 1,
          low: last.low,
          close: last.high));
      await tester.enterText(field('Period'), text);
      c.updateLast(last);
      await tester.pump();
    }
    final fresh = TradingChartController(volume: false)
      ..setBars(sampleBars(300))
      ..addIndicator(Rsi(21));
    expect(c.plotValues(0)[0][299], closeTo(fresh.plotValues(0)[0][299], 1e-9));
  });

  testWidgets('names, categories and choices are translated', (tester) async {
    c.addIndicator(Vwap());
    late BuildContext inside;
    await pumpUi(tester, Builder(builder: (context) {
      inside = context;
      return const SizedBox.expand();
    }), translate: (s) => '[$s]');
    showIndicatorPicker(inside, controller: c, prefs: prefs);
    await tester.pumpAndSettle();
    expect(find.text('[Oscillators]'), findsOneWidget);
    expect(find.text('[Weighted moving average]'), findsOneWidget);
    Navigator.of(inside).pop();
    await tester.pumpAndSettle();
    showIndicatorSettings(inside, controller: c, id: Vwap().id);
    await tester.pumpAndSettle();
    for (final text in ['[Anchor]', '[day]', '[Hour offset]']) {
      expect(find.text(text), findsOneWidget);
    }
  });

  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('golden: Bollinger and VWAP settings $name', (tester) async {
      c
        ..addIndicator(Bollinger(20))
        ..addIndicator(Vwap());
      for (final (x, file) in [
        (Bollinger(20), 'bollinger'),
        (Vwap(), 'vwap'),
      ]) {
        await openSettings(tester, x.id, size: size);
        await expectLater(find.byType(WidgetsApp),
            matchesGoldenFile('goldens/settings_${file}_$name.png'));
        Navigator.of(page).pop();
        await tester.pumpAndSettle();
      }
    });
  }

  for (final (name, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('golden: indicator settings $name', (tester) async {
      c.addIndicator(Ema(20));
      await openSettings(tester, 'ema_20_close', size: size);
      await expectLater(find.byType(WidgetsApp),
          matchesGoldenFile('goldens/indicator_settings_$name.png'));
    });
  }
}
