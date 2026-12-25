---
title: "Change the colours of a Flutter chart"
menu: "Colours and themes"
description: "Light and dark charts, your own candle colours, grid, text size and line width. How ChartTheme works, with an example to copy."
---
Everything about the look is in a `ChartTheme`. Two are ready: `ChartTheme.dark` and `ChartTheme.light`.

{{shot chart_colors|A light chart with blue and orange candles}}

<p class="actions"><a class="button" href="/live/?sample=chart_colors" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/chart-colors">All the code</a></p>

## Your own colours

Take one of the two and change what you want with `copyWith`:

{{code chart_colors#theme}}

Colours are numbers: `0x`, two digits for how solid it is, then the six you know from the web. `0xFF1E88E5` is a solid blue, `0x661E88E5` the same blue, half see-through. If you have a Flutter `Color`, use `color.toARGB32()`.

## Light and dark

Change the theme at any time. The chart draws itself again:

{{code chart_colors#switch}}

To follow the device, look at `Theme.of(context).brightness` and set the theme when it changes.

## What you can change

| Name | What it is |
|---|---|
| `background`, `grid`, `text` | The basics |
| `upColor`, `downColor` | The body of a candle that rose or fell |
| `upWickColor`, `downWickColor` | The thin lines of a candle |
| `volumeUpColor`, `volumeDownColor` | The volume at the bottom |
| `lineColor`, `lineWidth` | The line of a line chart |
| `areaTopColor`, `areaBottomColor` | The shade of an area chart |
| `textSize` | The size of the numbers on the axes |
| `showGrid`, `showPriceLine`, `showCountdown` | Switches |
| `showOhlc`, `showChange`, `showIndicatorValues` | What the top left corner says |

The full list is on the page of `ChartTheme`.

## Think of people who do not see red and green

About one man in twelve cannot tell them apart well. Blue and orange, as above, work for nearly everybody. Or let users choose: `tradingchart_ui` has a settings window for it.

{{shot chart_settings|The settings of tradingchart_ui}}

## The screen around it

In `tradingchart_ui` the toolbar, lists and menus take their colours from the same theme. Change the chart, and the rest follows.

{{shot light_look|The whole screen in light colours}}

## Next

{{cards /guides/labels-and-crosshair /guides/save-and-load /guides/chart-types}}
