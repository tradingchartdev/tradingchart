import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const BarReplay()));

class BarReplay extends StatefulWidget {
  const BarReplay({super.key});

  @override
  State<BarReplay> createState() => _BarReplayState();
}

class _BarReplayState extends State<BarReplay> {
  final controller = TradingChartController(pricePrecision: 2);
  Timer? timer;

  @override
  void initState() {
    super.initState();
    controller
      ..setBars(sampleBars())
      ..addIndicator(Ema(20));
    // #region start
    // Go back 60 bars.
    final bars = controller.bars;
    controller.setReplayTime(
      controller.endOf(bars.time(bars.length - 60).toInt()),
    );
    // #endregion
  }

  // #region play
  /// Shows one more bar.
  void step() {
    final next = controller.nextReplayTime;
    if (next != null) controller.setReplayTime(next);
  }

  void playOrPause() => setState(() {
    if (timer != null) {
      timer!.cancel();
      timer = null;
    } else {
      timer = Timer.periodic(const Duration(milliseconds: 400), (_) => step());
    }
  });
  // #endregion

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bar replay'),
        actions: [
          IconButton(
            onPressed: playOrPause,
            icon: Icon(timer == null ? Icons.play_arrow : Icons.pause),
          ),
          IconButton(onPressed: step, icon: const Icon(Icons.skip_next)),
          TextButton(
            onPressed: () => controller.setReplayTime(null),
            child: const Text('Back to now'),
          ),
        ],
      ),
      body: TradingChart(controller: controller),
    );
  }
}
