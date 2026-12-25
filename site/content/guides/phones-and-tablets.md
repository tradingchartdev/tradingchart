---
title: "Charts on phones and small screens"
menu: "Phones and tablets"
description: "How the chart and the trading screen adapt to phones and tablets: the bar at the bottom, touch gestures, and tips for small Flutter layouts."
---
You use the same widget everywhere. It looks at the room it gets, not at the kind of device. So it also adapts when somebody makes a browser window small.

{{shot phone_screen|The trading screen on a phone}}

## What changes on a small screen

- The buttons move to **one bar at the bottom**, where a thumb reaches them.
- On the chart type, the timeframe and the symbol you can **turn**, like a wheel: up or down for the next one. A tap opens the full list.
- The watchlist **slides over** the chart.
- Everything else is behind the button with the three dots.

{{shot phone_menu|The menu on a phone}}

It works from a width of 320 points.

## With a finger

| The user | What happens |
|---|---|
| drags | The chart moves |
| pinches | It zooms |
| presses long, then moves | The crosshair follows |
| drags the prices on the right | The chart stretches |
| taps those prices twice | The chart fits by itself again |
| taps a drawing | It is selected |
| presses long on a drawing | Its menu opens |

## Only a chart

{{shot phone_chart|TradingChart alone on a phone}}

`TradingChart` needs a size. Three tips for phones:

1. In a page that scrolls, give it a **fixed height**, such as `SizedBox(height: 320)`. A finger on the chart moves the chart, so leave some room beside it to scroll the page.
2. Use a `SafeArea`, so that no camera covers the prices.
3. Let people turn the phone. A wide chart shows more of the past.

## Test it without a phone

Run the app with `flutter run -d chrome` and make the window small.

## Next

{{cards /guides/trading-screen /help/speed}}
