import 'package:material_ui/material_ui.dart';
// #region import
import 'package:tradingchart_ui/tradingchart_ui.dart';
// #endregion

import 'sample_source.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const TradingScreen()));

class TradingScreen extends StatefulWidget {
  const TradingScreen({super.key});

  @override
  State<TradingScreen> createState() => _TradingScreenState();
}

class _TradingScreenState extends State<TradingScreen> {
  // #region screen
  // Keep the source in a field, not in build(): a new one starts again.
  final source = SampleSource();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TradingTerminal(
        source: source,
        initialSymbol: 'AURORA',
        initialTimeframe: Timeframe.minutes(60),
      ),
    );
  }
  // #endregion
}
