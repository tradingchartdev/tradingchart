import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const LivePrices()));

class LivePrices extends StatefulWidget {
  const LivePrices({super.key});

  @override
  State<LivePrices> createState() => _LivePricesState();
}

class _LivePricesState extends State<LivePrices> {
  final controller = TradingChartController(pricePrecision: 2);
  final timeframe = Timeframe.minutes(1);
  late final StreamSubscription<PriceTick> subscription;

  @override
  void initState() {
    super.initState();
    final bars = sampleBars(step: timeframe.duration);
    controller.setBars(bars);
    // #region listen
    var last = bars.last;
    subscription = priceStream().listen((tick) {
      // The last bar with the new price, or the next bar when its minute has
      // begun. Null when the price is older than the last bar.
      final bar = addTick(last, tick, timeframe);
      if (bar == null) return;
      last = bar;
      controller.updateLast(bar);
    });
    // #endregion
  }

  // #region stream
  /// Stands in for the WebSocket of your server: four prices a second.
  Stream<PriceTick> priceStream() {
    final random = Random();
    var price = 100.0;
    return Stream.periodic(const Duration(milliseconds: 250), (_) {
      price += (random.nextDouble() - 0.5) * 0.1;
      return (
        time: DateTime.now().millisecondsSinceEpoch,
        price: price,
        volume: random.nextDouble() * 20,
      );
    });
  }
  // #endregion

  @override
  void dispose() {
    subscription.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Live prices')),
      body: TradingChart(controller: controller),
    );
  }
}
