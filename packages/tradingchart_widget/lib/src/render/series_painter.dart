import 'dart:ui';

import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/rendering.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import '../controller.dart';
import '../legend.dart';
import 'drawing_painter.dart';
import 'geometry.dart';
import 'scene.dart';

/// Per pane: own-scale indicators (volume), compared symbols and candles (main
/// pane), then the other indicators' fills, plots and levels. A few batched draw calls each.
class SeriesPainter extends CustomPainter {
  SeriesPainter(this.controller, {required this.formatPrice, this.fontFamily})
      : super(
            repaint: Listenable.merge(
                [controller, controller.viewport, controller.drawings]));

  final TradingChartController controller;
  final PriceFormatter formatPrice;
  final String? fontFamily;
  final _geometry = SeriesGeometry();
  final _shapes = ShapePainter();
  final _buffer = FloatBuffer();
  final _buffer2 = FloatBuffer();
  final _area = Paint()..style = PaintingStyle.fill;
  final _byColor = <int, FloatBuffer>{};
  final _fill = Paint()..style = PaintingStyle.fill;
  final _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.bevel
    ..strokeWidth = 1;

  @override
  void paint(Canvas canvas, Size size) {
    final scene = ChartScene.compute(controller, size);
    if (controller.bars.isEmpty) return;
    final t = controller.theme;
    _shapes.beginFrame(fontFamily);
    for (final pane in scene.panes) {
      if (pane.plot.isEmpty) continue;
      canvas.save();
      canvas.clipRect(pane.plot);
      final shapes = {
        for (final k in [...pane.indicators, ...pane.guests])
          k: scene.shapesOf(controller, pane, k, formatPrice)
      };
      // Areas go behind everything, or they would tint the bars.
      for (final k in shapes.keys) {
        _shapesOf(canvas, pane, k, shapes[k]!.where(_behind));
      }
      for (final k in pane.indicators) {
        if (pane.own.containsKey(k)) _indicator(canvas, scene, pane, k, t);
      }
      if (pane.isMain) {
        for (final line in scene.lines) {
          _compared(canvas, scene, pane, line);
        }
        _series(canvas, scene, pane, t);
      }
      for (final k in pane.indicators) {
        if (!pane.own.containsKey(k)) _indicator(canvas, scene, pane, k, t);
      }
      for (final k in shapes.keys) {
        _shapesOf(canvas, pane, k, shapes[k]!.where((s) => !_behind(s)));
      }
      final space = scene.space(controller, pane, formatPrice);
      final drawings = drawingsIn(controller, scene, pane);
      for (final (d, tool) in drawings) {
        _shapes.paint(canvas, tool.build(d, space.fixedIf(tool.paneFixed)),
            d.style, pane.plot);
      }
      for (final (d, tool) in drawings) {
        if (infoOf(tool, d) ?? false) {
          _shapes.paintInfo(canvas, d, space, controller.theme, pane.plot);
        }
      }
      canvas.restore();
    }
    _shapes.endFrame();
  }

  void dispose() => _shapes.dispose();

