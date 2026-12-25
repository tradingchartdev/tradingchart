---
title: "Example: toolbars around your own data"
menu: "The chart scaffold"
description: "TradingChartScaffold gives a Flutter chart its toolbars, tools and settings while your app loads the bars and keeps the lists."
---
Between a bare chart and the complete screen: the toolbars are there, and the data is up to you.

{{sample chart_scaffold}}

## What to look at

- `onTimeframe` is called when the user chooses one. Load its bars and rebuild.
- Without `leftBuilder` there is no list on the left.

## Read more

{{cards /guides/trading-screen /start/which-package}}
