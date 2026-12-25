import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const BarsFromJson()));

class BarsFromJson extends StatefulWidget {
  const BarsFromJson({super.key});

  @override
  State<BarsFromJson> createState() => _BarsFromJsonState();
}

class _BarsFromJsonState extends State<BarsFromJson> {
  final controller = TradingChartController(pricePrecision: 2);

  @override
  void initState() {
    super.initState();
    controller.setBars(readBars(answer));
    // #region zoom
    // Few bars: zoom in, once the chart knows its size.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final bars = controller.bars;
      controller.showTimes(bars.time(0), bars.time(bars.length - 1));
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
      appBar: AppBar(title: const Text('Bars from JSON')),
      body: TradingChart(controller: controller),
    );
  }
}

// #region json
/// What a server may send: the day, then open, high, low, close and volume.
const answer = '''
[
  {"date": "2026-11-02", "o": 50.1, "h": 51.4, "l": 49.8, "c": 51.0, "v": 820},
  {"date": "2026-11-03", "o": 51.0, "h": 52.2, "l": 50.6, "c": 51.9, "v": 910},
  {"date": "2026-11-04", "o": 51.9, "h": 52.0, "l": 50.2, "c": 50.5, "v": 1040},
  {"date": "2026-11-05", "o": 50.5, "h": 51.1, "l": 49.4, "c": 49.9, "v": 760},
  {"date": "2026-11-06", "o": 49.9, "h": 51.8, "l": 49.7, "c": 51.6, "v": 890},
  {"date": "2026-11-09", "o": 51.6, "h": 53.3, "l": 51.5, "c": 53.0, "v": 1210},
  {"date": "2026-11-10", "o": 53.0, "h": 53.9, "l": 52.4, "c": 52.7, "v": 980},
  {"date": "2026-11-11", "o": 52.7, "h": 54.6, "l": 52.5, "c": 54.2, "v": 1130},
  {"date": "2026-11-12", "o": 54.2, "h": 54.8, "l": 53.1, "c": 53.5, "v": 870},
  {"date": "2026-11-13", "o": 53.5, "h": 55.2, "l": 53.3, "c": 55.0, "v": 1320},
  {"date": "2026-11-16", "o": 55.0, "h": 55.7, "l": 54.1, "c": 54.4, "v": 940},
  {"date": "2026-11-17", "o": 54.4, "h": 54.9, "l": 52.9, "c": 53.2, "v": 1010}
]
''';
// #endregion

// #region read
List<Bar> readBars(String json) {
  double number(Object? value) => (value! as num).toDouble();
  return [
    for (final row in (jsonDecode(json) as List).cast<Map<String, dynamic>>())
      Bar(
        // The Z makes it a UTC time.
        time: DateTime.parse('${row['date']}T00:00:00Z').millisecondsSinceEpoch,
        open: number(row['o']),
        high: number(row['h']),
        low: number(row['l']),
        close: number(row['c']),
        volume: number(row['v']),
      ),
  ];
}
// #endregion
