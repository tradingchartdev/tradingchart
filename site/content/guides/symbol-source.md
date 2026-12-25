---
title: "Connect your prices: the SymbolSource"
menu: "Connect your prices"
description: "How the trading screen gets its symbols, candles, live ticks and quotes from your server. The four functions explained with a working example."
---
The trading screen asks **your** class for everything it shows. That class is a `SymbolSource`. For a list of symbols that you know at the start, extend `ListSymbolSource`: it already has the search.

## 1. The symbols

{{code sample_source#symbols}}

A `SymbolInfo` needs only an `id`, the name your server knows. The rest is for people: a longer text, a category that becomes a tab in the search, and `precision`, the digits after the point.

{{shot symbol_search|Categories become tabs in the search}}

## 2. The past

{{code sample_source#bars}}

`bars()` is asked for one **page** at a time:

- Without `before`: the newest bars.
- With `before`: those just before that time.
- An **empty list** means: there are no more.

`timeframes` says what your server has. The screen offers many more and builds them itself: from 1 minute it makes 5, 15 and 45 minutes, from days it makes weeks and months. For most apps one minute, one hour and one day are enough.

## 3. The live prices

{{code sample_source#live}}

`ticks()` is for the chart: every price of one symbol, as a `Stream`. `quotes()` is for the watchlist: first **all** symbols that were asked for, then only those that changed.

A `SymbolQuote` needs the price. With `previousClose` the list can also show the change.

## When something breaks

Let it throw. If `bars()` throws an error, the user sees a message with a button to try again. If a stream ends or fails, the screen opens it again after a while and loads what was missed. You do not have to write that.

To hear about it, use `TradingTerminal.onError`.

## Thousands of symbols

Then do not load them all. Implement `SymbolSource` itself, with two more functions: `search()` asks your server, and `lookup()` gives the symbols of a saved list.

## Three tips

1. **Keep the source in a field** of your `State`. A new one starts the screen again.
2. **One connection.** If many symbols come over one WebSocket, open it once in the source and share it, not once for each `ticks()`.
3. **Keep bars you have loaded** in memory, or on the device. If your source is also a `SavedBarsSource`, the chart shows the kept bars at once and asks for new ones after that.

## Next

{{cards /guides/bars-from-a-server /guides/live-prices /guides/trading-screen}}
