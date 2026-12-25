---
title: "Chart is empty, wrong or slow? Common mistakes"
menu: "Common mistakes"
description: "Fix a Flutter chart that stays empty, shows 1970, has bars in the wrong order, starts again by itself or gets slow. Causes and solutions."
---
## The chart is empty

- **There are no bars yet.** Call `setBars()`. If the bars come later, that is fine: the chart shows them when they are there.
- **It has no room.** In a `Column` it needs an `Expanded`, or a `SizedBox` with a height. Flutter then writes about "unbounded height" in the console.

## All bars are in January 1970

Your times are in seconds, and the chart wants **milliseconds**. Multiply by 1000.

## An error says that bars are out of order

Bars go from the oldest to the newest, and no time may be there twice. Many servers send the newest first: use `.reversed.toList()`.

## The bars are some hours off

- The chart shows UTC until you set a [time zone](/guides/labels-and-crosshair).
- `DateTime.parse('2026-11-02 14:00')` reads the time **of the device**. Write a `Z` at the end if it means UTC.

## Everything starts again by itself

Something is made in `build()` that should be made once: the controller, or the source of the trading screen. Make them fields of the `State`.

## The controller was used after being disposed

A price came in after the screen had closed. Cancel your stream or timer in `dispose()`, **before** `controller.dispose()`.

## An indicator is already on the chart

The same indicator with the same settings can be there only once. Look first with `indexOfIndicator()`: it is below 0 when it is not there.

## A saved chart does not load

Give the `IndicatorRegistry` all indicators that may be in it: `catalogFactories`, and [your own](/guides/custom-indicator).

## The digits are wrong

`1.08` should be `1.08342`? Set `pricePrecision: 5` in the controller, or `precision` in the `SymbolInfo`.

## It is slow

- Measure with `flutter run --profile`. The debug mode is many times slower.
- Is a formatter written inside `build()`? [Put it outside](/guides/labels-and-crosshair).
- Does your own indicator start at 0 instead of `fromIndex`? [Read the one rule](/guides/custom-indicator#the-one-rule-to-remember).

## Still stuck?

Open an [issue on GitHub](https://github.com/tradingchartdev/tradingchart/issues) with a small program that shows it.
