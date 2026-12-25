import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const Indicators()));

class Indicators extends StatefulWidget {
  const Indicators({super.key});

  @override
  State<Indicators> createState() => _IndicatorsState();
}

class _IndicatorsState extends State<Indicators> {
  // #region add
  final controller = TradingChartController(pricePrecision: 2);

  @override
  void initState() {
    super.initState();
    controller.setBars(sampleBars());
    controller
      ..addIndicator(Ema(20)) // on the chart
      ..addIndicator(Bollinger(20)) // on the chart
      ..addIndicator(Rsi(14)) // below it, in its own pane
      ..addIndicator(Macd()); // below it, in its own pane
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
  // #endregion

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Indicators'),
        actions: [
          // #region menu
          PopupMenuButton<IndicatorEntry>(
            icon: const Icon(Icons.add),
            itemBuilder: (context) => [
              for (final entry in indicatorCatalog)
                PopupMenuItem(value: entry, child: Text(entry.name)),
            ],
            onSelected: (entry) {
              final indicator = entry.create();
              // A chart has each indicator with the same settings once.
              if (controller.indexOfIndicator(indicator.id) < 0) {
                controller.addIndicator(indicator);
              }
            },
          ),
          // #endregion
        ],
      ),
      body: TradingChart(controller: controller),
    );
  }
}
