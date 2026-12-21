import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:tradingchart_flutter/tradingchart_flutter.dart';

/// Deterministic random-walk 1-minute bars starting 2026-12-01 UTC.
List<Bar> sampleBars(int n, {int seed = 1}) {
  final rng = Random(seed);
  final start = DateTime.utc(2026, 12, 1).millisecondsSinceEpoch;
  var close = 100.0;
  return List.generate(n, (i) {
    final open = close;
    close = open + (rng.nextDouble() - 0.5) * 2;
    return Bar(
      time: start + i * 60000,
      open: open,
      high: max(open, close) + rng.nextDouble(),
      low: min(open, close) - rng.nextDouble(),
      close: close,
      volume: 100 + rng.nextDouble() * 900,
    );
  });
}

/// Puts [child] at the top-left of the test screen, so local == global.
Widget host(Widget child, {Size size = const Size(800, 400)}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(size: size, child: child),
      ),
    );
