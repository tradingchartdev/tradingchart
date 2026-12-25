---
title: "Log, percent and inverted price scales"
menu: "Price scales"
description: "How to use a logarithmic, percent or indexed price axis in a Flutter chart, set a fixed range, turn it upside down, or lock it."
---
The axis on the right shows prices. There are four ways to count on it.

{{shot scale_percent|The percent scale: how far each price is from the first bar on the screen}}

<p class="actions"><a class="button" href="/live/?sample=price_scales" rel="nofollow">Try them</a> <a class="button quiet" href="/samples/price-scales">All the code</a></p>

## The four modes

| `ScaleMode` | What it shows | Good for |
|---|---|---|
| `linear` | Prices, with equal steps | Most charts |
| `log` | Prices, with equal steps in **percent** | Many years, or prices that grew a lot |
| `percent` | The change since the first bar on the screen | "How much did it gain?" |
| `indexed` | The first bar on the screen is 100 | Comparing |

Why `log`? From 10 to 20 is a doubling, and so is from 100 to 200. On a linear scale the second one looks ten times bigger. On a log scale both are equally high.

{{code price_scales#buttons}}

`setScale()` takes the name of a pane first. `'main'` is the one with the prices. [Panes](/guides/panes) below it have scales of their own.

## Fit by itself, or fixed

At the start the scale fits what is on the screen. When the user drags the axis, it stays as they left it, and a double click lets it fit again.

You can fix it with code too: `PriceScaleSettings` has `auto`, `min` and `max`. With `inverted` the chart stands on its head, which some people use for currencies.

`lockScale()` keeps the scale of a pane exactly as it is now, also when the user drags or new prices come.

## Next

{{cards /guides/panes /guides/compare-symbols /guides/labels-and-crosshair}}
