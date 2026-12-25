import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const CustomTool()));

class CustomTool extends StatefulWidget {
  const CustomTool({super.key});

  @override
  State<CustomTool> createState() => _CustomToolState();
}

class _CustomToolState extends State<CustomTool> {
  final controller = TradingChartController(pricePrecision: 2);

  @override
  void initState() {
    super.initState();
    controller.setBars(sampleBars());
    // #region use
    controller.drawingTools.register(const HouseTool());

    final bars = controller.bars;
    controller.addDrawing(
      Drawing(
        id: 'house',
        tool: 'house',
        anchors: [
          (time: bars.time(bars.length - 92), price: 101.2),
          (time: bars.time(bars.length - 70), price: 104.6),
        ],
        style: const DrawingStyle(lineColor: 0xFFFFB300, fillColor: 0x33FFB300),
      ),
    );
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
      appBar: AppBar(
        title: const Text('My own drawing tool'),
        actions: [
          IconButton(
            onPressed: () => controller.startDrawing('house'),
            icon: const Icon(Icons.home),
          ),
        ],
      ),
      body: TradingChart(controller: controller),
    );
  }
}

// #region tool
/// A house between two corners.
class HouseTool extends DrawingTool {
  const HouseTool();

  /// Its name in saved drawings and in `startDrawing`.
  @override
  String get type => 'house';

  /// The user places two points.
  @override
  int get anchorCount => 2;

  @override
  List<Shape> build(Drawing drawing, PaneSpace space) {
    // From time and price to pixels.
    final a = space.toPixel(drawing.anchors[0]);
    final b = space.toPixel(drawing.anchors[1]);
    final roof = b.y + (a.y - b.y) * 0.4;
    final outline = [
      (x: a.x, y: a.y),
      (x: a.x, y: roof),
      (x: (a.x + b.x) / 2, y: b.y),
      (x: b.x, y: roof),
      (x: b.x, y: a.y),
    ];
    return [FillShape(outline), Polygon(outline)];
  }
}
// #endregion
