---
title: "How fast is it? Measured with 200,000 bars"
menu: "Speed"
description: "Frame times of the Flutter chart on a computer and a phone, with 10,000 to 200,000 candles, many indicators, drawings and five charts."
---
To move smoothly on a screen with 120 frames a second, everything must be done in **8.3 milliseconds** per frame. With 60 frames a second, in 16.7.

These numbers are **p90**: nine of ten frames were at least this fast. *Build* is the work of Dart, *raster* the painting. All in milliseconds, in Flutter's profile mode.

## More bars do not make it slower

The test moves the chart for five seconds and zooms for five more, with an average on it and ten new prices a second.

| Device | Bars | Build | Raster |
|---|---|---|---|
| Computer (Apple M1) | 10,000 | 1.03 | 2.65 |
| Computer (Apple M1) | 50,000 | 1.11 | 2.67 |
| Computer (Apple M1) | 200,000 | 1.03 | 2.64 |
| Phone (Xiaomi 11T Pro) | 10,000 | 1.45 | 3.94 |
| Phone (Xiaomi 11T Pro) | 50,000 | 1.46 | 4.17 |
| Phone (Xiaomi 11T Pro) | 200,000 | 1.40 | 4.13 |

Why? Only the bars on the screen are drawn. And to find the highest and lowest price among them, the chart does not look at each one: it keeps a tree of them, and a few steps are enough.

## With a lot on it

Measured on the computer, with 50,000 bars unless it says otherwise:

| What | Build | Raster |
|---|---|---|
| 8 indicators | 2.83 | 2.94 |
| 200 drawings and 3 panes, in the whole screen | 2.91 | 2.36 |
| A watchlist of 500 symbols, 50 prices a second | 2.52 | 2.18 |
| 5 live charts of 5,000 bars each | 1.76 | 3.03 |
| 5 compared symbols | 3.27 | 1.71 |

These have not been measured on a phone yet.

## Measure it yourself

The program is [in the repository](https://github.com/tradingchartdev/tradingchart/tree/master/apps/benchmark), together with all results. Your numbers will be a little different: they depend on the device, the version of Flutter and what else is running.

## Keep your app fast, too

1. **Test in profile mode**: `flutter run --profile`. Debug mode says nothing about speed.
2. **Do not rebuild for each price.** Give it to the controller, without `setState`.
3. **Keep formatters outside `build()`.** [Why](/guides/labels-and-crosshair).
4. **Load bars in pages.** Not for the chart, but for the [first answer of your server](/guides/load-history).

## Next

{{cards /help/common-mistakes /guides/custom-indicator}}
