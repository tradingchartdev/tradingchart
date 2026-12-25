---
title: "Flutter chart types: candlestick, line, area, bars"
menu: "Chart types"
description: "All 12 chart types with a picture of each: candlestick, hollow candles, Heikin Ashi, OHLC bars, line, area, baseline, columns and more."
---
The same bars can be drawn in twelve ways. Changing it is one line, and the zoom, the indicators and the drawings stay.

<p class="actions"><a class="button" href="/live/?sample=chart_types" rel="nofollow">Try them all</a> <a class="button quiet" href="/samples/chart-types">All the code</a></p>

## All types

{{types}}

## Change the type

`controller.chartType` takes a `ChartType`. This is a menu with all of them:

{{code chart_types#menu}}

## Which one to use

- **Candles** when people want to see how the price moved within each bar. This is what traders expect.
- **Line** or **area** when only the direction matters, for example in a simple app about savings.
- **Heikin Ashi** to see a trend with less noise. Its bars are averages: their prices are **not** real prices.
- **Baseline** to show clearly what is above and below a level.
- **Hollow candles** say two things at once: empty or full tells whether the price rose within the bar, and the colour compares its close with the close before.

> The line types use only the close of each bar. So the scale on the right fits the closes, and the chart can look a little taller than with candles.

## Colours

The colours of each type are in the [theme](/guides/colors-and-themes).

## Next

{{cards /guides/price-scales /guides/colors-and-themes /guides/indicators}}
