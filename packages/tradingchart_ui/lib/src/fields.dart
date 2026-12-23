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
