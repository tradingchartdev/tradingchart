import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const Panes()));

class Panes extends StatefulWidget {
  const Panes({super.key});

  @override
  State<Panes> createState() => _PanesState();
}

class _PanesState extends State<Panes> {
  final controller = TradingChartController(pricePrecision: 2);

  @override
  void initState() {
    super.initState();
    controller.setBars(sampleBars());
    // #region panes
    controller
      ..addIndicator(Rsi(14))
      ..addIndicator(Macd())
      ..moveIndicator('volume', newPane: true); // out of the main pane

    // Two in one pane: this one joins the RSI.
    final rsiPane = controller.panes.panes[1].id;
    controller.addIndicator(StochRsi(), pane: rsiPane);

    // The price gets three times the height of each other pane.
    controller.resizePanes({
      for (final pane in controller.panes.panes)
        pane.id: pane.id == 'main' ? 3 : 1,
    });
    // #endregion
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Panes')),
      body: TradingChart(controller: controller),
    );
  }
}
