---
title: "Example: a live candlestick chart"
menu: "Live prices"
description: "A Flutter chart with real-time prices: the last candle moves with each tick and a new one starts every minute. Ready for your WebSocket."
---
The last candle moves four times a second, and each minute a new one begins.

{{sample live_prices}}

## What to look at

- `addTick()` decides whether a price changes the last bar or starts a new one.
- `updateLast()` gives that bar to the chart.
- The subscription is cancelled in `dispose()`.
- To use your own prices, replace `priceStream()` and nothing else.

## Read more

{{cards /guides/live-prices /guides/symbol-source}}
