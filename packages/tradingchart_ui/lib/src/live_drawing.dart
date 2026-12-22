import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

/// The inside of a panel about drawing [id]: rebuilds as it changes, and
/// closes the panel when it is gone or another symbol's drawings are loaded.
class LiveDrawing extends StatefulWidget {
  const LiveDrawing(
      {super.key,
      required this.controller,
      required this.id,
      required this.builder});

  final TradingChartController controller;
  final String id;
  final Widget Function(BuildContext context, Drawing d) builder;

  @override
  State<LiveDrawing> createState() => _LiveDrawingState();
}

class _LiveDrawingState extends State<LiveDrawing> {
  late final _epoch = widget.controller.drawingsEpoch;
  late final _changes =
      Listenable.merge([widget.controller, widget.controller.drawings]);
  late Drawing? _drawing = _find();
  bool _closed = false;

  Drawing? _find() => widget.controller.drawingsEpoch == _epoch
      ? widget.controller.drawings.value.byId(widget.id)
      : null;

  @override
  void initState() {
    super.initState();
    _changes.addListener(_changed);
  }

  @override
  void dispose() {
    _changes.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (_closed) return;
    final d = _find();
    if (d != null) {
      if (!identical(d, _drawing)) setState(() => _drawing = d);
      return;
    }
    _closed = true;
    // Not pop: another panel may be on top of this one.
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) {
      Navigator.of(context).removeRoute(route);
    }
  }

  @override
  Widget build(BuildContext context) => switch (_drawing) {
        final d? => widget.builder(context, d),
        null => const SizedBox.shrink(),
      };
}
