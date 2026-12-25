import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'icons.dart';
import 'ui_theme.dart';

/// Something to press, with a mouse, a finger or the keyboard. A press does
/// not take the focus: the chart keeps getting its keys.
class UiPressable extends StatefulWidget {
  const UiPressable({
    super.key,
    required this.onTap,
    this.onLongPress,
    this.onSecondaryTap,
    required this.builder,
  });

  /// Null: disabled.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSecondaryTap;

  /// [active]: hovered by the mouse or focused by the keyboard.
  final Widget Function(BuildContext context, bool active) builder;

  @override
  State<UiPressable> createState() => _UiPressableState();
}

class _UiPressableState extends State<UiPressable> {
  bool _hover = false, _focus = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return FocusableActionDetector(
      enabled: enabled,
      mouseCursor:
          enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onShowHoverHighlight: (v) => setState(() => _hover = v),
      onShowFocusHighlight: (v) => setState(() => _focus = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onTap?.call())
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onSecondaryTap: widget.onSecondaryTap,
        child: widget.builder(context, enabled && (_hover || _focus)),
      ),
    );
  }
}

/// A button with an icon, its label, or both. [label] is English and gets
/// translated; it is also the tooltip and what screen readers say.
class UiButton extends StatelessWidget {
  const UiButton({
    super.key,
    required this.label,
    this.icon,
    this.child,
    this.showLabel = false,
    this.selected,
    this.primary = false,
    this.onTap,
    this.onLongPress,
    this.onSecondaryTap,
  });

  final String label;
  final UiIconData? icon;

  /// Shown in place of [icon].
  final Widget? child;
  final bool showLabel;