  /// The bars in the main pane, drawn as [TradingChartController.chartType].
  void _series(
      Canvas canvas, ChartScene scene, PaneScene pane, ChartTheme theme) {
    final t = theme.forType(controller.chartType);
    final bars = controller.seriesBars;
    final s = pane.price;
    final g = _geometry;
    switch (controller.chartType) {
      case ChartType.columns:
        buildColumns(
            g.upBodies, g.downBodies, bars, scene, s, pane.plot.bottom);
        _vertices(canvas, g.upBodies, t.upColor);
        _vertices(canvas, g.downBodies, t.downColor);
      case ChartType.highLow:
        buildHighLow(_buffer, bars, scene, s);
        _vertices(canvas, _buffer, t.lineColor);
      case ChartType.line:
        buildPolyline(_buffer, bars.close, scene, s);
        _segments(canvas, _buffer, t.lineColor, t.lineWidth);
      case ChartType.lineWithMarkers:
        buildPolyline(_buffer, bars.close, scene, s);
        _segments(canvas, _buffer, t.lineColor, t.lineWidth);
        if (scene.viewport.barSpacing >= 4) {
          buildPoints(_buffer, bars.close, scene, s);
          _points(canvas, _buffer, t.lineColor, t.lineWidth * 3);
        }
      case ChartType.stepLine:
        buildSteps(_buffer, bars.close, scene, s);
        _segments(canvas, _buffer, t.lineColor, t.lineWidth);
      case ChartType.area:
        final plot = pane.plot;
        final bottom = s.yToPrice(plot.bottom);
        buildBand(_buffer, bars.close, (_) => bottom, scene, s);
        if (!_buffer.isEmpty) {
          _area.shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(t.areaTopColor), Color(t.areaBottomColor)],
          ).createShader(plot);
          canvas.drawVertices(Vertices.raw(VertexMode.triangles, _buffer.view),
              BlendMode.srcOver, _area);
        }
        buildPolyline(_buffer, bars.close, scene, s);
        _segments(canvas, _buffer, t.lineColor, t.lineWidth);
      case ChartType.hlcArea:
        buildBand(_buffer, bars.high, bars.close, scene, s);
        _vertices(canvas, _buffer, t.hlcUpFillColor);
        buildBand(_buffer, bars.close, bars.low, scene, s);
        _vertices(canvas, _buffer, t.hlcDownFillColor);
        buildPolyline(_buffer, bars.high, scene, s);
        _segments(canvas, _buffer, t.upColor, 1);
        buildPolyline(_buffer, bars.low, scene, s);
        _segments(canvas, _buffer, t.downColor, 1);
        buildPolyline(_buffer, bars.close, scene, s);
        _segments(canvas, _buffer, t.lineColor, t.lineWidth);
      case ChartType.baseline:
        final plot = pane.plot;
        final baseY = plot.bottom - plot.height * t.baselineLevel;
        final base = s.yToPrice(baseY);
        buildBand(_buffer, bars.close, (_) => base, scene, s);
        buildPolyline(_buffer2, bars.close, scene, s);
        for (final (clip, fill, line) in [
          (
            Rect.fromLTRB(plot.left, plot.top, plot.right, baseY),
            t.baselineUpFillColor,
            t.baselineUpLineColor
          ),
          (
            Rect.fromLTRB(plot.left, baseY, plot.right, plot.bottom),
            t.baselineDownFillColor,
            t.baselineDownLineColor
          ),
        ]) {
          canvas.save();
          canvas.clipRect(clip);
          _vertices(canvas, _buffer, fill);
          _segments(canvas, _buffer2, line, t.lineWidth);
          canvas.restore();
        }
      case final type:
        final style = theme.styleOf(type);
        var colors = _barColors();
        if (controller.settledBricks case final settled?) {
          final own = colors;
          colors = (i) {
            final color = own?.call(i);
            if (i < settled) return color;
            final c = Color(
                color ?? (style.rises(bars, i) ? t.upColor : t.downColor));
            return c.withValues(alpha: c.a * 0.4).toARGB32();
          };
        }
        g.build(bars, scene, type: type, style: style, colorOf: colors);
        final ohlc = type == ChartType.bars;
        final spacing = scene.viewport.barSpacing;
        // Zoomed out there are only wicks: then they are the bars.
        final own = !ohlc && (style.wick || spacing >= 2);
        final width = ohlc && !style.thin
            ? (spacing * 0.25).floorToDouble().clamp(1.0, 8.0)
            : 1.0;
        _segments(canvas, g.upWicks, own ? t.upWickColor : t.upColor, width);
        _segments(
            canvas, g.downWicks, own ? t.downWickColor : t.downColor, width);
        _vertices(canvas, g.upBodies, t.upColor);
        _vertices(canvas, g.downBodies, t.downColor);
        _segments(canvas, g.upBorders, style.upBorderColor ?? t.upColor, 1);
        _segments(
            canvas, g.downBorders, style.downBorderColor ?? t.downColor, 1);
        g.own.forEach((color, b) {
          _segments(canvas, b.lines, color, width);
          _vertices(canvas, b.bodies, color);
        });
    }
  }

  /// The colours that indicators give the bars; null when none does.
  int? Function(int i)? _barColors() {
    final c = controller;
    final hidden = {for (final p in c.panes.panes) ...p.hidden};
    final all = [
      for (var k = c.indicatorCount - 1; k >= 0; k--)
        if (c.indicatorAt(k) case final x
            when x.colorsBars && !hidden.contains(x.id))
          k,
    ];
    if (all.isEmpty) return null;
    return (i) {
      for (final k in all) {
        if (c.barColorOf(k, i) case final color?) return color;
      }
      return null;
    };
  }

  void _compared(
      Canvas canvas, ChartScene scene, PaneScene pane, ComparedLine line) {
    final s = line.series, f = line.factor;
    final close = controller.comparedCloses(s.id, scene.range!.first);
    buildPolyline(_buffer, (i) => close(i) * f, scene, pane.price);
    _path(canvas, s.color, s.width);
  }

  /// The segments in [_buffer] as one line.
  void _path(Canvas canvas, int color, double width) {
    if (_buffer.isEmpty) return;
    _stroke
      ..color = Color(color)
      ..strokeWidth = width;
    canvas.drawPath(linePath(_buffer), _stroke);
  }

  void _indicator(
      Canvas canvas, ChartScene scene, PaneScene pane, int k, ChartTheme t) {
    final ind = controller.indicatorAt(k);
    final values = controller.plotValues(k);
    final s = pane.scaleOf(k);
    for (final f in ind.fills) {
      final b = f.plotB;
      final l = f.levelB;
      final below = f.colorBelow;
      buildFill(_buffer, values[f.plotA], scene, s,
          b: b == null ? null : values[b],
          level: l == null ? null : ind.levels[l].value,
          below: below == null ? null : _buffer2,
          shift: ind.plots[f.plotA].shift);
      _vertices(canvas, _buffer, f.color);
      if (below != null) _vertices(canvas, _buffer2, below);
    }
    for (var p = 0; p < ind.plots.length; p++) {
      switch (ind.plots[p]) {
        case LinePlot(:final color, :final width, dots: true, :final shift):
          final v = values[p];
          buildPoints(_buffer, (i) => v[i], scene, s, shift);
          _points(canvas, _buffer, color, width);
        case LinePlot(:final color, :final width, :final dash, :final shift):
          buildLine(_buffer, values[p], scene, s, shift);
          if (dash == LineDash.solid) {
            _path(canvas, color, width);
            continue;
          }
          final (on, period) = dashPattern(dash, width);
          dashSegments(_buffer, _buffer2,
              on: on,
              period: period,
              top: pane.plot.top - width,
              bottom: pane.plot.bottom + width);
          _dashes(canvas, _buffer2, color, width, dash);
        case final HistogramPlot h:
          buildHistogram(_byColor, values[p], h, controller.bars, scene, s, t);
          _byColor.forEach((color, b) => _vertices(canvas, b, color));
      }
    }
    for (final l in ind.levels) {
      final y = s.priceToY(l.value);
      _buffer.clear();
      if (l.dash == LineDash.solid) {
        _buffer.line(pane.plot.left, y, pane.plot.right, y);
      } else {
        final (on, period) = dashPattern(l.dash, l.width);
        dashLine(_buffer, pane.plot.left, y, pane.plot.right, y,
            on: on, period: period);
      }
      _dashes(canvas, _buffer, l.color, l.width, l.dash);
    }
  }

  static bool _behind(Shape s) => s is FillShape && !s.over;

  void _shapesOf(Canvas canvas, PaneScene pane, int k, Iterable<Shape> shapes) {
    if (shapes.isEmpty) return;
    _shapes.paint(canvas, shapes.toList(), controller.indicatorAt(k).shapeStyle,
        pane.plot);
  }

  void _vertices(Canvas canvas, FloatBuffer b, int color) {
    if (b.isEmpty) return;
    _fill.color = Color(color);
    canvas.drawVertices(
        Vertices.raw(VertexMode.triangles, b.view), BlendMode.srcOver, _fill);
  }

  void _segments(Canvas canvas, FloatBuffer b, int color, double width) {
    if (b.isEmpty) return;
    _stroke
      ..color = Color(color)
      ..strokeWidth = width;
    canvas.drawRawPoints(PointMode.lines, b.view, _stroke);
  }

  /// Like [_segments], with round dots.
  void _dashes(
      Canvas canvas, FloatBuffer b, int color, double width, LineDash dash) {
    if (dash == LineDash.dotted) _stroke.strokeCap = StrokeCap.round;
    _segments(canvas, b, color, width);
    _stroke.strokeCap = StrokeCap.butt;
  }

  void _points(Canvas canvas, FloatBuffer b, int color, double size) {
    if (b.isEmpty) return;
    _stroke
      ..color = Color(color)
      ..strokeWidth = size
      ..strokeCap = StrokeCap.round;
    canvas.drawRawPoints(PointMode.points, b.view, _stroke);
    _stroke.strokeCap = StrokeCap.butt;
  }

  @override
  bool shouldRepaint(SeriesPainter oldDelegate) =>
      oldDelegate.controller != controller;
}
