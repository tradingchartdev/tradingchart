import 'dart:typed_data';
import 'dart:ui' hide TextStyle;

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;
import 'package:flutter/services.dart' show JSONMessageCodec;
import 'package:flutter/widgets.dart' show CustomPaint, CustomPainter;
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/drawing_painter.dart';
import 'package:tradingchart_widget/src/render/geometry.dart';
import 'package:tradingchart_widget/src/render/overlay_painter.dart';
import 'package:tradingchart_widget/src/render/scene.dart';
import 'package:tradingchart_widget/src/render/series_painter.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

void main() {
  test('clipSegment keeps the part inside the rect', () {
    const r = Rect.fromLTRB(0, 0, 100, 100);
    expect(clipSegment((x: 10.0, y: 10.0), (x: 90.0, y: 90.0), 0, 1, r),
        (0.0, 1.0));
    expect(clipSegment((x: -50.0, y: 50.0), (x: 50.0, y: 50.0), 0, 1, r),
        (0.5, 1.0));
    // An endless horizontal line through x = 40 + t.
    final h = clipSegment((x: 40.0, y: 30.0), (x: 41.0, y: 30.0),
        double.negativeInfinity, double.infinity, r)!;
    expect(40 + h.$1, 0);
    expect(40 + h.$2, 100);
    expect(
        clipSegment((x: 200.0, y: 0.0), (x: 300.0, y: 0.0), 0, 1, r), isNull);
    expect(
        clipSegment((x: 5.0, y: 5.0), (x: 5.0, y: 5.0), double.negativeInfinity,
            double.infinity, r),
        isNull);
  });

  test('dashLine takes its pattern', () {
    final b = FloatBuffer();
    dashLine(b, 0, 0, 20, 0, on: 2, period: 10);
    expect(b.view.toList(), [0, 0, 2, 0, 10, 0, 12, 0]);
  });

  test('drawingsIn: shown drawings of a pane, bottom first', () {
    final c = TradingChartController()..setBars(sampleBars(100));
    Drawing d(String id,
            {String pane = 'main',
            int z = 0,
            bool hidden = false,
            String tool = 'trendLine',
            int anchors = 2,
            List<TimeframeRange> visibleOn = const []}) =>
        Drawing(
            id: id,
            tool: tool,
            paneId: pane,
            z: z,
            hidden: hidden,
            visibleOn: visibleOn,
            anchors: [
              for (var k = 0; k < anchors; k++)
                (time: c.bars.time(k), price: 100.0)
            ]);
    c.setDrawings(DrawingSet([
      d('top', z: 2),
      d('a'),
      d('b'),
      d('gone', pane: 'nope'),
      d('hidden', hidden: true),
      d('short', anchors: 1),
      d('unknownTool', tool: 'gizmo'),
      d('hourly', visibleOn: const [TimeframeRange(TimeframeUnit.hours, 1, 4)]),
    ]));
    final scene = ChartScene.compute(c, const Size(800, 400));
    expect([for (final (x, _) in drawingsIn(c, scene, scene.main)) x.id],
        ['a', 'b', 'gone', 'top']);
    expect(scene.paneFor('nope'), same(scene.main));
    c.hideAll = true;
    expect(drawingsIn(c, scene, scene.main), isEmpty);
  });

  group('ShapePainter', () {
    const plot = Rect.fromLTRB(0, 0, 400, 200);
    Calls paint(List<Shape> shapes,
        {DrawingStyle style = const DrawingStyle()}) {
      final calls = Calls();
      ShapePainter().paint(calls, shapes, style, plot);
      return calls;
    }

    const a = (x: 0.0, y: 0.0), b = (x: 100.0, y: 0.0);

    test('a shape colour replaces the style colour', () {
      final calls = paint(const [
        Segment(a, b, color: 0xFF112233),
        Segment(a, b),
        FillShape([a, b, (x: 50, y: 50)], color: 0xFF445566),
      ]);
      expect(calls.lines.map((l) => l.$1), [0xFF112233, 0xFF2962FF]);
      expect(calls.paths.single.$1, 0xFF445566);
    });

    test('a segment dash replaces the style dash', () {
      final calls = paint(const [Segment(a, b, dash: LineDash.dashed)]);
      expect(calls.lines.single.$2.length, 4 * 10); // 6 on, 4 off
    });

    const dashed = DrawingStyle(dash: LineDash.dashed);
    double painted(Calls c) {
      var sum = 0.0;
      for (final (_, p) in c.lines) {
        for (var k = 0; k < p.length; k += 4) {
          sum += (Offset(p[k + 2], p[k + 3]) - Offset(p[k], p[k + 1])).distance;
        }
      }
      return sum;
    }

    test('dashes run on from one segment to the next', () {
      final calls = paint([
        for (var i = 0; i < 25; i++)
          Segment((x: i * 4.0, y: 0), (x: i * 4.0 + 4, y: 0),
              dash: LineDash.dashed, along: i * 4)
      ]);
      expect(painted(calls), closeTo(60, 0.01));
    });

    test('dashes run on across the points of a curve', () {
      final short = [for (var i = 0; i <= 100; i++) (x: i * 2.0, y: 10.0)];
      expect(painted(paint([Polyline(short)], style: dashed)), closeTo(120, 1));
      const c = (x: 200.0, y: 100.0);
      expect(painted(paint(const [Arc(c, 50, 0, 3.14159265)], style: dashed)),
          closeTo(157 * 0.6, 4));
      expect(painted(paint(const [Ellipse(c, 50, 50)], style: dashed)),
          closeTo(314 * 0.6, 4));
    });

    test('a translucent stroke is one path', () {
      final calls = paint(const [
        Polyline([a, b, (x: 100, y: 50)], color: 0x66FF0000)
      ]);
      expect(calls.paths.length, 1);
      expect(calls.lines, isEmpty);
    });

    test('a text box fits the measured text', () {
      final tp = TextPainter(
          text: const TextSpan(text: 'Hello', style: TextStyle(fontSize: 12)),
          textDirection: TextDirection.ltr)
        ..layout();
      final calls = paint(const [
        TextShape((x: 100, y: 100), 'Hello',
            size: 12, background: 0xFF000000, border: 0xFFFFFFFF, padding: 6)
      ]);
      expect(calls.rects.length, 2); // background, then border
      for (final (_, r) in calls.rects) {
        expect(r.width, closeTo(tp.width + 12, 0.01));
        expect(r.left, 94);
      }
    });

    test('texts are laid out once and only near the pane', () {
      final painter = ShapePainter();
      final calls = Calls();
      const shapes = [
        Segment(a, b, extendEnd: true),
        TextShape((x: 100, y: 100), 'Same', size: 12),
        TextShape((x: 100, y: 120), 'Same', size: 12),
        TextShape((x: 5000, y: 100), 'Far', size: 12),
      ];
      void frame(List<Shape> shapes) {
        painter.beginFrame();
        painter.paint(calls, shapes, const DrawingStyle(), plot);
        painter.endFrame();
      }

      frame(shapes);
      frame(shapes);
      expect(calls.paragraphs.length, 4);
      expect(calls.paragraphs.toSet().length, 1);
      frame(const [
        TextShape((x: 100, y: 100), 'Same', size: 12, color: 0xFFFF0000),
        TextShape((x: 100, y: 100), 'Same', size: 13),
      ]);
      expect(calls.paragraphs.toSet().length, 3);
      painter.dispose();
    });

    test('turned text is painted turned, also where only that is seen', () {
      // From far below the pane up into it.
      final calls =
          paint([TextShape((x: 100, y: 500), 'M' * 40, size: 10, turn: -1.5)]);
      expect(calls.paragraphs, hasLength(1));
      expect(calls.turns, [-1.5]);
      expect(
          paint(const [TextShape((x: 9, y: 9), 'M', size: 10)]).turns, isEmpty);
    });

    test('far anchors: the part in the pane is painted', () {
      const far = -1.6e7;
      final calls = paint(const [
        Segment((x: far, y: 50), (x: 200, y: 50)),
        FillShape([
          (x: far, y: 0),
          (x: 100, y: 0),
          (x: 100, y: 100),
          (x: far, y: 100),
        ]),
      ]);
      expect(calls.lines.single.$2, [0, 50, 200, 50]);
      final box = calls.paths.single.$2.getBounds();
      expect(box.left, -10);
      expect((box.top, box.right, box.bottom), (0, 100, 100));
      final translucent = paint(const [
        Polyline([(x: far, y: 50), (x: 200, y: 50)], color: 0x662962FF)
      ]);
      expect(translucent.lines.single.$2, [0, 50, 200, 50]);
    });

    test('wide text is painted while part of it can be in the pane', () {
      // The test font is 1 em per character, as in Chinese or Japanese.
      expect(
          paint([TextShape((x: -350, y: 100), 'M' * 40, size: 14)])
              .paragraphs
              .length,
          1);
      expect(
          paint([TextShape((x: 100, y: 330), 'M\n' * 20, size: 14)])
              .paragraphs
              .length,
          1);
    });

    test('unusable shapes are skipped, the rest is painted', () {
      final calls = paint(const [
        Segment((x: double.nan, y: 0), b),
        FillShape([a, b, (x: 0, y: double.negativeInfinity)]),
        Segment(a, b),
      ]);
      expect(calls.lines.single.$2, [0, 0, 100, 0]);
      expect(calls.paths, isEmpty);
    });
  });

  group('info box', () {
    const plot = Rect.fromLTRB(0, 0, 400, 200), box = Size(100, 30);
    Rect? at((double, double) a, (double, double) b, [Rect in_ = plot]) =>
        infoRect((x: a.$1, y: a.$2), (x: b.$1, y: b.$2), box, in_);

    test('sits past the end, back over the line', () {
      expect(at((50, 150), (200, 100)), const Rect.fromLTRB(100, 58, 200, 88));
      expect(at((50, 50), (200, 100)), const Rect.fromLTRB(100, 112, 200, 142));
      expect(at((350, 150), (200, 100)), const Rect.fromLTRB(200, 58, 300, 88));
    });

    test('on the other side without room, always inside the pane', () {
      expect(at((50, 150), (200, 10)), const Rect.fromLTRB(200, 22, 300, 52));
      expect(at((50, 50), (200, 190)), const Rect.fromLTRB(200, 148, 300, 178));
      expect(at((10, 150), (30, 100))!.left, 0);
      expect(at((390, 150), (380, 100))!.right, 400);
      expect(at((0, 9), (20, 5), const Rect.fromLTRB(0, 0, 40, 20)),
          Offset.zero & box);
    });

    test('goes away with the end of the line', () {
      expect(at((50, 150), (401, 100)), isNull);
      expect(at((50, 150), (200, -1)), isNull);
      expect(at((50, 150), (double.nan, 100)), isNull);
    });

    late TradingChartController c;
    setUp(() => c = TradingChartController(volume: false)
      ..setBars(sampleBars(100))
      ..addIndicator(Osc())
      ..pip = 0.0001);

    Drawing line(String tool,
            {Map<String, Object?> props = const {}, String pane = 'main'}) =>
        Drawing(id: 'd', tool: tool, paneId: pane, props: props, anchors: [
          for (final i in [60, 80])
            (time: c.bars.time(i), price: c.bars.close(70))
        ]);

    String format(double p) => p.toStringAsFixed(5);
    (int, int) boxes() {
      final below = Calls(), above = Calls();
      SeriesPainter(c, formatPrice: format).paint(below, const Size(800, 400));
      OverlayPainter(c,
              formatPrice: format,
              formatTime: (t) => '$t',
              clock: DateTime.now,
              tick: ValueNotifier(0))
          .paint(above, const Size(800, 400));
      return (below.boxes, above.boxes);
    }

    test('while selected, or always', () {
      c.setDrawings(DrawingSet([line('trendLine')]));
      expect(boxes(), (0, 0));
      c.select('d');
      expect(boxes(), (0, 1));
      c.setDrawings(DrawingSet([
        line('trendLine', props: {'info': true})
      ]));
      expect(boxes(), (1, 0));
      c.select('d');
      expect(boxes(), (1, 0)); // not twice
      c.setDrawings(DrawingSet([line('infoLine')])); // saved before the switch
      expect(boxes(), (1, 0));
      c.setDrawings(DrawingSet([line('priceRange')]));
      c.select('d');
      expect(boxes(), (0, 0));
    });

    test('while placing, from the second anchor on', () {
      c.startDrawing('parallelChannel');
      c.placeAnchor((time: c.bars.time(60), price: 100), 'main');
      final one = c.placing.value!.anchors.length;
      expect(boxes(), (0, one > 1 ? 1 : 0));
      c.placeAnchor((time: c.bars.time(80), price: 100), 'main');
      expect(boxes(), (0, 1));
    });

    test('pips only of prices', () {
      final scene = ChartScene.compute(c, const Size(800, 400));
      expect(scene.space(c, scene.main).pip, 0.0001);
      expect(scene.space(c, scene.main, format).pip, 0.0001);
      expect(scene.space(c, scene.panes.last, format).pip, isNull);
      expect(() => c.pip = 0, throwsArgumentError);
      c.pip = null;
      expect(scene.space(c, scene.main).pip, isNull);
    });
  });

  testWidgets('a font that loads late is used', (tester) async {
    final c = TradingChartController()..setBars(sampleBars(100));
    await tester.pumpWidget(host(TradingChart(controller: c)));
    List<CustomPainter?> painters() => [
          for (final p in tester.widgetList<CustomPaint>(find.descendant(
              of: find.byType(TradingChart),
              matching: find.byType(CustomPaint))))
            p.painter
        ];
    final before = painters().whereType<SeriesPainter>().single;
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/system',
        const JSONMessageCodec().encodeMessage({'type': 'fontsChange'}),
        (_) {});
    await tester.pump();
    expect(painters().whereType<SeriesPainter>().single, isNot(same(before)));
  });

  testWidgets('clicks placed so far are joined until the tool can draw',
      (tester) async {
    final c = TradingChartController()..setBars(sampleBars(100));
    c.drawingTools.register(const FiveClicks());
    c.startDrawing('five');
    final times = [for (var i = 60; i < 63; i++) c.bars.time(i)];
    for (final t in times) {
      c.placeAnchor((time: t, price: 100), 'main');
    }
    final overlay = OverlayPainter(c,
        formatPrice: (p) => '$p',
        formatTime: (t) => '$t',
        clock: DateTime.now,
        tick: ValueNotifier(0));
    final calls = Calls();
    overlay.paint(calls, const Size(800, 400));
    // Two joining lines in the style's colour.
    expect(calls.lines.where((l) => l.$1 == 0xFF2962FF).single.$2.length, 8);
  });
}

final class FiveClicks extends DrawingTool {
  const FiveClicks();
  @override
  String get type => 'five';
  @override
  int get anchorCount => 5;
  @override
  List<Shape> build(Drawing d, PaneSpace space) => const [];
}

/// Records colours and geometry instead of painting.
class Calls extends Fake implements Canvas {
  final lines = <(int, List<double>)>[];
  final paths = <(int, Path)>[];
  final rects = <(int, Rect)>[];
  final paragraphs = <Paragraph>[];
  final turns = <double>[];
  int boxes = 0;

  @override
  void drawRawPoints(PointMode mode, Float32List points, Paint paint) =>
      lines.add((paint.color.toARGB32(), [...points]));
  @override
  void drawPath(Path path, Paint paint) =>
      paths.add((paint.color.toARGB32(), path));
  @override
  void drawRect(Rect rect, Paint paint) =>
      rects.add((paint.color.toARGB32(), rect));
  @override
  void rotate(double radians) => turns.add(radians);
  @override
  void drawRRect(RRect rrect, Paint paint) => boxes++;
  @override
  void drawParagraph(Paragraph p, Offset offset) => paragraphs.add(p);
  @override
  void noSuchMethod(Invocation i) {}
}
