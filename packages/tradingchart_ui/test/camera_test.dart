import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'helpers.dart';
import 'split_helpers.dart';
import 'terminal_helpers.dart';

void main() {
  testDesktop('a picture: only the charts, without buttons', (tester) async {
    final camera = ChartCamera(), chart = TradingChartController();
    expect(await camera.take(), null);
    await pumpUi(
        tester,
        TradingTerminal(
            source: TestSource(data: (id, t) => run(50)),
            controller: chart,
            camera: camera,
            initialSymbol: 'AAA',
            initialTimeframe: Timeframe.minutes(1)));
    await settle(tester);
    chart.addIndicator(Rsi(14));
    await tester.pump();
    expect(find.byType(LegendCorners), findsWidgets);

    Uint8List? png;
    final taken = camera.take(pixelRatio: 2).then((p) => png = p);
    await tester.pump();
    expect(find.byType(LegendButton), findsNothing);
    expect(find.byType(LegendCorners), findsNothing);
    expect(find.textContaining('RSI'), findsWidgets);
    await tester.runAsync(() => taken);
    await tester.pump();
    expect(find.byType(LegendCorners), findsWidgets);

    final image = await tester.runAsync(() async =>
        (await (await ui.instantiateImageCodec(png!)).getNextFrame()).image);
    expect(Size(image!.width / 2, image.height / 2),
        tester.getSize(find.byType(ChartArea)));
    image.dispose();

    await tester.pumpWidget(const SizedBox());
    expect(await camera.take(), null);
    chart.dispose();
  });
}
