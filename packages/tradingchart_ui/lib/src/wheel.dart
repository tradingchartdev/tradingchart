import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Marks what is in the bar at the bottom, where a finger turns through the
/// choices, and what opens from it.
class AtBottom extends InheritedWidget {
  const AtBottom({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AtBottom>() != null;

  @override
  bool updateShouldNotify(AtBottom old) => false;
}

/// One of several things, with its neighbours faint above and below. Turning
/// it picks another one, once it stops. Put it in a button for the full list.
class UiWheel extends StatefulWidget {
  const UiWheel({
    super.key,
    required this.count,
    required this.index,
    required this.onPicked,
    required this.width,
    required this.itemBuilder,
  });

  /// A wheel of names, as wide as the longest one or [maxWidth].
  static Widget labels({
    required List<String> labels,
    required int index,
    required ValueChanged<int> onPicked,
    TextStyle? style,
    double maxWidth = 92,
  }) =>
      Builder(builder: (context) {
        final longest = labels.fold('', (a, b) => b.length > a.length ? b : a);
        final painter = TextPainter(
            text: TextSpan(
                text: longest,
                style: DefaultTextStyle.of(context).style.merge(style)),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context))
          ..layout();
        final width = math.min(painter.width.ceilToDouble(), maxWidth) + 8;
        painter.dispose();
        return UiWheel(
            count: labels.length,
            index: index,
            onPicked: onPicked,
            width: width,
            itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(labels[i], maxLines: 1, style: style))));
      });

  final int count;
  final int index;
  final ValueChanged<int> onPicked;
  final double width;
  final IndexedWidgetBuilder itemBuilder;

  static double heightOf(BuildContext context) =>
      math.max(52, _extent(context) * 2.1);

  static double _extent(BuildContext context) =>
      math.max(24, MediaQuery.textScalerOf(context).scale(18));

  @override
  State<UiWheel> createState() => _UiWheelState();
}

class _UiWheelState extends State<UiWheel> {
  late int _at = widget.index;
  late var _scroll = FixedExtentScrollController(initialItem: _at);
  Timer? _stopped;
  bool _turning = false;

  @override
  void didUpdateWidget(UiWheel old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index && old.count == widget.count) return;
    if (_turning && _at < widget.count || _at == widget.index) return;
    // A new one starts at the right place: a jump would be seen.
    _stopped?.cancel();
    _turning = false;
    final gone = _scroll;
    WidgetsBinding.instance.addPostFrameCallback((_) => gone.dispose());
    _scroll = FixedExtentScrollController(initialItem: _at = widget.index);
  }

  @override
  void dispose() {
    _stopped?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  bool _heard(ScrollNotification n) {
    if (n is ScrollStartNotification) {
      _turning = true;
      _stopped?.cancel();
    } else if (n is ScrollEndNotification) {
      _stopped?.cancel();
      _stopped = Timer(const Duration(milliseconds: 200), () {
        _turning = false;
        if (_at != widget.index && _at < widget.count) widget.onPicked(_at);
      });
    }
    return true;
  }

  /// One click of a mouse wheel is one step. Smaller moves, of a trackpad,
  /// scroll.
  void _signal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent || e.scrollDelta.dy.abs() < 40) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (_) {
      final to = _at + e.scrollDelta.dy.sign.toInt();
      if (to < 0 || to >= widget.count) return;
      _scroll.animateToItem(to,
          duration: const Duration(milliseconds: 120), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.width,
        height: UiWheel.heightOf(context),
        child: NotificationListener<ScrollNotification>(
          onNotification: _heard,
          child: ScrollConfiguration(
            behavior:
                ScrollConfiguration.of(context).copyWith(scrollbars: false),
            child: Stack(fit: StackFit.expand, children: [
              ListWheelScrollView.useDelegate(
                key: ObjectKey(_scroll),
                controller: _scroll,
                physics: const FixedExtentScrollPhysics(),
                itemExtent: UiWheel._extent(context),
                diameterRatio: 8,
                overAndUnderCenterOpacity: 0.35,
                onSelectedItemChanged: (i) => _at = i,
                childDelegate: ListWheelChildBuilderDelegate(
                    childCount: widget.count,
                    builder: (context, i) =>
                        Center(child: widget.itemBuilder(context, i))),
              ),
              // On top: it hears the mouse before the list does.
              Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerSignal: _signal),
            ]),
          ),
        ),
      );
}
