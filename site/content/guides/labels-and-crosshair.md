---
title: "Format prices, times and the legend"
menu: "Labels and crosshair"
description: "Show prices with a currency sign, write dates your way, set the time zone and replace the values in the corner of a Flutter chart."
---
When the user points at a bar, two lines cross there: the **crosshair**. Its labels say the time and the price, and the top left corner shows the values of that bar. All of them can be changed.

{{shot crosshair|Prices with a dollar sign, a short date, and a legend of our own}}

<p class="actions"><a class="button" href="/live/?sample=own_labels" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/own-labels">All the code</a></p>

## Three functions

{{code own_labels#formats}}

- `TradingChart.priceFormatter` writes every price.
- `TradingChart.timeFormatter` writes the time under the crosshair.
- `TradingChart.legendBuilder` builds what is in the corner. It gets the bar under the pointer, or the last bar when there is no pointer.

> **Keep these functions outside `build()`**, as here. A function written inside is a new one each time, and the chart must then prepare its drawing again and again.

## Digits

If you only want another number of digits, you need no function: `TradingChartController(pricePrecision: 5)`.

## Time zone

Bars are in UTC. `TradingChart.timeZoneOffset` moves what the user reads: with `Duration(hours: 2)`, 12:00 UTC is shown as 14:00. The data stays as it is.

For the time zone of the device use `DateTime.now().timeZoneOffset`. Bars of a day or longer are dates, and those are the same everywhere.

## Know what the user points at

`controller.crosshair` is a `ValueNotifier`. Listen to it, and read `controller.crosshairBar` and `controller.crosshairPrice`, for example to show the values somewhere else on your screen.

## The font

The chart uses the font of the device. `TradingChart.fontFamily` takes the name of one from your `pubspec.yaml`. Choose one with digits of equal width, or the prices will tremble while they change.

## Next

{{cards /guides/colors-and-themes /guides/translation}}
