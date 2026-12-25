import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const LoadHistory()));

class LoadHistory extends StatefulWidget {
  const LoadHistory({super.key});

  @override
  State<LoadHistory> createState() => _LoadHistoryState();
}

class _LoadHistoryState extends State<LoadHistory> {
  final controller = TradingChartController(pricePrecision: 2);

  // #region server
  /// Stands in for your server, which has 5,000 bars.
  final all = sampleBars(count: 5000);

  /// The 300 bars just before [time].
  Future<List<Bar>> barsBefore(int time) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final older = all.where((bar) => bar.time < time).toList();
    return older.sublist(max(0, older.length - 300));
  }
  // #endregion

  @override
  void initState() {
    super.initState();
    controller.setBars(all.sublist(all.length - 300));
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
        title: ListenableBuilder(
          listenable: controller,
          builder: (context, _) =>
              Text('${controller.bars.length} bars loaded'),
        ),
      ),
      // #region chart
      body: TradingChart(
        controller: controller,
        onNeedHistory: (oldestTime) async {
          controller.prependBars(await barsBefore(oldestTime));
        },
      ),
      // #endregion
    );
  }
}
