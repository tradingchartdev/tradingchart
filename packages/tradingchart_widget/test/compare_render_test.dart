import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/scene.dart';
import 'package:tradingchart_widget/src/render/tags.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

const size = Size(600, 300), mainId = PaneLayout.mainId;

/// Main bars closing at [f], a minute apart.
List<Bar> bars(int n, double Function(int i) f, {int from = 0}) => [
      for (var i = from; i < from + n; i++)
        Bar(
            time: i * 60000,
            open: f(i),
            high: f(i),
            low: f(i),
            close: f(i),
            volume: 1)
    ];

TradingChartController chart(List<Bar> main, Map<String, List<Bar>> lines,
    {PriceScaleSettings? scale, ChartTheme theme = ChartTheme.dark}) {
  const colors = [0xFFE8710A, 0xFFA45EE5, 0xFF0097A7, 0xFFEC407A, 0xFF8D8D00];
  final c = TradingChartController(theme: theme)..setBars(main);
  for (final (i, id) in lines.keys.indexed) {
    c
      ..addCompared(ComparedSeries(id: id, color: colors[i]))
      ..setComparedBars(id, lines[id]!);
  }
  if (scale != null) c.setScale(mainId, scale);
  return c;
}

void main() {
  ChartScene sceneOf(TradingChartController c) => ChartScene.compute(c, size);

  /// Where line [k] is at bar [i].
  double yOf(TradingChartController c, int i, [int k = 0]) {
    final scene = sceneOf(c), l = scene.lines[k];
    return scene.main.price
        .priceToY(c.comparedCloses(l.series.id, i)(i) * l.factor);
  }

  for (final mode in ScaleMode.values) {
    for (final inverted in [false, true]) {
      test('${mode.name}${inverted ? ', inverted' : ''}: meets the main price',
          () {
        final c = chart(bars(300, (i) => 1 + i / 100),
            {'x': bars(300, (i) => 40000 + i * 100)},
            scale: PriceScaleSettings(mode: mode, inverted: inverted));
        for (final right in [299.0, 150.0]) {
          c.viewport.value = ChartViewport(barSpacing: 8, rightIndex: right);
          final scene = sceneOf(c), at = scene.baseIndex!;
          expect(scene.xOf(at), inInclusiveRange(0, 8));
          expect(yOf(c, at),
              closeTo(scene.main.price.priceToY(c.bars.close(at)), 1e-6));
          final l = scene.lines.single, i = at + 40;
          final change = (40000 + i * 100) / (40000 + at * 100);
          expect(
              l.change(40000.0 + i * 100), closeTo((change - 1) * 100, 1e-9));
          expect(
              yOf(c, i),
              closeTo(
                  scene.main.price.priceToY(c.bars.close(at) * change), 1e-6));
        }
      });
    }
  }

  test('starts later: at the main base; after the screen: no line', () {
    final c = chart(bars(100, (_) => 10), {
      'x': bars(10, (i) => 5.0 + i, from: 90),
    });
    final scene = sceneOf(c);
    expect(yOf(c, 90), closeTo(scene.main.price.priceToY(10), 1e-6));
    expect(scene.lines.single.base, 95);
    c.viewport.value = const ChartViewport(barSpacing: 8, rightIndex: 80);
    expect(sceneOf(c).lines, isEmpty);
  });

  test('automatic scaling holds the lines on the screen, not hidden ones', () {
    // One flat, one that falls to a tenth, one that triples.
    final c = chart(bars(60, (_) => 10), {
      'down': bars(60, (i) => i < 30 ? 100 : 10),
      'up': bars(60, (i) => i < 30 ? 1 : 3),
    });
    var p = sceneOf(c).main.price;
    expect((p.min < 1, p.max > 30), (true, true));
    for (final s in c.comparison.series) {
      c.changeCompared(s.copyWith(hidden: true));
    }
    expect(sceneOf(c).lines, isEmpty);
    p = sceneOf(c).main.price;
    expect((p.min > 9, p.max < 11), (true, true));
    c
      ..changeCompared(c.comparison.series.first.copyWith(hidden: false))
      ..setScale(mainId, c.panes.main.scale.manual(9, 12));
    p = sceneOf(c).main.price;
    expect((p.min, p.max), (9, 12));
  });

  test('the base is the drawn close: Heikin Ashi, lines', () {
    for (final type in [ChartType.heikinAshi, ChartType.line]) {
      final c = TradingChartController()
        ..setBars(sampleBars(100))
        ..chartType = type
        ..addCompared(const ComparedSeries(id: 'x', color: 1))
        ..setComparedBars('x', sampleBars(100, seed: 5));
      final scene = sceneOf(c), at = scene.baseIndex!;
      expect(yOf(c, at),
          closeTo(scene.main.price.priceToY(c.seriesBars.close(at)), 1e-6));
    }
  });

  test('a base that is not above zero gives no line', () {
    for (final (main, own) in [
      (10.0, 0.0),
      (10.0, -4.0),
      (0.0, 5.0),
      (-3.0, 5.0)
    ]) {
      final c = chart(bars(50, (_) => main), {'x': bars(50, (_) => own)});
      expect(sceneOf(c).lines, isEmpty, reason: '$main $own');
    }
    final c = chart(
        bars(50, (_) => 10), {'x': bars(50, (i) => i < 40 ? 5 : -5)},
        scale: const PriceScaleSettings(mode: ScaleMode.log));
    expect(sceneOf(c).main.price.mode, ScaleMode.linear);
    expect(yOf(c, 49).isFinite, isTrue);
  });

  testWidgets('no bars, no plot', (tester) async {
    for (final (main, s) in [
      (bars(0, (_) => 1), size),
      (bars(50, (_) => 1), Size.zero),
      (bars(50, (_) => 1), const Size(70, 30))
    ]) {
      final c = chart(main, {'x': bars(50, (_) => 1), 'y': const []});
      await tester.pumpWidget(host(TradingChart(controller: c), size: s));
      expect(tester.takeException(), isNull);
    }
  });

  group('spreadTags', () {
    List<double?> spread(List<double> wanted,
            {double bottom = 200, ({double top, double bottom})? taken}) =>
        spreadTags(wanted, 20, top: 0, bottom: bottom, taken: taken);

    test('alone it stays, equal ones move apart', () {
      expect(spread([]), isEmpty);
      expect(spread([77]), [77]);
      expect(spread([100, 100, 100]), [100, 120, 140]);
      expect(spread([0, 5]), [10, 30]);
      expect(spread([200, 195]), [190, 170]);
    });

    test('around the main price', () {
      const taken = (top: 90.0, bottom: 110.0);
      expect(spread([95, 105], taken: taken), [80, 120]);
      expect(spread([100], taken: taken), [120]);
      expect(spread([100], taken: (top: 90, bottom: 130)), [140]);
      expect(spread([20, 180], taken: taken), [20, 180]);
      // No room below: above.
      expect(spread([195, 196], taken: (top: 170, bottom: 200)), [140, 160]);
    });

    test('no room', () {
      expect(spread([5, 5, 5], bottom: 40).nonNulls, hasLength(2));
      expect(spread([5], bottom: 19), [null]);
      expect(spread([5], taken: (top: -5, bottom: 205)), [null]);
    });

    test('never over each other', () {
      final rng = Random(4);
      for (var round = 0; round < 500; round++) {
        final bottom = rng.nextInt(200).toDouble();
        final at = rng.nextDouble() * bottom;
        final taken = rng.nextBool()
            ? null
            : (top: at - 10, bottom: at + (rng.nextBool() ? 10 : 30));
        final wanted = [
          for (var i = rng.nextInt(6); i > 0; i--) rng.nextDouble() * bottom
        ];
        final out = spread(wanted, bottom: bottom, taken: taken);
        final shown = out.nonNulls.toList()..sort();
        for (final (i, y) in shown.indexed) {
          expect(y, inInclusiveRange(10 - 1e-6, bottom - 10 + 1e-6));
          if (i > 0) expect(y - shown[i - 1], greaterThanOrEqualTo(20 - 1e-6));
          if (taken != null) {
            expect(y <= taken.top - 10 + 1e-6 || y >= taken.bottom + 10 - 1e-6,
                isTrue);
          }
        }
        if (taken == null) {
          expect(shown.length, min(wanted.length, (bottom / 20).floor()));
          if (shown.length == wanted.length) {
            for (var a = 0; a < wanted.length; a++) {
              for (var b = 0; b < wanted.length; b++) {
                if (wanted[a] < wanted[b]) expect(out[a]!, lessThan(out[b]!));
              }
            }
          }
        }
      }
    });
  });

  group('goldens', () {
    Future<void> shoot(
        WidgetTester tester, TradingChartController c, String name,
        {Size size = size, bool countdown = false}) async {
      if (countdown) c.interval = const Duration(minutes: 1);
      final last = c.bars.time(c.bars.length - 1).toInt();
      await tester.pumpWidget(host(
          TradingChart(
              controller: c,
              clock: () => DateTime.fromMillisecondsSinceEpoch(
                  last + (countdown ? 20000 : 90000000),
                  isUtc: true)),
          size: size));
      await expectLater(
          find.byType(TradingChart), matchesGoldenFile('goldens/$name.png'));
      await tester.pumpWidget(const SizedBox());
    }

    Map<String, List<Bar>> three() => {
          'one': sampleBars(120, seed: 2),
          'two': sampleBars(120, seed: 3),
          'three': sampleBars(120, seed: 6),
        };

    testWidgets('percent', (tester) async {
      await shoot(tester, chart(sampleBars(120), three()), 'compare_percent',
          countdown: true);
      await shoot(
          tester,
          chart(sampleBars(120), three(), theme: ChartTheme.light),
          'compare_percent_light');
    });

    testWidgets('logarithmic', (tester) async {
      await shoot(
          tester,
          chart(sampleBars(120), three(),
              scale: const PriceScaleSettings(mode: ScaleMode.log)),
          'compare_log');
    });

    testWidgets('five tags at one price', (tester) async {
      await shoot(
          tester,
          chart(sampleBars(120), {
            for (var i = 0; i < 5; i++) 'S$i': sampleBars(120),
          }),
          'compare_five_tags',
          countdown: true);
    });

    testWidgets('a white line', (tester) async {
      final c = chart(sampleBars(120), {'w': sampleBars(120, seed: 2)});
      c.changeCompared(
          c.comparison.series.single.copyWith(color: 0xFFFFFFFF, width: 4));
      await shoot(tester, c, 'compare_white');
    });
  });
}
