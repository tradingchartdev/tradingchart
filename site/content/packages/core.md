---
title: "tradingchart_core: chart logic without Flutter"
menu: "tradingchart_core"
description: "The pure Dart base of tradingchart: bars, timeframes, indicators and drawing tools without Flutter. Use it on a server or in a command line tool."
---
<p class="actions"><a class="button" href="https://pub.dev/packages/tradingchart_core">On pub.dev</a> <a class="button quiet" href="https://pub.dev/documentation/tradingchart_core/latest/">All classes</a> <a class="button quiet" href="https://github.com/tradingchartdev/tradingchart/tree/master/packages/tradingchart_core">Source</a></p>

```bash
dart pub add tradingchart_core
```

The part without a screen. The other packages build on it and bring it along, so you rarely add it yourself. Use it for a program in Dart **without** Flutter, such as a server.

## What is in it

| Class | What it is |
|---|---|
| `Bar`, `BarSeries` | One bar, and a compact list of many |
| `Timeframe` | The length of a bar: 5 minutes, 1 day, 3 months |
| `Indicator` | The base of all indicators |
| `DrawingTool` | The base of all drawing tools |
| `ChartTheme`, `ChartTemplate` | Colours and settings, as JSON |
| `SymbolSource` | What the trading screen asks your app for |

Two functions are handy anywhere:

- `joinBars()` makes bigger bars from smaller ones, such as hours from minutes.
- `addTick()` puts one price into the last bar.

## An RSI without a chart

{{code rsi_without_chart}}

The indicator writes into lists that you make: one for each plot, and one for each hidden helper. The list has `NaN` where there is no value yet.

## Next

{{cards /packages/indicators /guides/custom-indicator}}
