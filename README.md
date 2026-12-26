# tradingchart

Flutter financial charting packages, built from scratch for speed and customisation.

Docs and running samples: [flutter.tradingchart.dev](https://flutter.tradingchart.dev).
See it in a real app: [tradingchart.dev](https://hello.tradingchart.dev).

| Package | What |
|---|---|
| [tradingchart_ui](packages/tradingchart_ui) | A complete trading screen: up to 5 charts, comparing, bar replay, symbol search, watchlists, drawing tools (start here) |
| [tradingchart_widget](packages/tradingchart_widget) | The chart widget alone, for your own screen |
| [tradingchart_indicators](packages/tradingchart_indicators) | 50 indicators: RSI, MACD, Bollinger, Ichimoku and more. Part of tradingchart_ui |
| [tradingchart_core](packages/tradingchart_core) | Pure Dart core |

Apps: `apps/example` (the whole screen on made-up offline prices),
`apps/benchmark` (frame times, see `apps/benchmark/RESULTS.md`).

    flutter pub get
    (cd packages/tradingchart_core && dart test)
    (cd packages/tradingchart_indicators && dart test)
    (cd packages/tradingchart_widget && flutter test)
    (cd packages/tradingchart_ui && flutter test)
    (cd apps/example && flutter run)

Licensed under Apache-2.0.
