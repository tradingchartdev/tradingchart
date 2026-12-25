---
title: "What are candles and bars?"
menu: "Candles and bars"
description: "Candlestick charts explained for programmers: what open, high, low, close and volume mean, what a timeframe is, and how a bar looks in Dart."
---
Prices change all the time, sometimes many times a second. Nobody can read a list of a million prices. So a chart cuts time into equal pieces and shows a summary of each piece. That summary is a **bar**.

## Four prices and an amount

A bar has these numbers:

| Name | Meaning |
|---|---|
| **time** | When this piece of time starts |
| **open** | The first price in it |
| **high** | The highest price in it |
| **low** | The lowest price in it |
| **close** | The last price in it |
| **volume** | How much was traded in it. It may be left out |

Together they are often called **OHLCV**, after the first letters.

## The candle

A **candle** is a way to draw a bar:

- The thick part, the **body**, goes from open to close.
- The thin lines, the **wicks**, reach up to the high and down to the low.
- It is **green** when the price rose (close above open) and **red** when it fell.

{{shot type_candles|Candles: green when the price rose, red when it fell}}

One look at a candle tells you where the price began, where it ended and how far it went in between. That is why they are so popular. There are [eleven other ways](/guides/chart-types) to draw the same bars.

## The timeframe

How long is one bar? That is the **timeframe**, also called the interval. In a 5 minute chart each bar is 5 minutes long. In a daily chart, one day.

Twelve bars of 5 minutes make one bar of 1 hour: take the first open, the highest high, the lowest low, the last close, and add up the volume. The package can do that for you with `joinBars()`.

## In Dart

A bar is a `Bar`. This is how the samples make their prices, with a little randomness:

{{code sample_data}}

Three things to remember:

1. **Times are UTC, in milliseconds.** That is what `millisecondsSinceEpoch` gives you. The chart shows UTC too, until you tell it your time zone with `TradingChart.timeZoneOffset`.
2. **Oldest first.** The first bar in the list is the oldest one.
3. **`time` is the start of the bar**, not its end.

> The last bar is special: its time is not over yet. Its close is the price right now, and it changes with every new price. How to do that is in [live prices](/guides/live-prices).

## Next

{{cards /start/install /start/first-chart}}
