import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'controller.dart';
import 'drawing_controls.dart';
import 'legend.dart';
import 'render/drawing_painter.dart';
import 'render/scene.dart';

/// How far [MagnetMode.weak] pulls, in pixels.
const magnetDistance = 20.0;

/// Freehand strokes: pixels between two points, and the most points.
const _strokeStep = 3.0;
const _strokePoints = 2000;

/// Pixels a pointer of [kind] may miss a drawing by: 16 touch, 8 otherwise.
double hitTolerance(PointerDeviceKind kind) =>
    kind == PointerDeviceKind.touch ? 16 : 8;

/// Pixels a pointer of [kind] moves before a press is a drag.
double _slop(PointerDeviceKind kind) =>
    kind == PointerDeviceKind.touch ? kTouchSlop : kPrecisePointerPanSlop;

/// Pointer handling for drawings. TradingChartState asks it before its own
/// gestures; methods that return true took the event.
final class DrawingInput {
  DrawingInput(this.c, {required this.formatPrice});

  final TradingChartController c;
  final PriceFormatter formatPrice;

  Offset _start = Offset.zero;
  bool _moved = false;

  /// Touch while placing: where the pending anchor was at pointer down.
  Pt? _pendingFrom;

  /// Dragging a drawing: its id, the anchor being moved (null: all of
  /// them) and the drawing at pointer down.
  ({String id, int? handle, Drawing from})? _drag;

  /// The freehand stroke being drawn, and its pane.
  ({List<Anchor> anchors, String paneId})? _stroke;
  Offset _strokeEnd = Offset.zero;

  bool get _freehand =>
      c.drawingTools[c.activeTool ?? '']?.placement == ToolPlacement.freehand;

  bool down(PointerDownEvent e, ChartScene scene) {
    _stroke = null;
    _start = e.localPosition;
    _moved = false;
    _pendingFrom = null;
    _drag = null;
    if (_freehand) {
      final j = scene.frame.paneAt(e.localPosition);
      if (j == null) return false;
      c.clearPlacing();
      final pane = scene.panes[j];
      final paneId = pane.pane.id;
      _stroke = (
        anchors: [_strokeAnchor(e.localPosition, paneId, scene)],
        paneId: paneId
      );
      _strokeEnd = e.localPosition;
      return true;
    }
    if (c.activeTool != null) {
      final p = c.placing.value;
      if (e.kind != PointerDeviceKind.touch || p == null) return false;
      _pendingFrom = spaceOf(p, scene).toPixel(p.anchors.last);
      return true;
    }
    final tol = hitTolerance(e.kind);
    final hit = _handleAt(e.localPosition, scene, tol) ??
        _drawingAt(e.localPosition, scene, tol);
    if (hit == null) return false;
    final d = c.drawings.value.byId(hit.id)!;
    if (d.locked || c.lockAll) return false; // a tap still selects it
    c.select(d.id);
    // Read again: onSelectionChanged may have changed or removed it.
    final from = c.drawings.value.byId(d.id);
    if (from != null) _drag = (id: d.id, handle: hit.handle, from: from);
    return true;
  }

  /// A second finger went down. True when this gesture gives way to a pinch,
  /// false when a drawing is already being dragged.
  bool yieldToPinch() {
    if (_drag != null && _moved) return false;
    if (_stroke != null) {
      _stroke = null;
      c.clearPlacing();
    }
    _drag = null;
    _pendingFrom = null;
    return true;
  }

  Anchor _strokeAnchor(Offset pos, String paneId, ChartScene scene) => scene
      .space(c, scene.paneFor(paneId))
      .fixedIf(c.drawingTools[c.activeTool ?? '']?.paneFixed ?? false)
      .toAnchor((x: pos.dx, y: pos.dy), snap: false);

  void _extendStroke(Offset pos, ChartScene scene) {
    final s = _stroke!;
    if ((pos - _strokeEnd).distance < _strokeStep) return;
    // Cancelled or finished from outside: Esc, Enter, another symbol.
    if (!_freehand || (_moved && c.placing.value == null)) {
      _stroke = null;
      return;
    }
    _moved = true;
    _strokeEnd = pos;
    if (s.anchors.length == _strokePoints) s.anchors.removeLast();
    s.anchors.add(_strokeAnchor(pos, s.paneId, scene));
    c.placeStroke(s.anchors, s.paneId);
  }

  void move(PointerMoveEvent e, ChartScene scene) {
    if (_stroke != null) return _extendStroke(e.localPosition, scene);
    final delta = e.localPosition - _start;
    if (!_moved) {
      if (delta.distance <= _slop(e.kind)) return;
      _moved = true;
      final g = _drag;
      if (g != null) {
        // The drawing changed since the press (another symbol, an undo).
        if (!identical(c.drawings.value.byId(g.id), g.from)) {
          _drag = null;
        } else {
          c.beginDrag();
        }
      }
    }
    final from = _pendingFrom;
    if (from != null) {
      final p = c.placing.value;
      if (p == null) return;
      _movePending(p, Offset(from.x + delta.dx, from.y + delta.dy), scene);
      return;
    }
    final g = _drag;
    final d = g == null ? null : c.drawings.value.byId(g.id);
    if (g == null || d == null) return;
    final pane = scene.paneFor(d.paneId);
    final space = spaceOf(d, scene);
    final h = g.handle;
    final from0 = c.drawnAt(g.from).anchors;
    if (h == null) {
      c.dragDrawing(d.copyWith(anchors: [
        for (final a in from0) space.shift(a, delta.dx, delta.dy),
      ]));
    } else if (h < d.anchors.length) {
      final ref =
          from0.length > 1 ? space.toPixel(from0[h == 0 ? 1 : h - 1]) : null;
      final to =
          space.toAnchor(snap(e.localPosition, pane, scene, space, ref: ref));
      final bars = d.anchorBars;
      c.dragDrawing(d.copyWith(anchors: [...d.anchors]..[h] = to, anchorBars: [
        for (var k = 0; k < d.anchors.length; k++)
          k == h
              ? c.anchorBarOf(d, c.drawingTools[d.tool], to, space)
              : k < bars.length
                  ? bars[k]
                  : null
      ]));
    }
  }

