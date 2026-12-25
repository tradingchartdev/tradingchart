---
title: "The four tradingchart packages"
menu: "Overview"
description: "What is in tradingchart_ui, tradingchart_widget, tradingchart_indicators and tradingchart_core, how they fit together, and where their API is."
---
The project is split into four packages. Each one builds on those before it.

| Package | What it is | Needs |
|---|---|---|
| [tradingchart_core](/packages/core) | Bars, arithmetic, drawing tools as geometry. No Flutter | nothing |
| [tradingchart_indicators](/packages/indicators) | 50 indicators. No Flutter | core |
| [tradingchart_widget](/packages/widget) | The chart: `TradingChart` and its controller | core |
| [tradingchart_ui](/packages/ui) | Toolbars, watchlist, search, the complete screen | all of them |

**You add only one.** The others come with it, and one `import` is enough. [Which one?](/start/which-package)

## Why four?

So that nobody carries what they do not need. A server that computes averages needs no Flutter, and an app with one small chart needs no toolbar.

## Versions

All are below version 1.0. That means: names can still change from one version to the next. What changed is in the changelog of each package. Write the version with a `^` in your `pubspec.yaml`, as `flutter pub add` does, and update when you have time to look.

## The API pages

Each class and function has its page on pub.dev. On this site, names such as `TradingChartController` lead there: just click them.

{{cards /packages/ui /packages/widget /packages/indicators /packages/core}}
