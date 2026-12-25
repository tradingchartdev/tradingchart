import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_source.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const OwnButtons()));

class OwnButtons extends StatefulWidget {
  const OwnButtons({super.key});

  @override
  State<OwnButtons> createState() => _OwnButtonsState();
}

class _OwnButtonsState extends State<OwnButtons> {
  final source = SampleSource();

  void say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TradingTerminal(
        source: source,
        initialSymbol: 'AURORA',
        initialTimeframe: Timeframe.minutes(60),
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
        // #region own
        // Buttons in the top bar.
        actions: [
          UiButton(
            label: 'Help',
            icon: UiIcons.smile,
            onTap: () => say('Help is on the way'),
          ),
        ],
        // Anything over each chart, such as your name.
        chartOverlay: (context, chart, symbol) => const Align(
          alignment: Alignment.bottomLeft,
          child: IgnorePointer(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'My company',
                style: TextStyle(fontSize: 22, color: Colors.white38),
              ),
            ),
          ),
        ),
        // Your own lines in the menu of a drawing.
        drawingMenu: (context, chart, symbol, drawing) => [
          UiMenuItem('Share this drawing', onTap: () => say(drawing.tool)),
        ],
        // Anything under the watchlist.
        watchlistFooter: const Padding(
          padding: EdgeInsets.all(12),
          child: Text('Prices are made up', textAlign: TextAlign.center),
        ),
        // #endregion
      ),
    );
  }
}
