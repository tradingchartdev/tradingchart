import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'compare.dart';

typedef PriceFormatter = String Function(double price);

/// Formats a UTC millisecond time for the crosshair label.
typedef TimeFormatter = String Function(int utcMs);

/// Builds the legend for [bar] (the hovered bar, else the last bar; null
/// when there are no bars).
typedef LegendBuilder = Widget Function(BuildContext context, Bar? bar);

/// `O 1.10  H 1.20  L 1.00  C 1.15  +0.05 (+4.55%)`, coloured by the bar's
/// direction. [ChartTheme.showOhlc] and [ChartTheme.showChange] choose the
/// parts.
class DefaultLegend extends StatelessWidget {
  const DefaultLegend({
    super.key,
    required this.bar,
    required this.theme,
    required this.formatPrice,
    this.previousClose,
    this.byPreviousClose = false,
  });

  final Bar? bar;
  final ChartTheme theme;
  final PriceFormatter formatPrice;

  /// Close of the bar before, for the change. Null: no change is shown.
  final double? previousClose;

  /// Whether the colour says how the bar closed against the bar before.
  final bool byPreviousClose;

  /// The change with its sign, or null when there is none to show.
  String? _change(double close) {
    final before = previousClose;
    if (before == null || !(before > 0)) return null;
    final d = close - before, text = formatPrice(d.abs());
    final sign = text == formatPrice(0)
        ? ''
        : d > 0
            ? '+'
            : '-';
    return '$sign$text (${changeText(d / before * 100)})';
  }

  @override
  Widget build(BuildContext context) {
    final b = bar;
    if (b == null) return const SizedBox.shrink();
    final change = theme.showChange ? _change(b.close) : null;
    if (!theme.showOhlc && change == null) return const SizedBox.shrink();
    final rises =
        b.close >= (byPreviousClose ? previousClose ?? b.open : b.open);
    return Text(
      [
        if (theme.showOhlc)
          'O ${formatPrice(b.open)}  H ${formatPrice(b.high)}  '
              'L ${formatPrice(b.low)}  C ${formatPrice(b.close)}',
        if (change != null) change,
      ].join('  '),
      style: TextStyle(
        color: Color(rises ? theme.upColor : theme.downColor),
        fontSize: theme.textSize,
      ),
    );
  }
}

/// Short number for indicator values and their axes: 1.23K, 4.50M, 7.00B.
String formatCompact(double v) {
  final a = v.abs();
  if (a >= 1e9) return '${(v / 1e9).toStringAsFixed(2)}B';
  if (a >= 1e6) return '${(v / 1e6).toStringAsFixed(2)}M';
  if (a >= 1e3) return '${(v / 1e3).toStringAsFixed(2)}K';
  return v.toStringAsFixed(2);
}

/// [v] as text in format [f]; [price] writes the chart's prices.
String formatValue(ValueFormat f, double v, PriceFormatter price) =>
    switch (f) {
      ValueFormat.price => price(v),
      ValueFormat.compact => formatCompact(v),
      ValueFormat.fine => v.toStringAsFixed(5),
    };

/// The size of bricks or a spread: in pips when the symbol has a [pip], else as a price.
String brickSizeText(double size, double? pip, PriceFormatter price) {
  if (pip == null) return price(size);
  final pips = size / pip;
  return '${pips.toStringAsFixed(pips < 100 ? 1 : 0)} pips';
}

/// A small text button used in legends.
class LegendButton extends StatelessWidget {
  const LegendButton(this.glyph,
      {super.key, required this.theme, required this.onTap});

  final String glyph;
  final ChartTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(glyph,
              style: TextStyle(
                  color: Color(theme.text), fontSize: theme.textSize)),
        ),
      );
}

/// Four corners that point out, to make a pane bigger, or in.
class LegendCorners extends StatelessWidget {
  const LegendCorners(
      {super.key, required this.out, required this.theme, required this.onTap});

  final bool out;
  final ChartTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: out ? 'Full screen' : 'Show all panes',
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: CustomPaint(
                size: Size.square(theme.textSize),
                painter: _Corners(out, Color(theme.text))),
          ),
        ),
      );
}

class _Corners extends CustomPainter {
  const _Corners(this.out, this.color);

  final bool out;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 12, path = Path();
    // The tip of each corner, and where its two ends are.
    final tip = (out ? 1 : 4) * u, end = (out ? 4 : 1) * u, w = 12 * u;
    for (final (x, ex) in [(tip, end), (w - tip, w - end)]) {
      for (final (y, ey) in [(tip, end), (w - tip, w - end)]) {
        path
          ..moveTo(ex, y)
          ..lineTo(x, y)
          ..lineTo(x, ey);
      }
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 * u);
  }

  @override
  bool shouldRepaint(_Corners old) => old.out != out || old.color != color;
}

/// Shows whether a pane's scale is locked; a tap changes it.
class LegendPadlock extends StatelessWidget {
  const LegendPadlock(
      {super.key,
      required this.locked,
      required this.theme,
      required this.onTap});

  final bool locked;
  final ChartTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: locked ? 'Unlock scale' : 'Lock scale',
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: CustomPaint(
                size: Size.square(theme.textSize),
                painter: _Padlock(locked, Color(theme.text))),
          ),
        ),
      );
}

