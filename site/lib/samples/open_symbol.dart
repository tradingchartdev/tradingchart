import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_source.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const OpenSymbol()));

class OpenSymbol extends StatefulWidget {
  const OpenSymbol({super.key});

  @override
  State<OpenSymbol> createState() => _OpenSymbolState();
}

class _OpenSymbolState extends State<OpenSymbol> {
  final source = SampleSource();
  // #region opener
  final opener = SymbolOpener();

  @override
  void dispose() {
    opener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('News'),
        actions: [
          TextButton(
            onPressed: () =>
                opener.open('COMET', timeframe: Timeframe.minutes(5)),
            child: const Text('Comet coin rises'),
          ),
          TextButton(
            onPressed: () => opener.open('SUNSTONE'),
            child: const Text('Sunstone falls'),
          ),
        ],
      ),
      body: TradingTerminal(
        source: source,
        opener: opener,
        initialSymbol: 'AURORA',
      ),
    );
  }
  // #endregion
}
