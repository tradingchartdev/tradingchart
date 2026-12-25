---
title: "Several charts side by side in Flutter"
menu: "Split charts"
description: "Show up to five live charts in one Flutter screen, in 29 layouts, with the crosshair, symbol, timeframe and dates in step."
---
See a day and an hour of the same symbol at once, or five symbols together.

{{shot charts_split|One chart on the left, two on the right}}

<p class="actions"><a class="button" href="/live/?sample=split_charts" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/split-charts">All the code</a></p>

## Start with a layout

{{code split_charts#layout}}

The text is short: `c` for columns or `r` for rows, then how many charts are in each.

| Text | Layout |
|---|---|
| `c1` | One chart |
| `c1,1` | Two, side by side |
| `r1,1` | Two, one above the other |
| `c1,2` | One on the left, two on the right |
| `r2,3` | Two above, three below |

Users choose another one with the layout button, and drag the lines between the charts.

{{shot layout_menu|All layouts, and what the charts share}}

## In step

At the bottom of that menu the user decides what the charts share: the symbol, the timeframe, the crosshair, the place in time, or the dates that are shown. The crosshair is shared from the start: point at a bar in one chart, and the others show the same moment.

## The active chart

One chart is active, with a frame around it. The buttons and drawing tools belong to that one. A click on another chart makes it the active one.

## Small screens

On Android and iOS, three charts are the most, because five would be too small to read. A message tells the user.

## Requests

Each chart asks your source for its own bars, when it is first shown. So your server may get up to five requests at once.

## Without the trading screen

`TradingChart` is a normal widget. Put two of them in a `Row`, each in an `Expanded` and with its own controller. Only the sharing you would then write yourself.

## Next

{{cards /guides/compare-symbols /guides/trading-screen /guides/save-and-load}}
