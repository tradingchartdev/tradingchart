---
title: "Write a custom drawing tool"
menu: "Your own drawing tool"
description: "Add your own drawing tool to a Flutter chart: say how many points it has and what to draw. Moving, selecting, undo and saving come for free."
---
A drawing tool turns a few points into lines and areas. You write that part. Placing, moving, selecting, undo and saving work by themselves.

{{shot custom_tool|A house, because we can}}

<p class="actions"><a class="button" href="/live/?sample=custom_tool" rel="nofollow">Draw a house</a> <a class="button quiet" href="/samples/custom-tool">All the code</a></p>

## The tool

{{code custom_tool#tool}}

Three parts are enough:

- **`type`** is its name.
- **`anchorCount`** is how many points the user places. With -1 there is no limit, and a double click ends the drawing.
- **`build()`** gives back what to draw.

## The shapes

| Shape | What it is |
|---|---|
| `Segment` | A line between two points, or on to the edge |
| `Polyline` | A line through many points |
| `Polygon` | A closed outline |
| `FillShape` | A filled area |
| `Ellipse`, `Arc` | Round things |
| `TextShape` | A text |

Without a colour of its own, a shape takes the colours of the drawing's `DrawingStyle`. So users can change them.

`PaneSpace.toPixel()` turns an `Anchor` into pixels. `y` grows **downwards**, as everywhere on a screen.

## Register and use it

{{code custom_tool#use}}

Now `controller.startDrawing('house')` works like for any other tool.

## In the toolbar

With `tradingchart_ui`, give `TradingTerminal.families` the list `toolFamilies` and a family of yours: `[...toolFamilies, (name: 'Mine', tools: ['house'])]`.

## If a tool is missing

Someone may open drawings that were made with a tool their version of your app does not have. Those are not lost: they are not shown, and they are saved again as they were.

## Next

{{cards /guides/drawing-tools /guides/custom-indicator}}
