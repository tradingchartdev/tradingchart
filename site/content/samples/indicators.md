---
title: "Example: RSI, MACD and Bollinger bands"
menu: "Indicators"
description: "Flutter example with an EMA, Bollinger bands, RSI and MACD on one chart, and a menu that adds any of the 53 indicators."
---
Four indicators at the start, and a plus button that adds any other.

{{sample indicators}}

## What to look at

- Overlays and panes sort themselves out.
- The menu is made from `indicatorCatalog`, so it always has every indicator.
- An indicator with the same settings can be there only once, so the code checks first.

## Read more

{{cards /guides/indicators /lists/indicators}}
