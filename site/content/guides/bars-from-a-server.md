---
title: "Candles from a JSON or REST API in Flutter"
menu: "Bars from a server"
description: "Turn the JSON of any price API into candles for a Flutter chart: field names, dates, time zones, seconds or milliseconds, and the right order."
---
Almost every price service sends **JSON**: text with names and values. The only work is to turn that into a list of `Bar`.

{{shot bars_from_json|Twelve days, read from JSON}}

<p class="actions"><a class="button" href="/live/?sample=bars_from_json" rel="nofollow">Try it</a> <a class="button quiet" href="/samples/bars-from-json">All the code</a></p>

## The text

This is what a server may send:

{{code bars_from_json#json}}

## The reading

{{code bars_from_json#read}}

`num` is on purpose: a server may send `50` for one price and `50.1` for the next. Dart reads the first as an `int` and the second as a `double`, and `toDouble()` takes both.

## Getting it from the internet

Add the package [http](https://pub.dev/packages/http) with `flutter pub add http`. Its function `get` gives you an answer, and the text you need is in its `body`. Give that to `readBars`. Do it in `initState` or behind a button, never in `build()`.

## Check these four things

Nearly every chart that looks wrong has one of these:

| Check | Why |
|---|---|
| **Seconds or milliseconds?** | A `Bar` wants milliseconds. If all your bars are in January 1970, multiply by 1000 |
| **UTC?** | `DateTime.parse('2026-11-02')` means midnight **where the phone is**. With `T00:00:00Z` at the end it means UTC |
| **Oldest first?** | Many services send the newest first. Then use `.reversed.toList()` |
| **Numbers as text?** | Some send `"50.1"` in quotes. Then use `double.parse()` |

## Few bars

The chart starts with bars of a comfortable width, so twelve of them fill only the right side. This shows them all:

{{code bars_from_json#zoom}}

`showTimes()` needs to know how wide the chart is, and it knows that after the first frame.

## Next

{{cards /guides/live-prices /guides/load-history /help/common-mistakes}}
