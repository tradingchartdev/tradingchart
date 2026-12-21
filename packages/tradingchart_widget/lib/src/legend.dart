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
