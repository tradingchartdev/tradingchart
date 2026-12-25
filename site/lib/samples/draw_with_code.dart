import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const DrawWithCode()));

class DrawWithCode extends StatefulWidget {
  const DrawWithCode({super.key});

  @override
  State<DrawWithCode> createState() => _DrawWithCodeState();
}

class _DrawWithCodeState extends State<DrawWithCode> {
  // #region draw
  final controller = TradingChartController(pricePrecision: 2);

  @override
  void initState() {
    super.initState();
    controller.setBars(sampleBars());
    final bars = controller.bars;

    /// A place on the chart: a time and a price.
    Anchor at(int barsAgo, double price) =>
        (time: bars.time(bars.length - 1 - barsAgo), price: price);

    controller
      ..addDrawing(
        Drawing(
          id: 'trend',
          tool: 'trendLine',
          anchors: [at(47, 105.6), at(3, 100.6)],
          style: const DrawingStyle(lineColor: 0xFFFFB300, lineWidth: 3),
        ),
      )
      ..addDrawing(
        Drawing(
          id: 'target',
          tool: 'horizontalLine',
          anchors: [at(0, 103.5)],
          style: const DrawingStyle(
            lineColor: 0xFF26A69A,
            dash: LineDash.dashed,
          ),
        ),
      )
      ..addDrawing(
        Drawing(
          id: 'zone',
          tool: 'rectangle',
          anchors: [at(80, 103.6), at(62, 102.6)],
          style: const DrawingStyle(
            lineColor: 0xFF9C6ADE,
            fillColor: 0x339C6ADE,
          ),
        ),
      )
      ..addDrawing(
        Drawing(
          id: 'note',
          tool: 'callout',
          anchors: [at(28, 103.3), at(20, 105)],
          style: const DrawingStyle(
            lineColor: 0xFF2962FF,
            fillColor: 0xFF2962FF,
            textColor: 0xFFFFFFFF,
          ),
          props: const {'text': 'Look here'},
        ),
      );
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
      appBar: AppBar(title: const Text('Drawings made with code')),
      body: TradingChart(controller: controller),
    );
  }
}
