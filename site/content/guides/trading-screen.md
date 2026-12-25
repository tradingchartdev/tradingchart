---
title: "A complete trading screen in one Flutter widget"
menu: "The trading screen"
description: "TradingTerminal gives a Flutter app a watchlist, symbol search, live chart, drawing toolbar, indicators and settings. What it does and how to use it."
---
`TradingTerminal` is a whole screen in one widget. You give it a [source of prices](/guides/symbol-source), and it does the loading, the live prices, the menus and the saving.

{{shot watchlist|TradingTerminal with a filled watchlist}}

<p class="actions"><a class="button" href="/live/?sample=watchlist" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/trading-screen">All the code</a></p>

## The shortest version

{{code trading_screen#screen}}

It fills the room it gets, needs a `MaterialApp` (or another app widget) above it, and follows the size of the screen.

## What is on it

| Where | What |
|---|---|
| Left | [Watchlists](/guides/watchlists) with live prices |
| Top | Symbol, compare, timeframe, chart type, indicators, replay, undo, [layouts](/guides/split-charts), light or dark, settings |
| Right | The drawing tools in 10 families, magnet, lock, hide, and a list of everything on the chart |
| Middle | One to five charts |

{{shot timeframe_menu|Timeframes from one second to twelve months, with favourites}}

{{shot object_tree|Everything on the chart in one list: rename, hide, lock, delete}}

## The most used settings

| Name | What it does |
|---|---|
| `source` | Your prices. The only one you must give |
| `storage` | Where the user's work is [kept](/guides/save-and-load). Without it, it is forgotten when the app closes |
| `initialSymbol`, `initialTimeframe` | What to show the first time |
| `initialWatchlists`, `initialLayout` | The first lists and charts |
| `controller` | Your own controller for the first chart, for [colours](/guides/colors-and-themes) and indicators |
| `actions`, `chartOverlay`, `watchlistFooter` | [Your own buttons](/guides/own-buttons) and pictures |
| `translate` | [Another language](/guides/translation) |
| `onError` | Hears about failed requests |

"Initial" means: only while nothing is saved. After that, what the user did counts.

## Show a symbol from outside

If a news item or a message should open a chart, use a `SymbolOpener`:

{{code open_symbol#opener}}

## If you want to build more yourself

`TradingChartScaffold` is the same screen without a source, lists and saving. You load the bars, and it gives you the bars of buttons, the tools and the settings.

{{code chart_scaffold#build}}

{{shot chart_scaffold|TradingChartScaffold: toolbars, and your own data}}

## Next

{{cards /guides/symbol-source /guides/watchlists /guides/own-buttons /guides/phones-and-tablets}}
