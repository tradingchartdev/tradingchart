---
title: "Watchlists with live prices"
menu: "Watchlists"
description: "A watchlist for your Flutter app: sections, colours, live prices, sorting, flags and columns. How to fill it and what users can change."
---
A **watchlist** is the list of symbols somebody wants to keep an eye on. The trading screen has it on the left, with moving prices.

{{shot watchlist|A list with two sections}}

<p class="actions"><a class="button" href="/live/?sample=watchlist" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/watchlist">All the code</a></p>

## The first lists

{{code watchlist#lists}}

A `Watchlist` has a name and entries. An entry is a `WatchSymbol`, with the id of a symbol of your source, or a `WatchSection`, a heading with a colour.

These are used until the user changes something. Then the user's lists are saved in the [storage](/guides/save-and-load).

## What users can do

- Make more lists, rename them and delete them.
- Drag symbols and sections to another place.
- Sort by name, price or change.
- Give a symbol a coloured flag.
- Choose the columns: price, change, percent, volume, extended hours.
- Click a symbol to show it in the active chart.

## More information, more columns

Volume and the prices before and after trading hours only show when your `SymbolQuote` has them: `volume` and `extendedPrice`.

With `SymbolInfo.groups` you give a symbol qualities, such as a sector or a country. Users can then group the list by them.

## Pictures

`TradingTerminal.logoBuilder` gives each symbol a picture. Without it, it is the first letter in a circle.

## Under the list

`TradingTerminal.watchlistFooter` puts something small at the bottom, and `TradingTerminal.watchlistDrawer` something bigger with a height that the user can drag, such as news.

## Next

{{cards /guides/symbol-source /guides/own-buttons /guides/split-charts}}
