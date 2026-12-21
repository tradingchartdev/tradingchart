## Unreleased

- BREAKING: `Indicator` is an abstract class (extend it); `PlotSpec` is sealed: `LinePlot`, `HistogramPlot`.
- Indicator `levels`, `fills`, `title`, `ownScale`; `IndicatorPlacement.pane`.
- `Volume` indicator; `PaneLayout`; template version 2 with panes (version 1 still read).
- BREAKING: `PlotKind` removed; `ChartTemplate` has no `const` constructor; new `IndicatorPlacement.pane` value (exhaustive switches need a case).

## 0.1.1

- README: link to the widget package, tradingchart_widget.

## 0.1.0

- First release.
