import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_source.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const WatchlistSample()));

class WatchlistSample extends StatefulWidget {
  const WatchlistSample({super.key});

  @override
  State<WatchlistSample> createState() => _WatchlistSampleState();
}

class _WatchlistSampleState extends State<WatchlistSample> {
  // Keep the source in a field, not in build(): a new one starts again.
  final source = SampleSource();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TradingTerminal(
        source: source,
        initialSymbol: 'AURORA',
        initialTimeframe: Timeframe.minutes(60),
        // #region lists
        initialWatchlists: const [
          Watchlist('My list', [
            WatchSymbol('AURORA'),
            WatchSymbol('BOREAS'),
            WatchSymbol('CIRRUS'),
            WatchSection('Metals', 0xFFFF9800),
            WatchSymbol('SUNSTONE'),
            WatchSymbol('MOONSTONE'),
            WatchSection('Coins', 0xFF2962FF),
            WatchSymbol('COMET'),
            WatchSymbol('NEBULA'),
          ]),
          Watchlist('Shares', [WatchSymbol('DRIFT'), WatchSymbol('EMBER')]),
        ],
        // #endregion
      ),
    );
  }
}
