import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'controller.dart';

/// How placing and dragging snap to the drawn bars' open, high, low and
/// close (main pane only).
enum MagnetMode { off, weak, strong }

/// The drawing copied last, for every chart of the app, and where its anchors
/// were on the screen.
({Drawing drawing, List<Pt>? at})? _copied;

/// Copies of drawings, on the same chart or another one.
extension DrawingCopies on TradingChartController {
  /// Adds a copy of drawing [id] a little beside it, and selects it. Throws
  /// [ArgumentError] for an unknown id.
  void cloneDrawing(String id) {
    final d = drawnAt(_find(id));
    _addCopy(d, _beside(d, spaceOf?.call(d)));
  }

  /// Keeps drawing [id] for [pasteDrawing]. Throws [ArgumentError] for an
  /// unknown id.
  void copyDrawing(String id) {
    final d = drawnAt(_find(id));
    final space = spaceOf?.call(d);
    _copied = (
      drawing: d,
      at: space == null ? null : [for (final a in d.anchors) space.toPixel(a)]
    );
  }

  bool get canPaste => drawingTools[_copied?.drawing.tool ?? ''] != null;

  /// Adds the copied drawing and selects it: at its own times and prices, or
  /// in the middle of the chart when those are out of sight, as on a symbol
  /// with other prices.
  void pasteDrawing() {
    final copied = _copied;
    if (copied == null || !canPaste) return;
    final d = copied.drawing, space = spaceOf?.call(d);
    if (space == null || space.paneFixed || d.anchors.isEmpty) {
      return _addCopy(d, d.anchors);
    }
    final now = [for (final a in d.anchors) space.toPixel(a)];
    final then = copied.at ?? now;
    final xs = _inSight([for (final p in now) p.x], [for (final p in then) p.x],
        0, space.width);
    final ys = _inSight([for (final p in now) p.y], [for (final p in then) p.y],
        space.top, space.bottom);
    if (xs == null && ys == null) {
      final there = _drawings.value.drawings
          .any((o) => o.tool == d.tool && listEquals(o.anchors, d.anchors));
      return _addCopy(d, there ? _beside(d, space) : d.anchors);
    }
    _addCopy(d, [
      for (final (k, a) in d.anchors.indexed)
        switch (
            space.toAnchor((x: xs?[k] ?? now[k].x, y: ys?[k] ?? now[k].y))) {
          final to => (
              time: xs == null ? a.time : to.time,
              price: ys == null ? a.price : to.price
            )
        }
    ]);
  }

  /// Null when [now] reaches into [from]..[to], else [then] in its middle.
  static List<double>? _inSight(
      List<double> now, List<double> then, double from, double to) {
    if (now.reduce(math.min) <= to && now.reduce(math.max) >= from) return null;
    final by = (from + to - then.reduce(math.min) - then.reduce(math.max)) / 2;
    return [for (final v in then) v + by];
  }

  List<Anchor> _beside(Drawing d, PaneSpace? space) => space == null
      ? d.anchors
      : [for (final a in d.anchors) space.shift(a, 20, 20)];

  void _addCopy(Drawing d, List<Anchor> anchors) {
    final id = _freeId();
    addDrawing(Drawing(
        id: id,
        tool: d.tool,
        name: d.name,
        paneId: panes.panes.any((p) => p.id == d.paneId)
            ? d.paneId
            : PaneLayout.mainId,
        anchors: anchors,
        style: d.style,
        props: d.props,
        visibleOn: d.visibleOn,
        z: _topZ()));
    select(id);
  }
}

/// Tools whose anchors mean a time more than a price.
const _byTime = {
  'verticalLine', 'crossLine', 'dateRange', 'datePriceRange', //
  'regressionTrend', 'fibTimeZones', 'fibTrendTime',
};

/// A change that can be undone. [held]: the indicator it is about; null for
/// drawings, whose steps are of no use for another symbol.
@internal
final class UndoStep {
  const UndoStep(this.undo, this.redo, [this.held]);
  final VoidCallback undo, redo;
  final Object? held;
}

