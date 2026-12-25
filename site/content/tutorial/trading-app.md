---
title: "Tutorial: build a trading app with Flutter"
menu: "Build a trading app"
description: "Build a complete trading app screen in Flutter, step by step: watchlist, live candlestick chart, indicators, your colours and saved settings."
---
In this tutorial you build a complete trading screen: a watchlist with moving prices, a chart, a symbol search, drawing tools and settings. It takes about half an hour, and you can stop after each step with an app that works.

{{shot trading_app|What you have at the end}}

<p class="actions"><a class="button" href="/live/?sample=trading_app" rel="nofollow">Try the finished app</a></p>

**You need:** Flutter, and to know what a `StatefulWidget` is. If words like candle or timeframe are new to you, read [candles and bars](/start/candles-and-bars) first.

## Step 1: a new app

```bash
flutter create my_trading_app
cd my_trading_app
flutter pub add tradingchart_ui
```

## Step 2: where prices come from

The screen asks for prices through a **source**. That is a class of yours with four parts:

| Part | The screen asks |
|---|---|
| `symbols` | What can be shown? |
| `bars()` | Give me the past of this symbol |
| `ticks()` | Tell me each new price of this symbol |
| `quotes()` | Tell me the prices of all symbols in the watchlist |

For now, use a source with made-up prices. Later you change only this class, and nothing else in your app. Make two files in `lib/`.

The first is `sample_data.dart`:

{{code sample_data}}

The second is `sample_source.dart`:

{{code sample_source}}

It is the longest file of the tutorial, and most of it only invents prices. The [guide about sources](/guides/symbol-source) goes through it line by line.

## Step 3: the screen

Now the short part. Replace `lib/main.dart` with this:

{{code trading_screen}}

Run it with `flutter run`:

{{shot trading_screen|The first run: a chart with everything around it}}

You already have a lot. Try these:

- Click **AURORA** at the top to hide the list, and **Indicators** to add one.
- Draw a line with a tool from the bar on the right.
- Click the chart, then type a letter: a symbol search opens.

> **Keep the source in a field.** If you write `source: SampleSource()` inside `build()`, Flutter makes a new one again and again, and each time the screen starts from the beginning.

## Step 4: fill the watchlist

The list on the left is empty. Give it something to start with. Change `build()`:

{{code watchlist#lists}}

A `WatchSection` is a heading with a colour. This is only the start: users add, move and remove symbols themselves.

{{shot watchlist|The watchlist with sections and live prices}}

## Step 5: your colours and indicators

Until now the screen made its own controller. Make one yourself to choose how the first chart looks:

{{code trading_app#colors}}

Colours are written as `0xFF` and then the six letters and digits you know from the web: `#22C55E` becomes `0xFF22C55E`. The `FF` at the front means: not see-through.

Give it to the screen with `controller: controller`, and add `controller.dispose()` in `dispose()`.

## Step 6: remember what the user does

If you close the app now, all drawings and lists are gone. The screen can save everything by itself. It only needs to know **where**. Add a package that keeps small texts on the device:

```bash
flutter pub add shared_preferences
```

Then write a class with two functions, one that reads and one that writes:

{{code trading_app#storage}}

With `storage: DeviceStorage()` the screen saves each change: lists, drawings, indicators, colours, layouts. After a restart everything is back.

## Step 7: put it together

This is the finished `lib/main.dart`, with a button of its own in the top bar:

{{code trading_app}}

Run it on a phone, too. It is the same code, but the buttons move to the bottom:

{{shot phone_screen|The same app on a phone}}

## Step 8: real prices

Everything above stays as it is. Write a new class like `SampleSource` that asks **your** server, and use it in place of the old one. These guides show how:

{{cards /guides/symbol-source /guides/bars-from-a-server /guides/live-prices}}

> **Before you publish an app:** check that you are allowed to show the prices to others. Many data services let you use them yourself, but want an agreement when you pass them on.

## Where to go from here

{{cards /guides/split-charts /guides/own-buttons /guides/translation /guides/custom-indicator}}
