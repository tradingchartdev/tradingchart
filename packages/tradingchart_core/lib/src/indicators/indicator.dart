import 'dart:typed_data';

import '../bar_series.dart';
import '../drawings/drawing.dart' show DrawingStyle, LineDash;
import '../drawings/pane_space.dart';
import '../drawings/shape.dart';
import '../timeframe.dart';

/// Where an indicator goes when added without a pane: on the main pane or in
/// a new pane below. Users can move it anywhere later.
enum IndicatorPlacement { overlay, pane }

/// How an indicator's values are written in legends and on its pane's axis:
/// like the chart's prices, short (1.23K), or with 5 decimals.
enum ValueFormat { price, compact, fine }

/// One output of an indicator. Each plot has one output array.
sealed class PlotSpec {
  const PlotSpec({required this.name, this.shift = 0});

  final String name;

  /// Bars to the right (negative: left) at which each value is drawn. The
  /// value of bar `i` appears at bar `i + shift`, also past the last bar.
  final int shift;
}

final class LinePlot extends PlotSpec {
  const LinePlot(
      {required super.name,
      required this.color,
      this.width = 1.5,
      this.dash = LineDash.solid,
      this.dots = false,
      super.shift});

  /// Transparent for a line that [Indicator.shapes] draws: the legend then has
  /// its values in the text colour. 0: the legend leaves it out.
  final int color;

  /// Line width, or the size of the dots.
  final double width;

  /// Not for [dots].
  final LineDash dash;

  /// A dot per value instead of a line.
  final bool dots;
}

/// How a histogram bar picks up/down colour: by the value's sign, by the
/// bar's direction (close >= open), as volume does, or by whether the value
/// is at least the one before it.
enum HistogramColorBy { sign, bar, change }

/// Bars from zero to each value. A null colour means the theme's volume
/// colour for that direction. Fading colours (MACD style) are used when the
/// value is smaller in size than the previous one.
final class HistogramPlot extends PlotSpec {
  const HistogramPlot({
    required super.name,
    this.up,
    this.down,
    this.upFading,
    this.downFading,
    this.colorBy = HistogramColorBy.sign,
    super.shift,
  });

  final int? up;
  final int? down;
  final int? upFading;
  final int? downFading;
  final HistogramColorBy colorBy;

  /// Whether value [v] after [prev], on a bar that closed up ([barUp]), uses
  /// the up colour.
  bool isUp(double v, double prev, bool barUp) => switch (colorBy) {
        HistogramColorBy.sign => v >= 0,
        HistogramColorBy.bar => barUp,
        HistogramColorBy.change => !prev.isFinite || v >= prev,
      };

  /// Colour of [v] after [prev]; null = the theme's volume colour.
  int? colorOf(double v, double prev, bool barUp) {
    final fading = prev.isFinite && v.abs() < prev.abs();
    return isUp(v, prev, barUp)
        ? (fading ? upFading ?? up : up)
        : (fading ? downFading ?? down : down);
  }
}

/// A horizontal line at a fixed value, such as RSI 70 and 30.
final class Level {
  /// [dash] goes before [dashed].
  const Level(this.value,
      {required this.color, this.width = 1, bool dashed = true, LineDash? dash})
      : dash = dash ?? (dashed ? LineDash.dashed : LineDash.solid);

  final double value;
  final int color;
  final double width;
  final LineDash dash;

  bool get dashed => dash != LineDash.solid;
}

/// Shading between plot [plotA] and either plot [plotB] or level [levelB]
/// (indexes into the indicator's plots and levels).
final class PlotFill {
  const PlotFill.plots(this.plotA, int this.plotB,
      {required this.color, this.colorBelow})
      : levelB = null;
  const PlotFill.level(this.plotA, int this.levelB, {required this.color})
      : plotB = null,
        colorBelow = null;

  final int plotA;
  final int? plotB;
  final int? levelB;
  final int color;

  /// Colour where plot A is below plot B; null = [color] on both sides.
  final int? colorBelow;
}