/// The controller's drawings: the set, selection, the tool being placed,
/// undo and redo.
///
/// [drawings], [selection] and [placing] are separate notifiers, so dragging
/// a drawing repaints without rebuilding widgets. The controller itself
/// notifies on committed changes (for [canUndo]) and on the toggles.
mixin DrawingControls on ChangeNotifier {
  /// Tools by type. [DrawingToolRegistry.register] adds your own.
  DrawingToolRegistry drawingTools = DrawingToolRegistry.standard();

  MagnetMode _magnet = MagnetMode.off;
  bool _stay = false;

  /// Set by the chart that shows this controller: where a drawing is, for
  /// tools that work out their anchors in pixels.
  @internal
  PaneSpace? Function(Drawing d)? spaceOf;

  /// Called when the user has placed a drawing, already added and selected.
  void Function(Drawing d)? onDrawingPlaced;

  final _drawings = ValueNotifier(const DrawingSet());
  static const _steps = 100;
  final _undo = <UndoStep>[], _redo = <UndoStep>[];
  final _edits = ValueNotifier(0);
  final _selection = ValueNotifier<String?>(null);
  final _placing = ValueNotifier<Drawing?>(null);
  String? _activeTool;
  int _placed = 0;
  DrawingSet? _dragBase;
  bool _lockAll = false;
  bool _hideAll = false;
  int _epoch = 0;

  ValueListenable<DrawingSet> get drawings => _drawings;

  /// Increments on every [setDrawings]: another symbol's drawings, which may
  /// use the same ids.
  int get drawingsEpoch => _epoch;

  /// Fires after every committed change: add, update, remove, restack,
  /// remove all, undo, redo, end of a drag. Not on [setDrawings].
  Listenable get drawingEdits => _edits;

  ValueListenable<String?> get selection => _selection;
  String? get selectedDrawing => _selection.value;

  /// The drawing being placed: the anchors placed so far, then the pending
  /// one (following the pointer) if any. Null when none.
  ValueListenable<Drawing?> get placing => _placing;

  /// How many anchors of [placing] are placed.
  int get placedAnchors => _placed;

  String? get activeTool => _activeTool;

  /// Whether a change of the drawings, or an indicator that was added or
  /// removed, can be undone.
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Adds [step], which was just done, to what can be undone.
  @internal
  void record(UndoStep step) {
    _undo.add(step);
    if (_undo.length > _steps) _undo.removeAt(0);
    _redo.clear();
  }

  /// The indicators that undo and redo know.
  @internal
  Iterable<Object> get held => [..._undo, ..._redo].map((s) => s.held).nonNulls;

  @internal
  void forgetIndicators() => _forget((s) => s.held != null);

  void _forget(bool Function(UndoStep s) which) {
    _undo.removeWhere(which);
    _redo.removeWhere(which);
  }

  void _recordDrawings(DrawingSet before, DrawingSet after) =>
      record(UndoStep(() => _restore(before), () => _restore(after)));

  MagnetMode get magnet => _magnet;
  set magnet(MagnetMode value) {
    if (value == _magnet) return;
    _magnet = value;
    notifyListeners();
  }

  /// Keep the tool active after a drawing is placed.
  bool get stayInDrawingMode => _stay;
  set stayInDrawingMode(bool value) {
    if (value == _stay) return;
    _stay = value;
    notifyListeners();
  }

  /// No drawing moves or is deleted by gestures or keys.
  bool get lockAll => _lockAll;
  set lockAll(bool value) {
    if (value == _lockAll) return;
    _lockAll = value;
    notifyListeners();
  }

  /// No drawing is drawn or hit.
  bool get hideAll => _hideAll;
  set hideAll(bool value) {
    if (value == _hideAll) return;
    _hideAll = value;
    notifyListeners();
  }

  /// Loads another symbol's drawings: clears their undo history and selection and
  /// cancels placing and dragging. Does not fire [drawingEdits]. Throws
  /// [ArgumentError] (changing nothing) for a duplicate id or a drawing that
  /// could not be saved.
  void setDrawings(DrawingSet s) {
    final ids = <Object?>{for (final r in s.unknown) r['id']};
    for (final d in s.drawings) {
      _check(d);
      if (!ids.add(d.id)) throw ArgumentError('duplicate drawing "${d.id}"');
    }
    cancelDrawing();
    _dragBase = null;
    _forget((s) => s.held == null);
    _epoch++;
    _selection.value = null;
    _drawings.value = s;
    notifyListeners();
  }

  /// Throws [ArgumentError] if [d]'s id is in use or [d] could not be saved
  /// (an anchor that is not finite, a bad style, props that are not JSON).
  void addDrawing(Drawing d) {
    _check(d);
    if (_drawings.value.hasId(d.id)) {
      throw ArgumentError('drawing "${d.id}" already exists');
    }
    _commit(_drawings.value.withDrawing(d));
  }

  /// Throws [ArgumentError] for an unknown id or if [d] could not be saved.
  void updateDrawing(Drawing d) {
    _find(d.id);
    _check(d);
    _commit(_drawings.value.withDrawing(d));
  }

  void removeDrawing(String id) {
    if (_drawings.value.byId(id) == null) return;
    if (_selection.value == id) _selection.value = null;
    _commit(_drawings.value.without(id));
  }

  /// Removes every drawing (unknown records stay). Undoable.
  void removeAllDrawings() {
    final s = _drawings.value;
    if (s.drawings.isEmpty) return;
    _selection.value = null;
    _commit(DrawingSet(const [], s.unknown));
  }

  /// Restacks all drawings, one undo step. Throws [ArgumentError] unless
  /// [bottomToTop] holds every drawing's id once.
  void reorderDrawings(List<String> bottomToTop) {
    final all = _drawings.value.drawings;
    final z = {for (final (k, id) in bottomToTop.indexed) id: k};
    if (bottomToTop.length != all.length ||
        !all.every((d) => z.containsKey(d.id))) {
      throw ArgumentError.value(
          bottomToTop, 'bottomToTop', 'must hold every drawing id once');
    }
    _commit(DrawingSet([for (final d in all) d.copyWith(z: z[d.id])],
        _drawings.value.unknown));
  }

  void bringToFront(String id) => _restack(id, front: true);
  void sendToBack(String id) => _restack(id, front: false);

  void undo() {
    endDrag();
    if (_undo.isEmpty) return;
    final step = _undo.removeLast();
    _redo.add(step);
    step.undo();
  }

  void redo() {
    endDrag();
    if (_redo.isEmpty) return;
    final step = _redo.removeLast();
    _undo.add(step);
    step.redo();
  }

  /// Throws [ArgumentError] for an unknown id.
  void select(String? id) {
    if (id != null) _find(id);
    _selection.value = id;
  }

  /// Makes [type] the active tool: taps now place its anchors. Throws
  /// [ArgumentError] for an unknown tool.
  void startDrawing(String type) {
    if (drawingTools[type] == null) {
      throw ArgumentError('unknown drawing tool "$type"');
    }
    _activeTool = type;
    _placing.value = null;
    _placed = 0;
    _selection.value = null;
    notifyListeners();
  }

  void cancelDrawing() {
    if (_activeTool == null && _placing.value == null) return;
    _activeTool = null;
    _placing.value = null;
    _placed = 0;
    notifyListeners();
  }

  /// Places the next anchor of the active tool. The first anchor picks the
  /// pane ([paneId]). Adds the drawing once the tool has all its anchors.
  /// Ignores an anchor equal to the last one, or not finite.
  ///
  /// Tools that store more anchors than they take clicks need [space], the
  /// pane they are placed in; without it they throw [ArgumentError].
  void placeAnchor(Anchor a, String paneId, {PaneSpace? space}) {
    final type = _activeTool;
    final tool = type == null ? null : drawingTools[type];
    if (type == null || tool == null || !_finite(a)) return;
    final p = _placing.value;
    if (p != null && _placed > 0 && p.anchors[_placed - 1] == a) return;
    final last = tool.anchorCount > 0 && _placed + 1 >= tool.anchorCount;
    if (last && space == null && tool.minAnchors > tool.anchorCount) {
      throw ArgumentError('tool "$type" needs a space to be placed');
    }
    final anchors = [...?p?.anchors.take(_placed), a];
    _placed = anchors.length;
    _placing.value =
        p?.copyWith(anchors: anchors) ?? _new(tool, paneId, anchors);
    if (last) _complete(tool, space);
  }

  /// Freehand tools: [anchors] is the stroke so far, all of them placed.
  /// [finishDrawing] adds it.
  void placeStroke(List<Anchor> anchors, String paneId) {
    final type = _activeTool;
    final tool = type == null ? null : drawingTools[type];
    if (tool == null || !anchors.every(_finite)) return;
    _placed = anchors.length;
    _placing.value = _placing.value?.copyWith(anchors: [...anchors]) ??
        _new(tool, paneId, [...anchors]);
  }

  /// Drops the anchors placed so far; the tool stays active.
  void clearPlacing() {
    if (_placing.value == null) return;
    _placing.value = null;
    _placed = 0;
    notifyListeners();
  }

  Drawing _new(DrawingTool tool, String paneId, List<Anchor> anchors) =>
      Drawing(
          id: _freeId(),
          tool: tool.type,
          paneId: paneId,
          anchors: anchors,
          style: tool.defaultStyle,
          props: tool.defaultProps,
          z: _topZ());

  /// Moves the anchor that is not placed yet (pointer hover, touch drag).
  /// Ignored before the first anchor.
  void movePendingAnchor(Anchor a) {
    final p = _placing.value;
    if (p == null || !_finite(a)) return;
    _placing.value = p.copyWith(anchors: [...p.anchors.take(_placed), a]);
  }

  /// Ends an open-ended drawing (double tap, Enter). With fewer anchors than
  /// the tool needs, drops it instead.
  void finishDrawing() {
    final p = _placing.value;
    if (p == null) return;
    final tool = drawingTools[p.tool];
    if (tool == null || _placed < tool.minAnchors) return clearPlacing();
    _complete(tool, spaceOf?.call(p));
  }

  /// For gestures: [dragDrawing] then changes drawings live, without undo
  /// history, until [endDrag] records one step. Any other change to the
  /// drawings ends the drag first.
  void beginDrag() => _dragBase ??= _drawings.value;

  /// Replaces the drawing with [d]'s id; ignored when it is gone, an anchor
  /// is not finite or the drag has ended.
  void dragDrawing(Drawing d) {
    if (_dragBase == null ||
        _drawings.value.byId(d.id) == null ||
        !d.anchors.every(_finite)) {
      return;
    }
    _drawings.value = _drawings.value.withDrawing(d);
  }

  void endDrag() {
    final base = _dragBase;
    _dragBase = null;
    if (base == null || identical(base, _drawings.value)) return;
    _recordDrawings(base, _drawings.value);
    _edits.value++;
    notifyListeners();
  }

  /// Ends the drag and puts the drawings back as they were at [beginDrag].
  void cancelDrag() {
    final base = _dragBase;
    _dragBase = null;
    if (base != null) _drawings.value = base;
  }

  void _complete(DrawingTool tool, PaneSpace? space) {
    final p = _placing.value!;
    final placed = p.anchors.take(_placed).toList();
    final anchors = space == null ? placed : tool.complete(placed, space);
    // The id is chosen now: a redo while placing may have taken p.id.
    final d = Drawing(
        id: _freeId(),
        tool: p.tool,
        paneId: p.paneId,
        anchors: anchors,
        anchorBars: [
          if (space != null)
            for (final (i, a) in anchors.indexed)
              i < placed.length && a == placed[i]
                  ? anchorBarOf(p, tool, a, space)
                  : null
        ],
        style: p.style,
        props: p.props,
        z: p.z);
    _placing.value = null;
    _placed = 0;
    if (!stayInDrawingMode) _activeTool = null;
    addDrawing(d);
    _selection.value = d.id;
    onDrawingPlaced?.call(d);
  }

  void _commit(DrawingSet next) {
    endDrag();
    _recordDrawings(_drawings.value, next);
    _drawings.value = next;
    _edits.value++;
    notifyListeners();
  }

  void _restore(DrawingSet s) {
    final id = _selection.value;
    if (id != null && s.byId(id) == null) _selection.value = null;
    _drawings.value = s;
    _edits.value++;
    notifyListeners();
  }

  void _restack(String id, {required bool front}) {
    final d = _find(id);
    final zs = [for (final x in _drawings.value.drawings) x.z];
    _commit(_drawings.value.withDrawing(d.copyWith(
        z: front ? zs.reduce(math.max) + 1 : zs.reduce(math.min) - 1)));
  }

  /// The bar that [a], just placed or dragged for [d], is on.
  @internal
  AnchorBar? anchorBarOf(Drawing d, DrawingTool? tool, Anchor a, PaneSpace s) =>
      tool == null ||
              tool.placement == ToolPlacement.freehand ||
              _byTime.contains(d.tool) ||
              d.paneId != PaneLayout.mainId
          ? null
          : s.barAt(a);

  static bool _finite(Anchor a) => a.time.isFinite && a.price.isFinite;

  /// Throws [ArgumentError] for a drawing that would not survive saving.
  static void _check(Drawing d) {
    try {
      Drawing.fromJson(jsonDecode(jsonEncode(d.toJson())));
    } on FormatException catch (e) {
      throw ArgumentError('drawing "${d.id}": ${e.message}');
    } on JsonUnsupportedObjectError catch (e) {
      throw ArgumentError('drawing "${d.id}" is not JSON: $e');
    }
  }

  Drawing _find(String id) =>
      _drawings.value.byId(id) ??
      (throw ArgumentError('unknown drawing "$id"'));

  int _topZ() {
    final all = _drawings.value.drawings;
    return all.isEmpty ? 0 : all.map((d) => d.z).reduce(math.max) + 1;
  }

  String _freeId() {
    var n = 1;
    while (_drawings.value.hasId('d$n')) {
      n++;
    }
    return 'd$n';
  }

  @override
  void dispose() {
    _dragBase = null; // a chart may still end its drag
    _drawings.dispose();
    _edits.dispose();
    _selection.dispose();
    _placing.dispose();
    super.dispose();
  }
}
