## Unreleased

- Indicator panes: add, stack, move, hide, remove, resize by dragging, reorder; pane legends.
- Histogram, level and fill drawing. Volume is the `Volume` indicator (on by default).
- BREAKING: `volumeRange` removed; `addIndicator` takes `pane` / `newPane`.
- Indicator legend rows now show under a custom `legendBuilder` too; an indicator whose fill names a missing plot or level is rejected with `ArgumentError`.

## 0.1.1

- `plotValues` lists now hold exactly one value per bar (they had spare capacity at the end).
- README: how to pass price and time formatters without slowing the chart.

## 0.1.0

- First release.
