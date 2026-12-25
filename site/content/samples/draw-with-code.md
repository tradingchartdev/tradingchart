---
title: "Example: draw lines and zones with code"
menu: "Draw with code"
description: "Put a trend line, a price level, a coloured zone and a text on a Flutter chart from your Dart code. Users can still move them."
---
These drawings come from the program, not from the user. They can still be moved.

{{sample draw_with_code}}

## What to look at

- An `Anchor` is a time and a price, so a drawing keeps its place when the chart moves.
- Set `locked: true` in a `Drawing` that nobody should move.

## Read more

{{cards /guides/drawing-tools}}
