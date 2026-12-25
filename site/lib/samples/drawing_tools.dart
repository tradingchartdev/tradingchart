import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const DrawingTools()));

class DrawingTools extends StatefulWidget {
  const DrawingTools({super.key});

  @override
  State<DrawingTools> createState() => _DrawingToolsState();
}

class _DrawingToolsState extends State<DrawingTools> {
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

  // #region buttons
  static const tools = {
    'trendLine': Icons.show_chart,
    'horizontalLine': Icons.horizontal_rule,
    'rectangle': Icons.crop_square,
    'fibRetracement': Icons.format_line_spacing,
    'brush': Icons.brush,
    'arrow': Icons.arrow_right_alt,
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('Draw'),
          actions: [
            for (final MapEntry(key: tool, value: icon) in tools.entries)
              IconButton(
                isSelected: controller.activeTool == tool,
                onPressed: () => controller.startDrawing(tool),
                icon: Icon(icon),
              ),
            IconButton(
              onPressed: controller.canUndo ? controller.undo : null,
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              onPressed: controller.canRedo ? controller.redo : null,
              icon: const Icon(Icons.redo),
            ),
          ],
        ),
        body: TradingChart(controller: controller),
      ),
    );
  }
  // #endregion
}
