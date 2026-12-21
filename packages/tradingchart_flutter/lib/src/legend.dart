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
