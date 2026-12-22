import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'controller.dart';
import 'drawing_controls.dart';
import 'render/drawing_painter.dart';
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

  /// Dragging a drawing: its id, the anchor being moved (null: all of
  /// them) and its anchors at pointer down.
  ({String id, int? handle, List<Anchor> from})? _drag;

  bool down(PointerDownEvent e, ChartScene scene) {
    _start = e.localPosition;
    _moved = false;
    _pendingFrom = null;
    _drag = null;
    if (c.activeTool != null) {
      final p = c.placing.value;
      if (e.kind != PointerDeviceKind.touch || p == null) return false;
      _pendingFrom =
          scene.space(c, scene.paneFor(p.paneId)).toPixel(p.anchors.last);
      return true;
    }
    final tol = hitTolerance(e.kind);
    final hit = _handleAt(e.localPosition, scene, tol) ??
        _drawingAt(e.localPosition, scene, tol);
    if (hit == null) return false;
    final d = c.drawings.value.byId(hit.id)!;
    if (d.locked || c.lockAll) return false; // a tap still selects it
    c.select(d.id);
    _drag = (id: d.id, handle: hit.handle, from: d.anchors);
    return true;
  }

  void move(PointerMoveEvent e, ChartScene scene) {
    final delta = e.localPosition - _start;
    if (!_moved && delta.distance <= kTouchSlop) return;
    _moved = true;
    final from = _pendingFrom;
    if (from != null) {
      final p = c.placing.value;
      if (p == null) return;
      final pane = scene.paneFor(p.paneId);
      c.movePendingAnchor(scene.space(c, pane).toAnchor(snap(
          Offset(from.x + delta.dx, from.y + delta.dy), pane, scene,
          ref: _lastPlaced(scene))));
      return;
    }
    final g = _drag;
    final d = g == null ? null : c.drawings.value.byId(g.id);
    if (g == null || d == null) return;
    c.beginDrag();
    final pane = scene.paneFor(d.paneId);
    final space = scene.space(c, pane);
    final h = g.handle;
    if (h == null) {
      c.dragDrawing(d.copyWith(anchors: [
        for (final a in g.from) _shifted(space, a, delta),
      ]));
    } else if (h < d.anchors.length) {
      final ref =
          g.from.length > 1 ? space.toPixel(g.from[h == 0 ? 1 : h - 1]) : null;
      c.dragDrawing(d.copyWith(
          anchors: [...d.anchors]..[h] =
              space.toAnchor(snap(e.localPosition, pane, scene, ref: ref))));
    }
  }

  bool up(PointerEvent e) {
    final from = _pendingFrom;
    _pendingFrom = null;
    if (_drag != null) {
      _drag = null;
      c.endDrag();
    }
    if (e is! PointerUpEvent) return false;
    final p = c.placing.value;
    if (from != null && _moved && p != null) {
      c.placeAnchor(p.anchors.last, p.paneId);
    }
    return !_moved;
  }

  /// A tap in a pane. While a tool is active it places an anchor (a double
  /// tap finishes an open-ended tool); otherwise it selects the drawing under
  /// it, or clears the selection. True when used.
  bool tap(PointerUpEvent e, ChartScene scene, {required bool isDouble}) {
    final j = scene.frame.paneAt(e.localPosition);
    if (j == null) return false;
    final type = c.activeTool;
    if (type == null) {
      final hit = _drawingAt(e.localPosition, scene, hitTolerance(e.kind));
      if (hit != null) {
        c.select(hit.id);
        return true;
      }
      if (c.selectedDrawing != null) c.select(null);
      return false;
    }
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

  /// Drawing keys. True when used.
  bool key(KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return false;
    final k = e.logicalKey;
    final keys = HardwareKeyboard.instance;
    if ((keys.isMetaPressed || keys.isControlPressed) &&
        k == LogicalKeyboardKey.keyZ) {
      keys.isShiftPressed ? c.redo() : c.undo();
      return true;
    }
    if (k == LogicalKeyboardKey.escape) {
      if (c.activeTool != null) {
        c.cancelDrawing();
        return true;
      }
      if (c.selectedDrawing == null) return false;
      c.select(null);
      return true;
    }
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      if (c.placing.value == null) return false;
      c.finishDrawing();
      return true;
    }
    if (k == LogicalKeyboardKey.delete || k == LogicalKeyboardKey.backspace) {
      final id = c.selectedDrawing;
      final d = id == null ? null : c.drawings.value.byId(id);
      if (d == null || d.locked || c.lockAll) return false;
      c.removeDrawing(d.id);
      return true;
    }
    return false;
  }

  /// A handle of the selected drawing near [pos].
  ({String id, int? handle})? _handleAt(
      Offset pos, ChartScene scene, double tol) {
    final id = c.selectedDrawing;
    final d = id == null ? null : c.drawings.value.byId(id);
    if (d == null || d.hidden || c.hideAll) return null;
    final space = scene.space(c, scene.paneFor(d.paneId));
    final r = math.max(tol, handleRadius);
    for (var k = 0; k < d.anchors.length; k++) {
      final p = space.toPixel(d.anchors[k]);
      if ((Offset(p.x, p.y) - pos).distance <= r) return (id: d.id, handle: k);
    }
    return null;
  }

  /// The topmost shown drawing under [pos].
  ({String id, int? handle})? _drawingAt(
      Offset pos, ChartScene scene, double tol) {
    final j = scene.frame.paneAt(pos);
    if (j == null) return null;
    final pane = scene.panes[j];
    final space = scene.space(c, pane);
    final pt = (x: pos.dx, y: pos.dy);
    for (final (d, tool) in drawingsIn(c, scene, pane).reversed) {
      if (hitTest(tool.build(d, space), pt, tol)) {
        return (id: d.id, handle: null);
      }
    }
    return null;
  }

  static Anchor _shifted(PaneSpace space, Anchor a, Offset delta) {
    final p = space.toPixel(a);
    return space.toAnchor((x: p.x + delta.dx, y: p.y + delta.dy));
  }
}
