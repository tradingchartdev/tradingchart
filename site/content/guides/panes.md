---
title: "Several panes in one chart"
menu: "Panes"
description: "Put indicators such as RSI, MACD and volume below the price, stack them, change their order and height, and let one fill the whole chart."
---
A **pane** is a part of the chart with its own price axis. The bars are in the main pane. Indicators such as the RSI open a new one below. All panes share the time at the bottom, and they move together.

{{shot panes|Four panes: price, two indicators in one, MACD, and volume}}

<p class="actions"><a class="button" href="/live/?sample=panes" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/panes">All the code</a></p>

## Arrange them with code

{{code panes#panes}}

| Function | What it does |
|---|---|
| `addIndicator()` | Adds one where it belongs, or in the pane you name |
| `moveIndicator()` | Moves one to another pane, or to a new one |
| `movePane()` | Changes the order |
| `resizePanes()` | Sets the heights. They are shares: 3 is three times as high as 1 |
| `maximizePane()` | One pane fills the chart. Null brings the others back |

`controller.panes` tells you which panes there are. The first one is always called `main`.

## What the user can do

- **Drag the line** between two panes to change their heights.
- Use the **arrows** in the corner to move a pane up or down.
- Remove the last indicator of a pane, and the pane closes.

## Saving

Panes, their order, heights and scales are part of the [template](/guides/save-and-load). You do not have to save them yourself.

## Next

{{cards /guides/indicators /guides/price-scales /guides/save-and-load}}
