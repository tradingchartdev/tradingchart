import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const ChartColors()));

class ChartColors extends StatefulWidget {
  const ChartColors({super.key});

  @override
  State<ChartColors> createState() => _ChartColorsState();
}

class _ChartColorsState extends State<ChartColors> {
  // #region theme
  final controller = TradingChartController(
    pricePrecision: 2,
    theme: ChartTheme.light.copyWith(
      background: 0xFFFFFBF2,
      grid: 0xFFF1E9D8,
      upColor: 0xFF1E88E5,
      upWickColor: 0xFF1E88E5,
      downColor: 0xFFF4511E,
      downWickColor: 0xFFF4511E,
      volumeUpColor: 0x661E88E5,
      volumeDownColor: 0x66F4511E,
    ),
  );
  // #endregion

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My colours'),
        actions: [
          // #region switch
          TextButton(
            onPressed: () => controller.theme = ChartTheme.light,
            child: const Text('Light'),
          ),
          TextButton(
            onPressed: () => controller.theme = ChartTheme.dark,
            child: const Text('Dark'),
          ),
          // #endregion
        ],
      ),
      body: TradingChart(controller: controller),
    );
  }
}
