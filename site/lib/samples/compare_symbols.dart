import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const CompareSymbols()));

class CompareSymbols extends StatefulWidget {
  const CompareSymbols({super.key});

  @override
  State<CompareSymbols> createState() => _CompareSymbolsState();
}

class _CompareSymbolsState extends State<CompareSymbols> {
  // #region compare
  final controller = TradingChartController(pricePrecision: 2);

  @override
  void initState() {
    super.initState();
    controller
      ..setBars(sampleBars())
      ..addCompared(const ComparedSeries(id: 'BOREAS', color: 0xFFE8710A))
      ..setComparedBars('BOREAS', sampleBars(price: 62, seed: 5))
      ..addCompared(const ComparedSeries(id: 'CIRRUS', color: 0xFF9C6ADE))
      ..setComparedBars('CIRRUS', sampleBars(price: 410, seed: 9));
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
      appBar: AppBar(title: const Text('Three symbols, in percent')),
      body: TradingChart(controller: controller),
    );
  }
}
