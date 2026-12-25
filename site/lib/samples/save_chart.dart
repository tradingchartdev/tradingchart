import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const SaveChart()));

class SaveChart extends StatefulWidget {
  const SaveChart({super.key});

  @override
  State<SaveChart> createState() => _SaveChartState();
}

class _SaveChartState extends State<SaveChart> {
  final controller = TradingChartController(pricePrecision: 2);

  @override
  void initState() {
    super.initState();
    controller
      ..setBars(sampleBars())
      ..addIndicator(Sma(50));
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  // #region save
  String? savedLook;
  String? savedDrawings;

  void save() => setState(() {
    // Colours, chart type, indicators and panes.
    savedLook = jsonEncode(controller.template.toJson());
    // What the user has drawn. Keep it per symbol.
    savedDrawings = jsonEncode(controller.drawings.value.toJson());
  });

  void load() {
    controller
      ..applyTemplate(
        ChartTemplate.fromJson(
          jsonDecode(savedLook!),
          IndicatorRegistry(catalogFactories),
        ),
      )
      ..setDrawings(
        DrawingSet.fromJson(
          jsonDecode(savedDrawings!),
          controller.drawingTools,
        ),
      );
  }
  // #endregion

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Save and load'),
        actions: [
          TextButton(
            onPressed: () => controller.addIndicator(
              // Another period each time: an id can be there only once.
              Ema(5 + controller.template.indicators.length * 5),
            ),
            child: const Text('Add an average'),
          ),
          TextButton(onPressed: save, child: const Text('Save')),
          TextButton(
            onPressed: savedLook == null ? null : load,
            child: const Text('Load'),
          ),
        ],
      ),
      body: TradingChart(controller: controller),
    );
  }
}
