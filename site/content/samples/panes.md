---
title: "Example: a chart with several panes"
menu: "Panes"
description: "A Flutter chart with four panes: price, RSI with a second indicator, MACD and volume. Shows how to stack, move and resize panes in code."
---
Four panes that move together. Drag the lines between them to change their heights.

{{sample panes}}

## What to look at

- `moveIndicator()` takes the volume out of the main pane.
- `StochRsi` joins the pane of the RSI.
- `resizePanes()` takes shares, not pixels.

## Read more

{{cards /guides/panes}}
