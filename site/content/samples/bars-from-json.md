---
title: "Example: candles from JSON"
menu: "Bars from JSON"
description: "Read candles from JSON in Dart and show them in a Flutter chart: dates to milliseconds, numbers to doubles, and zoom to fit all bars."
---
A server sends text, and the chart wants bars. This is the step between them.

{{sample bars_from_json}}

## What to look at

- `readBars()` is the only part you change for another server.
- The `Z` at the end of the time makes it UTC.
- `showTimes()` zooms so that all twelve bars fill the screen.

## Read more

{{cards /guides/bars-from-a-server}}
