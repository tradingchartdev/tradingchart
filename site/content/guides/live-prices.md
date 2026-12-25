---
title: "Live prices: a real-time Flutter chart"
menu: "Live prices"
description: "Show real-time prices on a Flutter chart: update the last candle on every tick, start a new one in time, and use a WebSocket or any stream."
---
A live chart does one of two things when a new price comes in:

- It changes the **last bar**: a new close, and maybe a new high or low.
- When the time of that bar is over, it starts a **new bar**.

{{shot live_prices|The last bar moves with each price. Under the price you see how long it still has}}

<p class="actions"><a class="button" href="/live/?sample=live_prices" rel="nofollow">See it move</a> <a class="button quiet" href="/samples/live-prices">All the code</a></p>

## One function for both

`updateLast()` takes a bar. If its time is the same as that of the last bar, it replaces it. If it is newer, it is added. So you can hand over every bar your server sends:

- your server sends whole bars: call `controller.updateLast(bar)` and you are done;
- your server sends single prices, called **ticks**: let `addTick()` make the bar.

{{code live_prices#listen}}

A `PriceTick` is a time, a price and an amount. `addTick()` gives you back the changed bar, or the first one of the next time. It gives null for a price that is older than the last bar, which happens on slow connections.

## Where the prices come from

In the sample, a timer invents them:

{{code live_prices#stream}}

In your app this is a **WebSocket**: a connection that stays open, on which the server sends each new price. The package [web_socket_channel](https://pub.dev/packages/web_socket_channel) gives you a `Stream` of messages. Turn each message into a `PriceTick`, and the rest stays the same.

## Do not forget to stop

Keep the `StreamSubscription` and cancel it in `dispose()`. Otherwise prices keep coming for a chart that is no longer there.

## When the user looks at the past

If the user has scrolled back, a new price does not pull the chart away from where they are. `controller.scrollToLast()` brings them back to now. A double click on an empty place does the same.

## How often?

As often as you like. Several prices between two frames cost only one drawing, and an indicator computes only its last value again. See [speed](/help/speed).

> With the complete [trading screen](/guides/trading-screen) you write none of this. Its source has a function `ticks()`, and the screen does the rest, including starting again when the connection breaks.

## Next

{{cards /guides/load-history /guides/bars-from-a-server /guides/symbol-source}}
