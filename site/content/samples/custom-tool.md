---
title: "Example: write your own drawing tool"
menu: "Your own drawing tool"
description: "Add a new drawing tool to a Flutter chart in 30 lines of Dart: two points in, a filled shape out. Moving, undo and saving included."
---
Press the house at the top, then click two corners on the chart.

{{sample custom_tool}}

## What to look at

- `build()` gets the points and gives back shapes. It never paints by itself.
- Select the house and drag a corner: nothing in the code deals with that.

## Read more

{{cards /guides/custom-drawing-tool}}