/// Which price of a bar an indicator reads.
enum PriceSource {
  open,
  high,
  low,
  close,
  hl2,
  hlc3,
  ohlc4;

  double of(BarData b, int i) => switch (this) {
        PriceSource.open => b.open(i),
        PriceSource.high => b.high(i),
        PriceSource.low => b.low(i),
        PriceSource.close => b.close(i),
        PriceSource.hl2 => (b.high(i) + b.low(i)) / 2,
        PriceSource.hlc3 => (b.high(i) + b.low(i) + b.close(i)) / 3,
        PriceSource.ohlc4 =>
          (b.open(i) + b.high(i) + b.low(i) + b.close(i)) / 4,
      };
}

/// The bars of a symbol (its id) in a timeframe.
typedef BarsKey = ({String symbol, Timeframe timeframe});

/// Turns bars into plots. Built-ins and (later) user scripts both extend
/// this, so the renderer cannot tell them apart.
abstract class Indicator {
  const Indicator();

  /// Unique on one chart, e.g. `ema_20_close`.
  String get id;

  IndicatorPlacement get placement;

  List<PlotSpec> get plots;

  /// Name shown in the pane legend.
  String get title => plots.isEmpty ? id : plots.first.name;

  List<Level> get levels => const [];

  List<PlotFill> get fills => const [];

  /// True: drawn on its own scale in the bottom 20% of a pane it shares with
  /// other series (volume). Alone in a pane it uses the pane's scale.
  bool get ownScale => false;

  /// Extra arrays for running values, after the plots in `compute`'s `out`.
  /// They are kept between calls like the plots, but never drawn.
  int get hiddenCount => 0;

  ValueFormat get format => placement == IndicatorPlacement.overlay && !ownScale
      ? ValueFormat.price
      : ValueFormat.compact;

  /// Allowed values of text settings, by JSON key, for settings screens. An
  /// empty list: any text, that the user types.
  Map<String, List<String>> get choices => const {};

  /// Writes values for bars `fromIndex..bars.length - 1` into `out[plot][i]`
  /// (NaN = no value). Values before [fromIndex] are from earlier calls and
  /// may be read. Each `out[plot]` is at least `bars.length` long.
  ///
  /// A live bar is computed again on every tick, so keep running values in
  /// [hiddenCount] arrays and read them at `i - 1`, never in fields.
  void compute(BarData bars, int fromIndex, List<Float64List> out);

  /// The bars of other symbols or timeframes that this one reads on a chart of
  /// [chart]. `TradingTerminal` loads them from its source, back to where the
  /// chart begins, and keeps them live. Never those of [chart] itself. The
  /// same for the same [chart], but it may get longer at its end while the
  /// indicator computes: until those bars are there, `computeWith` gets fewer
  /// lists or empty ones.
  List<BarsKey> otherBars(BarsKey chart) => const [];

  /// As [compute], for one that also reads what the chart shows (null: its app
  /// did not say) and the bars of [otherBars]: [others] has as many lists,
  /// empty while there are none.
  ///
  /// They can end later than [bars], as in a replay: for bar `i` use only what
  /// was known at its end.
  void computeWith(BarData bars, int fromIndex, List<Float64List> out,
          BarsKey? chart, List<BarData> others) =>
      compute(bars, fromIndex, out);

  /// True: it may change values of bars before `fromIndex`, as a ZigZag does
  /// with its last turn. Charts then read all its values again after each
  /// change, and compute it anew when bars are taken away, as in a replay.
  bool get rewrites => false;

  /// True: it only makes sense on bars of time, as a test of trades does. On a
  /// chart of bricks ([ChartType.isBricks]) it gets the bars that the bricks
  /// are made of, and the chart draws nothing of it.
  bool get needsTime => false;

  /// Tells that something else it draws has changed, such as events that an
  /// app loads. Charts then compute it again. A broadcast stream.
  Stream<void>? get changes => null;

