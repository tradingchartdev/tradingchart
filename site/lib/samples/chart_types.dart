import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const ChartTypes()));

class ChartTypes extends StatefulWidget {
  const ChartTypes({super.key});

  @override
  State<ChartTypes> createState() => _ChartTypesState();
}

class _ChartTypesState extends State<ChartTypes> {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chart types'),
        actions: [
          // #region menu
          ListenableBuilder(
            listenable: controller,
            builder: (context, _) => DropdownButton<ChartType>(
              value: controller.chartType,
              items: [
                for (final type in ChartType.values)
                  DropdownMenuItem(value: type, child: Text(type.name)),
              ],
              onChanged: (type) => controller.chartType = type!,
            ),
          ),
          // #endregion
          const SizedBox(width: 16),
        ],
      ),
      body: TradingChart(controller: controller),
    );
  }
}
