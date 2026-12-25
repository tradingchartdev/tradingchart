---
title: "tradingchart_indicators: 50 indicators in Dart"
menu: "tradingchart_indicators"
description: "Fifty technical indicators in pure Dart: RSI, MACD, Bollinger, Ichimoku and more. For Flutter charts, or without a screen on a server."
---
<p class="actions"><a class="button" href="https://pub.dev/packages/tradingchart_indicators">On pub.dev</a> <a class="button quiet" href="https://pub.dev/documentation/tradingchart_indicators/latest/">All classes</a> <a class="button quiet" href="https://github.com/tradingchartdev/tradingchart/tree/master/packages/tradingchart_indicators">Source</a></p>

```bash
dart pub add tradingchart_indicators
```

Fifty indicators, written in Dart without Flutter. `tradingchart_ui` has them already. Add this package yourself if you use only [tradingchart_widget](/packages/widget).

{{shot indicators|Four of them on one chart}}

## What is in it

- **50 classes**, such as `Rsi`, `Macd` and `Ichimoku`. [All with pictures](/lists/indicators).
- **`indicatorCatalog`**: a list with names and categories, for a menu.
- **`catalogFactories`**: makes them again from [saved JSON](/guides/save-and-load).

## Good to know

- An average that builds on the one before, such as the EMA, starts from the plain average of its first bars. Other programs may start differently, so the first values can differ a little.
- `Vwap` starts again each day at midnight UTC. Its setting `hourOffset` moves that.
- A dot of `Fractals` is known only two bars later. That is how it is meant.
- `Vwap` and `Vwma` need volume. Without it they show nothing.

## Without a screen

An indicator works on a `BarSeries`, with no chart at all. See [tradingchart_core](/packages/core).

## Next

{{cards /lists/indicators /guides/indicators /guides/custom-indicator}}
