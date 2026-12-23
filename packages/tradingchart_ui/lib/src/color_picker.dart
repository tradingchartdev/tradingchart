import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'fields.dart';
import 'icons.dart';
import 'panel.dart';
import 'ui_theme.dart';

/// The picker's ready colours (ARGB), ten in a row: greys, bright colours,
/// then six shades of each, from light to dark.
const uiSwatches = [
  0xFFFFFFFF, 0xFFDBDBDB, 0xFFB8B8B8, 0xFF9C9C9C, 0xFF808080, //
  0xFF636363, 0xFF4A4A4A, 0xFF2E2E2E, 0xFF141414, 0xFF000000,
  0xFFE5484D, 0xFFF2A93B, 0xFFF5D90A, 0xFF46A758, 0xFF1DB98A, //
  0xFF22B8CF, 0xFF2962FF, 0xFF6741D9, 0xFF9C36B5, 0xFFE64980,
  0xFFF8D1D2, 0xFFFCEACE, 0xFFFCF6C2, 0xFFD1E9D5, 0xFFC6EEE2, //
  0xFFC8EDF3, 0xFFCAD8FF, 0xFFD9D0F6, 0xFFE6CDEC, 0xFFF9D2DF,
  0xFFF3ADAF, 0xFFF9D8A7, 0xFFFAEE91, 0xFFACD7B4, 0xFF99E0CA, //
  0xFF9CDFE9, 0xFF9FB8FF, 0xFFBBAAEE, 0xFFD2A5DE, 0xFFF4ADC6,
  0xFFEE888B, 0xFFF7C780, 0xFFF8E660, 0xFF87C692, 0xFF6CD2B3, //
  0xFF6FD1E0, 0xFF7499FF, 0xFF9C84E6, 0xFFBF7CCF, 0xFFEF89AC,
  0xFFE96368, 0xFFF4B658, 0xFFF6DF2F, 0xFF62B471, 0xFF3FC49C, //
  0xFF43C3D6, 0xFF497AFF, 0xFF7E5EDF, 0xFFAB54C0, 0xFFEA6493,
  0xFFA03236, 0xFFA97629, 0xFFAC9807, 0xFF31753E, 0xFF148261, //
  0xFF188191, 0xFF1D45B2, 0xFF482E98, 0xFF6D267F, 0xFFA1335A,
  0xFF672023, 0xFF6D4C1B, 0xFF6E6204, 0xFF204B28, 0xFF0D533E, //
  0xFF0F535D, 0xFF122C73, 0xFF2E1D62, 0xFF461851, 0xFF67213A,
];

const _hues = [
  'Red', 'Orange', 'Yellow', 'Green', 'Teal', //
  'Cyan', 'Blue', 'Violet', 'Purple', 'Pink',
];

/// How many own colours are kept: two rows, less the plus.
const _maxOwn = 19;

/// `2962FF` or `802962FF` (alpha first), with or without `#`. Six digits
/// take [alpha]. Null for anything else.
int? parseHexColor(String text, int alpha) {
  final m = RegExp(r'^#?((?:[0-9a-fA-F]{2}){3,4})$').firstMatch(text.trim());
  if (m == null) return null;
  final v = int.parse(m[1]!, radix: 16);
  return m[1]!.length == 6 ? argbWithAlpha(v, alpha) : v;
}

/// A table of colours, the user's own ones, opacity and, for a line, its
/// thickness and type.
class UiColorPicker extends StatefulWidget {
  const UiColorPicker({
    super.key,
    required this.color,
    this.onStart,
    required this.onChanged,
    this.onEnd,
    this.width,
    this.onWidth,
    this.dash,
    this.onDash,
  });

  final int color;

  /// [onStart] and [onEnd] wrap each change, for one undo step.
  final VoidCallback? onStart;
  final ValueChanged<int> onChanged;
  final VoidCallback? onEnd;

  /// The thickness of the line this colour is for. Null: not a line.
  final double? width;
  final ValueChanged<double>? onWidth;

  /// Its type. Null: no choice of it.
  final LineDash? dash;
  final ValueChanged<LineDash>? onDash;

  @override
  State<UiColorPicker> createState() => _UiColorPickerState();
}

class _UiColorPickerState extends State<UiColorPicker> {
  late int _color = widget.color;
  late double? _width = widget.width;
  late LineDash? _dash = widget.dash;

  /// The colour on the wheel; null while the table shows. Black and greys
  /// keep their place on the wheel this way.
  HSVColor? _wheel;

  int get _alpha => _color >>> 24;