  bool up(PointerEvent e, ChartScene scene) {
    if (_stroke != null) {
      _stroke = null;
      if (!_moved) return e is PointerUpEvent;
      if (e is PointerUpEvent) {
        c.finishDrawing();
      } else {
        c.clearPlacing();
      }
      return false;
    }
    final from = _pendingFrom;
    _pendingFrom = null;
    if (_drag != null) {
      _drag = null;
      c.endDrag();
    }
    if (e is! PointerUpEvent) return false;
    final p = c.placing.value;
    if (from != null && _moved && p != null) {
      c.placeAnchor(p.anchors.last, p.paneId, space: spaceOf(p, scene));
    }
    return !_moved;
  }

  /// A tap in a pane. While a tool is active it places an anchor (a double
  /// tap finishes an open-ended tool and is one anchor for others); otherwise it selects the drawing under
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
    if (_freehand) return true; // a stroke needs a drag
    final p = c.placing.value;
    if (isDouble && p != null) {
      if ((c.drawingTools[type]?.anchorCount ?? 0) < 0) c.finishDrawing();
      return true;
    }
    final pane = p == null ? scene.panes[j] : scene.paneFor(p.paneId);
    final space = scene
        .space(c, pane, formatPrice)
        .fixedIf(c.drawingTools[type]?.paneFixed ?? false);
    c.placeAnchor(
        space.toAnchor(
            snap(e.localPosition, pane, scene, space, ref: _lastPlaced(scene))),
        p?.paneId ?? pane.pane.id,
        space: space);
    return true;
  }

  /// Mouse hover while placing: the pending anchor follows the pointer.
  void hover(Offset pos, ChartScene scene) {
    final p = c.placing.value;
    if (c.activeTool == null || p == null) return;
    _movePending(p, pos, scene);
  }

  void _movePending(Drawing p, Offset pos, ChartScene scene) {
    final space = spaceOf(p, scene);
    c.movePendingAnchor(space.toAnchor(snap(
        pos, scene.paneFor(p.paneId), scene, space,
        ref: _lastPlaced(scene))));
  }

  /// Where [d] is: its pane, and its tool's kind of anchors.
  PaneSpace spaceOf(Drawing d, ChartScene scene) => scene
      .space(c, scene.paneFor(d.paneId), formatPrice)
      .fixedIf(c.drawingTools[d.tool]?.paneFixed ?? false);

  /// [pos] after the Shift angle lock (45 degree steps around [ref]) and the
  /// magnet (main pane only, not for pane-fixed tools).
  Pt snap(Offset pos, PaneScene pane, ChartScene scene, PaneSpace space,
      {Pt? ref}) {
    var x = pos.dx, y = pos.dy;
    if (ref != null && HardwareKeyboard.instance.isShiftPressed) {
      final dx = x - ref.x, dy = y - ref.y;
      final len = math.sqrt(dx * dx + dy * dy);
      final a = (math.atan2(dy, dx) / (math.pi / 4)).round() * (math.pi / 4);
      x = ref.x + math.cos(a) * len;
      y = ref.y + math.sin(a) * len;
    }
    final m = c.magnet;
    if (m == MagnetMode.off ||
        space.paneFixed ||
        !pane.isMain ||
        c.bars.isEmpty) {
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
    return spaceOf(p, scene).toPixel(p.anchors[n - 1]);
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
    if (keys.isMetaPressed || keys.isControlPressed) {
      final id = c.selectedDrawing;
      if (k == LogicalKeyboardKey.keyC && id != null) {
        c.copyDrawing(id);
        return true;
      }
      if (k == LogicalKeyboardKey.keyV && c.canPaste) {
        c.pasteDrawing();
        return true;
      }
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
    final saved = id == null ? null : c.drawings.value.byId(id);
    if (saved == null || !isShown(c, saved)) return null;
    final d = c.drawnAt(saved);
    if (!c.drawingTools[d.tool]!.hasHandles) return null;
    final pane = scene.paneFor(d.paneId);
    if (!pane.plot.contains(pos)) return null;
    final space = spaceOf(d, scene);
    final r = math.max(tol, handleRadius);
    for (var k = 0; k < d.anchors.length; k++) {
      final p = space.toPixel(d.anchors[k]);
      if ((Offset(p.x, p.y) - pos).distance <= r) return (id: d.id, handle: k);
    }
    return null;
  }

  /// The id of the topmost shown drawing under [pos], for a pointer of [kind].
  String? drawingAt(Offset pos, ChartScene scene, PointerDeviceKind kind) =>
      _drawingAt(pos, scene, hitTolerance(kind))?.id;

  /// The topmost shown drawing under [pos].
  ({String id, int? handle})? _drawingAt(
      Offset pos, ChartScene scene, double tol) {
    final j = scene.frame.paneAt(pos);
    if (j == null) return null;
    final pane = scene.panes[j];
    final space = scene.space(c, pane, formatPrice);
    final pt = (x: pos.dx, y: pos.dy);
    for (final (d, tool) in drawingsIn(c, scene, pane).reversed) {
      if (hitTest(tool.build(d, space.fixedIf(tool.paneFixed)), pt, tol)) {
        return (id: d.id, handle: null);
      }
    }
    return null;
  }
}
