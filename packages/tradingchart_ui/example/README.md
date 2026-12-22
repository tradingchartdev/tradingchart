# Example

```dart
import 'package:flutter/widgets.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

final controller = TradingChartController();

void main() {
  controller.setBars([
    for (var i = 0; i < 300; i++)
      Bar(
        time: i * 60000,
        open: 100 + i % 7,
        high: 104 + i % 7,
        low: 98 + i % 7,
        close: 102 + i % 5,
      ),
  ]);
  runApp(WidgetsApp(
    color: const Color(0xFF000000),
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings, pageBuilder: (context, _, __) => builder(context)),
    home: TradingChartScaffold(controller: controller, title: 'DEMO'),
  ));
}
```

A full app with an instrument list, timeframes and live prices:
[apps/example](https://github.com/tradingchartdev/tradingchart/tree/master/apps/example).