  /// A see-through colour stays so, but never invisible.
  int _seen(int argb) => argbWithAlpha(argb, _alpha == 0 ? 0xFF : _alpha);

  void _live(int argb) {
    setState(() => _color = argb);
    widget.onChanged(argb);
  }

  void _set(int argb) {
    widget.onStart?.call();
    _live(argb);
    widget.onEnd?.call();
  }

  void _turn(HSVColor to) {
    _wheel = to;
    _live(_seen(to.toColor().toARGB32()));
  }

  Widget _swatch(Key key, String label, int color, {VoidCallback? onRemove}) {
    final c = UiColors.of(context);
    final chosen = color & 0xFFFFFF == _color & 0xFFFFFF;
    return Semantics(
      button: true,
      selected: chosen,
      label: uiTr(context, label),
      child: UiPressable(
        key: key,
        onTap: () => _set(_seen(color)),
        onLongPress: onRemove,
        onSecondaryTap: onRemove,
        builder: (_, active) => Padding(
          padding: const EdgeInsets.all(2),
          child: Container(
              decoration: BoxDecoration(
                  color: Color(color),
                  border: Border.all(
                      color: chosen
                          ? c.accent
                          : active
                              ? c.text
                              : c.border,
                      width: chosen ? 2 : 1),
                  borderRadius: BorderRadius.circular(4))),
        ),
      ),
    );
  }

  Widget _grid(List<Widget> children) => GridView.count(
      crossAxisCount: 10,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: children);

  List<Widget> _table() {
    final own = UiTheme.ownColorsOf(context);
    return [
      _grid([
        for (final (i, s) in uiSwatches.indexed)
          _swatch(ValueKey('swatch $i'),
              i < 10 ? 'Grey ${i + 1}' : '${_hues[i % 10]} ${i ~/ 10}', s),
      ]),
      const SizedBox(height: 6),
      ValueListenableBuilder(
        valueListenable: own,
        builder: (_, colors, __) => _grid([
          for (final (i, s) in colors.indexed)
            _swatch(ValueKey('own $i'), 'Own colour ${i + 1}', s,
                onRemove: () => own.value = [...colors]..removeAt(i)),
          FittedBox(
            child: UiButton(
                label: 'Own colour',
                icon: UiIcons.plus,
                onTap: () =>
                    setState(() => _wheel = HSVColor.fromColor(Color(_color)))),
          ),
        ]),
      ),
    ];
  }

  List<Widget> _mixer(HSVColor at) => [
        Center(
          child: _Wheel(
              color: at,
              onStart: widget.onStart,
              onChanged: _turn,
              onEnd: widget.onEnd),
        ),
        const SizedBox(height: 8),
        _faint('Brightness'),
        UiSlider(
            label: 'Brightness',
            value: at.value,
            onStart: widget.onStart,
            onChanged: (v) => _turn(_wheel!.withValue(v)),
            onEnd: widget.onEnd),
        Row(children: [
          UiButton(
              label: 'Back',
              showLabel: true,
              onTap: () => setState(() => _wheel = null)),
          const Spacer(),
          Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                  color: at.withAlpha(1).toColor(),
                  border: Border.all(color: UiColors.of(context).border),
                  borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 8),
          UiButton(
              label: 'Add',
              showLabel: true,
              primary: true,
              onTap: () {
                final own = UiTheme.ownColorsOf(context);
                final color = argbWithAlpha(_color, 0xFF);
                final all = [
                  for (final o in own.value)
                    if (o != color) o,
                  color
                ];
                own.value = all.length > _maxOwn ? all.sublist(1) : all;
                setState(() => _wheel = null);
              }),
        ]),
      ];

  Widget _faint(String text) => Text(uiTr(context, text),
      style: TextStyle(color: UiColors.of(context).faint));

  @override
  Widget build(BuildContext context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_wheel case final at?) ..._mixer(at) else ..._table(),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _faint('Opacity')),
              Text('${(_alpha / 2.55).round()}%'),
            ]),
            UiSlider(
              label: 'Opacity',
              value: _alpha / 255,
              onStart: widget.onStart,
              onChanged: (v) => _live(argbWithAlpha(_color, (v * 255).round())),
              onEnd: widget.onEnd,
            ),
            if (_width case final width?) ...[
              const SizedBox(height: 4),
              _faint('Thickness'),
              const SizedBox(height: 4),
              UiWidthPicker(
                  // 1.5, as many indicators start, shows as 2.
                  value: width.roundToDouble(),
                  onChanged: (v) {
                    setState(() => _width = v);
                    widget.onWidth?.call(v);
                  }),
            ],
            if (_dash case final dash?) ...[
              const SizedBox(height: 8),
              _faint('Line type'),
              const SizedBox(height: 4),
              UiDashPicker(
                  value: dash,
                  onChanged: (v) {
                    setState(() => _dash = v);
                    widget.onDash?.call(v);
                  }),
            ],
          ]);
}

