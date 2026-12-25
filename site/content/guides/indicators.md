---
title: "Add RSI, MACD and moving averages to a Flutter chart"
menu: "Indicators"
description: "How to add technical indicators to a Flutter chart: RSI, MACD, EMA, Bollinger bands and 49 more, with settings, colours and a menu."
---
An **indicator** is a calculation on the bars, drawn on the chart. A moving average is the simplest one: the average close of the last 20 bars, as a line.

{{shot indicators|EMA and Bollinger bands on the price, RSI and MACD in panes of their own}}

<p class="actions"><a class="button" href="/live/?sample=indicators" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/indicators">All the code</a></p>

## Add one

{{code indicators#add}}

Each indicator knows where it belongs. `Ema` and `Bollinger` have the size of a price, so they go **over the bars**. `Rsi` goes from 0 to 100, so it gets a **pane of its own** below.

There are 53. [See them all with pictures](/lists/indicators).

## Settings

What you can change is in the constructor: `Rsi(14)` looks at 14 bars, `Macd()` starts with the usual numbers. Colours and widths are there as well, for example `Ema(20, color: 0xFFFFB300, width: 2)`.

To change one that is on the chart, replace it. This changes the settings of an average to 50 bars and keeps its place:

`controller.replaceIndicator('ema_20_close', Ema(50))`

The first word is the **id**. Every indicator has one, made from its settings, and you find it in `Indicator.id`.

## Hide and remove

- `setIndicatorHidden()` hides it and keeps it.
- `removeIndicator()` takes it away. `undo()` brings it back.

Users can do both themselves with the little buttons beside its name.

## Let the user choose

`indicatorCatalog` is a list of all indicators with a name, a category and a function that makes one. So a menu is short:

{{code indicators#menu}}

A chart can have the same kind twice with different settings, such as two averages with 20 and 50 bars. It cannot have the same settings twice.

> `tradingchart_ui` has a finished window for this, with a search, categories, favourites and settings.

{{shot indicator_picker|The indicator window of tradingchart_ui}}

## Is it fast?

Yes. When a price changes, only the last value is computed again, not all of them. Eight indicators on 50,000 bars [still leave time to spare](/help/speed).

## Do I have to understand them?

To build an app: no. People who use such charts know what they look for. If you want to explain them in your app, start with the short texts in the [list](/lists/indicators).

## Next

{{cards /lists/indicators /guides/panes /guides/custom-indicator}}
