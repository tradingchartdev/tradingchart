---
title: "What is tradingchart?"
description: "A plain introduction to tradingchart, a free set of Flutter packages for candlestick charts: what it does, what it does not do, and who it is for."
---
tradingchart is a set of free packages for Flutter that draw **price charts**: the kind you see in apps for shares, coins or currencies. You give it a list of prices. It draws the chart, and the user can move it, zoom it, add indicators and draw on it.

{{shot indicators|A chart made with tradingchart}}

## What you get

- **A chart widget.** `TradingChart` goes anywhere in your app, like any other widget.
- **A complete trading screen.** `TradingTerminal` has the chart and everything around it: a watchlist, a symbol search, timeframes, a drawing toolbar and settings.
- **[53 indicators](/lists/indicators)** such as RSI, MACD and Bollinger bands.
- **[68 drawing tools](/lists/drawing-tools)** such as trend lines and Fibonacci levels.
- **[12 chart types](/guides/chart-types)**, from candles to a simple line.

It runs wherever Flutter runs: Android, iOS, the web, macOS, Windows and Linux.

## What you bring

**The prices.** The packages never contact a server. They do not know where your prices come from, and they do not care: a file, your own server, or a data service that you have an account with.

That is on purpose. You stay free to choose, and no data leaves your app without you knowing. While you learn, use the [made-up prices](/samples/first-chart) that all samples on this site use.

## What it does not do

- It has no prices of its own.
- It does not buy or sell anything. It shows prices.
- It gives no advice about money.

## Who this is for

This site is for **developers** who build apps with Flutter. You do not have to know anything about trading. If you can make a new Flutter app and run it, you can follow every page here. New words are explained the first time they come up, starting with [candles and bars](/start/candles-and-bars).

Good to know if you compare packages:

- It uses no other packages besides Flutter itself.
- It is open source under the Apache 2.0 license, so you may use it in apps that you sell.
- It is young. Names can still change between versions, and the changelog of each package says so when they do.

## Next

{{cards /start/candles-and-bars /start/install /start/first-chart}}
