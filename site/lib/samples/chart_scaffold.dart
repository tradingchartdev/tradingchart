import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() => runApp(
  MaterialApp(theme: ThemeData.dark(), home: const ChartScaffoldSample()),
);

class ChartScaffoldSample extends StatefulWidget {
  const ChartScaffoldSample({super.key});

  @override
  State<ChartScaffoldSample> createState() => _ChartScaffoldSampleState();
}

class _ChartScaffoldSampleState extends State<ChartScaffoldSample> {
  final controller = TradingChartController(pricePrecision: 2);
  var timeframe = const Duration(hours: 1);

  @override
  void initState() {
    super.initState();
    load(timeframe);
  }

  void load(Duration t) => setState(() {
    timeframe = t;
    controller.setBars(sampleBars(step: t));
  });

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  // #region build
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TradingChartScaffold(
        controller: controller,
        title: 'AURORA',
        timeframes: const [
          (label: '5m', interval: Duration(minutes: 5)),
          (label: '1h', interval: Duration(hours: 1)),
          (label: '1D', interval: Duration(days: 1)),
        ],
        timeframe: timeframe,
        onTimeframe: load,
      ),
    );
  }
  // #endregion
}
