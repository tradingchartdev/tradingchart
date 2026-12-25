import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_source.dart';

void main() => runApp(
  MaterialApp(theme: ThemeData.dark(), home: const TranslationSample()),
);

class TranslationSample extends StatefulWidget {
  const TranslationSample({super.key});

  @override
  State<TranslationSample> createState() => _TranslationSampleState();
}

class _TranslationSampleState extends State<TranslationSample> {
  final source = SampleSource();

  // #region words
  static const german = {
    'Symbol': 'Symbol',
    'Last': 'Kurs',
    'Change': 'Diff.',
    'Compare': 'Vergleichen',
    'Indicators': 'Indikatoren',
    'Search': 'Suche',
    'All': 'Alle',
    'Favourites': 'Favoriten',
    'Averages': 'Durchschnitte',
    'Trend': 'Trend',
    'Oscillators': 'Oszillatoren',
    'Volatility': 'Schwankung',
    'Volume': 'Volumen',
    'My chart': 'Mein Chart',
    'Settings': 'Einstellungen',
    'Undo': 'Rückgängig',
    'Redo': 'Wiederholen',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TradingTerminal(
        source: source,
        initialSymbol: 'AURORA',
        initialWatchlists: const [
          Watchlist('Meine Liste', [
            WatchSymbol('AURORA'),
            WatchSymbol('SUNSTONE'),
            WatchSymbol('COMET'),
          ]),
        ],
        // A word that is missing stays English.
        translate: (english) => german[english] ?? english,
      ),
    );
  }
  // #endregion
}
