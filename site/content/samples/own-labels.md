---
title: "Example: currency, dates and legend"
menu: "Your own labels"
picture: crosshair
description: "Show prices with a dollar sign, short dates under the crosshair and your own text in the corner of a Flutter chart."
---
Move the mouse over the chart: the text in the corner follows the bar under it.

{{sample own_labels}}

## What to look at

- The three functions are `static`, so they are the same object at every build.
- `legendBuilder` gets null when there are no bars yet.

## Read more

{{cards /guides/labels-and-crosshair}}
