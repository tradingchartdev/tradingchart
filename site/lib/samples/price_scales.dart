import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const PriceScales()));

class PriceScales extends StatefulWidget {
  const PriceScales({super.key});

  @override
  State<PriceScales> createState() => _PriceScalesState();
}

class _PriceScalesState extends State<PriceScales> {
  final controller = TradingChartController(pricePrecision: 2);

  @override
  void initState() {
    super.initState();
    controller.setBars(sampleBars(count: 1500, step: const Duration(days: 1)));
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
        title: const Text('Price scales'),
        actions: [
          // #region buttons
          for (final mode in ScaleMode.values)
            TextButton(
              onPressed: () =>
                  controller.setScale('main', PriceScaleSettings(mode: mode)),
              child: Text(mode.name),
            ),
          // #endregion
        ],
      ),
      body: TradingChart(controller: controller),
    );
  }
}
