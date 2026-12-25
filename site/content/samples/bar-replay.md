---
title: "Example: replay the past bar by bar"
menu: "Bar replay"
description: "A Flutter chart that goes back 60 candles and plays them again, with buttons for play, pause and one step. Complete example code."
---
Press play, and the past comes again, one bar every 0.4 seconds.

{{sample bar_replay}}

## What to look at

- The average is computed as if the later bars did not exist.
- `controller.nextReplayTime` is null at the end, so the timer has nothing more to do.

## Read more

{{cards /guides/bar-replay}}
