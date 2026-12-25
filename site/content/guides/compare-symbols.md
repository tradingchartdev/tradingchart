---
title: "Compare several symbols in one Flutter chart"
menu: "Compare symbols"
description: "Lay up to five other symbols over a Flutter chart as lines, in percent, so that shares with very different prices can be compared."
---
Which one did better this month? Prices do not tell you: one share costs 27 and another 412. In **percent** they can be compared.

{{shot compare_symbols|Three symbols that all start at 0 percent at the left edge}}

<p class="actions"><a class="button" href="/live/?sample=compare_symbols" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/compare-symbols">All the code</a></p>

## Add a symbol

{{code compare_symbols#compare}}

Two steps for each one: `addCompared()` says that it is there and in which colour, and `setComparedBars()` gives its bars. Up to five are possible.

With the first one, the scale changes to percent. All lines begin at 0 at the left edge of the screen. When the user moves the chart, the left edge is another day, and the lines begin there. Remove the last one, and the old scale is back.

## Good to know

- Load the bars in the **same timeframe** as the chart.
- They are matched by **time**. If one market was closed, its line just goes on.
- Live prices: `updateCompared()` works like `updateLast()`.
- After you load older bars for the chart, load them for the compared symbols, too.

> In the [trading screen](/guides/trading-screen) users add symbols themselves with the Compare button. You write nothing: the screen asks your source for the bars.

{{shot compare_search|Choosing a symbol to compare in tradingchart_ui}}

## Next

{{cards /guides/price-scales /guides/split-charts}}
