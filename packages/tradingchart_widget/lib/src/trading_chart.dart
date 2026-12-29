import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'controller.dart';
import 'drawing_input.dart';
import 'events.dart';
import 'legend.dart';
import 'scale_lock.dart';
import 'render/background_painter.dart';
import 'render/frame.dart';
import 'render/hit.dart';
import 'render/overlay_painter.dart';
import 'render/scene.dart';
import 'render/series_painter.dart';

/// A candlestick chart with volume, indicator overlays, crosshair and legend.
///
/// Give it a bounded size (it falls back to 400 x 300 when unbounded). Pass
/// stable formatter functions: new ones rebuild the painters.
class TradingChart extends StatefulWidget {
  const TradingChart({
    super.key,
    required this.controller,
    this.timeZoneOffset = Duration.zero,
    this.onNeedHistory,
    this.title,
    this.legendBuilder,
    this.priceFormatter,
    this.timeFormatter,
    this.onIndicatorSettings,
    this.onIndicatorEdit,
    this.onIndicatorMenu,
    this.onComparedSettings,
    this.onComparedRetry,
    this.clock = DateTime.now,
    this.onDrawingsChanged,
    this.onSelectionChanged,
    this.onContextMenu,
    this.onSeriesSettings,
    this.onPaneDoubleTap,
    this.onFullScreen,
    this.onDrawingSettings,
    this.onPickBar,
    this.autofocus = false,
    this.fontFamily,
  });

  final TradingChartController controller;

  /// Clock used for labels. Data stays in UTC. Bars of a day or more are
  /// dates, the same in every time zone.
  final Duration timeZoneOffset;

  /// Called (one call at a time) when the user scrolls near the oldest bar.
  /// Load older bars and pass them to [TradingChartController.prependBars].
  /// If a call adds no bars, it is not called again until the next setBars.
  final Future<void> Function(int oldestTime)? onNeedHistory;

  /// What the chart shows, such as its symbol: before the legend, or above it
  /// when the chart is narrow. Hidden without [ChartTheme.showTitle].
  final Widget? title;

  final LegendBuilder? legendBuilder;

  /// Price text everywhere. Default: `toStringAsFixed(pricePrecision)`.
  final PriceFormatter? priceFormatter;

  /// Crosshair time label. Default: `2026-12-21 14:05` in [timeZoneOffset],
  /// and the date alone for bars of a day or more.
  final TimeFormatter? timeFormatter;

  /// Called when the user taps an indicator's settings button. Without it the
  /// button is hidden.
  final void Function(String id)? onIndicatorSettings;

  /// What the edit button in the title of an indicator does, for one that
  /// users of the app write themselves. Null: it has no such button.
  final VoidCallback? Function(Indicator indicator)? onIndicatorEdit;

  /// Called on a right click on an indicator or its title, and on a long press
  /// on the title, with the place on the screen. Without it a right click on
  /// one calls [onContextMenu].
  final void Function(Offset globalPosition, String id)? onIndicatorMenu;

  /// Called when the user taps a compared symbol's settings button. Without
  /// it the button is hidden. On screens narrower than 600 its whole row is
  /// this button, and hide and remove are not there: offer them yourself.
  final void Function(String id)? onComparedSettings;

  /// Called when the user taps the retry button of a compared symbol with
  /// [ComparedSeries.canRetry]. Without it the button is hidden.
  final void Function(String id)? onComparedRetry;

  /// Now, for the bar countdown under the last price. Override in tests.
  final DateTime Function() clock;

  /// Called after every committed drawing change (add, update, remove,
  /// restack, remove all, undo, redo, end of a drag), not while dragging and
  /// not on [TradingChartController.setDrawings]. Save the set here.
  final void Function(DrawingSet drawings)? onDrawingsChanged;

  /// Called when the selected drawing changes (null: none).
  final void Function(String? id)? onSelectionChanged;

  /// Called on a right click, with its place on the screen and the drawing
  /// under it (null: none), and on a long press on a drawing.
  final void Function(Offset globalPosition, String? drawingId)? onContextMenu;

  /// Called on a double click or tap on the bars. On an indicator, a compared
  /// symbol or a drawing it calls [onIndicatorSettings],
  /// [onComparedSettings] or [onDrawingSettings]. Elsewhere, and without the
  /// callback, it calls [onPaneDoubleTap].
  final VoidCallback? onSeriesSettings;

  /// Called on a double click or tap on an empty place of a pane, for
  /// [TradingChartController.maximizePane]. Null: it goes to the last bar.
  final void Function(String paneId)? onPaneDoubleTap;

  /// Puts a button in the corner of every pane that calls it, for
  /// [TradingChartController.maximizePane] with `fullScreen`. Null: none.
  final void Function(String paneId)? onFullScreen;

  /// Called on a double click or tap on a drawing.
  final void Function(String id)? onDrawingSettings;

  /// While set, a click or tap calls it with the time (UTC ms) of the bar
  /// there, and draws and selects nothing. Everything else works as always.
  final void Function(int time)? onPickBar;

  /// Take the keyboard at the start, if nothing else has it. Otherwise the
  /// first press on the chart does.
  final bool autofocus;

  /// The font of all its texts, one that the app has in its pubspec. It should
  /// have digits of equal width, or prices move while they change. Default:
  /// the platform's.
  final String? fontFamily;

  /// The room its price and time axes take.
  static const axisInsets = EdgeInsets.only(
      right: ChartFrame.priceAxisWidth, bottom: ChartFrame.timeAxisHeight);

  @override
  State<TradingChart> createState() => TradingChartState();
}

