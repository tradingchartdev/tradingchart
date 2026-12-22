import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'controller.dart';
import 'drawing_controls.dart';
import 'render/scene.dart';

/// How far [MagnetMode.weak] pulls, in pixels.
const magnetDistance = 20.0;

/// Pixels a pointer of [kind] may miss a drawing by: 16 touch, 8 otherwise.
double hitTolerance(PointerDeviceKind kind) =>
    kind == PointerDeviceKind.touch ? 16 : 8;

/// Pointer handling for drawings. TradingChartState asks it before its own
/// gestures; methods that return true took the event.
final class DrawingInput {
  DrawingInput(this.c);

  final TradingChartController c;

  Offset _start = Offset.zero;
  bool _moved = false;

  /// Touch while placing: where the pending anchor was at pointer down.
  Pt? _pendingFrom;

  /// Takes [e] when it starts a drawing gesture. Mouse placing goes through
  /// [tap] and [hover]; a touch while anchors are being placed is taken here.
  bool down(PointerDownEvent e, ChartScene scene) {
    _start = e.localPosition;
    _moved = false;
    _pendingFrom = null;
    if (c.activeTool == null) return false;
    final p = c.placing.value;
    if (e.kind != PointerDeviceKind.touch || p == null) return false;
    _pendingFrom =
        scene.space(c, scene.paneFor(p.paneId)).toPixel(p.anchors.last);
    return true;
  }

  void move(PointerMoveEvent e, ChartScene scene) {
    final delta = e.localPosition - _start;
    if (!_moved && delta.distance <= kTouchSlop) return;
    _moved = true;
    final from = _pendingFrom;
    final p = c.placing.value;
    if (from == null || p == null) return;
    final pane = scene.paneFor(p.paneId);
    c.movePendingAnchor(scene.space(c, pane).toAnchor(snap(
        Offset(from.x + delta.dx, from.y + delta.dy), pane, scene,
        ref: _lastPlaced(scene))));
  }

  /// Ends the gesture [down] took. True when the pointer did not move: the
  /// caller handles it as a tap.
  bool up(PointerEvent e) {
    final from = _pendingFrom;
    _pendingFrom = null;
    if (e is! PointerUpEvent) return false;
    final p = c.placing.value;
    if (from != null && _moved && p != null) {
      c.placeAnchor(p.anchors.last, p.paneId);
    }
    return !_moved;
  }

  /// A tap in a pane while a tool is active: places an anchor, or finishes
  /// an open-ended tool on a double tap. True when used.
  bool tap(PointerUpEvent e, ChartScene scene, {required bool isDouble}) {
    final j = scene.frame.paneAt(e.localPosition);
    final type = c.activeTool;
    if (j == null || type == null) return false;
    final p = c.placing.value;
    if (isDouble && p != null && (c.drawingTools[type]?.anchorCount ?? 0) < 0) {
      c.finishDrawing();
      return true;
    }
    final pane = p == null ? scene.panes[j] : scene.paneFor(p.paneId);
    c.placeAnchor(
        scene.space(c, pane).toAnchor(
            snap(e.localPosition, pane, scene, ref: _lastPlaced(scene))),
        p?.paneId ?? pane.pane.id);
    return true;
  }

  /// Mouse hover while placing: the pending anchor follows the pointer.
  void hover(Offset pos, ChartScene scene) {
    final p = c.placing.value;
    if (c.activeTool == null || p == null) return;
    final pane = scene.paneFor(p.paneId);
    c.movePendingAnchor(scene
        .space(c, pane)
        .toAnchor(snap(pos, pane, scene, ref: _lastPlaced(scene))));
  }

  /// [pos] after the Shift angle lock (45 degree steps around [ref]) and the
  /// magnet (main pane only).
  Pt snap(Offset pos, PaneScene pane, ChartScene scene, {Pt? ref}) {
    var x = pos.dx, y = pos.dy;
    if (ref != null && HardwareKeyboard.instance.isShiftPressed) {
      final dx = x - ref.x, dy = y - ref.y;
      final len = math.sqrt(dx * dx + dy * dy);
      final a = (math.atan2(dy, dx) / (math.pi / 4)).round() * (math.pi / 4);
      x = ref.x + math.cos(a) * len;
      y = ref.y + math.sin(a) * len;
    }
    final m = c.magnet;
    if (m == MagnetMode.off || !pane.isMain || c.bars.isEmpty) {
      return (x: x, y: y);
    }
    final i = scene.viewport.xToIndex(x, scene.frame.plotWidth).round();
    if (i < 0 || i >= c.bars.length) return (x: x, y: y);
    final b = c.seriesBars;
    var best = y, dist = double.infinity;
    for (final price in [b.open(i), b.high(i), b.low(i), b.close(i)]) {
      final py = pane.price.priceToY(price);
      if ((py - y).abs() < dist) {
        dist = (py - y).abs();
        best = py;
      }
    }
    return (
      x: x,
      y: m == MagnetMode.strong || dist <= magnetDistance ? best : y
    );
  }

  /// The last placed anchor of the drawing being placed, in pixels.
  Pt? _lastPlaced(ChartScene scene) {
    final p = c.placing.value;
    final n = c.placedAnchors;
    if (p == null || n == 0) return null;
    return scene.space(c, scene.paneFor(p.paneId)).toPixel(p.anchors[n - 1]);
  }
}
