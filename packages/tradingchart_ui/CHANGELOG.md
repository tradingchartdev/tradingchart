## 0.3.0

- The indicator picker offers 36 indicators from the new package tradingchart_indicators, in five categories. Their settings work without a registry.
- Settings show buttons for text settings with `Indicator.choices`.
- Setting labels end in "colour" everywhere: a `translate` key like "Band color" is now "Band colour".
- BREAKING: a registry of your own must hold the catalog too: `IndicatorRegistry({...catalogFactories, 'mine': Mine.fromJson})`. The same goes for `ChartTemplate.fromJson`. `IndicatorEntry` moved to tradingchart_indicators (still exported here).

## 0.2.0

- First release: `TradingChartScaffold` with drawing toolbar, style bar, drawing settings, indicator
  picker and settings, object tree, context menus and top bar, for wide screens and phones.