class TradingChartState extends State<TradingChart>
    with SingleTickerProviderStateMixin {
  late BackgroundPainter _background;
  late SeriesPainter _series;
  late OverlayPainter _overlay;
  late PriceFormatter _formatPrice;
  Size _size = Size.zero;
  final _pointers = <int, Offset>{};
  VelocityTracker? _velocity;
  Timer? _longPress;
  bool _scrubbing = false;

  /// The finger went down while the crosshair of a long press shows.
  bool _held = false;
  bool _moved = false;

  /// Where the finger was while it moves the prices up and down; null before.
  double? _pricesY;
  Offset _downPos = Offset.zero;
  double? _pinchDistance;
  double _trackpadScale = 1;
  int _lastTapMs = -1000;
  Offset _lastTapPos = Offset.zero;
  Ticker? _fling;
  FrictionSimulation? _flingSim;
  double _flingX = 0;
  TradingChartController? _loadingFor;
  (TradingChartController, int)? _exhausted;
  Timer? _historyPause;
  final _legendIndex = ValueNotifier<int?>(null);

  /// The bar where compared symbols start: their changes are from there.
  final _baseIndex = ValueNotifier<int?>(null);
  late Listenable _legendInputs;
  int? _resizing;
  late DrawingInput _input;
  int? _drawPointer;
  final _focus = FocusNode(debugLabel: 'TradingChart');
  int? _resizePointer;

  /// Pane id whose price axis is being dragged, the pointer doing it and the
  /// pane's scale when it started.
  String? _stretchPane;
  int? _stretchPointer;
  PriceScale? _stretchFrom;

  /// Pointers that went down on a legend button: not chart gestures.
  final _legendPointers = <int>{};

  /// As [EventMarks.open].
  final _openEvent = ValueNotifier<int?>(null);
  double _resizeY = 0;
  MouseCursor _cursor = MouseCursor.defer;

  /// Bumped once a second while a countdown shows; repaints the overlay only.
  final _clockTick = ValueNotifier(0);
  Timer? _clock;
  bool _countdownShown = false;

  TradingChartController get _c => widget.controller;
  ChartScene get _scene => ChartScene.compute(_c, _size);

  @override
  void initState() {
    super.initState();
    _makePainters();
    _input = DrawingInput(_c, formatPrice: (p) => _formatPrice(p));
    _listen(_c);
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
  }

  /// Runs only while there can be a countdown.
  void _syncClock() {
    if (!_c.theme.showCountdown || _c.replayTime != null) {
      _clock?.cancel();
      _clock = null;
    } else if (_clock == null) {
      _startClock();
    }
  }

  /// Fires on the next whole second, then every second.
  void _startClock() {
    _clock =
        Timer(Duration(milliseconds: 1000 - widget.clock().millisecond), () {
      _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tickClock());
      _tickClock();
    });
  }

  void _tickClock() {
    final c = _c, n = c.bars.length;
    final shown = n > 0 &&
        !c.chartType.isBricks &&
        countdownText(c.bars.time(n - 1).toInt(), c.interval,
                widget.clock().millisecondsSinceEpoch) !=
            null;
    if (!shown && !_countdownShown) return;
    _countdownShown = shown;
    _clockTick.value++;
  }

  void _listen(TradingChartController c) {
    for (final l in [c, c.viewport, c.crosshair]) {
      l.addListener(_updateLegendIndex);
    }
    c.addListener(_syncClock);
    _syncClock();
    c.drawingEdits.addListener(_drawingsEdited);
    c.selection.addListener(_selectionChanged);
    _legendInputs = Listenable.merge([c, _legendIndex]);
    c
      ..spaceOf = _spaceOf
      ..priceAt = _priceAt
      ..takeFocus = _takeFocus;
    _updateLegendIndex();
  }

  void _unlisten(TradingChartController c) {
    for (final l in [c, c.viewport, c.crosshair]) {
      l.removeListener(_updateLegendIndex);
    }
    c.removeListener(_syncClock);
    c.drawingEdits.removeListener(_drawingsEdited);
    c.selection.removeListener(_selectionChanged);
    if (c.spaceOf == _spaceOf) c.spaceOf = null;
    if (c.priceAt == _priceAt) c.priceAt = null;
    // Unless another chart shows it by now.
    if (c.takeFocus == _takeFocus) {
      c
        ..takeFocus = null
        ..shownWidth = null;
    }
  }

  void _takeFocus() => _focus.requestFocus();

  PaneSpace? _spaceOf(Drawing d) => _input.spaceOf(d, _scene);

  double? _priceAt(Offset position) {
    final scene = _scene, j = scene.frame.paneAt(position);
    if (j == null || !scene.panes[j].isMain) return null;
    final price = scene.panes[j].price.yToPrice(position.dy);
    return price.isFinite ? price : null;
  }

  void _drawingsEdited() => widget.onDrawingsChanged?.call(_c.drawings.value);
  void _selectionChanged() =>
      widget.onSelectionChanged?.call(_c.selectedDrawing);

  void _updateLegendIndex() {
    final pos = _c.crosshair.value;
    _legendIndex.value = _c.bars.isEmpty
        ? null
        : pos == null
            ? _c.bars.length - 1
            : barIndexAt(_c, pos.dx, _size);
    _baseIndex.value = _c.bars.isEmpty || _c.comparison.series.isEmpty
        ? null
        : _vp.xToIndex(0, _plotWidth).ceil();
  }

  @override
  void didUpdateWidget(TradingChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget;
    if (old.controller != widget.controller) {
      _unlisten(old.controller);
      _abandonDrag(old.controller);
      _input = DrawingInput(_c, formatPrice: (p) => _formatPrice(p));
      _listen(_c);
    }
    if (old.controller != widget.controller ||
        old.priceFormatter != widget.priceFormatter ||
        old.timeFormatter != widget.timeFormatter ||
        old.timeZoneOffset != widget.timeZoneOffset ||
        old.clock != widget.clock ||
        old.fontFamily != widget.fontFamily) {
      _disposePainters();
      _makePainters();
    }
  }

  /// Ends a drawing drag on [c], which this chart no longer shows, and drops
  /// its pointer. In a microtask: ending notifies, which must not happen
  /// during a build.
  void _abandonDrag(TradingChartController c) {
    if (_drawPointer == null) return;
    _pointers.remove(_drawPointer);
    _drawPointer = null;
    _release();
    scheduleMicrotask(c.endDrag);
  }

  int _offsetAt(int time) =>
      _c.offsetAt?.call(time) ?? widget.timeZoneOffset.inMilliseconds;

  void _makePainters() {
    final precision = _c.pricePrecision;
    _formatPrice = widget.priceFormatter ?? (p) => p.toStringAsFixed(precision);
    final formatTime = widget.timeFormatter ??
        (t) => _c.hasWholeDays
            ? formatTimeLong(tradingDay(t), wholeDay: true)
            : formatTimeLong(t + _offsetAt(t));
    _background = BackgroundPainter(_c,
        formatPrice: _formatPrice,
        timeZoneOffset: widget.timeZoneOffset,
        fontFamily: widget.fontFamily);
    _series = SeriesPainter(_c,
        formatPrice: _formatPrice, fontFamily: widget.fontFamily);
    _overlay = OverlayPainter(_c,
        formatPrice: _formatPrice,
        formatTime: formatTime,
        clock: widget.clock,
        tick: _clockTick,
        fontFamily: widget.fontFamily);
  }

  /// A font finished loading: lay the texts out again.
  void _fontsChanged() => setState(() {
        _disposePainters();
        _makePainters();
      });

  void _disposePainters() {
    _background.dispose();
    _series.dispose();
    _overlay.dispose();
  }

  @override
  void dispose() {
    _longPress?.cancel();
    _historyPause?.cancel();
    _fling?.dispose();
    _unlisten(_c);
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    _abandonDrag(_c);
    _legendIndex.dispose();
    _baseIndex.dispose();
    _openEvent.dispose();
    _clock?.cancel();
    _clockTick.dispose();
    _focus.dispose();
    _typed.dispose();
    _typing.dispose();
    _disposePainters();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      _size = Size(
        constraints.hasBoundedWidth ? constraints.maxWidth : 400,
        constraints.hasBoundedHeight ? constraints.maxHeight : 300,
      );
      _c.shownWidth = _plotWidth;
      return Focus(
        focusNode: _focus,
        autofocus: widget.autofocus,
        onKeyEvent: (_, e) => _field != null
            // The letters are for the field, and for nobody else.
            ? KeyEventResult.skipRemainingHandlers
            : _input.key(e) || _keyIndicators(e)
                ? KeyEventResult.handled
                : KeyEventResult.ignored,
        child: MouseRegion(
          cursor: _cursor,
          onHover: _hover,
          onExit: (_) {
            _c.crosshair.value = null;
            _showHint(null);
          },
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _down,
            onPointerMove: _move,
            onPointerUp: _up,
            onPointerCancel: _up,
            onPointerSignal: _signal,
            onPointerPanZoomStart: (_) => _trackpadScale = 1,
            onPointerPanZoomUpdate: _panZoom,
            child: SizedBox.fromSize(
              size: _size,
              child: Stack(children: [
                Positioned.fill(
                    child: RepaintBoundary(
                        child: CustomPaint(painter: _background))),
                Positioned.fill(
                    child:
                        RepaintBoundary(child: CustomPaint(painter: _series))),
                Positioned.fill(
                    child:
                        RepaintBoundary(child: CustomPaint(painter: _overlay))),
                Positioned.fill(
                  child: EventMarks(
                    controller: _c,
                    size: _size,
                    open: _openEvent,
                    offset: _offsetAt,
                    enabled: widget.onPickBar == null,
                    onPress: _legendPointers.add,
                    fontFamily: widget.fontFamily,
                  ),
                ),
                Positioned.fill(
                  // Runs before the chart's Listener, so a press on a legend
                  // button never pans, scrubs or double-taps the chart.
                  child: Listener(
                    onPointerDown: (e) => _legendPointers.add(e.pointer),
                    child: _legends(),
                  ),
                ),
                if (_hint case final hint?) _hintBox(hint),
                if (_field case final field?) _fieldBox(field),
              ]),
            ),
          ),
        ),
      );
    });
  }

  double get _plotWidth =>
      math.max(0.0, _size.width - ChartFrame.priceAxisWidth);
  ChartViewport get _vp => _c.viewport.value;

  ChartFrame get _frame => _scene.frame;

  /// The divider to drag from [e]. Easy to grab, unless a drawing is being
  /// placed, which can go close to it.
  int? _dividerAt(PointerEvent e) => _frame.dividerAt(
      e.localPosition.dy,
      _c.placing.value != null
          ? ChartFrame.dividerHeight / 2
          : e.kind == PointerDeviceKind.touch
              ? 12
              : 6);

  void _hover(PointerHoverEvent e) {
    // Browsers send one when a finger lifts; it would leave a crosshair.
    if (e.kind == PointerDeviceKind.touch) return;
    _c.crosshair.value = e.localPosition;
    if (_c.placing.value != null) _input.hover(e.localPosition, _scene);
    final f = _frame;
    final cursor = _dividerAt(e) != null
        ? SystemMouseCursors.resizeRow
        : f.axisAt(e.localPosition) != null
            ? SystemMouseCursors.resizeUpDown
            : _buttonAt(e.localPosition) != null
                ? SystemMouseCursors.click
                : MouseCursor.defer;
    if (cursor != _cursor) setState(() => _cursor = cursor);
    _showHint(e.localPosition);
    _point(e.localPosition, false);
  }

  ({String text, Offset at})? _hint;

  /// What an indicator says about the place [at]; null takes it away.
  void _showHint(Offset? at) {
    final text = at == null || _c.activeTool != null
        ? null
        : _indicatorsAt(at)
            .map((x) => x.$1.hintAt(x.$2, _c.bars, (x: at.dx, y: at.dy)))
            .nonNulls
            .firstOrNull;
    if (text == null && _hint == null) return;
    setState(() => _hint = text == null ? null : (text: text, at: at!));
  }

  /// Beside the pointer, to the side with more room.
  Widget _hintBox(({String text, Offset at}) hint) {
    final t = _c.theme, at = hint.at;
    final right = at.dx < _size.width / 2, below = at.dy < _size.height / 2;
    return Positioned(
      left: right ? at.dx + 14 : null,
      right: right ? null : _size.width - at.dx + 14,
      top: below ? at.dy + 14 : null,
      bottom: below ? null : _size.height - at.dy + 14,
      child: IgnorePointer(
        child: Container(
          constraints: BoxConstraints(
              maxWidth: math.min(300, _size.width / 2),
              maxHeight: _size.height / 2),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
              color: Color(t.labelBackground),
              borderRadius: BorderRadius.circular(6)),
          child: Text(hint.text,
              overflow: TextOverflow.fade,
              style: TextStyle(
                  color: Color(t.labelText),
                  fontSize: t.textSize,
                  fontFamily: widget.fontFamily)),
        ),
      ),
    );
  }

  void _resize(double y) {
    final f = _frame, d = _resizing!;
    final panes = _c.panes.panes;
    if (d + 1 >= panes.length) return;
    final ha = f.panes[d].height, hb = f.panes[d + 1].height;
    final total = ha + hb;
    if (total <= 0) return;
    const min = ChartFrame.minPaneHeight;
    final lo = math.min(min, total / 2), hi = math.max(total - min, total / 2);
    final next = (ha + y - _resizeY).clamp(lo, hi).toDouble();
    _resizeY = y;
    final w = panes[d].weight + panes[d + 1].weight;
    _c.resizePanes({
      panes[d].id: w * next / total,
      panes[d + 1].id: w * (total - next) / total
    });
  }

  /// Down stretches (more range), up squeezes, around the range's centre.
  void _stretch(double y) {
    final panes = _c.panes.panes;
    final j = panes.indexWhere((p) => p.id == _stretchPane);
    if (j < 0) return;
    if ((y - _downPos.dy).abs() > kTouchSlop) _moved = true;
    if (!_moved || panes[j].scale.locked) return;
    final r = _stretchFrom!.stretched(math.exp((y - _downPos.dy) / 200));
    if (!(r.min.isFinite && r.max.isFinite && r.min < r.max)) return;
    _c.setScale(panes[j].id, panes[j].scale.manual(r.min, r.max));
  }

  Offset _onPlot(Offset p) => Offset(p.dx.clamp(0, _plotWidth),
      p.dy.clamp(0, math.max(0, _frame.panes.last.bottom - 1)));

  void _setViewport(ChartViewport v) {
    _c.viewport.value = v.clamp(_c.bars.length, _plotWidth);
    _maybeLoadHistory(_plotWidth);
  }

  void _down(PointerDownEvent e) {
    if (_legendPointers.contains(e.pointer)) return;
    _showHint(null);
    _openEvent.value = null;
    _closeField();
    if (!_focus.hasFocus) _focus.requestFocus();
    if (e.kind == PointerDeviceKind.mouse && e.buttons == kSecondaryButton) {
      final drawing = _input.drawingAt(e.localPosition, _scene, e.kind);
      final menu = widget.onIndicatorMenu;
      if (drawing == null && menu != null) {
        final hit = hitAt(_c, _scene, e.localPosition, hitTolerance(e.kind));
        if (hit case (kind: HitKind.indicator, :final id)) {
          return menu(e.position, id);
        }
      }
      widget.onContextMenu?.call(e.position, drawing);
      return;
    }
    _fling?.stop();
    _longPress?.cancel();
    _pointers[e.pointer] = e.localPosition;
    if (_resizing != null || _stretchPane != null) return;
    if (_drawPointer != null) {
      if (!_input.yieldToPinch()) return;
      _drawPointer = null;
    }
    String? pressed; // the drawing under a finger, for its menu
    if (_pointers.length == 1) {
      _held = false;
      final d = _dividerAt(e);
      if (d != null) {
        _resizing = d;
        _resizePointer = e.pointer;
        _resizeY = e.localPosition.dy;
        return;
      }
      final a = _frame.axisAt(e.localPosition);
      if (a != null) {
        _stretchPane = _c.panes.panes[a].id;
        _stretchPointer = e.pointer;
        _stretchFrom = ChartScene.compute(_c, _size).panes[a].price;
        _downPos = e.localPosition;
        _moved = false;
        return;
      }
      final touch = e.kind == PointerDeviceKind.touch;
      if (touch && _c.activeTool != null) _c.crosshair.value = null;
      _held = touch && _c.crosshair.value != null;
      if (touch &&
          _c.activeTool == null &&
          widget.onPickBar == null &&
          widget.onContextMenu != null) {
        pressed = _input.drawingAt(e.localPosition, _scene, e.kind);
        if (pressed case final id?) {
          _longPress = Timer(kLongPressTimeout, () => _pressedLong(e, id));
        }
      }
      _downPos = e.localPosition;
      _stopped = false;
      if (widget.onPickBar == null && _c.activeTool == null) {
        _point(e.localPosition, true);
        for (final (x, space) in _indicatorsAt(e.localPosition).toList()) {
          if (!x.dragsAt(space, _c.bars, _pt(e.localPosition))) continue;
          _longPress?.cancel();
          _grab = (
            what: x,
            guest: space.guest,
            pointer: e.pointer,
            last: e.localPosition
          );
          _moved = false;
          return;
        }
      }
      if (widget.onPickBar == null && _input.down(e, _scene)) {
        _drawPointer = e.pointer;
        return;
      }
    }
    if (_pointers.length == 1) {
      _moved = false;
      _pricesY = null;
      _downPos = e.localPosition;
      _velocity = VelocityTracker.withKind(e.kind)
        ..addPosition(e.timeStamp, e.localPosition);
      if (e.kind == PointerDeviceKind.touch &&
          _c.activeTool == null &&
          pressed == null) {
        _longPress = Timer(kLongPressTimeout, () {
          _scrubbing = true;
          _c.crosshair.value = _onPlot(_pointers.values.first);
        });
      }
    } else {
      _release();
    }
  }

  /// Opens the menu of drawing [id]. The finger does nothing more.
  void _pressedLong(PointerDownEvent e, String id) {
    _input.yieldToPinch();
    _drawPointer = null;
    _held = false;
    _pointers.remove(e.pointer);
    unawaited(Feedback.forLongPress(context));
    widget.onContextMenu?.call(e.position, id);
  }

  /// The fingers now down pinch or pan, and are not a tap when they lift.
  void _release() {
    _moved = true;
    _velocity = null;
    _pinchDistance = _pointers.length >= 2 ? _spread() : null;
    _restart();
  }

  /// The finger that is left starts from where it is.
  void _restart() {
    _pricesY = null;
    if (_pointers.length == 1) _downPos = _pointers.values.first;
  }

  void _move(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.localPosition;
    if (_resizing != null) {
      if (e.pointer == _resizePointer) _resize(e.localPosition.dy);
      return;
    }
    if (_stretchPane != null) {
      if (e.pointer == _stretchPointer) _stretch(e.localPosition.dy);
      return;
    }
    if (_grab case final g?) {
      if (e.pointer == g.pointer) _drag(e.localPosition);
      return;
    }
    if (_drawPointer != null) {
      if (e.pointer != _drawPointer) return;
      if ((e.localPosition - _downPos).distance > kTouchSlop) {
        _longPress?.cancel();
      }
      _input.move(e, _scene);
      if (e.kind == PointerDeviceKind.mouse) {
        _c.crosshair.value = e.localPosition;
      }
      return;
    }
    if (_pointers.length >= 2) {
      final d = _spread(), p = _pinchDistance;
      if (p != null && p > 0 && d > 0) {
        _setViewport(_vp.zoom(d / p, _focal().dx, _plotWidth));
      }
      _pinchDistance = d;
      return;
    }
    if (_c.activeTool == null) _point(e.localPosition, true, from: _downPos);
    if (_holds) {
      _stopped = true;
      _longPress?.cancel();
    }
    _velocity?.addPosition(e.timeStamp, e.localPosition);
    if (_scrubbing) {
      _c.crosshair.value = _onPlot(e.localPosition);
      return;
    }
    if ((e.localPosition - _downPos).distance > kTouchSlop) {
      _moved = true;
      _longPress?.cancel();
    }
    if (_held) {
      final at = _c.crosshair.value;
      if (_moved && at != null) _c.crosshair.value = _onPlot(at + e.delta);
      return;
    }
    if (e.kind == PointerDeviceKind.mouse) _c.crosshair.value = e.localPosition;
    if (!_moved || _stopped) return;
    _setViewport(_vp.pan(e.delta.dx));
    _panPrices(e.localPosition);
  }

  /// Moves the prices of the pane under the finger up and down. An automatic
  /// scale stays so until the finger clearly goes that way, not just drifts.
  void _panPrices(Offset at) {
    final scene = _scene, j = scene.frame.paneAt(_downPos);
    if (j == null) return;
    final pane = scene.panes[j], s = pane.pane.scale;
    if (s.locked) return;
    final by = at - _downPos, dy = by.dy.abs(), from = _pricesY;
    if (from == null) {
      final clear = dy > 24 && (dy > by.dx.abs() / 2 || dy > 60);
      if (!s.auto || clear) _pricesY = at.dy;
      return;
    }
    if (at.dy == from) return;
    _pricesY = at.dy;
    final r = pane.price.shifted(at.dy - from);
    if (!(r.min.isFinite && r.max.isFinite && r.min < r.max)) return;
    _c.setScale(pane.pane.id, s.manual(r.min, r.max));
  }

  void _up(PointerEvent e) {
    if (_legendPointers.remove(e.pointer)) return;
    if (_pointers.remove(e.pointer) == null) return;
    _longPress?.cancel();
    if (_resizing != null) {
      if (e.pointer == _resizePointer) {
        _resizing = null;
        _release();
      }
      return;
    }
    if (_stretchPane != null) {
      if (e.pointer == _stretchPointer) {
        _stretchPane = null;
        if (!_moved && e is PointerUpEvent) _tap(e);
        _release();
      }
      return;
    }
    if (_grab case final g?) {
      if (e.pointer == g.pointer) {
        if (_moved) _drag(g.last, done: true);
        _grab = null;
        _point(e.localPosition, false, from: _downPos);
        if (!_moved && e is PointerUpEvent) _tap(e);
        _release();
      }
      return;
    }
    if (_drawPointer != null) {
      if (e.pointer == _drawPointer) {
        _drawPointer = null;
        if (_input.up(e, _scene) && e is PointerUpEvent) _tap(e);
        _release();
      }
      return;
    }
    if (_pointers.isNotEmpty) {
      _pinchDistance = _pointers.length >= 2 ? _spread() : null;
      _restart();
      return;
    }
    _pinchDistance = null;
    if (_scrubbing) {
      _scrubbing = false; // the crosshair stays until a tap
      return;
    }
    if (_c.activeTool == null) _point(e.localPosition, false, from: _downPos);
    if (e is! PointerUpEvent) return;
    if (!_moved) {
      _tap(e);
      return;
    }
    if (_held || _stopped) return;
    final v = _velocity?.getVelocity().pixelsPerSecond.dx ?? 0;
    if (v.abs() > 100) _startFling(v);
  }

  void _tap(PointerUpEvent e) {
    final held = _held;
    if (held) _c.crosshair.value = null;
    _held = false;
    final pick = widget.onPickBar;
    if (pick != null && _frame.paneAt(e.localPosition) != null) {
      _lastTapMs = -1000;
      final i = barIndexAt(_c, e.localPosition.dx, _size);
      if (i != null) pick(_c.bars.time(i).toInt());
      return;
    }
    if (held) return;
    final now = e.timeStamp.inMilliseconds;
    final isDouble =
        now - _lastTapMs < 300 && (e.localPosition - _lastTapPos).distance < 20;
    if (isDouble) {
      _lastTapMs = -1000;
    } else {
      _lastTapMs = now;
      _lastTapPos = e.localPosition;
    }
    final drawing = _c.activeTool != null;
    if (!drawing && _tapIndicators(e.localPosition)) {
      _lastTapMs = -1000;
      return;
    }
    final used = _input.tap(e, _scene, isDouble: isDouble);
    if (drawing) {
      // The second click of a double one that ends a drawing opens nothing.
      if (_c.activeTool == null) _lastTapMs = -1000;
    } else if (used && isDouble) {
      final id = _c.selectedDrawing;
      if (id != null) widget.onDrawingSettings?.call(id);
    }
    if (used || !isDouble) return;
    final a = _frame.axisAt(e.localPosition);
    if (a != null) {
      final p = _c.panes.panes[a];
      if (!p.scale.locked) _c.setScale(p.id, p.scale.automatic);
    } else if (!_openSettings(e)) {
      final j = _frame.paneAt(e.localPosition);
      final own = widget.onPaneDoubleTap;
      own == null || j == null ? _c.scrollToLast() : own(_c.panes.panes[j].id);
    }
  }

  /// The indicators of the pane at [at], the topmost first, with their place.
  Iterable<(Indicator, PaneSpace)> _indicatorsAt(Offset at) sync* {
    if (_c.indicatorCount == 0 || _c.bars.isEmpty) return;
    final scene = _scene, j = scene.frame.paneAt(at);
    if (j == null) return;
    final pane = scene.panes[j];
    for (final k in [...pane.indicators, ...pane.guests].reversed) {
      yield (_c.indicatorAt(k), scene.spaceOf(_c, pane, k));
    }
  }

  /// The indicator that has something to press at [at]; none while drawing.
  (Indicator, PaneSpace)? _buttonAt(Offset at) => _c.activeTool != null
      ? null
      : _indicatorsAt(at)
          .where((x) => x.$1.tapsAt(x.$2, _c.bars, (x: at.dx, y: at.dy)))
          .firstOrNull;

  static Pt _pt(Offset at) => (x: at.dx, y: at.dy);

  /// Tells the indicators where the mouse or the finger is. What began in the
  /// pane at [from] stays with that pane, also when it ends outside of it.
  void _point(Offset at, bool pressed, {Offset? from}) {
    for (final (x, space) in _indicatorsAt(from ?? at).toList()) {
      x.pointedAt(space, _c.bars, _pt(at), pressed: pressed);
    }
  }

  /// Something of an indicator that is being dragged.
  ({Indicator what, bool guest, int pointer, Offset last})? _grab;

  /// This drag does not move the chart, see [Indicator.holdsChart].
  bool _stopped = false;

  bool get _holds {
    for (var k = 0; k < _c.indicatorCount; k++) {
      if (_c.indicatorAt(k).holdsChart) return true;
    }
    return false;
  }

  void _drag(Offset to, {bool done = false}) {
    final g = _grab!;
    if ((to - _downPos).distance > 4) _moved = true;
    if (!_moved) return;
    // The place of the pane now: the prices may have moved meanwhile.
    final space = _indicatorsAt(_downPos)
        .where((x) => identical(x.$1, g.what) && x.$2.guest == g.guest)
        .firstOrNull
        ?.$2;
    if (space == null) return;
    g.what.dragged(space, _c.bars, _pt(g.last), _pt(to), done: done);
    _grab = (what: g.what, guest: g.guest, pointer: g.pointer, last: to);
  }

  bool _keyIndicators(KeyEvent e) {
    final keys = HardwareKeyboard.instance;
    if (e is KeyUpEvent ||
        _c.activeTool != null ||
        keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed) {
      return false;
    }
    final label = e.logicalKey == LogicalKeyboardKey.space
        ? 'Space'
        : e.logicalKey.keyLabel;
    var used = false;
    for (final x in [
      for (var k = 0; k < _c.indicatorCount; k++) _c.indicatorAt(k)
    ]) {
      used = x.keyed(label, repeated: e is KeyRepeatEvent) || used;
    }
    return used;
  }

  /// A field that the user types into, and its text.
  TypedField? _field;
  final _typed = TextEditingController();
  final _typing = FocusNode(debugLabel: 'TradingChart field');

  void _openField(TypedField field) {
    _typed.value = TextEditingValue(
        text: field.text,
        selection:
            TextSelection(baseOffset: 0, extentOffset: field.text.length));
    setState(() => _field = field);
    _typing.requestFocus();
  }

  void _closeField() {
    final field = _field;
    if (field == null) return;
    setState(() => _field = null);
    _focus.requestFocus();
    field.done(_typed.text);
  }

  Widget _fieldBox(TypedField f) => Positioned(
        left: f.at.x,
        top: f.at.y,
        width: f.width,
        height: f.height,
        child: Listener(
          onPointerDown: (e) => _legendPointers.add(e.pointer),
          child: Container(
            color: Color(f.background),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: DefaultTextEditingShortcuts(
              child: EditableText(
                controller: _typed,
                focusNode: _typing,
                textAlign: switch (f.align) {
                  ShapeTextAlign.left => TextAlign.left,
                  ShapeTextAlign.center => TextAlign.center,
                  ShapeTextAlign.right => TextAlign.right,
                },
                style: TextStyle(
                    color: Color(f.color),
                    fontSize: f.size,
                    fontFamily: widget.fontFamily),
                cursorColor: Color(f.color),
                backgroundCursorColor: Color(f.background),
                selectionColor: const Color(0x662962FF),
                onSubmitted: (_) => _closeField(),
                onTapOutside: (_) {},
              ),
            ),
          ),
        ),
      );

  /// Tells the indicators of a tap; true when it was only for one of them.
  bool _tapIndicators(Offset at) {
    final button = _buttonAt(at);
    for (final (x, space)
        in button == null ? _indicatorsAt(at).toList() : [button]) {
      x.tapped(space, _c.bars, (x: at.dx, y: at.dy));
    }
    if (button case (final x, final space)?) {
      if (x.fieldAt(space, _c.bars, _pt(at)) case final field?) {
        _openField(field);
      }
    }
    _showHint(at);
    return button != null;
  }

  /// Of what is drawn there; false when there is nothing to open.
  bool _openSettings(PointerUpEvent e) {
    final hit = hitAt(_c, _scene, e.localPosition, hitTolerance(e.kind));
    final open = switch (hit?.kind) {
      HitKind.series => widget.onSeriesSettings,
      HitKind.indicator => switch (widget.onIndicatorSettings) {
          final f? => () => f(hit!.id),
          null => null,
        },
      HitKind.compared => switch (widget.onComparedSettings) {
          final f? => () => f(hit!.id),
          null => null,
        },
      null => null,
    };
    open?.call();
    return open != null;
  }

  void _signal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (event) {
      final s = event as PointerScrollEvent;
      final d = s.scrollDelta;
      if (d.dy != 0) {
        _setViewport(
            _vp.zoom(math.exp(-d.dy / 300), s.localPosition.dx, _plotWidth));
      } else if (d.dx != 0) {
        _setViewport(_vp.pan(-d.dx));
      }
    });
  }

  void _panZoom(PointerPanZoomUpdateEvent e) {
    final ratio = e.scale / _trackpadScale;
    _trackpadScale = e.scale;
    _setViewport(
        _vp.pan(e.panDelta.dx).zoom(ratio, e.localPosition.dx, _plotWidth));
  }

  double _spread() {
    final p = _pointers.values.take(2).toList();
    return p.length < 2 ? 0 : (p[0] - p[1]).distance;
  }

  Offset _focal() {
    final p = _pointers.values.take(2).toList();
    return (p[0] + p[1]) / 2;
  }

  void _startFling(double velocity) {
    _flingSim = FrictionSimulation(0.135, 0, velocity);
    _flingX = 0;
    _fling ??= createTicker((elapsed) {
      final t = elapsed.inMicroseconds / 1e6;
      final sim = _flingSim!;
      final x = sim.x(t);
      _setViewport(_vp.pan(x - _flingX));
      _flingX = x;
      if (sim.isDone(t)) _fling!.stop();
    });
    _fling!
      ..stop()
      ..start();
  }

  Future<void> _maybeLoadHistory(double width) async {
    final load = widget.onNeedHistory;
    final c = _c;
    if (load == null || _loadingFor == c || c.bars.isEmpty) return;
    if (_exhausted == (c, c.epoch) || _historyPause != null) return;
    if (c.viewport.value.xToIndex(0, width) > 20) return;
    _loadingFor = c;
    final epoch = c.epoch, oldest = c.bars.time(0);
    try {
      await load(oldest.toInt());
      if (c.epoch == epoch && c.bars.time(0) == oldest) _exhausted = (c, epoch);
    } catch (e, stack) {
      // Wait a moment before retrying, so a failing feed is not hammered.
      _historyPause = Timer(const Duration(seconds: 2), () {
        _historyPause = null;
      });
      FlutterError.reportError(FlutterErrorDetails(
        exception: e,
        stack: stack,
        library: 'tradingchart_widget',
        context: ErrorDescription('while loading older history'),
      ));
    } finally {
      if (_loadingFor == c) _loadingFor = null;
    }
  }

  /// Smaller charts have no room for legends.
  static const _legendSize = Size(160, 100);

  Widget _legends() =>
      _size.width < _legendSize.width || _size.height < _legendSize.height
          ? const SizedBox()
          : ListenableBuilder(
              listenable: _legendInputs,
              builder: (context, _) {
                final layout = _c.panes.panes;
                final frame = _frame;
                final i = _legendIndex.value;
                final t = _c.theme;
                final children = <Widget>[];
                for (var j = 0; j < layout.length; j++) {
                  final pane = layout[j];
                  final rect = frame.panes[j];
                  if (rect.height < 16) continue;
                  final isMain = pane.id == PaneLayout.mainId;
                  children.add(Positioned(
                    left: 8,
                    top: rect.top + 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isMain && pane.scale.locked && _c.legendButtons)
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            _padlock(pane),
                            _mainLegend(i),
                          ])
                        else if (isMain)
                          _mainLegend(i),
                        if (isMain && _c.comparison.series.isNotEmpty)
                          _comparedLegends(i),
                        for (final id in pane.indicatorIds)
                          if (_c.indexOfIndicator(id) >= 0)
                            if (!isMain &&
                                id == pane.indicatorIds.first &&
                                _c.legendButtons)
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                _indicatorLegend(id, pane, i),
                                _padlock(pane),
                              ])
                            else
                              _indicatorLegend(id, pane, i),
                      ],
                    ),
                  ));
                  final all = _c.maximizedPane == null;
                  final full = widget.onFullScreen;
                  if (_c.legendButtons &&
                      (layout.length > 1 || !all || full != null)) {
                    final gap = all && full == null ? 4.0 : 0.0;
                    children.add(Positioned(
                      right: ChartFrame.priceAxisWidth + gap,
                      top: rect.top + gap,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (all && j > 0)
                          LegendButton('↑',
                              theme: t,
                              onTap: () => _c.movePane(pane.id, j - 1)),
                        if (all && j < layout.length - 1)
                          LegendButton('↓',
                              theme: t,
                              onTap: () => _c.movePane(pane.id, j + 1)),
                        if (!all)
                          LegendCorners(
                              out: false,
                              theme: t,
                              onTap: () => _c.maximizePane(null))
                        else if (full != null)
                          LegendCorners(
                              out: true, theme: t, onTap: () => full(pane.id)),
                      ]),
                    ));
                  }
                }
                return DefaultTextStyle.merge(
                    style: TextStyle(fontFamily: widget.fontFamily),
                    child: Stack(children: children));
              },
            );

  Widget _padlock(Pane pane) => LegendPadlock(
      locked: pane.scale.locked,
      theme: _c.theme,
      onTap: () => _c.lockScale(pane.id, !pane.scale.locked));

  Widget _mainLegend(int? i) {
    final bar = i == null ? null : _c.seriesBars[i];
    final builder = widget.legendBuilder;
    final values = builder != null
        ? builder(context, bar)
        : DefaultLegend(
            bar: bar,
            theme: _c.theme.forType(_c.chartType),
            byPreviousClose: _c.theme.styleOf(_c.chartType).byPreviousClose,
            formatPrice: _formatPrice,
            previousClose:
                i == null || i == 0 ? null : _c.seriesBars.close(i - 1));
    final title = _c.theme.showTitle ? widget.title : null;
    final size = _c.brickSizeInUse;
    final bricks = size == null
        ? null
        : Text(
            '${_c.chartType == ChartType.renko ? 'Renko' : 'Range'} '
            '${brickSizeText(size, _c.pip, _formatPrice)}',
            style: TextStyle(
                color: Color(_c.theme.text), fontSize: _c.theme.textSize));
    // By the width of the chart, not of the values: those change all the time.
    final wide = _size.width >= 640;
    final gap = SizedBox(width: wide ? 12 : 0, height: wide ? 0 : 3);
    return IgnorePointer(
      child: Flex(
        direction: wide ? Axis.horizontal : Axis.vertical,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            wide ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            ConstrainedBox(
              // Clear of the buttons on the right.
              constraints: BoxConstraints(
                  maxWidth: math.max(
                      0, _size.width - ChartFrame.priceAxisWidth - 100)),
              child: DefaultTextStyle.merge(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Color(_c.theme.text),
                      fontSize: _c.theme.textSize + 1,
                      fontWeight: FontWeight.w600),
                  child: title),
            ),
            gap,
          ],
          if (bricks != null) ...[bricks, gap],
          values,
          ValueListenableBuilder(
            valueListenable: _c.bidAsk,
            builder: (context, _, __) => switch (_c.shownBidAsk) {
              final q? => Padding(
                  padding:
                      EdgeInsets.only(left: wide ? 12 : 0, top: wide ? 0 : 3),
                  child: Text(
                      'Spread ${brickSizeText(q.ask - q.bid, _c.pip, _formatPrice)}',
                      style: TextStyle(
                          color: Color(_c.theme.text),
                          fontSize: _c.theme.textSize)),
                ),
              null => const SizedBox.shrink(),
            },
          ),
        ],
      ),
    );
  }

  Widget _comparedLegends(int? i) => ValueListenableBuilder(
        valueListenable: _baseIndex,
        builder: (context, _, __) {
          final lines = {for (final l in _scene.lines) l.series.id: l};
          double? change(String id) {
            final line = lines[id];
            if (i == null || line == null) return null;
            final v = line.change(_c.comparedCloses(id, i)(i));
            return v.isFinite ? v : null;
          }

          final settings = widget.onComparedSettings;
          final retry = widget.onComparedRetry;
          return ConstrainedBox(
            constraints: BoxConstraints(maxWidth: math.max(0, _plotWidth - 8)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final s in _c.comparison.series)
                  CompareLegend(
                    series: s,
                    change: change(s.id),
                    theme: _c.theme,
                    onHide: () =>
                        _c.changeCompared(s.copyWith(hidden: !s.hidden)),
                    onRemove: () => _c.removeCompared(s.id),
                    onSettings: settings == null ? null : () => settings(s.id),
                    onRetry: retry == null ? null : () => retry(s.id),
                    buttons: _c.legendButtons,
                  ),
              ],
            ),
          );
        },
      );

  Widget _indicatorLegend(String id, Pane pane, int? i) {
    final k = _c.indexOfIndicator(id);
    final ind = _c.indicatorAt(k);
    final settings = widget.onIndicatorSettings;
    final menu = widget.onIndicatorMenu;
    final hidden = pane.hidden.contains(id);
    final row = IndicatorLegend(
      indicator: ind,
      values: _c.plotValues(k),
      index: i,
      hidden: hidden,
      theme: _c.theme,
      format: (v) => formatValue(ind.format, v, _formatPrice),
      onHide: () => _c.setIndicatorHidden(id, !hidden),
      onRemove: () => _c.removeIndicator(id),
      onSettings: settings == null ? null : () => settings(id),
      onEdit: widget.onIndicatorEdit?.call(ind),
      showValues: _c.theme.showIndicatorValues,
      buttons: _c.legendButtons,
    );
    if (menu == null) return row;
    return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapUp: (d) => menu(d.globalPosition, id),
        onLongPressStart: (d) {
          unawaited(Feedback.forLongPress(context));
          menu(d.globalPosition, id);
        },
        child: row);
  }
}
