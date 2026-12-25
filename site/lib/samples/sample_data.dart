import 'dart:math';

import 'package:tradingchart_ui/tradingchart_ui.dart';

/// Made-up prices, so that every sample runs without a server.
///
/// Gives [count] bars, oldest first. The newest one starts at the current
/// [step], such as this hour, and closes at [price]. The same [seed] always
/// gives the same shape.
List<Bar> sampleBars({
  int count = 500,
  Duration step = const Duration(hours: 1),
  double price = 100,
  int seed = 1,
}) {
  final random = Random(seed);
  final length = step.inMilliseconds;
  final now = DateTime.now().millisecondsSinceEpoch;
  final newest = now - now % length;
  final bars = <Bar>[];
  var close = price;
  var trend = 0.0;
  // From the newest bar back to the oldest one.
  for (var i = 0; i < count; i++) {
    trend = trend * 0.96 + (random.nextDouble() - 0.5) * 0.0011;
    final open = close * (1 + trend + (random.nextDouble() - 0.5) * 0.008);
    bars.add(
      Bar(
        time: newest - i * length,
        open: open,
        high: max(open, close) * (1 + random.nextDouble() * 0.003),
        low: min(open, close) * (1 - random.nextDouble() * 0.003),
        close: close,
        volume: 200 + random.nextDouble() * 600 + trend.abs() * 60000,
      ),
    );
    close = open;
  }
  return bars.reversed.toList();
}
