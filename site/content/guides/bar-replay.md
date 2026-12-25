---
title: "Bar replay: play the past again"
menu: "Bar replay"
description: "Go back to any moment in a Flutter chart and let the candles come again one by one, to practise. With code for play, pause and single steps."
---
In a **replay** the chart goes back to a moment in the past and hides everything after it. Then the bars come again, one by one. People use it to practise: what would I have done here?

{{shot bar_replay|The chart as it was 60 bars ago, with buttons to go on}}

<p class="actions"><a class="button" href="/live/?sample=bar_replay" rel="nofollow">Press play</a> <a class="button quiet" href="/samples/bar-replay">All the code</a></p>

## Go back

{{code bar_replay#start}}

`setReplayTime()` takes a moment. The chart shows only bars that had **ended** by then. The indicators do not know the future either: an average at the last bar is what it was at that time.

`endOf()` gives you the end of a bar, because a `Bar` only knows its start.

## Step and play

{{code bar_replay#play}}

- `controller.nextReplayTime` is the moment with one bar more. It is null when there are no more.
- `controller.previousReplayTime` is one bar less.
- `setReplayTime(null)` leaves the replay and shows the present.

## Let the user pick the start

Give `TradingChart.onPickBar` a function. While it is there, a click on a bar calls it with the time of that bar.

## Live prices during a replay

Keep giving them to the chart. It keeps them and does not show them until their time has come. After the replay nothing is missing.

> The [trading screen](/guides/trading-screen) has a replay button, with play, speed and "go to date". With several charts, all of them go back together.

{{shot replay_pick|Choosing the start in tradingchart_ui}}

## Next

{{cards /guides/split-charts /guides/live-prices}}
