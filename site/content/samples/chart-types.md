---
title: "Example: switch between chart types"
menu: "Chart types"
description: "A Flutter chart with a menu to switch between candlestick, line, area, bars, Heikin Ashi and seven other chart types while it runs."
---
A menu with all twelve types. The zoom stays as it is when you change.

{{sample chart_types}}

## What to look at

- `ChartType.values` has all types, so the menu makes itself.
- `ListenableBuilder` rebuilds only the menu when the controller changes.

## Read more

{{cards /guides/chart-types}}
