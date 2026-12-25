---
title: "Add your own buttons, logo and menus"
menu: "Your own buttons"
description: "Make the trading screen your own: buttons in the top bar, a logo over the chart, lines in the menus and anything under the watchlist."
---
The trading screen has places for your own things, so you do not have to change the package.

{{shot own_buttons|A button in the top bar, a name on the chart, and a text under the list}}

<p class="actions"><a class="button" href="/live/?sample=own_buttons" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/own-buttons">All the code</a></p>

## All of them in one example

{{code own_buttons#own}}

## The places

| Name | Where |
|---|---|
| `actions` | Buttons in the top bar. On a phone they are in the menu |
| `chartOverlay` | Anything over each chart. It gets the chart and its symbol |
| `chartMenu` | Lines in the menu of the chart, with the price that was clicked |
| `drawingMenu` | Lines in the menu of a drawing |
| `indicatorMenu` | Lines in the menu of an indicator |
| `watchlistMenu` | Lines in the menu of a symbol |
| `watchlistFooter`, `watchlistDrawer` | Under the watchlist |

All of these are settings of `TradingTerminal`.

> Put a picture over the chart in an `IgnorePointer`. Otherwise the user cannot drag the chart where the picture is.

## Buttons that fit in

`UiButton` looks like the other buttons and follows the light and dark colours. `UiIcons` has the icons that the screen itself uses. Any other widget works as well.

## Next

{{cards /guides/colors-and-themes /guides/translation /guides/trading-screen}}
