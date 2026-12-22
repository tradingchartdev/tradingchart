import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'icons.dart';
import 'ui_theme.dart';

/// Floats [child] over the chart: at the top right, clear of the
/// legend, or at the bottom on phones. A [UiFloatHandle] inside [child] moves it; it always stays inside.
class UiFloat extends StatefulWidget {
  const UiFloat({super.key, required this.child});

  final Widget child;

  @override
  State<UiFloat> createState() => _UiFloatState();
}

class _UiFloatState extends State<UiFloat> {
  final _child = GlobalKey();

  /// Null: the default place.
  Offset? _at;

  /// Where the child really is: the layout keeps it inside.
  void _start() {
    final box = _child.currentContext!.findRenderObject()! as RenderBox;
    final area = context.findRenderObject()! as RenderBox;
    _at = box.localToGlobal(Offset.zero, ancestor: area);
  }

  void _move(Offset by) => setState(() => _at = _at! + by);

  @override
  Widget build(BuildContext context) => CustomSingleChildLayout(
      delegate: _FloatLayout(_at, bottom: uiIsPhone(context)),
      child: KeyedSubtree(key: _child, child: widget.child));
}

final class _FloatLayout extends SingleChildLayoutDelegate {
  const _FloatLayout(this.at, {required this.bottom});

  final Offset? at;
  final bool bottom;

  static const _gap = 8.0;

  /// Room for the time axis.
  static const _axis = 32.0;

  /// Room for the price axis.
  static const _prices = 64.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.deflate(const EdgeInsets.all(_gap)).loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final right = math.max(_gap, size.width - childSize.width - _gap);
    final low = math.max(_gap, size.height - childSize.height - _gap);
    final p = at ??
        (bottom
            ? Offset((size.width - childSize.width) / 2, low - _axis + _gap)
            : Offset(right - _prices, _gap));
    return Offset(p.dx.clamp(_gap, right), p.dy.clamp(_gap, low));
  }

  @override
  bool shouldRelayout(_FloatLayout old) => old.at != at || old.bottom != bottom;
}

/// Drags the [UiFloat] around it; nothing without one.
class UiFloatHandle extends StatelessWidget {
  const UiFloatHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final float = context.findAncestorStateOfType<_UiFloatState>();
    if (float == null) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: MouseRegion(
        cursor: SystemMouseCursors.move,
        child: GestureDetector(
          key: const ValueKey('drag bar'),
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) => float._start(),
          onPanUpdate: (d) => float._move(d.delta),
          child: SizedBox(
            width: 20,
            height: uiIsPhone(context) ? 44 : 34,
            child: Center(
                child: UiIcon(UiIcons.drag,
                    size: 18, color: UiColors.of(context).faint)),
          ),
        ),
      ),
    );
  }
}