  /// What to draw besides the plots, such as zones, marks and texts, in
  /// pixels: [space] turns a time and a price into a place. Areas are drawn
  /// behind the bars unless [FillShape.over], the rest over them, clipped to the pane; the automatic
  /// scale ignores them.
  ///
  /// Called for every frame with the bars [from] to [to] that are on the
  /// screen, so look up here what [compute] kept in [values] (the plots, then
  /// the [hiddenCount] arrays) and do not go through all bars.
  List<Shape> shapes(PaneSpace space, BarData bars, List<Float64List> values,
          int from, int to) =>
      const [];

  /// True: it also draws on the main pane while it is in another one.
  /// [shapes], [tapsAt] and [tapped] are then called for both, for the main
  /// pane with [PaneSpace.guest].
  bool get drawsOnMain => false;

  /// Whether there is something to press at [at], such as a button among the
  /// [shapes]: a tap there is only for this indicator, and the mouse shows a
  /// hand. Asked at each move of the mouse.
  bool tapsAt(PaneSpace space, BarData bars, Pt at) => false;

  /// The user tapped or clicked at [at] in its pane: where [tapsAt] says so, or
  /// anywhere on the chart that no indicator claims. Tell through [changes]
  /// when it looks different now.
  void tapped(PaneSpace space, BarData bars, Pt at) {}

  /// Whether a drag that begins at [at] moves something of this indicator, and
  /// not the chart. [dragged] is called then.
  bool dragsAt(PaneSpace space, BarData bars, Pt at) => false;

  /// The mouse or finger that went down at a place of [dragsAt] moved [from]
  /// its last place [to] another; [done]: it was lifted.
  void dragged(PaneSpace space, BarData bars, Pt from, Pt to,
      {required bool done}) {}

  /// The mouse is at [at] in its pane, or a finger while it is down. [pressed]:
  /// the left button or the finger is down. For an indicator that follows it
  /// by itself; also called when it goes down and up.
  void pointedAt(PaneSpace space, BarData bars, Pt at,
      {required bool pressed}) {}

  /// While true, a drag does not move the chart.
  bool get holdsChart => false;

  /// A key was pressed while the chart has the focus. [label] is what stands
  /// on it, such as `A`, `F2` or `Arrow Left`; [repeated]: it is held down.
  /// True: nobody else gets it. Not asked while Ctrl, Alt or Cmd is down.
  bool keyed(String label, {required bool repeated}) => false;

  /// What the user can type into at [at], after a tap there; null: nothing.
  TypedField? fieldAt(PaneSpace space, BarData bars, Pt at) => null;

  /// The text to show beside [at], such as what a mark means: under the mouse,
  /// or where a finger tapped. Null: none. Asked at each move of the mouse.
  String? hintAt(PaneSpace space, BarData bars, Pt at) => null;

  /// True: [barColor] is asked for each bar on the screen.
  bool get colorsBars => false;

  /// The colour of the chart's bar [i], candle or OHLC, instead of that of its
  /// style; null leaves it. [values] as in [shapes]. The indicator that was
  /// added last wins.
  int? barColor(List<Float64List> values, int i) => null;

  /// How [shapes] look where a shape has no colour, line type or size of its
  /// own.
  DrawingStyle get shapeStyle => const DrawingStyle();

  /// Must include a `type` key known to the [IndicatorRegistry].
  Map<String, Object?> toJson();
}

/// A field of an indicator while the user types into it: the chart lays a real
/// one over it, see [Indicator.fieldAt].
final class TypedField {
  const TypedField({
    required this.at,
    required this.width,
    required this.height,
    required this.text,
    required this.done,
    this.size = 13,
    this.align = ShapeTextAlign.left,
    this.color = 0xFF000000,
    this.background = 0xFFFFFFFF,
  });

  /// Its corner at the top left, in pixels.
  final Pt at;
  final double width, height;

  /// What is in it at first.
  final String text;

  /// Called with the new text, also when it is the old one.
  final void Function(String text) done;

  /// The size of the letters.
  final double size;
  final ShapeTextAlign align;
  final int color, background;
}