  /// For buttons that are on or off; null for others.
  final bool? selected;
  final bool primary;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSecondaryTap;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final text = uiTr(context, label);
    final on = selected ?? false;
    final color = primary
        ? c.onAccent
        : on
            ? c.accent
            : c.text;
    final side = uiIsPhone(context) ? 44.0 : 34.0;
    final icon = this.icon;
    final button = Semantics(
      button: true,
      enabled: onTap != null,
      selected: selected,
      label: text,
      onTap: onTap,
      excludeSemantics: true,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: UiPressable(
          onTap: onTap,
          onLongPress: onLongPress,
          onSecondaryTap: onSecondaryTap,
          builder: (_, active) => Container(
            constraints: BoxConstraints(minWidth: side, minHeight: side),
            padding: EdgeInsets.symmetric(horizontal: showLabel ? 10 : 0),
            decoration: BoxDecoration(
                color: primary
                    ? c.accent.withValues(alpha: active ? 0.85 : 1)
                    : active
                        ? c.hover
                        : null,
                borderRadius: BorderRadius.circular(6)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (child != null)
                  child!
                else if (icon != null)
                  UiIcon(icon, color: color),
                if (showLabel) ...[
                  if (icon != null || child != null) const SizedBox(width: 6),
                  Flexible(
                    child: Text(text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: color)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return showLabel ? button : UiTooltip(text, child: button);
  }
}

/// Shows [text] by the mouse after half a second of hover.
class UiTooltip extends StatefulWidget {
  const UiTooltip(this.text, {super.key, required this.child});

  /// Already translated.
  final String text;
  final Widget child;

  @override
  State<UiTooltip> createState() => _UiTooltipState();
}

class _UiTooltipState extends State<UiTooltip> {
  final _portal = OverlayPortalController();
  Timer? _timer;

  void _hide() {
    _timer?.cancel();
    if (_portal.isShowing) _portal.hide();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _hide(),
        child: MouseRegion(
          opaque: false,
          onEnter: (_) {
            _timer?.cancel();
            _timer = Timer(const Duration(milliseconds: 500), _portal.show);
          },
          onExit: (_) => _hide(),
          child: OverlayPortal(
            controller: _portal,
            overlayChildBuilder: (_) {
              final c = UiColors.of(context);
              return IgnorePointer(
                child: CustomSingleChildLayout(
                  delegate: AnchoredLayout(uiRectOf(context)),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                        color: c.text, borderRadius: BorderRadius.circular(4)),
                    child: Text(widget.text,
                        style: TextStyle(color: c.background, fontSize: 12)),
                  ),
                ),
              );
            },
            child: widget.child,
          ),
        ),
      );
}

/// Where [context]'s widget is on the screen.
Rect uiRectOf(BuildContext context) {
  final box = context.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Puts a popup under [anchor], above it without room below, or to its left
/// or right with [beside]; always inside [insets].
final class AnchoredLayout extends SingleChildLayoutDelegate {
  const AnchoredLayout(this.anchor,
      {this.beside = false, this.insets = EdgeInsets.zero});

  final Rect anchor;
  final bool beside;
  final EdgeInsets insets;

  static const _gap = 4.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final room = insets + const EdgeInsets.all(_gap);
    return BoxConstraints(
        maxWidth: math.max(0, constraints.maxWidth - room.horizontal),
        maxHeight: math.max(0, constraints.maxHeight - room.vertical));
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    var x = anchor.left, y = anchor.bottom + _gap;
    final bottom = size.height - insets.bottom - _gap;
    if (beside) {
      y = anchor.top;
      x = anchor.center.dx > size.width / 2
          ? anchor.left - _gap - childSize.width
          : anchor.right + _gap;
    } else if (y + childSize.height > bottom &&
        anchor.top - _gap - childSize.height >= insets.top) {
      y = anchor.top - _gap - childSize.height;
    }
    return Offset(
        _between(insets.left + _gap, x,
            size.width - insets.right - _gap - childSize.width),
        _between(insets.top + _gap, y, bottom - childSize.height));
  }

  static double _between(double lo, double x, double hi) =>
      math.max(lo, math.min(x, hi));

  @override
  bool shouldRelayout(AnchoredLayout old) =>
      old.anchor != anchor || old.beside != beside || old.insets != insets;
}

/// A label with a switch.
class UiToggle extends StatelessWidget {
  const UiToggle(
      {super.key,
      required this.label,
      required this.value,
      required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final text = uiTr(context, label);
    void tap() => onChanged(!value);
    return Semantics(
      toggled: value,
      label: text,
      onTap: tap,
      excludeSemantics: true,
      child: UiPressable(
        onTap: tap,
        builder: (_, active) => ConstrainedBox(
          constraints: BoxConstraints(minHeight: uiIsPhone(context) ? 44 : 32),
          child: Row(children: [
            Expanded(child: Text(text)),
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 34,
              height: 20,
              padding: const EdgeInsets.all(3),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              decoration: BoxDecoration(
                  color: value ? c.accent : c.border,
                  border: active ? Border.all(color: c.text) : null,
                  borderRadius: BorderRadius.circular(10)),
              child: Container(
                  width: 12,
                  decoration: BoxDecoration(
                      color: value ? c.onAccent : c.text,
                      shape: BoxShape.circle)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A row of labels, one of them selected. Scrolls when it does not fit.
class UiTabs extends StatelessWidget {
  const UiTabs(
      {super.key,
      required this.labels,
      required this.index,
      required this.onChanged});

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => ScrollConfiguration(
        // A mouse has no other way to those that do not fit.
        behavior: ScrollConfiguration.of(context)
            .copyWith(dragDevices: PointerDeviceKind.values.toSet()),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (i, l) in labels.indexed)
              UiButton(
                  label: l,
                  showLabel: true,
                  selected: i == index,
                  onTap: () => onChanged(i)),
          ]),
        ),
      );
}

/// Picks a value from [min] to [max]; arrow keys move it by a twentieth.
/// [onStart] and [onEnd] wrap each change, for one undo step.
class UiSlider extends StatelessWidget {
  const UiSlider({
    super.key,
    required this.label,
    required this.value,
    this.min = 0,
    this.max = 1,
    this.onStart,
    required this.onChanged,
    this.onEnd,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final VoidCallback? onStart;
  final ValueChanged<double> onChanged;
  final VoidCallback? onEnd;

  void _step(double by) {
    onStart?.call();
    onChanged((value + by * (max - min)).clamp(min, max));
    onEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final share =
        max > min ? ((value - min) / (max - min)).clamp(0.0, 1.0) : 0.0;
    return Semantics(
      slider: true,
      label: uiTr(context, label),
      value: value.toStringAsFixed(2),
      increasedValue: (value + (max - min) / 20).toStringAsFixed(2),
      decreasedValue: (value - (max - min) / 20).toStringAsFixed(2),
      onIncrease: () => _step(0.05),
      onDecrease: () => _step(-0.05),
      child: Focus(
        onKeyEvent: (_, e) {
          final by = switch (e.logicalKey) {
            LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowUp => 0.05,
            LogicalKeyboardKey.arrowLeft ||
            LogicalKeyboardKey.arrowDown =>
              -0.05,
            _ => 0.0,
          };
          if (by == 0 || e is KeyUpEvent) return KeyEventResult.ignored;
          _step(by);
          return KeyEventResult.handled;
        },
        child: LayoutBuilder(builder: (context, box) {
          final focused = Focus.of(context).hasFocus;
          void at(double x) =>
              onChanged(min + (x / box.maxWidth).clamp(0.0, 1.0) * (max - min));
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              onStart?.call();
              at(d.localPosition.dx);
              onEnd?.call();
            },
            onHorizontalDragStart: (d) {
              onStart?.call();
              at(d.localPosition.dx);
            },
            onHorizontalDragUpdate: (d) => at(d.localPosition.dx),
            onHorizontalDragEnd: (_) => onEnd?.call(),
            child: SizedBox(
              height: uiIsPhone(context) ? 44 : 28,
              child: Stack(alignment: Alignment.center, children: [
                Container(
                    height: 4,
                    decoration: BoxDecoration(
                        color: c.border,
                        borderRadius: BorderRadius.circular(2))),
                Align(
                  alignment: Alignment(share * 2 - 1, 0),
                  child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                          color: c.accent,
                          border: focused
                              ? Border.all(color: c.text, width: 2)
                              : null,
                          shape: BoxShape.circle)),
                ),
              ]),
            ),
          );
        }),
      ),
    );
  }
}

/// A text box. [label] names it for screen readers; [hint] shows while it is
/// empty.
class UiTextField extends StatefulWidget {
  const UiTextField({
    super.key,
    required this.label,
    this.hint,
    this.initial = '',
    this.autofocus = false,
    this.selectAll = false,
    this.typing = false,
    this.lines = 1,
    this.keyboardType,
    this.onChanged,
    this.onSubmitted,
    this.onDone,
  });

  final String label;
  final String? hint;

  /// The text it starts with. A changed value replaces the text unless the
  /// field has the focus.
  final String initial;
  final bool autofocus;
  final bool selectAll;

  /// The user is already typing [initial]: the next letter goes after it, and
  /// Enter keeps the focus, except on phones and
  /// tablets.
  final bool typing;
  final int lines;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// The field lost the focus or was submitted.
  final ValueChanged<String>? onDone;

  @override
  State<UiTextField> createState() => _UiTextFieldState();
}

// ponytail: no drag handles on touch; long press selects a word and opens the
// menu. Draw handles here if people edit long texts on phones.
class _Controls extends EmptyTextSelectionControls
    with TextSelectionHandleControls {}

final _controls = _Controls();

class _UiTextFieldState extends State<UiTextField>
    implements TextSelectionGestureDetectorBuilderDelegate {
  late final _text = TextEditingController(text: widget.initial);
  final _focus = FocusNode();
  late final _gestures = TextSelectionGestureDetectorBuilder(delegate: this);

  @override
  final editableTextKey = GlobalKey<EditableTextState>();
  @override
  bool get forcePressEnabled => false;
  @override
  bool get selectionEnabled => true;

  @override
  void initState() {
    super.initState();
    _text.addListener(_edited);
    _focus.addListener(_focused);
    if (widget.selectAll) _select();
  }

  void _select() => _text.selection =
      TextSelection(baseOffset: 0, extentOffset: _text.text.length);

  late String _last = widget.initial;
  void _edited() {
    if (_text.text == _last) return;
    _last = _text.text;
    setState(() {}); // the hint
    widget.onChanged?.call(_last);
  }

  void _focused() {
    setState(() {});
    if (_focus.hasFocus && widget.typing) {
      // Desktop platforms select the whole text on focus.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _text.selection = TextSelection.collapsed(offset: _text.text.length);
        }
      });
    }
    if (!_focus.hasFocus) widget.onDone?.call(_text.text);
  }

  @override
  void didUpdateWidget(UiTextField old) {
    super.didUpdateWidget(old);
    if (old.initial != widget.initial && !_focus.hasFocus) {
      _last = widget.initial;
      _text.text = widget.initial;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Widget _menu(BuildContext _, EditableTextState state) {
    final at = state.contextMenuAnchors.primaryAnchor;
    final c = UiColors.of(context);
    return UiTheme.carrier(context)(
      CustomSingleChildLayout(
        delegate: AnchoredLayout(at & Size.zero),
        child: Container(
          decoration: BoxDecoration(
              color: c.panel,
              border: Border.all(color: c.border),
              borderRadius: BorderRadius.circular(6)),
          child: Wrap(children: [
            for (final item in state.contextMenuButtonItems)
              if (_names[item.type] case final name?)
                UiButton(label: name, showLabel: true, onTap: item.onPressed),
          ]),
        ),
      ),
    );
  }

  static const _names = {
    ContextMenuButtonType.cut: 'Cut',
    ContextMenuButtonType.copy: 'Copy',
    ContextMenuButtonType.paste: 'Paste',
    ContextMenuButtonType.selectAll: 'Select all',
  };

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final style = DefaultTextStyle.of(context).style.copyWith(fontSize: 14);
    final hint = widget.hint;
    final single = widget.lines == 1;
    return Semantics(
      label: uiTr(context, widget.label),
      child: _gestures.buildGestureDetector(
        behavior: HitTestBehavior.translucent,
        child: MouseRegion(
          cursor: SystemMouseCursors.text,
          child: Container(
            constraints:
                BoxConstraints(minHeight: uiIsPhone(context) ? 44 : 32),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
                color: c.background,
                border:
                    Border.all(color: _focus.hasFocus ? c.accent : c.border),
                borderRadius: BorderRadius.circular(6)),
            child: Stack(children: [
              if (hint != null && _text.text.isEmpty)
                IgnorePointer(
                    child: Text(uiTr(context, hint),
                        maxLines: 1, style: style.copyWith(color: c.faint))),
              EditableText(
                key: editableTextKey,
                controller: _text,
                focusNode: _focus,
                autofocus: widget.autofocus,
                style: style,
                cursorColor: c.accent,
                backgroundCursorColor: c.faint,
                selectionColor: c.accent.withValues(alpha: 0.35),
                selectionControls: _controls,
                contextMenuBuilder: _menu,
                rendererIgnoresPointer: true,
                keyboardType: widget.keyboardType ??
                    (single ? TextInputType.text : TextInputType.multiline),
                maxLines: widget.lines,
                // By default Enter takes the focus away.
                onEditingComplete:
                    widget.typing && !uiIsTouch ? _text.clearComposing : null,
                onSubmitted: (s) {
                  widget.onSubmitted?.call(s);
                  widget.onDone?.call(s);
                },
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
