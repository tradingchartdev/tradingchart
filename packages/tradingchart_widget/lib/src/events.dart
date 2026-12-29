import 'dart:math' as math;
import 'dart:ui' show PointMode, PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'controller.dart';
import 'render/geometry.dart';
import 'render/scene.dart';

/// Something that happens at a time, also one to come: a round mark above the
/// time axis, and a card about it under the mouse or after a tap. See
/// [TradingChartController.events].
@immutable
class ChartEvent {
  const ChartEvent(
      {required this.time,
      required this.kind,
      required this.color,
      this.rank = 0,
      required this.mark,
      required this.details});

  /// UTC ms.
  final int time;

  /// What the card has as its title, such as `Results`.
  final String kind;

  /// Of the ring around [mark] and of the line beside [details].
  final int color;

  /// Events that are too close together share one mark: of the highest rank.
  final int rank;

  /// A picture, which is cut to a circle.
  final Widget mark;

  /// Stands below the time in the card. [known]: it has happened at the moment
  /// that the chart shows. False only in a replay: do not tell how it ended.
  final Widget Function(BuildContext context, bool known) details;
}

/// Events at one place: [top] is the one whose mark shows.
typedef EventGroup = ({int bar, ChartEvent top, List<ChartEvent> events});

const _size = 20.0;

/// The events of [c] on the screen, those that would cover each other in one
/// group. The groups stay the same while the chart moves sideways.
List<EventGroup> eventGroups(TradingChartController c, double width) {
  final bars = c.bars, step = c.interval;
  if (!c.theme.showEvents ||
      c.events.value.isEmpty ||
      bars.isEmpty ||
      step == null ||
      step > const Duration(days: 1) ||
      c.chartType.isBricks) {
    return const [];
  }
  final view = c.viewport.value, ms = step.inMilliseconds.toDouble();
  final each = math.max(1, (_size / view.barSpacing).ceil());
  final first = view.xToIndex(-_size, width) - each;
  final last = view.xToIndex(width + _size, width) + each;
  final groups = <int, List<(int, ChartEvent)>>{};
  for (final e in c.events.value) {
    final bar = bars.indexAt(e.time.toDouble(), ms).floor();
    if (bar < 0 || bar < first || bar > last) continue;
    (groups[bar ~/ each] ??= []).add((bar, e));
  }
  return [
    for (final group in groups.values)
      () {
        final (bar, top) =
            group.reduce((a, b) => b.$2.rank > a.$2.rank ? b : a);
        final events = [for (final (_, e) in group) e];
        return (bar: bar, top: top, events: events);
      }()
  ];
}

/// The marks of [TradingChartController.events] and the card of one of them.
class EventMarks extends StatelessWidget {
  const EventMarks(
      {super.key,
      required this.controller,
      required this.size,
      required this.open,
      required this.offset,
      required this.enabled,
      required this.onPress,
      this.fontFamily});

  final TradingChartController controller;
  final Size size;

  /// The time of an event in the group whose card shows.
  final ValueNotifier<int?> open;

  /// Of the clock at a time, in ms.
  final int Function(int time) offset;

  /// Whether the marks take the pointer.
  final bool enabled;

