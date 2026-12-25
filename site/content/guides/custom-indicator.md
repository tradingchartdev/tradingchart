---
title: "Write a custom indicator in Dart"
menu: "Your own indicator"
description: "Make your own technical indicator for a Flutter chart in about 50 lines of Dart: compute the values, draw lines and shades, save the settings."
---
If your idea is not among the [53 indicators](/lists/indicators), write it. An indicator is one class.

{{shot custom_indicator|Our own indicator: the highest high and lowest low of 20 bars}}

<p class="actions"><a class="button" href="/live/?sample=custom_indicator" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/custom-indicator">All the code</a></p>

## The whole class

{{code custom_indicator#indicator}}

## Use it

Like any other:

{{code custom_indicator#use}}

## Part by part

**`id`** must be different for different settings. So put the settings in it.

**`placement`** says where it goes: `IndicatorPlacement.overlay` over the bars, or `IndicatorPlacement.pane` in its own pane.

**`plots`** says what is drawn: a `LinePlot` for a line or dots, a `HistogramPlot` for columns. The order counts: the first is plot 0.

**`fills`** shades the room between two plots. **`levels`** draws lines at fixed values, such as 30 and 70 for the RSI.

**`compute()`** does the work. `out[0][i]` is the value of plot 0 at bar `i`. Use `double.nan` where there is no value yet, such as in the first 19 bars.

## The one rule to remember

`compute()` gets a `fromIndex`. **Start there, not at 0.** When a price changes, the chart asks only for the last bar, and that is what keeps it fast.

What you wrote for earlier bars is still in `out`, so you may read `out[0][i - 1]`. That is how an average that builds on the one before works.

> Never keep running sums in fields of the class. The last bar is computed again on every price, and your sum would count it many times. If you need a place to remember something for each bar, set `Indicator.hiddenCount` to 1. You get one more array in `out` that is never drawn.

## Draw something special

For marks, zones and texts there is `Indicator.shapes()`. It gives you the bars on the screen and a `PaneSpace`, which turns a time and a price into a place in pixels.

## Let users change the settings

`tradingchart_ui` makes the settings window out of `toJson()`: a number becomes a number field, and a key that ends in `color` becomes a colour picker. To put your indicator into its list, give `TradingTerminal.indicators` the entries of `builtInIndicators` and yours, and `TradingTerminal.registry` a registry that knows it.

## Next

{{cards /guides/custom-drawing-tool /guides/save-and-load /packages/core}}
