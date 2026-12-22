# tradingchart

Flutter financial charting packages, built from scratch for speed and customisation.

| Package | What |
|---|---|
| [tradingchart_ui](packages/tradingchart_ui) | A ready-made trading screen (start here) |
| [tradingchart_widget](packages/tradingchart_widget) | The chart widget alone, for your own screen |
| [tradingchart_indicators](packages/tradingchart_indicators) | 33 indicators: RSI, MACD, Bollinger, Ichimoku and more. Part of tradingchart_ui |
| [tradingchart_core](packages/tradingchart_core) | Pure Dart core |

Apps: `apps/example` (demo on generated offline data),
`apps/benchmark` (frame times, see `apps/benchmark/RESULTS.md`).

    flutter pub get
    (cd packages/tradingchart_core && dart test)
    (cd packages/tradingchart_indicators && dart test)
    (cd packages/tradingchart_widget && flutter test)
    (cd packages/tradingchart_ui && flutter test)
    (cd apps/example && flutter run)

Licensed under Apache-2.0.
