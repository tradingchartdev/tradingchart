---
title: "Which chart package do I need?"
menu: "Which package?"
description: "tradingchart_ui, widget, indicators or core? A short comparison with pictures to choose the right Flutter chart package for your app."
---
There are four packages. Most people need only **`tradingchart_ui`**: it contains the other three.

## Two questions

**1. Do you want a complete trading screen?**

Watchlist, search, toolbar, menus and settings, without building them? Then use [tradingchart_ui](/packages/ui).

{{shot watchlist|tradingchart_ui: the whole screen}}

**2. Do you only want a chart inside your own screen?**

With your own buttons, or none? Then use [tradingchart_widget](/packages/widget). Add [tradingchart_indicators](/packages/indicators) if you want more than two moving averages and the volume.

{{shot first_chart|tradingchart_widget: only the chart}}

## Side by side

| | widget | widget + indicators | ui |
|---|---|---|---|
| Chart with 12 types | yes | yes | yes |
| Live prices, history, replay | yes | yes | yes |
| 68 drawing tools | yes | yes | yes |
| SMA, EMA, volume | yes | yes | yes |
| 50 more indicators | | yes | yes |
| Drawing toolbar and menus | | | yes |
| Settings windows | | | yes |
| Watchlist and symbol search | | | yes |
| Up to 5 charts together | | | yes |
| Saves the user's work by itself | | | yes |

You can start with the small one and change later: the chart, its controller and your code around it stay the same.

## And tradingchart_core?

That is the part without Flutter: the bars, the arithmetic and the indicators' base. You need it by itself only for a program **without a screen**, for example a server in Dart that computes an RSI. See [tradingchart_core](/packages/core).

## Next

{{cards /start/first-chart /packages/overview}}
