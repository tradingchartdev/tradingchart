import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

typedef PriceFormatter = String Function(double price);

/// Formats a UTC millisecond time for the crosshair label.
typedef TimeFormatter = String Function(int utcMs);

/// Builds the legend for [bar] (the hovered bar, else the last bar; null
/// when there are no bars).
typedef LegendBuilder = Widget Function(BuildContext context, Bar? bar);

/// `O 1.10  H 1.20  L 1.00  C 1.15`, coloured by the bar's direction.
class DefaultLegend extends StatelessWidget {
  const DefaultLegend({
    super.key,
    required this.bar,
    required this.theme,
    required this.formatPrice,
  });

  final Bar? bar;
  final ChartTheme theme;
  final PriceFormatter formatPrice;

  @override
  Widget build(BuildContext context) {
    final b = bar;
    if (b == null) return const SizedBox.shrink();
    return Text(
      'O ${formatPrice(b.open)}  H ${formatPrice(b.high)}  '
      'L ${formatPrice(b.low)}  C ${formatPrice(b.close)}',
      style: TextStyle(
        color: Color(b.close >= b.open ? theme.upColor : theme.downColor),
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

  /// What plot [p] shows at bar [i], or null.
  double? _valueAt(int p, int i) {
    final from = i - indicator.plots[p].shift;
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
        if (!hidden && i != null)
          for (var p = 0; p < indicator.plots.length; p++)
            if (_valueAt(p, i) case final v?)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Text(format(v),
                    style: style.copyWith(
                        color: switch (indicator.plots[p]) {
                      LinePlot(:final color) => Color(color),
                      HistogramPlot() => Color(theme.text),
                    })),
              ),
        const SizedBox(width: 4),
        LegendButton(hidden ? '○' : '◉', theme: theme, onTap: onHide),
        if (settings != null) LegendButton('⚙', theme: theme, onTap: settings),
        LegendButton('✕', theme: theme, onTap: onRemove),
      ]),
    );
  }
}
