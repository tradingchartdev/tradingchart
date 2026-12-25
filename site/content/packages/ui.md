---
title: "tradingchart_ui: a trading screen for Flutter"
menu: "tradingchart_ui"
description: "The package with the complete Flutter trading screen: TradingTerminal, toolbars, watchlist, settings. Its main classes and where to read more."
---
<p class="actions"><a class="button" href="https://pub.dev/packages/tradingchart_ui">On pub.dev</a> <a class="button quiet" href="https://pub.dev/documentation/tradingchart_ui/latest/">All classes</a> <a class="button quiet" href="https://github.com/tradingchartdev/tradingchart/tree/master/packages/tradingchart_ui">Source</a></p>

```bash
flutter pub add tradingchart_ui
```

The biggest package, and the best one to start with. It contains the other three.

{{shot trading_app|Everything here is tradingchart_ui}}

## The main classes

| Class | What it is |
|---|---|
| `TradingTerminal` | The [complete screen](/guides/trading-screen) |
| `SymbolSource`, `ListSymbolSource` | [Where your prices come from](/guides/symbol-source) |
| `TerminalStorage` | [Where the user's work is kept](/guides/save-and-load) |
| `ChartLayout` | [How many charts, and where](/guides/split-charts) |
| `TradingChartScaffold` | Toolbars around one chart, with your own data |

## Parts to build with

Do you want a screen that looks different? The parts are public: `ChartTopBar`, `ChartBottomBar`, `DrawingToolbar`, `ObjectTree`, `IndicatorPicker`, `WatchlistPanel` and `SymbolSearch`. Put them under a `UiTheme`, which gives them their colours.

There are functions that open one window, too: `showIndicatorPicker()`, `showChartSettings()`, `showIndicatorSettings()` and `showDrawingSettings()`.

## Good to know

- It does not use Material or Cupertino. It looks the same on every device, and fits into any app.
- It brings no fonts and no pictures.
- Moving the chart rebuilds none of its widgets. A new price rebuilds one row of the list.

## Next

{{cards /tutorial/trading-app /guides/trading-screen /samples/trading-screen}}
