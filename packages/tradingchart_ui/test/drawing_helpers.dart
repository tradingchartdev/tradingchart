import 'package:tradingchart_ui/tradingchart_ui.dart';

/// A drawing of [type] with default settings on [c]'s last bars.
Drawing sample(TradingChartController c, String type, {String id = 'a'}) {
  final tool = c.drawingTools[type]!;
  final n = tool.minAnchors;
  final from = c.bars.length - 60;
  return Drawing(
    id: id,
    tool: type,
    anchors: [
      for (var i = 0; i < n; i++)
        tool.paneFixed
            ? (time: 0.4, price: 0.4)
            : (
                time: c.bars.time(from + i * 40 ~/ n),
                price: c.bars.close(from) + (i.isEven ? 1 : -1)
              )
    ],
    style: tool.defaultStyle,
    props: tool.defaultProps,
  );
}
