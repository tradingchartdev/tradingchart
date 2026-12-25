---
title: "Example: write your own indicator"
menu: "Your own indicator"
description: "A complete custom indicator in Dart for a Flutter chart: a channel of the highest high and lowest low, with a shaded area."
---
A band between the highest high and the lowest low of the last 20 bars.

{{sample custom_indicator}}

## What to look at

- `compute()` starts at `fromIndex`, so a new price costs almost nothing.
- `fills` shades the room between both lines.

## Read more

{{cards /guides/custom-indicator}}
