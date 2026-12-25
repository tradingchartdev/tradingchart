---
title: "Save charts and drawings in Flutter"
menu: "Save and load"
description: "Keep the indicators, colours and drawings of a chart as JSON on the device or a server, and load them again. For one chart or the whole screen."
---
Users put work into a chart: indicators, colours, lines. They expect to find it again tomorrow. Everything can be written as **JSON**, a text that you can keep anywhere.

{{shot save_chart|Add averages, save, change something, and load}}

<p class="actions"><a class="button" href="/live/?sample=save_chart" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/save-chart">All the code</a></p>

## Two parts

| Part | What is in it | Keep it |
|---|---|---|
| `controller.template` | Colours, chart type, indicators, panes, scales | Once, for all symbols |
| `controller.drawings` | What the user has drawn | For **each symbol** |

They are apart because a line at 184 only makes sense on the symbol it was drawn on.

{{code save_chart#save}}

An `IndicatorRegistry` knows how to make an indicator from its saved name. `catalogFactories` has all that come with the packages. Add [your own](/guides/custom-indicator) with `IndicatorRegistry({...catalogFactories, 'mine': Mine.fromJson})`.

## When to save

`TradingChart.onDrawingsChanged` is called after each change, not while the user is still dragging. Save the drawings there. For the rest, listen to the controller.

## Another symbol

When you show another symbol, do both: `setDrawings()` with its drawings, then `setBars()` with its bars. The steps for undo start fresh, too.

## The whole screen

With `TradingTerminal` you only say **where** to keep things. Two functions are enough:

{{code trading_app#storage}}

The screen saves by itself, a moment after each change: watchlists, drawings for each symbol, layouts, favourites, colours. If something saved is broken, it keeps a copy of it before it writes over it.

To keep it on a server, so that users find it on all their devices, let `read` and `write` talk to your server instead.

{{shot saved_layouts|Users can also save several layouts under names}}

## Next

{{cards /guides/trading-screen /guides/custom-indicator}}