/// All colours at one brightness: the hue goes around, and they fade to white
/// in the middle.
class _Wheel extends StatelessWidget {
  const _Wheel(
      {required this.color,
      required this.onStart,
      required this.onChanged,
      required this.onEnd});

  static const _size = 180.0;

  final HSVColor color;
  final VoidCallback? onStart;
  final ValueChanged<HSVColor> onChanged;
  final VoidCallback? onEnd;

  void _at(Offset p) {
    final d = p - const Offset(_size / 2, _size / 2);
    onChanged(HSVColor.fromAHSV(1, d.direction * 180 / math.pi % 360,
        math.min(1, d.distance / (_size / 2)), color.value));
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: uiTr(context, 'Colour wheel'),
        // Takes the finger at once: the panel around it must not scroll.
        child: RawGestureDetector(
          gestures: {
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new, (_) {})
          },
          child: Listener(
            key: const ValueKey('colour wheel'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              onStart?.call();
              _at(e.localPosition);
            },
            onPointerMove: (e) => _at(e.localPosition),
            onPointerUp: (_) => onEnd?.call(),
            onPointerCancel: (_) => onEnd?.call(),
            child: CustomPaint(
                size: const Size.square(_size), painter: _WheelPainter(color)),
          ),
        ),
      );
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.color);

  final HSVColor color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2, middle = Offset(r, r);
    final box = Offset.zero & size;
    Color rim(int i) => HSVColor.fromAHSV(1, i * 60 % 360, 1, 1).toColor();
    canvas
      ..drawCircle(
          middle,
          r,
          Paint()
            ..shader =
                SweepGradient(colors: [for (var i = 0; i <= 6; i++) rim(i)])
                    .createShader(box))
      ..drawCircle(
          middle,
          r,
          Paint()
            ..shader = const RadialGradient(
                    colors: [Color(0xFFFFFFFF), Color(0x00FFFFFF)])
                .createShader(box))
      ..drawCircle(
          middle, r, Paint()..color = Color.fromRGBO(0, 0, 0, 1 - color.value));
    final at = middle +
        Offset.fromDirection(
            color.hue * math.pi / 180, color.saturation * (r - 7));
    final ring = Paint()..style = PaintingStyle.stroke;
    canvas
      ..drawCircle(at, 7, Paint()..color = color.toColor())
      ..drawCircle(
          at,
          7,
          ring
            ..color = const Color(0xFF000000)
            ..strokeWidth = 4)
      ..drawCircle(
          at,
          7,
          ring
            ..color = const Color(0xFFFFFFFF)
            ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.color != color;
}

/// Shows a colour, and the line it is for with [width]; opens the picker.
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
    this.width,
    this.onWidth,
    this.dash,
    this.onDash,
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

  /// The thickness of the line this colour is for. Null: not a line.
  final double? width;
  final ValueChanged<double>? onWidth;

  /// Its type. Null: no choice of it.
  final LineDash? dash;
  final ValueChanged<LineDash>? onDash;

  @override
  Widget build(BuildContext context) => UiButton(
        label: label,
        onTap: () => showUiPanel<void>(context,
            anchor: uiRectOf(context), width: 260, builder: (_) {
          final panel = UiPanelBody(
              title: label,
              child: UiColorPicker(
                  color: color,
                  onStart: onStart,
                  onChanged: onChanged,
                  onEnd: onEnd,
                  width: width,
                  onWidth: onWidth,
                  dash: dash,
                  onDash: onDash));
          return wrap?.call(panel) ?? panel;
        }),
        child: Flex(
            direction: child == null ? Axis.horizontal : Axis.vertical,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (child != null) child!,
              if (width case final width?)
                Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: UiLinePicture(
                        color: Color(color),
                        width: width.clamp(1, 6),
                        dash: dash ?? LineDash.solid)),
              Container(
                  width: 20,
                  height: child == null ? 20 : 4,
                  decoration: BoxDecoration(
                      color: Color(color),
                      border: child == null
                          ? Border.all(color: UiColors.of(context).border)
                          : null,
                      borderRadius:
                          BorderRadius.circular(child == null ? 5 : 2))),
            ]),
      );
}
