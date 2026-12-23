import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/src/render/background_painter.dart';
import 'package:tradingchart_widget/src/render/overlay_painter.dart';
import 'package:tradingchart_widget/src/render/series_painter.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'helpers.dart';

void main() {
  testWidgets('fontFamily is the font of the axes, legends and drawings',
      (tester) async {
    final c = TradingChartController()..setBars(sampleBars(100));
    Future<void> show(String? font) => tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: TradingChart(controller: c, fontFamily: font)));
    Set<String?> painted() => {
          for (final p in tester
              .widgetList<CustomPaint>(find.byType(CustomPaint))
              .map((w) => w.painter))
            if (p is BackgroundPainter)
              p.fontFamily
            else if (p is SeriesPainter)
              p.fontFamily
            else if (p is OverlayPainter)
              p.fontFamily
        };
    Set<String?> written() => {
          for (final t in tester.widgetList<RichText>(find.byType(RichText)))
            t.text.style?.fontFamily
        };
    await show(null);
    expect(painted(), {null});
    await show('Mine');
    expect(painted(), {'Mine'});
    expect(written(), {'Mine'});
    final labels = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<BackgroundPainter>()
        .single
        .labels;
    expect(labels.get(labels.texts.first).text!.style!.fontFamily, 'Mine');
  });
}
