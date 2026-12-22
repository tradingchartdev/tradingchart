## 0.4.0

- New `TradingTerminal`: a complete screen for a `SymbolSource` of yours. It loads bars, follows live prices, builds bigger timeframes from smaller ones, comes back after broken connections, and keeps what the user sets up in a `TerminalStorage`.
- Symbol search with categories, recent symbols and the keyboard. Typing a letter over the chart opens it.
- Watchlists with live prices, sections, sorting and drag to move.
- A "Chart interval" panel with search, favourites and timeframes of the user's own, seconds included.
- `TradingChartScaffold`: `onTitle` makes the symbol a button, `timeframeBuilder` takes your own timeframe buttons, and `overlay` lies over the chart.

## 0.3.0

- The indicator picker offers 36 indicators from the new package tradingchart_indicators, in five categories. Their settings work without a registry.
- Settings show buttons for text settings with `Indicator.choices`.
- Setting labels end in "colour" everywhere: a `translate` key like "Band color" is now "Band colour".
- BREAKING: a registry of your own must hold the catalog too: `IndicatorRegistry({...catalogFactories, 'mine': Mine.fromJson})`. The same goes for `ChartTemplate.fromJson`. `IndicatorEntry` moved to tradingchart_indicators (still exported here).

## 0.2.0

- First release: `TradingChartScaffold` with drawing toolbar, style bar, drawing settings, indicator
  picker and settings, object tree, context menus and top bar, for wide screens and phones.
