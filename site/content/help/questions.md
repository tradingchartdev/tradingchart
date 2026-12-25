---
title: "Common questions about tradingchart"
menu: "Questions"
description: "Is it free? Where do prices come from? Can I use it in an app I sell? Does it work on the web? Short answers about the Flutter chart packages."
---
## Is it free?

Yes. It is open source under the Apache 2.0 license. There is no key and no limit.

## May I use it in an app that I sell?

Yes. Keep the license text with it, as Flutter does by itself on the page of licenses.

## Where do the prices come from?

From you. The packages have no prices and never contact a server. See [connect your prices](/guides/symbol-source).

## Which services can I use for prices?

Any that you can read with Dart. It must give you open, high, low and close for each time, and for live charts a stream. Before you show prices to others, read the terms of the service: many ask for an agreement.

## Can users buy and sell with it?

No. It draws charts. If your app can place orders, you can add your own buttons with [`chartOverlay`](/guides/own-buttons).

## Does it work on the web?

Yes, and all samples on this site run there. Also on Android, iOS, macOS, Windows and Linux.

## Do I need a state management package?

No. `TradingChartController` is a `ChangeNotifier`, a part of Flutter. It works with whatever you use, and without anything.

## Does it need Material?

No. The samples use it for the bar at the top. The chart works in any Flutter app.

## Can I show something other than shares?

Everything that has a value at a time: temperatures, visitors of a website, power use. If you have only one value for each time, use it for open, high, low and close, and choose the [line type](/guides/chart-types).

## Can I hide the axes for a tiny chart in a list?

Not at the moment. It is made for charts that people look into. For a tiny line without axes, a `CustomPaint` with a few lines of code is lighter.

## How do I get help?

Look at [common mistakes](/help/common-mistakes) first. If that does not help, open an [issue on GitHub](https://github.com/tradingchartdev/tradingchart/issues) with a small program that shows the problem.

## How can I help the project?

Tell us what you miss, improve a page (there is a link at the bottom of each), or give the packages a like on pub.dev, so that others find them.
