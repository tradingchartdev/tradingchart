---
title: "Drawing tools: trend lines and Fibonacci in Flutter"
menu: "Drawing tools"
description: "Let users draw trend lines, Fibonacci levels, shapes and text on a Flutter chart, with undo, a magnet and keys. Or make drawings with code."
---
People draw on charts: a line under a rising price, a box around an important area, a note. There are 68 tools for that, and they all work with a mouse and with a finger.

{{shot fib_drawn|Fibonacci levels, drawn with two clicks}}

<p class="actions"><a class="button" href="/live/?sample=drawing_tools" rel="nofollow">Draw something</a> <a class="button quiet" href="/samples/drawing-tools">All the code</a></p>

## Start a tool

`startDrawing()` takes the name of a tool. The next clicks or taps on the chart place its points. Here is a small toolbar with six tools, undo and redo:

{{code drawing_tools#buttons}}

The names are in the [list of all tools](/lists/drawing-tools).

## What works by itself

| The user | What happens |
|---|---|
| clicks a drawing | It is selected, with handles at its points |
| drags it, or a handle | It moves |
| presses Delete | It is removed |
| presses Ctrl or Cmd and Z | Undo. With Shift: redo |
| presses Ctrl or Cmd and C, then V | Copy and paste |
| presses Esc | Stops drawing |
| holds Shift | Lines keep to steps of 45 degrees |

On a touch screen the finger would hide the point. So the point sits a little beside the finger while you drag it.

## Helpers for your buttons

- `controller.magnet` with `MagnetMode.strong` lets points snap to the open, high, low and close of the bars.
- `controller.stayInDrawingMode` keeps the tool active, for many lines in a row.
- `controller.lockAll` protects the drawings, and `controller.hideAll` hides them.
- `removeAllDrawings()` clears the chart. It can be undone.

## Make drawings with code

You can draw for the user, such as a line at a price that matters:

{{code draw_with_code#draw}}

{{shot draw_with_code|These drawings were made with code. The user can move them}}

A `Drawing` has:

- **id**: a name you choose. Each one once per chart.
- **tool**: which tool draws it.
- **anchors**: its points. Each `Anchor` is a time and a price, so a drawing stays at the right place when the chart moves, and in every timeframe.
- **style**: colours, width and kind of line, in a `DrawingStyle`.
- **props**: what only this tool has, such as the text of a note.

Set `locked` if the user should not move it.

## The whole toolbar

With `tradingchart_ui` there is nothing to build. The toolbar has all tools in 10 families, favourites, a bar for the colours of the selected drawing, and a settings window.

## Save them

Drawings belong to a symbol: a line at 184 makes no sense on a chart where prices are around 60. [Save and load](/guides/save-and-load) shows how.

## Next

{{cards /lists/drawing-tools /guides/save-and-load /guides/custom-drawing-tool}}