  /// A pointer went down on a mark.
  final void Function(int pointer) onPress;
  final String? fontFamily;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: Listenable.merge(
          [controller, controller.viewport, controller.events, open]),
      builder: (context, _) {
        final scene = ChartScene.compute(controller, size);
        final width = scene.frame.plotWidth;
        final groups = eventGroups(controller, width);
        if (groups.isEmpty || width <= 0) return const SizedBox();
        final y = scene.frame.panes.last.bottom - _size - 3;
        final shown = open.value == null
            ? null
            : groups
                .where((g) => g.events.any((e) => e.time == open.value))
                .firstOrNull;
        return IgnorePointer(
          ignoring: !enabled || controller.activeTool != null,
          child: Stack(children: [
            if (shown != null)
              Positioned(
                left: 0,
                top: 0,
                width: width,
                height: y,
                child: IgnorePointer(
                  child: CustomPaint(
                      painter: _LineAt(scene.xOf(shown.bar),
                          Color(controller.theme.crosshairColor))),
                ),
              ),
            Positioned(
              // The pointer stays with it when a card opens.
              key: const Key('marks'),
              left: 0,
              top: y,
              width: width,
              height: _size,
              child: Stack(children: [
                // The highest rank last: over its neighbours.
                for (final g
                    in groups.toList()
                      ..sort((a, b) => a.top.rank.compareTo(b.top.rank)))
                  Positioned(
                    key: ValueKey((g.top.time, g.bar)),
                    left: scene.xOf(g.bar) - _size / 2,
                    child: _mark(g, identical(g, shown)),
                  ),
              ]),
            ),
            if (shown != null)
              Positioned(
                left: 0,
                top: 0,
                width: width,
                height: math.max(0, y - 6),
                child: IgnorePointer(
                  child: CustomSingleChildLayout(
                    delegate: _Above(scene.xOf(shown.bar)),
                    child: MergeSemantics(child: _card(context, shown, y)),
                  ),
                ),
              ),
          ]),
        );
      });

  Widget _mark(EventGroup g, bool isOpen) {
    final t = controller.theme;
    return Listener(
      onPointerDown: (e) => onPress(e.pointer),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        // Browsers send one when a finger lifts.
        onEnter: (e) {
          if (e.kind != PointerDeviceKind.touch) open.value = g.top.time;
        },
        onExit: (e) {
          if (e.kind != PointerDeviceKind.touch &&
              g.events.any((x) => x.time == open.value)) {
            open.value = null;
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (e) {
            if (e.kind == PointerDeviceKind.touch) {
              open.value = isOpen ? null : g.top.time;
            }
          },
          child: Semantics(
            container: true,
            button: true,
            label: g.events.length == 1
                ? g.top.kind
                : '${g.top.kind}, ${g.events.length}',
            child: Container(
              width: _size,
              height: _size,
              padding: const EdgeInsets.all(1),
              decoration: BoxDecoration(
                  color: Color(t.background),
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: Color(isOpen ? t.text : g.top.color), width: 2)),
              child: ClipOval(child: g.top.mark),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, EventGroup g, double room) {
    final t = controller.theme;
    // About as many as fit: those of the highest ranks, by time.
    final most = ((room - 60) / 80).floor().clamp(1, 5);
    final first = [...g.events]..sort((a, b) =>
        a.rank != b.rank ? b.rank.compareTo(a.rank) : a.time.compareTo(b.time));
    final shown = first.take(most).toList()
      ..sort((a, b) => a.time.compareTo(b.time));
    final more = first.length - shown.length;
    final now = controller.replayTime;
    final bold = TextStyle(fontWeight: FontWeight.w600);
    return DefaultTextStyle(
      style: TextStyle(
          color: Color(t.labelText),
          fontSize: 12,
          height: 1.35,
          fontFamily: fontFamily),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: Color(t.labelBackground),
            borderRadius: BorderRadius.circular(8)),
        // What does not fit on a very small chart is cut off.
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, e) in shown.indexed) ...[
                if (i == 0 || shown[i - 1].kind != e.kind)
                  Text(e.kind, style: bold.copyWith(fontSize: 13)),
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.only(left: 8),
                  decoration: BoxDecoration(
                      border: Border(
                          left: BorderSide(color: Color(e.color), width: 3))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(formatTimeLong(e.time + offset(e.time))),
                      e.details(context, now == null || e.time < now),
                    ],
                  ),
                ),
              ],
              if (more > 0)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('and $more more')),
            ],
          ),
        ),
      ),
    );
  }
}

/// At the bottom, its middle at [x] as far as there is room.
class _Above extends SingleChildLayoutDelegate {
  const _Above(this.x);
  final double x;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints box) => BoxConstraints(
      maxWidth: math.min(280, math.max(0, box.maxWidth - 8)),
      maxHeight: box.maxHeight);

  @override
  Offset getPositionForChild(Size size, Size child) => Offset(
      (x - child.width / 2)
          .clamp(4, math.max(4, size.width - child.width - 4))
          .toDouble(),
      size.height - child.height);

  @override
  bool shouldRelayout(_Above old) => old.x != x;
}

class _LineAt extends CustomPainter {
  const _LineAt(this.x, this.color);
  final double x;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (x < 0 || x > size.width) return;
    final line = FloatBuffer();
    dashLine(line, x, 0, x, size.height);
    canvas.drawRawPoints(PointMode.lines, line.view, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LineAt old) => old.x != x || old.color != color;
}
