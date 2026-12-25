---
title: "Example: a small drawing toolbar"
menu: "A drawing toolbar"
picture: fib_drawn
description: "Build your own drawing toolbar for a Flutter chart: trend line, Fibonacci, rectangle, brush, undo and redo in about 40 lines."
---
Choose a tool at the top, then click on the chart. Undo and redo work, also with the keyboard.

{{sample drawing_tools}}

## What to look at

- `controller.activeTool` tells which button to light up.
- After one drawing the tool is off again. `controller.stayInDrawingMode` changes that.

## Read more

{{cards /guides/drawing-tools /lists/drawing-tools}}
