import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'demo_source.dart';

/// Runs on made-up offline prices. Plug in your own [SymbolSource] for real
/// ones.
void main() => runApp(
  ExampleApp(
    source: DemoSource(),
    symbol: 'AURORA',
    watchlists: const [
      Watchlist('Watchlist', [
        WatchSymbol('AURORA'),
        WatchSymbol('BOREAS'),
        WatchSymbol('DRIFT'),
        WatchSection('Metals', 0xFFFF9800),
        WatchSymbol('SUNSTONE'),
        WatchSymbol('MOONSTONE'),
        WatchSection('Coins', 0xFF2962FF),
        WatchSymbol('COMET'),
        WatchSymbol('NEBULA'),
      ]),
    ],
  ),
);

class ExampleApp extends StatelessWidget {
  const ExampleApp({
    super.key,
    required this.source,
    required this.symbol,
    this.watchlists,
  });

  final SymbolSource source;
  final String symbol;
  final List<Watchlist>? watchlists;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'tradingchart example',
    debugShowCheckedModeBanner: false, // it covers the menu button
    theme: ThemeData.dark(),
    // Give it a storage to keep the user's lists and drawings: see the README
    // of tradingchart_ui.
    home: TradingTerminal(
      source: source,
      initialSymbol: symbol,
      initialTimeframe: Timeframe.minutes(1),
      initialWatchlists: watchlists,
      initialLayout: ChartLayout.parse('c1,1'),
    ),
  );
}
