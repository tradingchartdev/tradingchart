import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_source.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const SplitCharts()));

class SplitCharts extends StatefulWidget {
  const SplitCharts({super.key});

  @override
  State<SplitCharts> createState() => _SplitChartsState();
}

class _SplitChartsState extends State<SplitCharts> {
  // Keep the source in a field, not in build(): a new one starts again.
  final source = SampleSource();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TradingTerminal(
        source: source,
        initialSymbol: 'AURORA',
        // #region layout
        initialLayout: ChartLayout.parse('c1,2'), // one left, two right
        // #endregion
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
        ],
      ),
    );
  }
}
