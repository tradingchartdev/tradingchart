---
title: "Example: open a symbol from a news item"
menu: "Open a symbol"
description: "Change the symbol and timeframe of the trading screen from your own Flutter code, for example when a user taps a news item."
---
Two news items at the top. Press one, and the chart shows what it is about.

{{sample open_symbol}}

## What to look at

- A `SymbolOpener` is like a remote control: make it once, give it to the screen, and call `open()`.
- If a chart shows that symbol already, that chart becomes the active one.

## Read more

{{cards /guides/trading-screen}}
