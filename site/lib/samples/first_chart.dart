import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const FirstChart()));

class FirstChart extends StatefulWidget {
  const FirstChart({super.key});

  @override
  State<FirstChart> createState() => _FirstChartState();
}

class _FirstChartState extends State<FirstChart> {
  // #region controller
  final controller = TradingChartController(pricePrecision: 2);

  @override
  void initState() {
    super.initState();
    controller.setBars(sampleBars());
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
  // #endregion

  // #region build
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My first chart')),
      body: TradingChart(controller: controller),
    );
  }
  // #endregion
}
