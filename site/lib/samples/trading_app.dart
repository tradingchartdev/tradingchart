import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_source.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const TradingApp()));

class TradingApp extends StatefulWidget {
  const TradingApp({super.key});

  @override
  State<TradingApp> createState() => _TradingAppState();
}

class _TradingAppState extends State<TradingApp> {
  final source = SampleSource();

  // #region colors
  final controller = TradingChartController()
    ..theme = ChartTheme.dark.copyWith(
      background: 0xFF0B1220,
      upColor: 0xFF22C55E,
      upWickColor: 0xFF22C55E,
      downColor: 0xFFF43F5E,
      downWickColor: 0xFFF43F5E,
    )
    ..addIndicator(Ema(20))
    ..addIndicator(Rsi(14));
  // #endregion

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: TradingTerminal(
          source: source,
          controller: controller,
          storage: DeviceStorage(),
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
          actions: [
            UiButton(
              label: 'About',
              icon: UiIcons.smile,
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'My trading app',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// #region storage
/// Keeps the user's lists, settings and drawings on the device.
class DeviceStorage implements TerminalStorage {
  final prefs = SharedPreferencesAsync();

  @override
  Future<String?> read(String key) => prefs.getString(key);

  @override
  Future<void> write(String key, String value) => prefs.setString(key, value);
}
// #endregion
