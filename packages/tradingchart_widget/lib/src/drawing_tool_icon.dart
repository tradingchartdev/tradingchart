import 'package:flutter/widgets.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'render/drawing_painter.dart';

/// A tool's icon, drawn by the tool itself.
class DrawingToolIcon extends StatelessWidget {
  const DrawingToolIcon(
      {super.key,
      required this.tool,
      this.anchors,
      required this.color,
      this.size = 24});

  final DrawingTool tool;

  /// Where the tool's anchors go, as shares of the icon: time 0 (left) to 1,
  /// price 0 (bottom) to 1. Default: a rising zigzag.
  final List<Anchor>? anchors;
  final int color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _IconPainter(tool, anchors, color),
      );
}

/// Tools draw at this size, then the canvas is scaled to the icon's.
const _side = 100.0;

/// Bars for tools that read them, one per pixel of [_side].
final _bars = BarSeries()
  ..setAll([
    for (var i = 0; i <= 100; i++)
      () {
        final p = i * 0.6 + 20 + (i % 20 < 10 ? 8.0 : -8.0);
        return Bar(time: i * 60000, open: p, high: p, low: p, close: p);
      }()
  ]);

final class _IconPainter extends CustomPainter {
  const _IconPainter(this.tool, this.anchors, this.color);

  final DrawingTool tool;
  final List<Anchor>? anchors;
  final int color;

  List<Anchor> _default() {
    final n = tool.minAnchors < 3 && tool.anchorCount < 0 ? 4 : tool.minAnchors;
    if (n == 1) return const [(time: 0.5, price: 0.5)];
    return [
      for (var i = 0; i < n; i++)
        (
          time: 0.1 + 0.8 * i / (n - 1),
          price: n == 2 ? 0.1 + 0.8 * i : (i.isEven ? 0.2 : 0.8)
        )
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final space = PaneSpace(
            bars: _bars,
            viewport: const ChartViewport(barSpacing: 1, rightIndex: 99.5),
            width: _side,
            scale: const PriceScale(top: 0, bottom: _side, min: 0, max: 100),
            interval: 60000)
        .fixedIf(tool.paneFixed);
    final drawing = Drawing(
      id: 'icon',
      tool: tool.type,
      anchors: [
        for (final a in anchors ?? _default())
          tool.paneFixed
              ? (time: a.time, price: 1 - a.price)
              : (time: a.time * 100 * 60000, price: a.price * 100)
      ],
      style: tool.defaultStyle,
      props: tool.defaultProps,
    );
    final shapes = tool.build(drawing, space);
    final fill = argbWithAlpha(color, 0x40);
    final onlyText = shapes.every((s) => s is TextShape);
    const area = Rect.fromLTWH(0, 0, _side, _side);
    canvas
      ..save()
      ..scale(size.width / _side, size.height / _side)
      ..clipRect(area);
    final painter = ShapePainter()..beginFrame();
    painter.paint(
        canvas,
        [
          for (final s in shapes)
            if (_plain(s, onlyText) case final shape?) shape
        ],
        DrawingStyle(
            lineColor: color, lineWidth: 6, fillColor: fill, textColor: color),
        area);
    painter
      ..endFrame()
      ..dispose();
    canvas.restore();
  }

  /// [s] in the icon's own colours. Texts are too small to read here: only
  /// text tools keep one, as a large letter.
  Shape? _plain(Shape s, bool onlyText) => switch (s) {
        Segment() =>
          Segment(s.a, s.b, extendStart: s.extendStart, extendEnd: s.extendEnd),
        Polyline() => Polyline(s.points),
        Polygon() => Polygon(s.points),
        Ellipse() => Ellipse(s.center, s.rx, s.ry, rotation: s.rotation),
        Arc() => Arc(s.center, s.radius, s.start, s.sweep),
        FillShape() => FillShape(s.points),
        TextShape() when onlyText || s.border != null || s.background != null =>
          TextShape(onlyText ? const (x: _side / 2, y: _side / 2) : s.at, 'T',
              size: onlyText ? 80 : 36,
              align: ShapeTextAlign.center,
              border: onlyText ? null : color),
        TextShape() => null,
      };

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.tool != tool || old.anchors != anchors || old.color != color;
}
