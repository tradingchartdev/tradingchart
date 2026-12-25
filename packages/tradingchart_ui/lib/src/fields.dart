import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'ui_theme.dart';

const numberKeyboard =
    TextInputType.numberWithOptions(decimal: true, signed: true);

/// A finite number; a comma may stand for the decimal point.
double? parseNumber(String text) {
  final v = double.tryParse(text.trim().replaceAll(',', '.'));
  return v != null && v.isFinite ? v : null;
}

/// Without rounding noise or a trailing `.0`.
String numberText(double v) {
  final s = '${double.parse(v.toStringAsPrecision(12))}';
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

String timeText(double ms, Duration offset) => ms.abs() > _maxTime
    ? ''
    : formatTimeFull(ms.round() + offset.inMilliseconds);

const _maxTime = 8.0e15; // what DateTime can hold, less a day for the offset

/// `2026-12-21`, `2026-12-21 14:05` or with seconds, to UTC ms.
double? parseTime(String text, Duration offset) {
  final m =
      RegExp(r'^(\d{4})-(\d\d?)-(\d\d?)(?:[ T](\d\d?):(\d\d)(?::(\d\d))?)?$')
          .firstMatch(text.trim());
  if (m == null) return null;
  final [
    y,
    mo,
    d,
    h,
    mi,
    s
  ] = [for (var i = 1; i <= 6; i++) int.parse(m[i] ?? '0')];
  final t = DateTime.utc(y, mo, d, h, mi, s);
  // DateTime turns month 13 into January.
  if ((t.month, t.day, t.hour, t.minute, t.second) != (mo, d, h, mi, s)) {
    return null;
  }
  return (t.millisecondsSinceEpoch - offset.inMilliseconds).toDouble();
}

/// The clock of [chart] at [ms]; [other] when it has none of its own.
Duration offsetOn(TradingChartController chart, double ms, Duration other) =>
    switch (chart.offsetAt) {
      final at? when ms.abs() <= _maxTime =>
        Duration(milliseconds: at(ms.round())),
      _ => other,
    };

/// [parseTime] by the clock of [chart].
double? parseTimeOn(TradingChartController chart, String text, Duration other) {
  final near = parseTime(text, other);
  if (near == null || chart.offsetAt == null) return near;
  // The clock at about that time, and then at that time.
  final next = parseTime(text, offsetOn(chart, near, other))!;
  return parseTime(text, offsetOn(chart, next, other));
}

/// A label with [child] at the end of the line.
class UiField extends StatelessWidget {
  const UiField(this.label, {super.key, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(uiTr(context, label))),
        child,
      ]);
}

/// A text field for a value. [apply] takes the typed text, or returns false:
/// the old value stays, and shows again when the field is left.
class UiValueField extends StatefulWidget {
  const UiValueField(
      {super.key,
      required this.label,
      required this.text,
      this.keyboardType,
      required this.apply});

  final String label;
  final String text;
  final TextInputType? keyboardType;
  final bool Function(String text) apply;

  @override
  State<UiValueField> createState() => _UiValueFieldState();
}

class _UiValueFieldState extends State<UiValueField> {
  bool _refused = false;
  int _resets = 0;

  @override
  Widget build(BuildContext context) => UiTextField(
      key: ValueKey(_resets),
      label: widget.label,
      initial: widget.text,
      keyboardType: widget.keyboardType,
      onChanged: (s) => _refused = !widget.apply(s),
      onDone: (_) {
        if (!_refused || !mounted) return;
        setState(() {
          _refused = false;
          _resets++;
        });
      });
}

/// A labelled number between [min] and [max].
class UiNumberField extends StatelessWidget {
  const UiNumberField(
      {super.key,
      required this.label,
      required this.value,
      this.min,
      this.max,
      required this.onChanged});

  final String label;
  final double value;
  final double? min;
  final double? max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: UiField(label,
            child: SizedBox(
              width: 110,
              child: UiValueField(
                  label: label,
                  text: numberText(value),
                  keyboardType: numberKeyboard,
                  apply: (s) {
                    final v = parseNumber(s);
                    if (v == null ||
                        (min != null && v < min!) ||
                        (max != null && v > max!)) {
                      return false;
                    }
                    onChanged(v);
                    return true;
                  }),
            )),
      );
}

/// The width of a line, one of [widths], as pictures. Another [value] shows
/// none of them as chosen.
class UiWidthPicker extends StatelessWidget {
  const UiWidthPicker(
      {super.key,
      required this.value,
      this.widths = thin,
      required this.onChanged});

  static const thin = [1.0, 2.0, 3.0, 4.0];

  /// For markers and brushes.
  static const thick = [6.0, 10.0, 15.0, 20.0];

  final double value;
  final List<double> widths;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final w in widths)
        UiButton(
          label: 'Line width ${w.toInt()}',
          selected: w == value,
          onTap: () => onChanged(w),
          child: Container(
            width: 40,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: w == value ? c.accent.withValues(alpha: 0.18) : null,
                border: Border.all(color: w == value ? c.accent : c.border),
                borderRadius: BorderRadius.circular(4)),
            child: SizedBox(
                width: 24,
                height: w,
                child: ColoredBox(color: w == value ? c.accent : c.text)),
          ),
        ),
    ]);
  }
}

/// The type of a line, as pictures.
class UiDashPicker extends StatelessWidget {
  const UiDashPicker({super.key, required this.value, required this.onChanged});

  final LineDash value;
  final ValueChanged<LineDash> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final (dash, name) in const [
        (LineDash.solid, 'Solid'),
        (LineDash.dashed, 'Dashed'),
        (LineDash.dotted, 'Dotted'),
      ])
        UiButton(
          label: name,
          selected: dash == value,
          onTap: () => onChanged(dash),
          child: Container(
            width: 54,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: dash == value ? c.accent.withValues(alpha: 0.18) : null,
                border: Border.all(color: dash == value ? c.accent : c.border),
                borderRadius: BorderRadius.circular(4)),
            child: UiLinePicture(
                color: dash == value ? c.accent : c.text,
                width: 2,
                dash: dash,
                length: 38),
          ),
        ),
    ]);
  }
}

/// A piece of a line of [width] and [dash].
class UiLinePicture extends StatelessWidget {
  const UiLinePicture(
      {super.key,
      required this.color,
      required this.width,
      this.dash = LineDash.solid,
      this.length = 24});

  final Color color;
  final double width;
  final LineDash dash;
  final double length;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size(length, width), painter: _LinePainter(color, width, dash));
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.color, this.width, this.dash);

  final Color color;
  final double width;
  final LineDash dash;

  @override
  void paint(Canvas canvas, Size size) {
    final dots = dash == LineDash.dotted;
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = dots ? StrokeCap.round : StrokeCap.butt;
    final (on, period) = switch (dash) {
      LineDash.solid => (size.width, size.width),
      LineDash.dashed => (4 + width, 7 + width * 1.5),
      LineDash.dotted => (0.1, 2 + width * 2),
    };
    final y = size.height / 2;
    for (var x = dots ? width / 2 : 0.0; x < size.width; x += period) {
      canvas.drawLine(
          Offset(x, y), Offset(math.min(x + on, size.width), y), paint);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.color != color || old.width != width || old.dash != dash;
}
