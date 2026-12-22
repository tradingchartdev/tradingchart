import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'panel.dart';
import 'ui_theme.dart';

/// The picker's ready colours (ARGB): greys, then three shades of 8 hues.
const uiSwatches = [
  0xFFFFFFFF, 0xFFD0D4DC, 0xFFA3A9B5, 0xFF787F8D, //
  0xFF535965, 0xFF353A44, 0xFF1D2129, 0xFF000000,
  0xFFE5484D, 0xFFF2A93B, 0xFFF5D90A, 0xFF46A758,
  0xFF1DB98A, 0xFF3AA6D0, 0xFF2962FF, 0xFF8E4EC6,
  0xFFF2999C, 0xFFF9D49D, 0xFFFAEC84, 0xFFA2D3AB,
  0xFF8EDCC4, 0xFF9CD2E7, 0xFF94B0FF, 0xFFC6A6E2,
  0xFF8C2C30, 0xFF966924, 0xFF978606, 0xFF2B6736,
  0xFF127255, 0xFF246681, 0xFF193C9E, 0xFF57307A,
];

/// `2962FF` or `802962FF` (alpha first), with or without `#`. Six digits
/// take [alpha]. Null for anything else.
int? parseHexColor(String text, int alpha) {
  final m = RegExp(r'^#?((?:[0-9a-fA-F]{2}){3,4})$').firstMatch(text.trim());
  if (m == null) return null;
  final v = int.parse(m[1]!, radix: 16);
  return m[1]!.length == 6 ? argbWithAlpha(v, alpha) : v;
}

/// Swatches, opacity and a hex field.
class UiColorPicker extends StatefulWidget {
  const UiColorPicker({
    super.key,
    required this.color,
    this.onStart,
    required this.onChanged,
    this.onEnd,
  });

  final int color;

  /// [onStart] and [onEnd] wrap each change, for one undo step.
  final VoidCallback? onStart;
  final ValueChanged<int> onChanged;
  final VoidCallback? onEnd;

  @override
  State<UiColorPicker> createState() => _UiColorPickerState();
}

class _UiColorPickerState extends State<UiColorPicker> {
  late int _color = widget.color;

  int get _alpha => _color >>> 24;

  void _live(int argb) {
    setState(() => _color = argb);
    widget.onChanged(argb);
  }

  void _set(int argb) {
    widget.onStart?.call();
    _live(argb);
    widget.onEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final rgb = _color & 0xFFFFFF;
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          GridView.count(
            crossAxisCount: 8,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              for (final (i, s) in uiSwatches.indexed)
                Semantics(
                  button: true,
                  selected: s & 0xFFFFFF == rgb,
                  label: '#${_hex(s)}',
                  child: UiPressable(
                    key: ValueKey('swatch $i'),
                    // A see-through colour stays so, but never invisible.
                    onTap: () =>
                        _set(argbWithAlpha(s, _alpha == 0 ? 0xFF : _alpha)),
                    builder: (_, active) => Padding(
                      padding: const EdgeInsets.all(3),
                      child: Container(
                          decoration: BoxDecoration(
                              color: Color(s),
                              border: Border.all(
                                  color: s & 0xFFFFFF == rgb
                                      ? c.accent
                                      : active
                                          ? c.text
                                          : c.border,
                                  width: s & 0xFFFFFF == rgb ? 2 : 1),
                              borderRadius: BorderRadius.circular(5))),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(tr(context, 'Opacity'), style: TextStyle(color: c.faint)),
          UiSlider(
            label: 'Opacity',
            value: _alpha / 255,
            onStart: widget.onStart,
            onChanged: (v) => _live(argbWithAlpha(_color, (v * 255).round())),
            onEnd: widget.onEnd,
          ),
          const SizedBox(height: 4),
          UiTextField(
            label: 'Colour code',
            initial: _hex(_color),
            onChanged: (s) {
              final v = parseHexColor(s, _alpha);
              if (v != null && v != _color) _set(v);
            },
          ),
        ]);
  }
}

String _hex(int argb) =>
    (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

/// Shows a colour; opens the picker.
class UiColorButton extends StatelessWidget {
  const UiColorButton({
    super.key,
    required this.label,
    required this.color,
    this.child,
    this.wrap,
    this.onStart,
    required this.onChanged,
    this.onEnd,
  });

  final String label;
  final int color;

  /// Shown above the colour, such as an icon that says what it colours.
  final Widget? child;

  /// Goes around the picker's panel, such as one that closes it.
  final Widget Function(Widget panel)? wrap;
  final VoidCallback? onStart;
  final ValueChanged<int> onChanged;
  final VoidCallback? onEnd;

  @override
  Widget build(BuildContext context) => UiButton(
        label: label,
        onTap: () => showUiPanel<void>(context,
            anchor: globalRect(context), width: 260, builder: (_) {
          final panel = UiPanelBody(
              title: label,
              child: UiColorPicker(
                  color: color,
                  onStart: onStart,
                  onChanged: onChanged,
                  onEnd: onEnd));
          return wrap?.call(panel) ?? panel;
        }),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (child != null) child!,
          Container(
              width: 20,
              height: child == null ? 20 : 4,
              decoration: BoxDecoration(
                  color: Color(color),
                  border: child == null
                      ? Border.all(color: UiColors.of(context).border)
                      : null,
                  borderRadius: BorderRadius.circular(child == null ? 5 : 2))),
        ]),
      );
}