/// Closed and full, or open and only its outline.
class _Padlock extends CustomPainter {
  const _Padlock(this.locked, this.color);

  final bool locked;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 12;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 * u;
    final body = Rect.fromLTRB(2 * u, 5.5 * u, 10 * u, 11 * u);
    if (locked) canvas.drawRect(body, Paint()..color = color);
    canvas
      ..drawRect(body, line)
      ..drawPath(
          Path()
            ..moveTo(3.7 * u, 5.5 * u)
            ..lineTo(3.7 * u, 3.5 * u)
            ..arcToPoint(Offset(8.3 * u, 3.5 * u),
                radius: Radius.circular(2.3 * u))
            ..lineTo(8.3 * u, (locked ? 5.5 : 3.8) * u),
          line);
  }

  @override
  bool shouldRepaint(_Padlock old) =>
      old.locked != locked || old.color != color;
}

/// One indicator's legend row: title, values at bar [index] and buttons.
class IndicatorLegend extends StatelessWidget {
  const IndicatorLegend({
    super.key,
    required this.indicator,
    required this.values,
    required this.index,
    required this.hidden,
    required this.theme,
    required this.format,
    required this.onHide,
    required this.onRemove,
    this.onSettings,
    this.onEdit,
    this.showValues = true,
    this.buttons = true,
  });

  final Indicator indicator;
  final List<Float64List> values;
  final int? index;
  final bool hidden;
  final ChartTheme theme;
  final PriceFormatter format;
  final VoidCallback onHide;
  final VoidCallback onRemove;
  final VoidCallback? onSettings;
  final VoidCallback? onEdit;
  final bool showValues;
  final bool buttons;

  /// What plot [p] shows at bar [i], or null.
  double? _valueAt(int p, int i) {
    final plot = indicator.plots[p];
    if (plot is LinePlot && plot.color == 0) return null;
    final from = i - plot.shift;
    if (from < 0 || from >= values[p].length) return null;
    final v = values[p][from];
    return v.isFinite ? v : null;
  }

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(color: Color(theme.text), fontSize: theme.textSize);
    final i = index;
    final settings = onSettings;
    return Opacity(
      opacity: hidden ? 0.5 : 1,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(indicator.title, style: style),
        if (showValues && !hidden && i != null)
          for (var p = 0; p < indicator.plots.length; p++)
            if (_valueAt(p, i) case final v?)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Text(format(v),
                    style: style.copyWith(
                        color: switch (indicator.plots[p]) {
                      LinePlot(:final color) when color >>> 24 > 0 =>
                        Color(color),
                      _ => Color(theme.text),
                    })),
              ),
        if (buttons) ...[
          const SizedBox(width: 4),
          LegendButton(hidden ? '○' : '◉', theme: theme, onTap: onHide),
          if (settings != null)
            LegendButton('⚙', theme: theme, onTap: settings),
          if (onEdit case final edit?)
            Semantics(
                label: 'Edit',
                excludeSemantics: true,
                button: true,
                onTap: edit,
                child: LegendButton('{ }', theme: theme, onTap: edit)),
          LegendButton('✕', theme: theme, onTap: onRemove),
        ],
      ]),
    );
  }
}

/// One compared symbol's legend row: name, change in percent or a note, and
/// buttons. It shrinks to the room there is.
/// On screens narrower than 600 the whole row is the settings button.
class CompareLegend extends StatelessWidget {
  const CompareLegend({
    super.key,
    required this.series,
    required this.change,
    required this.theme,
    required this.onHide,
    required this.onRemove,
    this.onSettings,
    this.onRetry,
    this.buttons = true,
  });

  final ComparedSeries series;

  /// In percent; null: there is none.
  final double? change;
  final ChartTheme theme;
  final VoidCallback onHide;
  final VoidCallback onRemove;
  final VoidCallback? onSettings;
  final VoidCallback? onRetry;
  final bool buttons;

  @override
  Widget build(BuildContext context) {
    final s = series;
    final style = TextStyle(color: Color(s.color), fontSize: theme.textSize);
    final value = s.note ?? (change == null ? null : changeText(change!));
    Widget button(String glyph, VoidCallback onTap) =>
        LegendButton(glyph, theme: theme, onTap: onTap);
    // Buttons this small would remove the wrong one under a finger.
    final narrow = onSettings != null &&
        (MediaQuery.maybeSizeOf(context)?.width ?? 600) < 600;
    final row = Opacity(
      opacity: s.hidden ? 0.5 : 1,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(s.name,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
          ),
          if (value != null && !s.hidden)
            Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Text(value, style: style)),
          const SizedBox(width: 4),
          if (onRetry case final retry? when buttons && s.canRetry && !s.hidden)
            button('↻', retry),
          if (buttons && !narrow) ...[
            button(s.hidden ? '○' : '◉', onHide),
            if (onSettings case final settings?) button('⚙', settings),
            button('✕', onRemove),
          ],
        ]),
      ),
    );
    return narrow
        ? GestureDetector(
            onTap: onSettings,
            behavior: HitTestBehavior.opaque,
            child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7), child: row))
        : row;
  }
}
