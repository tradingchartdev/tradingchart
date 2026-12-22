# tradingchart_core

The pure Dart core of [tradingchart_widget](https://pub.dev/packages/tradingchart_widget): columnar bar storage,
viewport and price scale math, segment-tree autoscale, incremental indicators (SMA, EMA, volume),
68 drawing tools as plain geometry, timeframes and bar building, the `SymbolSource`
interface for an app's prices, and the theme, template, drawing and watchlist JSON models. No Flutter, no dependencies. Most apps use `tradingchart_widget`, which
re-exports this package.
