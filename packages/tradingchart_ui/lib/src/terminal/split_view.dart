import 'package:flutter/widgets.dart';

import '../ui_theme.dart';
import 'layout.dart';

/// Puts charts where a [ChartLayout] says, with lines to drag between them.
class SplitView extends StatefulWidget {
  const SplitView(
      {super.key,
      required this.layout,
      this.only,
      required this.chartBuilder,
      required this.onLayout});

  final ChartLayout layout;

  /// This chart fills the view; the others are not built.
  final int? only;
  final Widget Function(BuildContext context, int index) chartBuilder;

  /// Other sizes, with every move while a line is dragged.
  final ValueChanged<ChartLayout> onLayout;

  @override
  State<SplitView> createState() => _SplitViewState();
}

class _SplitViewState extends State<SplitView> {
  /// The layout and the pointer when the drag began.
  ChartLayout? _from;
  Offset _start = Offset.zero;

  /// How far a line can be touched on each side.
  static double get _reach => uiIsTouch ? 10 : 4;

  Widget _line(BuildContext context, LayoutLine l, Size size) => Positioned(
        left: l.rect.left - (l.vertical ? _reach : 0),
        top: l.rect.top - (l.vertical ? 0 : _reach),
        width: l.rect.width + (l.vertical ? 2 * _reach : 0),
        height: l.rect.height + (l.vertical ? 0 : 2 * _reach),
        child: MouseRegion(
          cursor: l.vertical
              ? SystemMouseCursors.resizeColumn
              : SystemMouseCursors.resizeRow,
          child: GestureDetector(
            key: ValueKey('line ${l.band} ${l.at}'),
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onPanDown: (d) {
              _from = widget.layout;
              _start = d.globalPosition;
            },
            onPanUpdate: (d) {
              final by = d.globalPosition - _start;
              widget.onLayout(
                  _from!.dragged(l, l.vertical ? by.dx : by.dy, size));
            },
            onDoubleTap: () => widget.onLayout(widget.layout.evened(l)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        final only = widget.only;
        final rects = widget.layout.rects(size, gap: ChartLayout.gap);
        return ColoredBox(
          color: UiColors.of(context).border,
          child: Stack(children: [
            for (final (i, rect) in rects.indexed)
              if (only == null || only == i)
                Positioned.fromRect(
                    key: ValueKey(i),
                    rect: only == i ? Offset.zero & size : rect,
                    // A long price can be wider than its axis.
                    child: ClipRect(child: widget.chartBuilder(context, i))),
            if (only == null)
              for (final l in widget.layout.lines(size))
                _line(context, l, size),
          ]),
        );
      });
}
