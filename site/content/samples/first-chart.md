---
title: "Example: a simple candlestick chart"
menu: "A first chart"
description: "The smallest complete Flutter candlestick chart: a controller, a list of bars and one widget. Good as a start for your own app."
---
The smallest program with a chart. Everything else builds on it.

{{sample first_chart}}

## What to look at

- The controller is made once, as a field of the `State`.
- `setBars()` gets the whole list, oldest bar first.
- `dispose()` frees it again.

## Read more

{{cards /start/first-chart /start/candles-and-bars}}
