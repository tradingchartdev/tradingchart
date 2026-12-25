import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const OwnLabels()));

class OwnLabels extends StatefulWidget {
  const OwnLabels({super.key});

  @override
  State<OwnLabels> createState() => _OwnLabelsState();
}

class _OwnLabelsState extends State<OwnLabels> {
  final controller = TradingChartController(pricePrecision: 2);

  @override
  void initState() {
    super.initState();
    controller.setBars(sampleBars(price: 1234));
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  // #region formats
  // Kept outside build(), so that the chart is not built again without need.
  static String dollars(double price) => '\$${price.toStringAsFixed(2)}';

  static String clock(int utcMs) {
    final t = DateTime.fromMillisecondsSinceEpoch(utcMs, isUtc: true);
    String two(int n) => '$n'.padLeft(2, '0');
    return '${two(t.day)}.${two(t.month)}. ${two(t.hour)}:${two(t.minute)}';
  }

  static Widget legend(BuildContext context, Bar? bar) {
    if (bar == null) return const SizedBox();
    final up = bar.close >= bar.open;
    return Text(
      '${up ? 'Up' : 'Down'} to ${dollars(bar.close)}',
      style: TextStyle(
        color: up ? Colors.greenAccent : Colors.redAccent,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Your own labels')),
      body: TradingChart(
        controller: controller,
        priceFormatter: dollars,
        timeFormatter: clock,
        legendBuilder: legend,
      ),
    );
  }
  // #endregion
}
