---
title: "Load older bars while the user scrolls"
menu: "Load older bars"
description: "Endless scrolling for a Flutter chart: start with a few hundred candles and load older ones from your server when the user drags to the left."
---
Do not load ten years of prices at the start. Load what fits on a screen or two, and get more when the user drags into the past.

{{shot load_history|Drag to the right to see older bars: the number at the top grows}}

<p class="actions"><a class="button" href="/live/?sample=load_history" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/load-history">All the code</a></p>

## The chart asks, you answer

{{code load_history#chart}}

`TradingChart.onNeedHistory` is called when the user comes near the oldest bar. It gives you the time of that bar. Get the bars **before** it and put them in front with `prependBars()`. The picture does not jump: the bars on the screen stay where they are.

The rules are simple:

- It is called **once at a time**. While your function works, it is not called again.
- If you add **no bars**, the chart understands that there are none left, and stops asking until the next `setBars()`.
- Bars must be **older** than the oldest one, and in order, oldest first.

## What your server needs

A way to ask for "300 bars before this time". In the sample, a function plays the server:

{{code load_history#server}}

Most price services have this. The name differs: `before`, `endTime`, `to` or `until`.

## How many at once?

Between 300 and 1,000 is good. Fewer, and the user waits often. Many more, and the first answer takes long. For the chart itself the number does not matter: it is as fast [with 200,000 bars](/help/speed) as with 10,000.

## Next

{{cards /guides/bars-from-a-server /guides/symbol-source}}
