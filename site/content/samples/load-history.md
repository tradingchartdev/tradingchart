---
title: "Example: load older candles on scroll"
menu: "Load older bars"
description: "Endless scrolling in a Flutter chart: older candles are loaded from a server when the user drags to the left. Complete example code."
---
The chart starts with 300 bars. Drag it to the right, and it gets 300 more each time you come near the end.

{{sample load_history}}

## What to look at

- `barsBefore()` plays the server, with half a second of waiting.
- `prependBars()` puts the older bars in front, and the picture stays where it is.
- When the server has no more, the chart stops asking by itself.

## Read more

{{cards /guides/load-history}}
