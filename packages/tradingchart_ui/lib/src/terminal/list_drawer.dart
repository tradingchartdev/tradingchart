import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../ui_theme.dart';

/// [list] with the app's own [drawer] under it. Dragging the bar between them
/// changes the drawer's height, down to the bar alone.
class ListDrawer extends StatefulWidget {
  const ListDrawer(
      {super.key,
      required this.list,
      required this.drawer,
      required this.height,
      required this.onHeight});

  final Widget list;
  final Widget drawer;

  /// The user's; it can be more than there is room for.
  final double height;
  final ValueChanged<double> onHeight;

  static const startHeight = 200.0;

  @override
  State<ListDrawer> createState() => _ListDrawerState();
}

class _ListDrawerState extends State<ListDrawer> {
  /// The height, and where the pointer was, when the drag began.
  double _from = 0, _start = 0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final c = UiColors.of(context);
        final bar = uiIsTouch ? 20.0 : 9.0;
        // Some of the list always stays.
        final most = math.max(0.0, box.maxHeight - bar - 120);
        final height = widget.height.clamp(0.0, most);
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: widget.list),
              MouseRegion(
                cursor: SystemMouseCursors.resizeRow,
                child: GestureDetector(
                  key: const ValueKey('drawer bar'),
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onVerticalDragDown: (d) {
                    _from = height;
                    _start = d.globalPosition.dy;
                  },
                  onVerticalDragUpdate: (d) => widget.onHeight(
                      (_from + _start - d.globalPosition.dy).clamp(0.0, most)),
                  onDoubleTap: () => widget.onHeight(ListDrawer.startHeight),
                  child: Container(
                    height: bar,
                    decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: c.border))),
                    alignment: Alignment.center,
                    child: Container(
                      width: 36,
                      height: 3,
                      decoration: BoxDecoration(
                          color: c.border,
                          borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                ),
              ),
              SizedBox(height: height, child: ClipRect(child: widget.drawer)),
            ]);
      });
}
