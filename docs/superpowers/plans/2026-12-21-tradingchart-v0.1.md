# tradingchart v0.1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship `tradingchart_core` 0.1.0 and `tradingchart` 0.1.0: a fast candlestick chart widget with volume, SMA/EMA overlays, crosshair, pan/zoom/fling, history paging, live updates, themes and template JSON, plus an example app, a benchmark app and CI.

**Architecture:** A pure Dart core (columnar `Float64List` bars, immutable `Viewport`, `PriceScale`, segment-tree autoscale, incremental indicators, JSON models) under a Flutter package that draws with three layered `CustomPainter`s behind `RepaintBoundary`s, batched into a few `drawVertices` / `drawRawPoints` calls per frame. Pan, zoom and crosshair go through `ValueNotifier`s, so they never rebuild widgets.

**Tech Stack:** Dart 3.12 / Flutter 3.44 (local), pub workspaces, `package:test`, `flutter_test` with goldens, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-21-tradingchart-design.md`

## Global Constraints

- Repo root: `/Volumes/external/App/tradingchart`. Pub workspace; every member pubspec has `resolution: workspace`.
- SDK floor: `sdk: ^3.6.0`; Flutter packages also `flutter: ">=3.27.0"`.
- `tradingchart_core`: no `dependencies` at all (dev_dependencies allowed). Never imports `dart:ui` or Flutter.
- `tradingchart`: dependencies are only the Flutter SDK and `tradingchart_core`.
- Example/benchmark apps: only official Dart/Flutter packages.
- Times are UTC milliseconds (`int` at the API, `double` in storage). Colours in core are ARGB `int`.
- License Apache-2.0. Never use "TradingView" or "Pine" in package names, docs or store text.
- Package names: `tradingchart_core`, `tradingchart`. Version 0.1.0 for both.
- Bad input at the API throws `ArgumentError`; bad JSON throws `FormatException`.
- Pan/zoom/crosshair never call `setState`. No per-bar allocation inside `paint()`.
- Functional style: pure functions and immutable values where it costs nothing (Viewport, PriceScale, ticks, formatting); mutation only in buffers, controller and widget state.
- Never use em or en dashes in any file; use a hyphen.

## Review Focus

1. Live-only feed: `updateLast` on a chart with no bars must show that first bar and follow it (Task 7 test `updateLast on empty chart starts and follows`).
2. Flat market (every bar the same price): no division by zero, candles drawn as 1 px bodies (Task 3 test `fit handles a flat range`, Task 8 test `flat market draws 1 px bodies`).
3. Older history arrives while the user is scrolled back: the same bars must stay on screen (Task 7 test `prependBars keeps the same bars on screen`).
4. History source has no more data (`onNeedHistory` adds nothing): must not be called again on every frame, and must work again after `setBars` (Task 10 test `empty history stops calls until setBars`).
5. Chart given zero or tiny size (collapsed panel): no exceptions (Task 8 test `zero size gives no geometry`, Task 9 test `zero and tiny sizes do not throw`).

---

## File Structure

```text
pubspec.yaml                                   workspace root
.gitignore
LICENSE, README.md, CONTRIBUTING.md            (Task 13)
.github/workflows/ci.yml, publish.yml          (Task 13)
tasks/todo.md                                  progress checklist
packages/tradingchart_core/
  pubspec.yaml, analysis_options.yaml, README.md, CHANGELOG.md, LICENSE, example/README.md
  lib/tradingchart_core.dart                   exports
  lib/src/bar.dart                             Bar value
  lib/src/bar_series.dart                      columnar storage
  lib/src/json.dart                            JSON read helpers
  lib/src/scale/viewport.dart                  X state and math
  lib/src/scale/price_scale.dart               Y mapping
  lib/src/scale/range_min_max.dart             segment tree
  lib/src/scale/price_ticks.dart               nice price levels
  lib/src/scale/time_ticks.dart                time steps, buckets, labels
  lib/src/indicators/indicator.dart            Indicator, PlotSpec, PriceSource
  lib/src/indicators/moving_averages.dart      Sma, Ema
  lib/src/indicators/registry.dart             IndicatorRegistry
  lib/src/model/theme.dart                     ChartTheme
  lib/src/model/template.dart                  ChartTemplate
  test/*_test.dart
packages/tradingchart/
  pubspec.yaml, analysis_options.yaml, README.md, CHANGELOG.md, LICENSE, example/README.md
  lib/tradingchart.dart                        exports (re-exports core)
  lib/src/controller.dart                      TradingChartController
  lib/src/trading_chart.dart                   TradingChart widget + gestures
  lib/src/legend.dart                          DefaultLegend + typedefs
  lib/src/render/frame.dart                    ChartFrame layout
  lib/src/render/scene.dart                    Scene, barIndexAt
  lib/src/render/geometry.dart                 FloatBuffer, SeriesGeometry, buildLine
  lib/src/render/label_cache.dart              TextPainter cache
  lib/src/render/background_painter.dart
  lib/src/render/series_painter.dart
  lib/src/render/overlay_painter.dart
  test/helpers.dart, test/*_test.dart, test/goldens/*.png
apps/example/                                  flutter create + lib/main.dart
apps/benchmark/                                flutter create + lib/main.dart, RESULTS.md
```

---

### Task 1: Workspace, `Bar` and `BarSeries`

**Files:**
- Create: `pubspec.yaml`, `.gitignore`, `tasks/todo.md`
- Create: `packages/tradingchart_core/pubspec.yaml`, `analysis_options.yaml`, `lib/tradingchart_core.dart`, `lib/src/bar.dart`, `lib/src/bar_series.dart`
- Test: `packages/tradingchart_core/test/bar_series_test.dart`

**Interfaces:**
- Produces: `Bar({required int time, required double open, high, low, close, double volume = 0})`;
  `BarSeries()` with `int length`, `bool isEmpty`, `double time(int i)`, `open(i)`, `high(i)`, `low(i)`, `close(i)`, `volume(i)`, `Bar operator [](int i)`, `void setAll(List<Bar>)`, `void prepend(List<Bar>)`, `void append(Bar)`, `void updateLast(Bar)`.

- [ ] **Step 1: Create the workspace files**

`pubspec.yaml`:
```yaml
name: tradingchart_workspace
publish_to: none
environment:
  sdk: ^3.6.0
workspace:
  - packages/tradingchart_core
```

`.gitignore`:
```text
.dart_tool/
build/
.idea/
*.iml
.DS_Store
```

`tasks/todo.md`:
```markdown
# tradingchart v0.1 - see docs/superpowers/plans/2026-12-21-tradingchart-v0.1.md
- [ ] 1 Workspace, Bar, BarSeries
- [ ] 2 Viewport
- [ ] 3 PriceScale, RangeMinMax, price ticks
- [ ] 4 Time ticks and labels
- [ ] 5 Indicators (SMA, EMA, registry)
- [ ] 6 Theme and template JSON
- [ ] 7 Widget package + controller
- [ ] 8 Frame, scene, geometry
- [ ] 9 Painters, TradingChart widget, goldens
- [ ] 10 Gestures and history paging
- [ ] 11 Example app
- [ ] 12 Benchmark app
- [ ] 13 Docs, license, CI, publishing
- [ ] 14 Final verification
```

`packages/tradingchart_core/pubspec.yaml`:
```yaml
name: tradingchart_core
description: Pure Dart core of the tradingchart financial charting packages - bar storage, viewport and price scale math, indicators and JSON models.
version: 0.1.0
homepage: https://flutter.tradingchart.dev
topics: [chart, finance, trading, candlestick]
environment:
  sdk: ^3.6.0
resolution: workspace
```

`packages/tradingchart_core/analysis_options.yaml`:
```yaml
include: package:lints/recommended.yaml
```

Then run:
```bash
cd /Volumes/external/App/tradingchart/packages/tradingchart_core && dart pub add --dev test lints
```
Expected: both added under `dev_dependencies`, `pub get` succeeds.

- [ ] **Step 2: Write the failing test**

`packages/tradingchart_core/test/bar_series_test.dart`:
```dart
import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

Bar bar(int t, [double c = 1]) =>
    Bar(time: t, open: c, high: c + 1, low: c - 1, close: c, volume: 10);

void main() {
  test('setAll stores bars in order', () {
    final s = BarSeries()..setAll([bar(1, 5), bar(2, 6)]);
    expect(s.length, 2);
    expect(s[0], bar(1, 5));
    expect(s.close(1), 6);
    expect(s.time(1), 2);
  });

  test('prepend puts older bars first, many times', () {
    final s = BarSeries()..setAll([bar(100000)]);
    for (var k = 1; k <= 1000; k++) {
      s.prepend([bar(100000 - 2 * k), bar(100000 - 2 * k + 1)]);
    }
    expect(s.length, 2001);
    for (var i = 1; i < s.length; i++) {
      expect(s.time(i), greaterThan(s.time(i - 1)));
    }
    expect(s[2000], bar(100000));
  });

  test('append grows past capacity', () {
    final s = BarSeries();
    for (var t = 0; t < 10000; t++) {
      s.append(bar(t));
    }
    expect(s.length, 10000);
    expect(s.time(0), 0);
    expect(s.time(9999), 9999);
  });

  test('updateLast replaces the last bar', () {
    final s = BarSeries()..setAll([bar(1), bar(2)]);
    s.updateLast(bar(2, 9));
    expect(s.length, 2);
    expect(s.close(1), 9);
  });

  test('rejects bad input', () {
    expect(() => BarSeries().setAll([bar(2), bar(1)]), throwsArgumentError);
    expect(() => BarSeries().setAll([bar(1), bar(1)]), throwsArgumentError);
    expect(
        () => BarSeries().setAll(
            [Bar(time: 1, open: double.nan, high: 1, low: 0, close: 1)]),
        throwsArgumentError);
    expect(
        () => BarSeries()
            .setAll([Bar(time: 1, open: 1, high: 0, low: 1, close: 1)]),
        throwsArgumentError);
    expect(
        () => BarSeries().setAll(
            [Bar(time: 1, open: 1, high: 1, low: 1, close: 1, volume: -1)]),
        throwsArgumentError);
    final s = BarSeries()..setAll([bar(5)]);
    expect(() => s.prepend([bar(5)]), throwsArgumentError);
    expect(() => s.append(bar(5)), throwsArgumentError);
    expect(() => s.updateLast(bar(6)), throwsArgumentError);
    expect(() => BarSeries().updateLast(bar(1)), throwsArgumentError);
    expect(s.length, 1);
  });

  test('operator [] checks the range', () {
    expect(() => BarSeries()[0], throwsRangeError);
  });
}
```

- [ ] **Step 3: Run it to verify it fails**

Run: `cd packages/tradingchart_core && dart test`
Expected: compile error, `Bar` / `BarSeries` not found.

- [ ] **Step 4: Implement**

`packages/tradingchart_core/lib/tradingchart_core.dart`:
```dart
/// Pure Dart core of the tradingchart packages.
library;

export 'src/bar.dart';
export 'src/bar_series.dart';
```

`packages/tradingchart_core/lib/src/bar.dart`:
```dart
/// One OHLCV bar. [time] is the bar's open time in UTC milliseconds.
final class Bar {
  const Bar({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    this.volume = 0,
  });

  final int time;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;

  @override
  bool operator ==(Object other) =>
      other is Bar &&
      other.time == time &&
      other.open == open &&
      other.high == high &&
      other.low == low &&
      other.close == close &&
      other.volume == volume;

  @override
  int get hashCode => Object.hash(time, open, high, low, close, volume);

  @override
  String toString() =>
      'Bar(t: $time, o: $open, h: $high, l: $low, c: $close, v: $volume)';
}
```

`packages/tradingchart_core/lib/src/bar_series.dart`:
```dart
import 'dart:math' as math;
import 'dart:typed_data';

import 'bar.dart';

/// Columnar OHLCV storage: one [Float64List] per field, with free room at
/// both ends so [prepend] (older history) and [append] (live bars) rarely copy.
///
/// Times are UTC milliseconds stored as doubles (exact up to 2^53; Int64List
/// does not exist on the web). Accessors such as [close] do not check the
/// index: callers keep `0 <= i < length`.
final class BarSeries {
  static const _minCapacity = 256;

  List<Float64List> _cols =
      List.generate(6, (_) => Float64List(_minCapacity));
  int _start = _minCapacity ~/ 2;
  int _length = 0;

  int get length => _length;
  bool get isEmpty => _length == 0;

  double time(int i) => _cols[0][_start + i];
  double open(int i) => _cols[1][_start + i];
  double high(int i) => _cols[2][_start + i];
  double low(int i) => _cols[3][_start + i];
  double close(int i) => _cols[4][_start + i];
  double volume(int i) => _cols[5][_start + i];

  Bar operator [](int i) {
    RangeError.checkValidIndex(i, this, 'i', _length);
    return Bar(
      time: time(i).toInt(),
      open: open(i),
      high: high(i),
      low: low(i),
      close: close(i),
      volume: volume(i),
    );
  }

  /// Replaces everything with [bars] (strictly increasing time).
  void setAll(List<Bar> bars) {
    _validate(bars);
    final capacity = math.max(_minCapacity, bars.length * 2);
    _cols = List.generate(6, (_) => Float64List(capacity));
    _start = (capacity - bars.length) ~/ 2;
    for (var k = 0; k < bars.length; k++) {
      _put(_start + k, bars[k]);
    }
    _length = bars.length;
  }

  /// Inserts older [bars] before the first bar.
  void prepend(List<Bar> bars) {
    if (bars.isEmpty) return;
    _validate(bars);
    if (_length > 0 && bars.last.time >= time(0)) {
      throw ArgumentError('prepended bars must be older than the first bar');
    }
    _ensureRoom(front: bars.length, back: 0);
    _start -= bars.length;
    for (var k = 0; k < bars.length; k++) {
      _put(_start + k, bars[k]);
    }
    _length += bars.length;
  }

  /// Adds a bar newer than the last one.
  void append(Bar bar) {
    _validate([bar]);
    if (_length > 0 && bar.time <= time(_length - 1)) {
      throw ArgumentError('appended bar must be newer than the last bar');
    }
    _ensureRoom(front: 0, back: 1);
    _put(_start + _length, bar);
    _length++;
  }

  /// Replaces the last bar; [bar] must have the same time.
  void updateLast(Bar bar) {
    if (_length == 0 || bar.time != time(_length - 1)) {
      throw ArgumentError(
          'updateLast needs a bar with the same time as the last bar');
    }
    _validate([bar]);
    _put(_start + _length - 1, bar);
  }

  void _ensureRoom({required int front, required int back}) {
    final capacity = _cols[0].length;
    if (_start >= front && capacity - _start - _length >= back) return;
    final next = math.max(_minCapacity, (_length + front + back) * 2);
    final start = front + (next - _length - front - back) ~/ 2;
    _cols = [
      for (final col in _cols)
        Float64List(next)..setRange(start, start + _length, col, _start),
    ];
    _start = start;
  }

  void _put(int at, Bar b) {
    _cols[0][at] = b.time.toDouble();
    _cols[1][at] = b.open;
    _cols[2][at] = b.high;
    _cols[3][at] = b.low;
    _cols[4][at] = b.close;
    _cols[5][at] = b.volume;
  }

  static void _validate(List<Bar> bars) {
    for (var k = 0; k < bars.length; k++) {
      final b = bars[k];
      if (!(b.open.isFinite &&
          b.high.isFinite &&
          b.low.isFinite &&
          b.close.isFinite &&
          b.volume.isFinite)) {
        throw ArgumentError('bar $k has a non-finite value: $b');
      }
      if (b.low > b.high) throw ArgumentError('bar $k has low > high: $b');
      if (b.volume < 0) throw ArgumentError('bar $k has negative volume: $b');
      if (k > 0 && b.time <= bars[k - 1].time) {
        throw ArgumentError(
            'bars must be in strictly increasing time order (index $k)');
      }
    }
  }
}
```

- [ ] **Step 5: Run the tests**

Run: `cd packages/tradingchart_core && dart test && dart analyze --fatal-infos`
Expected: all pass, no issues.

- [ ] **Step 6: Commit**

```bash
git add pubspec.yaml pubspec.lock .gitignore tasks packages/tradingchart_core
git commit -m "feat(core): workspace, Bar and columnar BarSeries"
```

---

### Task 2: `Viewport`

**Files:**
- Create: `packages/tradingchart_core/lib/src/scale/viewport.dart`
- Modify: `packages/tradingchart_core/lib/tradingchart_core.dart` (add export)
- Test: `packages/tradingchart_core/test/viewport_test.dart`

**Interfaces:**
- Produces: `Viewport({double barSpacing = 8, double rightIndex = 0})`, constants `minBarSpacing = 0.5`, `maxBarSpacing = 100.0`, `rightMarginBars = 5.0`; methods `followLast(int length)`, `indexToX(double i, double width)`, `xToIndex(double x, double width)`, `({int first, int last})? visibleRange(double width, int length)`, `pan(double dx)`, `zoom(double factor, double anchorX, double width)`, `clamp(int length, double width)`. All x values are relative to the plot's left edge.

- [ ] **Step 1: Write the failing test**

`packages/tradingchart_core/test/viewport_test.dart`:
```dart
import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  const v = Viewport(barSpacing: 10, rightIndex: 99);

  test('index and x convert both ways', () {
    expect(v.indexToX(99, 800), 795);
    expect(v.xToIndex(795, 800), 99);
  });

  test('pan right shows older bars', () {
    expect(v.pan(50).rightIndex, 94);
  });

  test('zoom keeps the bar under the anchor', () {
    final before = v.xToIndex(400, 800);
    final z = v.zoom(2, 400, 800);
    expect(z.barSpacing, 20);
    expect(z.xToIndex(400, 800), closeTo(before, 1e-9));
  });

  test('zoom clamps bar spacing', () {
    expect(const Viewport(barSpacing: 90).zoom(2, 0, 800).barSpacing, 100);
    expect(const Viewport(barSpacing: 0.6).zoom(0.5, 0, 800).barSpacing, 0.5);
  });

  test('visibleRange adds one bar each side and clamps to data', () {
    expect(v.visibleRange(800, 100), (first: 18, last: 99));
    expect(v.visibleRange(800, 0), isNull);
    expect(v.visibleRange(0, 100), isNull);
    expect(const Viewport(barSpacing: 10, rightIndex: -50).visibleRange(800, 100),
        isNull);
  });

  test('clamp keeps at least 3 bars on screen', () {
    expect(const Viewport(barSpacing: 10, rightIndex: -100).clamp(100, 800).rightIndex, 2);
    expect(const Viewport(barSpacing: 10, rightIndex: 1000).clamp(100, 800).rightIndex, 176);
    expect(v.clamp(100, 800), same(v));
  });

  test('followLast leaves room right of the last bar', () {
    expect(v.followLast(100).rightIndex, 104);
    expect(v.followLast(100).barSpacing, 10);
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

Run: `cd packages/tradingchart_core && dart test test/viewport_test.dart`
Expected: compile error, `Viewport` not found.

- [ ] **Step 3: Implement**

`packages/tradingchart_core/lib/src/scale/viewport.dart`:
```dart
import 'dart:math' as math;

/// Horizontal view state: how wide a bar is and which bar sits at the right
/// edge. Immutable; every change returns a new value.
///
/// Bar `i` is centred at `x = width - (rightIndex - i + 0.5) * barSpacing`,
/// with x measured from the plot's left edge.
final class Viewport {
  const Viewport({this.barSpacing = 8, this.rightIndex = 0});

  static const minBarSpacing = 0.5;
  static const maxBarSpacing = 100.0;

  /// Empty bars kept right of the last bar by [followLast].
  static const rightMarginBars = 5.0;

  final double barSpacing;
  final double rightIndex;

  /// Same zoom, scrolled so the last of [length] bars is visible.
  Viewport followLast(int length) => Viewport(
      barSpacing: barSpacing, rightIndex: length - 1 + rightMarginBars);

  double indexToX(double i, double width) =>
      width - (rightIndex - i + 0.5) * barSpacing;

  double xToIndex(double x, double width) =>
      rightIndex + 0.5 - (width - x) / barSpacing;

  /// Bars to draw (one extra each side), clamped to the data. Null when none.
  ({int first, int last})? visibleRange(double width, int length) {
    if (length == 0 || width <= 0) return null;
    final first = math.max(0, xToIndex(0, width).floor() - 1);
    final last = math.min(length - 1, rightIndex.ceil() + 1);
    return first <= last ? (first: first, last: last) : null;
  }

  /// Positive [dx] (finger moves right) shows older bars.
  Viewport pan(double dx) =>
      Viewport(barSpacing: barSpacing, rightIndex: rightIndex - dx / barSpacing);

  /// Multiplies bar spacing by [factor], keeping the bar under [anchorX] fixed.
  Viewport zoom(double factor, double anchorX, double width) {
    final spacing =
        (barSpacing * factor).clamp(minBarSpacing, maxBarSpacing).toDouble();
    final anchor = xToIndex(anchorX, width);
    return Viewport(
        barSpacing: spacing,
        rightIndex: anchor - 0.5 + (width - anchorX) / spacing);
  }

  /// Keeps at least 3 bars on screen.
  Viewport clamp(int length, double width) {
    if (length == 0 || width <= 0) return this;
    final lo = math.min(2.0, length - 1.0);
    final hi = math.max(lo, length - 1 + width / barSpacing - 3);
    final r = rightIndex.clamp(lo, hi).toDouble();
    return r == rightIndex ? this : Viewport(barSpacing: barSpacing, rightIndex: r);
  }

  @override
  bool operator ==(Object other) =>
      other is Viewport &&
      other.barSpacing == barSpacing &&
      other.rightIndex == rightIndex;

  @override
  int get hashCode => Object.hash(barSpacing, rightIndex);

  @override
  String toString() => 'Viewport(barSpacing: $barSpacing, rightIndex: $rightIndex)';
}
```

Add to `lib/tradingchart_core.dart`:
```dart
export 'src/scale/viewport.dart';
```

- [ ] **Step 4: Run the tests**

Run: `cd packages/tradingchart_core && dart test && dart analyze --fatal-infos`
Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add packages/tradingchart_core
git commit -m "feat(core): immutable Viewport with anchored zoom and clamping"
```

---

### Task 3: `PriceScale`, `RangeMinMax`, `priceTicks`

**Files:**
- Create: `packages/tradingchart_core/lib/src/scale/price_scale.dart`, `range_min_max.dart`, `price_ticks.dart`
- Modify: `packages/tradingchart_core/lib/tradingchart_core.dart`
- Test: `packages/tradingchart_core/test/price_scale_test.dart`, `range_min_max_test.dart`, `price_ticks_test.dart`

**Interfaces:**
- Produces: `PriceScale({required double top, bottom, min, max})`, `PriceScale.fit({required double top, required double bottom, required double low, required double high, double margin = 0.1})`, `priceToY(double)`, `yToPrice(double)`.
- Produces: `RangeMinMax()` with `build(int length, double Function(int) low, double Function(int) high)`, `set(int i, double low, double high)`, `({double low, double high}) query(int first, int last)` (inclusive; non-finite values ignored; returns `(inf, -inf)` when nothing counted).
- Produces: `List<double> priceTicks(double min, double max, int maxCount)`.

- [ ] **Step 1: Write the failing tests**

`packages/tradingchart_core/test/price_scale_test.dart`:
```dart
import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  test('price and y convert both ways', () {
    const s = PriceScale(top: 0, bottom: 100, min: 10, max: 20);
    expect(s.priceToY(10), 100);
    expect(s.priceToY(20), 0);
    expect(s.yToPrice(50), 15);
  });

  test('fit adds the margin', () {
    final s = PriceScale.fit(top: 0, bottom: 100, low: 10, high: 20);
    expect(s.min, 9);
    expect(s.max, 21);
  });

  test('fit handles a flat range', () {
    final s = PriceScale.fit(top: 0, bottom: 100, low: 5, high: 5);
    expect(s.min, closeTo(4.95, 1e-12));
    expect(s.max, closeTo(5.05, 1e-12));
    expect(s.priceToY(5), closeTo(50, 1e-9));
    final z = PriceScale.fit(top: 0, bottom: 100, low: 0, high: 0);
    expect((z.min, z.max), (-1.0, 1.0));
  });
}
```

`packages/tradingchart_core/test/range_min_max_test.dart`:
```dart
import 'dart:math';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  test('query matches brute force on random data', () {
    final rng = Random(1);
    final lows = List.generate(500, (_) => rng.nextDouble() * 100);
    final highs = [for (final l in lows) l + rng.nextDouble() * 10];
    final r = RangeMinMax()..build(500, (i) => lows[i], (i) => highs[i]);
    for (var k = 0; k < 200; k++) {
      final a = rng.nextInt(500), b = rng.nextInt(500);
      final first = min(a, b), last = max(a, b);
      final q = r.query(first, last);
      expect(q.low, lows.sublist(first, last + 1).reduce(min));
      expect(q.high, highs.sublist(first, last + 1).reduce(max));
    }
  });

  test('set updates a point and grows past capacity', () {
    final r = RangeMinMax()..build(3, (i) => i.toDouble(), (i) => i + 1.0);
    r.set(1, -5, 50);
    expect(r.query(0, 2), (low: -5.0, high: 50.0));
    for (var i = 3; i < 100; i++) {
      r.set(i, i.toDouble(), i + 1.0);
    }
    expect(r.query(50, 99), (low: 50.0, high: 100.0));
    expect(r.query(0, 99).low, -5);
  });

  test('non-finite values are ignored', () {
    final r = RangeMinMax()..build(3, (i) => i == 1 ? 7 : double.nan, (i) => i == 1 ? 8 : double.nan);
    expect(r.query(0, 2), (low: 7.0, high: 8.0));
    expect(r.query(0, 0), (low: double.infinity, high: double.negativeInfinity));
  });
}
```

`packages/tradingchart_core/test/price_ticks_test.dart`:
```dart
import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  test('nice steps of 1, 2, 5', () {
    expect(priceTicks(0, 10, 5), [0, 2, 4, 6, 8, 10]);
  });

  test('keeps the ends despite floating point error', () {
    final t = priceTicks(1.1, 1.2, 4);
    expect(t.length, 3);
    expect(t.first, closeTo(1.1, 1e-12));
    expect(t.last, closeTo(1.2, 1e-12));
  });

  test('empty for flat, reversed or non-finite ranges', () {
    expect(priceTicks(1, 1, 5), isEmpty);
    expect(priceTicks(2, 1, 5), isEmpty);
    expect(priceTicks(0, double.infinity, 5), isEmpty);
    expect(priceTicks(0, 1, 0), isEmpty);
  });
}
```

- [ ] **Step 2: Run them to verify they fail**

Run: `cd packages/tradingchart_core && dart test`
Expected: compile errors for `PriceScale`, `RangeMinMax`, `priceTicks`.

- [ ] **Step 3: Implement**

`packages/tradingchart_core/lib/src/scale/price_scale.dart`:
```dart
/// Maps price to y (pixels, growing down) for one pane. Immutable.
final class PriceScale {
  const PriceScale({
    required this.top,
    required this.bottom,
    required this.min,
    required this.max,
  });

  /// Fits [low]..[high] between [top] and [bottom], with [margin] (a share of
  /// the range) above and below. A flat range gets +-1% of the price (+-1 at
  /// zero), so nothing divides by zero.
  factory PriceScale.fit({
    required double top,
    required double bottom,
    required double low,
    required double high,
    double margin = 0.1,
  }) {
    final pad = high == low
        ? (low == 0 ? 1.0 : low.abs() * 0.01)
        : (high - low) * margin;
    return PriceScale(top: top, bottom: bottom, min: low - pad, max: high + pad);
  }

  final double top;
  final double bottom;
  final double min;
  final double max;

  double priceToY(double price) =>
      bottom - (price - min) / (max - min) * (bottom - top);

  double yToPrice(double y) =>
      min + (bottom - y) / (bottom - top) * (max - min);
}
```

`packages/tradingchart_core/lib/src/scale/range_min_max.dart`:
```dart
import 'dart:math' as math;
import 'dart:typed_data';

/// Range min/max over a growing array: an iterative segment tree with
/// O(log n) query and point update. Non-finite values are ignored.
final class RangeMinMax {
  RangeMinMax() {
    _alloc(1);
  }

  late int _size;
  late Float64List _min;
  late Float64List _max;

  void _alloc(int leaves) {
    _size = 1;
    while (_size < leaves) {
      _size <<= 1;
    }
    _min = Float64List(2 * _size)..fillRange(0, 2 * _size, double.infinity);
    _max = Float64List(2 * _size)
      ..fillRange(0, 2 * _size, double.negativeInfinity);
  }

  /// Rebuilds from [length] values. Leaves room to grow to twice the length.
  void build(int length, double Function(int i) low, double Function(int i) high) {
    _alloc(math.max(1, length * 2));
    for (var i = 0; i < length; i++) {
      _min[_size + i] = _finiteOr(low(i), double.infinity);
      _max[_size + i] = _finiteOr(high(i), double.negativeInfinity);
    }
    _rebuildParents();
  }

  /// Sets index [i], growing when [i] is past the current room.
  void set(int i, double low, double high) {
    if (i >= _size) _grow(i + 1);
    var p = _size + i;
    _min[p] = _finiteOr(low, double.infinity);
    _max[p] = _finiteOr(high, double.negativeInfinity);
    for (p >>= 1; p >= 1; p >>= 1) {
      _min[p] = math.min(_min[2 * p], _min[2 * p + 1]);
      _max[p] = math.max(_max[2 * p], _max[2 * p + 1]);
    }
  }

  /// Min of lows and max of highs over [first]..[last] inclusive.
  /// `(infinity, -infinity)` when every value there was ignored.
  ({double low, double high}) query(int first, int last) {
    var lo = double.infinity, hi = double.negativeInfinity;
    var l = first + _size, r = last + _size + 1;
    while (l < r) {
      if (l.isOdd) {
        lo = math.min(lo, _min[l]);
        hi = math.max(hi, _max[l]);
        l++;
      }
      if (r.isOdd) {
        r--;
        lo = math.min(lo, _min[r]);
        hi = math.max(hi, _max[r]);
      }
      l >>= 1;
      r >>= 1;
    }
    return (low: lo, high: hi);
  }

  void _grow(int leaves) {
    final oldMin = _min, oldMax = _max, oldSize = _size;
    _alloc(leaves * 2);
    _min.setRange(_size, _size + oldSize, oldMin, oldSize);
    _max.setRange(_size, _size + oldSize, oldMax, oldSize);
    _rebuildParents();
  }

  void _rebuildParents() {
    for (var p = _size - 1; p >= 1; p--) {
      _min[p] = math.min(_min[2 * p], _min[2 * p + 1]);
      _max[p] = math.max(_max[2 * p], _max[2 * p + 1]);
    }
  }
}

double _finiteOr(double v, double fallback) => v.isFinite ? v : fallback;
```

`packages/tradingchart_core/lib/src/scale/price_ticks.dart`:
```dart
import 'dart:math' as math;

/// "Nice" price levels (steps of 1, 2 or 5 times a power of ten) inside
/// [min]..[max], about [maxCount] of them.
List<double> priceTicks(double min, double max, int maxCount) {
  if (!min.isFinite || !max.isFinite || !(max > min) || maxCount < 1) {
    return const [];
  }
  final raw = (max - min) / maxCount;
  final magnitude =
      math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final step = const [1.0, 2.0, 5.0, 10.0]
      .map((m) => m * magnitude)
      .firstWhere((s) => s >= raw);
  final first = (min / step - 1e-9).ceil();
  final last = (max / step + 1e-9).floor();
  return [for (var k = first; k <= last; k++) k * step];
}
```

Add to `lib/tradingchart_core.dart`:
```dart
export 'src/scale/price_scale.dart';
export 'src/scale/price_ticks.dart';
export 'src/scale/range_min_max.dart';
```

- [ ] **Step 4: Run the tests**

Run: `cd packages/tradingchart_core && dart test && dart analyze --fatal-infos`
Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add packages/tradingchart_core
git commit -m "feat(core): PriceScale, segment-tree RangeMinMax, nice price ticks"
```

---

### Task 4: Time ticks and labels

**Files:**
- Create: `packages/tradingchart_core/lib/src/scale/time_ticks.dart`
- Modify: `packages/tradingchart_core/lib/tradingchart_core.dart`
- Test: `packages/tradingchart_core/test/time_ticks_test.dart`

**Interfaces:**
- Consumes: `BarSeries.time(i)`.
- Produces: `TimeStep` (`TimeStep.ms(int)`, `TimeStep.months(int)`, fields `ms`, `months`, getter `approxMs`), `const List<TimeStep> timeSteps`, `TimeStep pickTimeStep(double msPerPx, double minLabelPx)`, `int timeBucket(int localMs, TimeStep step)`, `List<int> timeTickIndices(BarSeries bars, int first, int last, TimeStep step, int offsetMs)`, `String formatTimeLabel(int localMs, TimeStep step)`, `String formatTimeFull(int localMs)`. "local" means UTC ms plus the display offset.

- [ ] **Step 1: Write the failing test**

`packages/tradingchart_core/test/time_ticks_test.dart`:
```dart
import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

int utc(int y, int mo, int d, [int h = 0, int mi = 0]) =>
    DateTime.utc(y, mo, d, h, mi).millisecondsSinceEpoch;

void main() {
  test('picks the smallest step that keeps labels apart', () {
    // 1-minute bars, 8 px each: 7500 ms per px, 80 px apart needs >= 10 min.
    expect(pickTimeStep(7500, 80).ms, 15 * 60000);
    expect(pickTimeStep(1e12, 80).months, 12);
  });

  test('weeks start on Monday', () {
    const week = TimeStep.ms(7 * 86400000);
    final monday = timeBucket(utc(2026, 12, 21), week);
    expect(timeBucket(utc(2026, 12, 20, 23, 59), week), monday - 1);
    expect(timeBucket(utc(2026, 12, 27, 23, 59), week), monday);
  });

  test('month buckets follow the calendar', () {
    const quarter = TimeStep.months(3);
    expect(timeBucket(utc(2026, 3, 31), quarter),
        isNot(timeBucket(utc(2026, 4, 1), quarter)));
    expect(timeBucket(utc(2026, 4, 1), quarter), timeBucket(utc(2026, 6, 30), quarter));
  });

  test('tick indices are where a new bucket starts', () {
    final s = BarSeries()
      ..setAll([
        for (var h = 0; h < 6; h++)
          Bar(time: utc(2026, 12, 21, h), open: 1, high: 1, low: 1, close: 1),
      ]);
    expect(timeTickIndices(s, 0, 5, const TimeStep.ms(2 * 3600000), 0), [2, 4]);
  });

  test('labels', () {
    const m15 = TimeStep.ms(15 * 60000);
    expect(formatTimeLabel(utc(2026, 12, 21, 14, 5), m15), '14:05');
    expect(formatTimeLabel(utc(2026, 12, 21), m15), '21 Dec');
    expect(formatTimeLabel(utc(2026, 12, 21), const TimeStep.ms(86400000)), '21');
    expect(formatTimeLabel(utc(2026, 12, 1), const TimeStep.ms(86400000)), 'Dec');
    expect(formatTimeLabel(utc(2027, 1, 1), const TimeStep.months(1)), '2027');
    expect(formatTimeLabel(utc(2026, 5, 1), const TimeStep.months(1)), 'May');
    expect(formatTimeFull(utc(2026, 12, 21, 14, 5)), '2026-12-21 14:05');
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

Run: `cd packages/tradingchart_core && dart test test/time_ticks_test.dart`
Expected: compile errors.

- [ ] **Step 3: Implement**

`packages/tradingchart_core/lib/src/scale/time_ticks.dart`:
```dart
import '../bar_series.dart';

const _minute = 60000;
const _hour = 60 * _minute;
const _day = 24 * _hour;
const _week = 7 * _day;
const _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Distance between time-axis labels: a fixed [ms], or whole calendar
/// [months] when [months] > 0.
final class TimeStep {
  const TimeStep.ms(this.ms) : months = 0;
  const TimeStep.months(this.months) : ms = 0;

  final int ms;
  final int months;

  int get approxMs => months > 0 ? months * 30 * _day : ms;
}

const timeSteps = [
  TimeStep.ms(_minute), TimeStep.ms(5 * _minute), TimeStep.ms(15 * _minute),
  TimeStep.ms(30 * _minute), TimeStep.ms(_hour), TimeStep.ms(2 * _hour),
  TimeStep.ms(4 * _hour), TimeStep.ms(6 * _hour), TimeStep.ms(12 * _hour),
  TimeStep.ms(_day), TimeStep.ms(2 * _day), TimeStep.ms(_week),
  TimeStep.months(1), TimeStep.months(3), TimeStep.months(6),
  TimeStep.months(12),
];

/// Smallest step whose labels land at least [minLabelPx] apart.
TimeStep pickTimeStep(double msPerPx, double minLabelPx) => timeSteps
    .firstWhere((s) => s.approxMs >= msPerPx * minLabelPx,
        orElse: () => timeSteps.last);

/// Which label bucket [localMs] falls in. Weeks start on Monday.
int timeBucket(int localMs, TimeStep step) {
  if (step.months > 0) {
    final d = DateTime.fromMillisecondsSinceEpoch(localMs, isUtc: true);
    return (d.year * 12 + d.month - 1) ~/ step.months;
  }
  // 1970-01-01 was a Thursday; shifting by 3 days puts week edges on Monday.
  final shifted = step.ms == _week ? localMs + 3 * _day : localMs;
  return (shifted / step.ms).floor();
}

/// Bars in [first]..[last] that start a new bucket: where labels go.
List<int> timeTickIndices(
    BarSeries bars, int first, int last, TimeStep step, int offsetMs) {
  final out = <int>[];
  final from = first > 0 ? first - 1 : 0;
  var prev = timeBucket(bars.time(from).toInt() + offsetMs, step);
  for (var i = first; i <= last; i++) {
    final b = timeBucket(bars.time(i).toInt() + offsetMs, step);
    if (b != prev) out.add(i);
    prev = b;
  }
  return out;
}

/// Short axis label for a tick at [localMs].
String formatTimeLabel(int localMs, TimeStep step) {
  final d = DateTime.fromMillisecondsSinceEpoch(localMs, isUtc: true);
  final month = _monthNames[d.month - 1];
  if (step.months >= 12) return '${d.year}';
  if (step.months > 0) return d.month == 1 ? '${d.year}' : month;
  if (step.ms >= _day) return d.day == 1 ? month : '${d.day}';
  if (d.hour == 0 && d.minute == 0) return '${d.day} $month';
  return '${_two(d.hour)}:${_two(d.minute)}';
}

/// Full label for the crosshair: `2026-12-21 14:05`.
String formatTimeFull(int localMs) {
  final d = DateTime.fromMillisecondsSinceEpoch(localMs, isUtc: true);
  return '${d.year}-${_two(d.month)}-${_two(d.day)} '
      '${_two(d.hour)}:${_two(d.minute)}';
}

String _two(int n) => n.toString().padLeft(2, '0');
```

Add to `lib/tradingchart_core.dart`:
```dart
export 'src/scale/time_ticks.dart';
```

- [ ] **Step 4: Run the tests**

Run: `cd packages/tradingchart_core && dart test && dart analyze --fatal-infos`
Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add packages/tradingchart_core
git commit -m "feat(core): time axis steps, buckets and labels"
```

---

### Task 5: Indicators: `Indicator`, `Sma`, `Ema`, `IndicatorRegistry`

**Files:**
- Create: `packages/tradingchart_core/lib/src/json.dart`, `lib/src/indicators/indicator.dart`, `moving_averages.dart`, `registry.dart`
- Modify: `packages/tradingchart_core/lib/tradingchart_core.dart`
- Test: `packages/tradingchart_core/test/indicators_test.dart`

**Interfaces:**
- Consumes: `BarSeries`.
- Produces: `readField<T>(Map<String, Object?>, String)`, `readInt`, `readNum`, `readEnum` (exported, used by user indicators too); `enum IndicatorPlacement { overlay }`, `enum PlotKind { line }`, `PlotSpec({required String name, required int color, PlotKind kind = PlotKind.line, double width = 1.5})`, `enum PriceSource { open, high, low, close, hl2, hlc3 }` with `double of(BarSeries, int)`; `abstract interface class Indicator { String get id; IndicatorPlacement get placement; List<PlotSpec> get plots; void compute(BarSeries bars, int fromIndex, List<Float64List> out); Map<String, Object?> toJson(); }`; `Sma(int period, {PriceSource source, int color})`, `Ema(...)` (ids `sma_<period>_<source>`, `ema_<period>_<source>`, JSON `type` `sma` / `ema`); `IndicatorRegistry([Map<String, IndicatorFactory>])` with `register`, `fromJson`.

- [ ] **Step 1: Write the failing test**

`packages/tradingchart_core/test/indicators_test.dart`:
```dart
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

BarSeries closes(List<double> cs) => BarSeries()
  ..setAll([
    for (var i = 0; i < cs.length; i++)
      Bar(time: i, open: cs[i], high: cs[i] + 1, low: cs[i] - 1, close: cs[i]),
  ]);

List<double> run(Indicator ind, BarSeries s, {int from = 0, List<Float64List>? out}) {
  final o = out ?? [Float64List(256)];
  ind.compute(s, from, o);
  return o[0].sublist(0, s.length);
}

void main() {
  // Expected values use KLineChart's formulas: SMA seed, then 2/(n+1).
  test('SMA', () {
    final v = run(Sma(3), closes([1, 2, 3, 4, 5]));
    expect(v[0].isNaN && v[1].isNaN, isTrue);
    expect(v.sublist(2), [2, 3, 4]);
  });

  test('EMA', () {
    final v = run(Ema(3), closes([1, 2, 3, 10, 5]));
    expect(v[1].isNaN, isTrue);
    expect(v.sublist(2), [2, 6, 5.5]);
  });

  test('incremental compute matches full compute', () {
    for (final ind in [Sma(3), Ema(3)]) {
      final s = closes([1, 2, 3, 10, 5]);
      final out = [Float64List(256)];
      ind.compute(s, 0, out);
      s.updateLast(const Bar(time: 4, open: 8, high: 9, low: 7, close: 8));
      ind.compute(s, 4, out);
      expect(out[0][4], run(ind, s)[4], reason: ind.id);
    }
  });

  test('period longer than the data gives NaN, no crash', () {
    expect(run(Sma(50), closes([1, 2])).every((x) => x.isNaN), isTrue);
    expect(run(Ema(50), closes([1, 2])).every((x) => x.isNaN), isTrue);
  });

  test('price sources', () {
    final s = closes([4]);
    expect(PriceSource.hl2.of(s, 0), 4);
    expect(PriceSource.high.of(s, 0), 5);
    expect(PriceSource.hlc3.of(s, 0), 4);
  });

  test('bad period throws ArgumentError', () {
    expect(() => Sma(0), throwsArgumentError);
    expect(() => Ema(-1), throwsArgumentError);
  });

  test('JSON round trip through the registry', () {
    final r = IndicatorRegistry();
    final e = r.fromJson(Ema(20, source: PriceSource.hl2, color: 0xFF112233).toJson()) as Ema;
    expect((e.period, e.source, e.color), (20, PriceSource.hl2, 0xFF112233));
    expect(r.fromJson(Sma(5).toJson()).id, 'sma_5_close');
  });

  test('hostile JSON throws FormatException', () {
    final r = IndicatorRegistry();
    expect(() => r.fromJson({'type': 'nope'}), throwsFormatException);
    expect(() => r.fromJson({'type': 'sma', 'period': 0, 'source': 'close', 'color': 1}),
        throwsFormatException);
    expect(() => r.fromJson({'type': 'sma', 'period': '5', 'source': 'close', 'color': 1}),
        throwsFormatException);
    expect(() => r.fromJson({'type': 'sma', 'period': 5, 'source': 'x', 'color': 1}),
        throwsFormatException);
  });

  test('users can register their own types', () {
    final r = IndicatorRegistry()..register('sma2', (j) => Sma(readInt(j, 'p')));
    expect(r.fromJson({'type': 'sma2', 'p': 7}).id, 'sma_7_close');
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

Run: `cd packages/tradingchart_core && dart test test/indicators_test.dart`
Expected: compile errors.

- [ ] **Step 3: Implement**

`packages/tradingchart_core/lib/src/json.dart`:
```dart
/// Reads [key] as a [T] or throws [FormatException].
T readField<T>(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v is! T) {
    throw FormatException('"$key" must be a $T, got ${v.runtimeType}');
  }
  return v;
}

int readInt(Map<String, Object?> json, String key) => readField<int>(json, key);

double readNum(Map<String, Object?> json, String key) =>
    readField<num>(json, key).toDouble();

/// Reads [key] as the name of one of [values].
E readEnum<E extends Enum>(Map<String, Object?> json, String key, List<E> values) {
  final name = readField<String>(json, key);
  return values.firstWhere((e) => e.name == name,
      orElse: () => throw FormatException('unknown $key "$name"'));
}
```

`packages/tradingchart_core/lib/src/indicators/indicator.dart`:
```dart
import 'dart:typed_data';

import '../bar_series.dart';

/// Where an indicator draws. Separate panes come in v0.2.
enum IndicatorPlacement { overlay }

/// How a plot is drawn. More kinds come in v0.2.
enum PlotKind { line }

/// One output line (or later histogram, shape...) of an indicator.
final class PlotSpec {
  const PlotSpec({
    required this.name,
    required this.color,
    this.kind = PlotKind.line,
    this.width = 1.5,
  });

  final String name;
  final int color;
  final PlotKind kind;
  final double width;
}

/// Which price of a bar an indicator reads.
enum PriceSource {
  open, high, low, close, hl2, hlc3;

  double of(BarSeries b, int i) => switch (this) {
        PriceSource.open => b.open(i),
        PriceSource.high => b.high(i),
        PriceSource.low => b.low(i),
        PriceSource.close => b.close(i),
        PriceSource.hl2 => (b.high(i) + b.low(i)) / 2,
        PriceSource.hlc3 => (b.high(i) + b.low(i) + b.close(i)) / 3,
      };
}

/// Turns bars into plots. Built-ins and (later) user scripts both implement
/// this, so the renderer cannot tell them apart.
abstract interface class Indicator {
  /// Unique on one chart, e.g. `ema_20_close`.
  String get id;

  IndicatorPlacement get placement;

  List<PlotSpec> get plots;

  /// Writes values for bars `fromIndex..bars.length - 1` into `out[plot][i]`
  /// (NaN = no value). Values before [fromIndex] are from earlier calls and
  /// may be read. Each `out[plot]` is at least `bars.length` long.
  void compute(BarSeries bars, int fromIndex, List<Float64List> out);

  /// Must include a `type` key known to the [IndicatorRegistry].
  Map<String, Object?> toJson();
}
```

`packages/tradingchart_core/lib/src/indicators/moving_averages.dart`:
```dart
import 'dart:math' as math;
import 'dart:typed_data';

import '../bar_series.dart';
import '../json.dart';
import 'indicator.dart';

/// Simple moving average.
final class Sma implements Indicator {
  Sma(this.period, {this.source = PriceSource.close, this.color = 0xFFF2A93B}) {
    if (period < 1) throw ArgumentError.value(period, 'period', 'must be >= 1');
  }

  factory Sma.fromJson(Map<String, Object?> j) => Sma(readInt(j, 'period'),
      source: readEnum(j, 'source', PriceSource.values),
      color: readInt(j, 'color'));

  final int period;
  final PriceSource source;
  final int color;

  @override
  String get id => 'sma_${period}_${source.name}';

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  late final List<PlotSpec> plots = [PlotSpec(name: 'SMA $period', color: color)];

  @override
  void compute(BarSeries bars, int fromIndex, List<Float64List> out) {
    final o = out[0];
    final s0 = math.max(0, fromIndex - period + 1);
    var sum = 0.0;
    for (var i = s0; i < fromIndex; i++) {
      sum += source.of(bars, i);
    }
    for (var i = fromIndex; i < bars.length; i++) {
      sum += source.of(bars, i);
      if (i - period >= s0) sum -= source.of(bars, i - period);
      o[i] = i >= period - 1 ? sum / period : double.nan;
    }
  }

  @override
  Map<String, Object?> toJson() =>
      {'type': 'sma', 'period': period, 'source': source.name, 'color': color};
}

/// Exponential moving average, seeded with the SMA of the first [period] bars.
final class Ema implements Indicator {
  Ema(this.period, {this.source = PriceSource.close, this.color = 0xFF4C8DF6}) {
    if (period < 1) throw ArgumentError.value(period, 'period', 'must be >= 1');
  }

  factory Ema.fromJson(Map<String, Object?> j) => Ema(readInt(j, 'period'),
      source: readEnum(j, 'source', PriceSource.values),
      color: readInt(j, 'color'));

  final int period;
  final PriceSource source;
  final int color;

  @override
  String get id => 'ema_${period}_${source.name}';

  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  late final List<PlotSpec> plots = [PlotSpec(name: 'EMA $period', color: color)];

  @override
  void compute(BarSeries bars, int fromIndex, List<Float64List> out) {
    final o = out[0];
    final n = bars.length;
    var start = fromIndex;
    if (start <= period - 1) {
      var sum = 0.0;
      for (var i = 0; i < math.min(n, period); i++) {
        sum += source.of(bars, i);
        o[i] = double.nan;
      }
      if (n < period) return;
      o[period - 1] = sum / period;
      start = period;
    }
    for (var i = start; i < n; i++) {
      o[i] = (2 * source.of(bars, i) + (period - 1) * o[i - 1]) / (period + 1);
    }
  }

  @override
  Map<String, Object?> toJson() =>
      {'type': 'ema', 'period': period, 'source': source.name, 'color': color};
}
```

`packages/tradingchart_core/lib/src/indicators/registry.dart`:
```dart
import '../json.dart';
import 'indicator.dart';
import 'moving_averages.dart';

typedef IndicatorFactory = Indicator Function(Map<String, Object?> json);

/// Rebuilds indicators from JSON by their `type`. Users add their own types.
final class IndicatorRegistry {
  IndicatorRegistry([Map<String, IndicatorFactory> extra = const {}])
      : _factories = {'sma': Sma.fromJson, 'ema': Ema.fromJson, ...extra};

  final Map<String, IndicatorFactory> _factories;

  void register(String type, IndicatorFactory factory) =>
      _factories[type] = factory;

  /// Throws [FormatException] for unknown types and bad values.
  Indicator fromJson(Map<String, Object?> json) {
    final type = readField<String>(json, 'type');
    final factory = _factories[type] ??
        (throw FormatException('unknown indicator type "$type"'));
    try {
      return factory(json);
    } on ArgumentError catch (e) {
      throw FormatException('bad "$type" indicator: ${e.message}');
    }
  }
}
```

Add to `lib/tradingchart_core.dart`:
```dart
export 'src/indicators/indicator.dart';
export 'src/indicators/moving_averages.dart';
export 'src/indicators/registry.dart';
export 'src/json.dart';
```

- [ ] **Step 4: Run the tests**

Run: `cd packages/tradingchart_core && dart test && dart analyze --fatal-infos`
Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add packages/tradingchart_core
git commit -m "feat(core): Indicator interface, incremental SMA/EMA, registry"
```

---

### Task 6: `ChartTheme` and `ChartTemplate`

**Files:**
- Create: `packages/tradingchart_core/lib/src/model/theme.dart`, `template.dart`
- Modify: `packages/tradingchart_core/lib/tradingchart_core.dart`
- Test: `packages/tradingchart_core/test/template_test.dart`

**Interfaces:**
- Consumes: `readInt`, `readNum`, `readField`, `IndicatorRegistry`, `Indicator`.
- Produces: `ChartTheme` with int fields `background, grid, text, upColor, downColor, upWickColor, downWickColor, volumeUpColor, volumeDownColor, crosshairColor, labelBackground, labelText`, `double textSize` (default 11), constants `ChartTheme.dark`, `ChartTheme.light`, `copyWith`, `toJson`, `ChartTheme.fromJson`, value `==`. `ChartTemplate({required ChartTheme theme, List<Indicator> indicators = const []})`, `static const version = 1`, `toJson()`, `ChartTemplate.fromJson(Object? json, IndicatorRegistry registry)`.

- [ ] **Step 1: Write the failing test**

`packages/tradingchart_core/test/template_test.dart`:
```dart
import 'dart:convert';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

void main() {
  final registry = IndicatorRegistry();

  test('theme JSON round trip and copyWith', () {
    final t = ChartTheme.dark.copyWith(upColor: 0xFF00FF00, textSize: 13);
    expect(ChartTheme.fromJson(t.toJson()), t);
    expect(t == ChartTheme.dark, isFalse);
  });

  test('template round trip through a JSON string', () {
    final t = ChartTemplate(theme: ChartTheme.light, indicators: [Ema(20), Sma(50)]);
    final back = ChartTemplate.fromJson(jsonDecode(jsonEncode(t.toJson())), registry);
    expect(back.theme, ChartTheme.light);
    expect(back.indicators.map((i) => i.id), ['ema_20_close', 'sma_50_close']);
  });

  test('hostile JSON throws FormatException', () {
    Map<String, Object?> good() => jsonDecode(jsonEncode(
        ChartTemplate(theme: ChartTheme.dark).toJson())) as Map<String, Object?>;
    expect(() => ChartTemplate.fromJson([], registry), throwsFormatException);
    expect(() => ChartTemplate.fromJson(good()..['type'] = 'layout', registry),
        throwsFormatException);
    expect(() => ChartTemplate.fromJson(good()..['version'] = 99, registry),
        throwsFormatException);
    expect(() => ChartTemplate.fromJson(good()..remove('theme'), registry),
        throwsFormatException);
    expect(() => ChartTemplate.fromJson(good()..['indicators'] = [42], registry),
        throwsFormatException);
    expect(() => ChartTemplate.fromJson(good()..['indicators'] = [{'type': 'x'}], registry),
        throwsFormatException);
    final big = good();
    (big['theme'] as Map<String, Object?>)['textSize'] = 1000;
    expect(() => ChartTemplate.fromJson(big, registry), throwsFormatException);
    final badColor = good();
    (badColor['theme'] as Map<String, Object?>)['grid'] = -1;
    expect(() => ChartTemplate.fromJson(badColor, registry), throwsFormatException);
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

Run: `cd packages/tradingchart_core && dart test test/template_test.dart`
Expected: compile errors.

- [ ] **Step 3: Implement**

`packages/tradingchart_core/lib/src/model/theme.dart`:
```dart
import '../json.dart';

/// Colours (ARGB ints) and text size of a chart. Immutable.
final class ChartTheme {
  const ChartTheme({
    required this.background,
    required this.grid,
    required this.text,
    this.textSize = 11,
    required this.upColor,
    required this.downColor,
    required this.upWickColor,
    required this.downWickColor,
    required this.volumeUpColor,
    required this.volumeDownColor,
    required this.crosshairColor,
    required this.labelBackground,
    required this.labelText,
  });

  static const dark = ChartTheme(
    background: 0xFF0F1117,
    grid: 0xFF1C1F26,
    text: 0xFF9BA1AD,
    upColor: 0xFF1DB98A,
    downColor: 0xFFE5484D,
    upWickColor: 0xFF1DB98A,
    downWickColor: 0xFFE5484D,
    volumeUpColor: 0x661DB98A,
    volumeDownColor: 0x66E5484D,
    crosshairColor: 0xFF6B7280,
    labelBackground: 0xFF2A2F3A,
    labelText: 0xFFFFFFFF,
  );

  static const light = ChartTheme(
    background: 0xFFFFFFFF,
    grid: 0xFFEEF0F3,
    text: 0xFF2B2F36,
    upColor: 0xFF0E9F6E,
    downColor: 0xFFD92D3A,
    upWickColor: 0xFF0E9F6E,
    downWickColor: 0xFFD92D3A,
    volumeUpColor: 0x550E9F6E,
    volumeDownColor: 0x55D92D3A,
    crosshairColor: 0xFF9CA3AF,
    labelBackground: 0xFF2B2F36,
    labelText: 0xFFFFFFFF,
  );

  final int background;
  final int grid;
  final int text;
  final double textSize;
  final int upColor;
  final int downColor;
  final int upWickColor;
  final int downWickColor;
  final int volumeUpColor;
  final int volumeDownColor;
  final int crosshairColor;
  final int labelBackground;
  final int labelText;

  ChartTheme copyWith({
    int? background,
    int? grid,
    int? text,
    double? textSize,
    int? upColor,
    int? downColor,
    int? upWickColor,
    int? downWickColor,
    int? volumeUpColor,
    int? volumeDownColor,
    int? crosshairColor,
    int? labelBackground,
    int? labelText,
  }) =>
      ChartTheme(
        background: background ?? this.background,
        grid: grid ?? this.grid,
        text: text ?? this.text,
        textSize: textSize ?? this.textSize,
        upColor: upColor ?? this.upColor,
        downColor: downColor ?? this.downColor,
        upWickColor: upWickColor ?? this.upWickColor,
        downWickColor: downWickColor ?? this.downWickColor,
        volumeUpColor: volumeUpColor ?? this.volumeUpColor,
        volumeDownColor: volumeDownColor ?? this.volumeDownColor,
        crosshairColor: crosshairColor ?? this.crosshairColor,
        labelBackground: labelBackground ?? this.labelBackground,
        labelText: labelText ?? this.labelText,
      );

  Map<String, Object?> toJson() => {
        'background': background,
        'grid': grid,
        'text': text,
        'textSize': textSize,
        'upColor': upColor,
        'downColor': downColor,
        'upWickColor': upWickColor,
        'downWickColor': downWickColor,
        'volumeUpColor': volumeUpColor,
        'volumeDownColor': volumeDownColor,
        'crosshairColor': crosshairColor,
        'labelBackground': labelBackground,
        'labelText': labelText,
      };

  /// Throws [FormatException] for missing keys, bad colours or text size.
  factory ChartTheme.fromJson(Map<String, Object?> j) {
    int color(String key) {
      final v = readInt(j, key);
      if (v < 0 || v > 0xFFFFFFFF) {
        throw FormatException('"$key" is not an ARGB colour: $v');
      }
      return v;
    }

    final size = readNum(j, 'textSize');
    if (size < 6 || size > 40) {
      throw FormatException('"textSize" must be 6..40, got $size');
    }
    return ChartTheme(
      background: color('background'),
      grid: color('grid'),
      text: color('text'),
      textSize: size,
      upColor: color('upColor'),
      downColor: color('downColor'),
      upWickColor: color('upWickColor'),
      downWickColor: color('downWickColor'),
      volumeUpColor: color('volumeUpColor'),
      volumeDownColor: color('volumeDownColor'),
      crosshairColor: color('crosshairColor'),
      labelBackground: color('labelBackground'),
      labelText: color('labelText'),
    );
  }

  List<Object> get _fields => [
        background, grid, text, textSize, upColor, downColor, upWickColor,
        downWickColor, volumeUpColor, volumeDownColor, crosshairColor,
        labelBackground, labelText,
      ];

  @override
  bool operator ==(Object other) {
    if (other is! ChartTheme) return false;
    final a = _fields, b = other._fields;
    for (var k = 0; k < a.length; k++) {
      if (a[k] != b[k]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_fields);
}
```

`packages/tradingchart_core/lib/src/model/template.dart`:
```dart
import '../indicators/indicator.dart';
import '../indicators/registry.dart';
import '../json.dart';
import 'theme.dart';

/// A chart's whole look: theme plus indicators. Saved and loaded as JSON.
final class ChartTemplate {
  const ChartTemplate({required this.theme, this.indicators = const []});

  static const version = 1;

  final ChartTheme theme;
  final List<Indicator> indicators;

  Map<String, Object?> toJson() => {
        'type': 'template',
        'version': version,
        'theme': theme.toJson(),
        'indicators': [for (final i in indicators) i.toJson()],
      };

  /// Throws [FormatException] for anything that is not a valid template.
  factory ChartTemplate.fromJson(Object? json, IndicatorRegistry registry) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('template must be a JSON object');
    }
    if (json['type'] != 'template') {
      throw const FormatException('not a template');
    }
    if (json['version'] != version) {
      throw FormatException('unsupported template version ${json['version']}');
    }
    final theme =
        ChartTheme.fromJson(readField<Map<String, Object?>>(json, 'theme'));
    final list = readField<List<Object?>>(json, 'indicators');
    return ChartTemplate(theme: theme, indicators: [
      for (final e in list)
        e is Map<String, Object?>
            ? registry.fromJson(e)
            : throw const FormatException('indicator must be a JSON object'),
    ]);
  }
}
```

Add to `lib/tradingchart_core.dart`:
```dart
export 'src/model/template.dart';
export 'src/model/theme.dart';
```

- [ ] **Step 4: Run the tests**

Run: `cd packages/tradingchart_core && dart test && dart analyze --fatal-infos`
Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add packages/tradingchart_core
git commit -m "feat(core): ChartTheme and ChartTemplate with strict JSON"
```

---

### Task 7: Widget package and `TradingChartController`

**Files:**
- Modify: `pubspec.yaml` (workspace member)
- Create: `packages/tradingchart/pubspec.yaml`, `analysis_options.yaml`, `lib/tradingchart.dart`, `lib/src/controller.dart`
- Test: `packages/tradingchart/test/helpers.dart`, `packages/tradingchart/test/controller_test.dart`

**Interfaces:**
- Consumes: everything exported by `tradingchart_core`.
- Produces: `TradingChartController({int pricePrecision = 2, ChartTheme theme = ChartTheme.dark})` extends `ChangeNotifier` with `pricePrecision`, `BarSeries bars`, `ValueNotifier<Viewport> viewport`, `ValueNotifier<Offset?> crosshair` (local px of the whole chart box), `RangeMinMax priceRange`, `RangeMinMax volumeRange` (high = volume), `ChartTheme theme` (get/set), `int epoch` (increments on `setBars`), `setBars(List<Bar>)`, `prependBars(List<Bar>)`, `updateLast(Bar)`, `addIndicator(Indicator)`, `removeIndicator(String id)`, `int indicatorCount`, `Indicator indicatorAt(int k)`, `List<Float64List> plotValues(int k)`, `RangeMinMax plotRange(int k, int p)`, `scrollToLast()`, `ChartTemplate template`, `applyTemplate(ChartTemplate)`.
- Produces (test helpers): `List<Bar> sampleBars(int n, {int seed = 1})`, `Widget host(Widget child, {Size size = const Size(800, 400)})`.

- [ ] **Step 1: Create the package**

Add the member to the root `pubspec.yaml`:
```yaml
workspace:
  - packages/tradingchart_core
  - packages/tradingchart
```

`packages/tradingchart/pubspec.yaml`:
```yaml
name: tradingchart
description: Fast, customisable financial candlestick charts for Flutter - volume, indicators, crosshair, pan and zoom, live updates, themes and templates.
version: 0.1.0
homepage: https://flutter.tradingchart.dev
topics: [chart, finance, trading, candlestick]
environment:
  sdk: ^3.6.0
  flutter: ">=3.27.0"
resolution: workspace
dependencies:
  flutter:
    sdk: flutter
  tradingchart_core: ^0.1.0
dev_dependencies:
  flutter_test:
    sdk: flutter
```

`packages/tradingchart/analysis_options.yaml`:
```yaml
include: package:flutter_lints/flutter.yaml
```

Run:
```bash
cd /Volumes/external/App/tradingchart/packages/tradingchart && flutter pub add --dev flutter_lints
```
Expected: `flutter_lints` added, pub get resolves `tradingchart_core` from the workspace.

- [ ] **Step 2: Write the failing test**

`packages/tradingchart/test/helpers.dart`:
```dart
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:tradingchart/tradingchart.dart';

/// Deterministic random-walk 1-minute bars starting 2026-12-01 UTC.
List<Bar> sampleBars(int n, {int seed = 1}) {
  final rng = Random(seed);
  final start = DateTime.utc(2026, 12, 1).millisecondsSinceEpoch;
  var close = 100.0;
  return List.generate(n, (i) {
    final open = close;
    close = open + (rng.nextDouble() - 0.5) * 2;
    return Bar(
      time: start + i * 60000,
      open: open,
      high: max(open, close) + rng.nextDouble(),
      low: min(open, close) - rng.nextDouble(),
      close: close,
      volume: 100 + rng.nextDouble() * 900,
    );
  });
}

/// Puts [child] at the top-left of the test screen, so local == global.
Widget host(Widget child, {Size size = const Size(800, 400)}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(size: size, child: child),
      ),
    );
```

`packages/tradingchart/test/controller_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart/tradingchart.dart';

import 'helpers.dart';

Bar at(int t, double c) => Bar(time: t, open: c, high: c, low: c, close: c, volume: 1);

void main() {
  test('setBars follows the last bar and bumps epoch', () {
    final c = TradingChartController()..setBars(sampleBars(100));
    expect(c.viewport.value.rightIndex, 104);
    expect(c.epoch, 1);
  });

  test('updateLast replaces same time, appends newer and follows', () {
    final c = TradingChartController()..setBars([at(0, 1), at(60, 2)]);
    c.updateLast(at(60, 3));
    expect((c.bars.length, c.bars.close(1)), (2, 3.0));
    final r = c.viewport.value.rightIndex;
    c.updateLast(at(120, 4));
    expect(c.bars.length, 3);
    expect(c.viewport.value.rightIndex, r + 1);
  });

  test('updateLast does not move a view scrolled into history', () {
    final c = TradingChartController()..setBars(sampleBars(100));
    c.viewport.value = const Viewport(barSpacing: 8, rightIndex: 10);
    c.updateLast(at(sampleBars(100).last.time + 60000, 1));
    expect(c.viewport.value.rightIndex, 10);
  });

  test('updateLast on empty chart starts and follows', () {
    final c = TradingChartController();
    c.updateLast(at(0, 5));
    expect(c.bars.length, 1);
    expect(c.viewport.value.rightIndex, 5);
    expect(c.priceRange.query(0, 0), (low: 5.0, high: 5.0));
  });

  test('updateLast with an older time throws and changes nothing', () {
    final c = TradingChartController()..setBars([at(0, 1), at(60, 2)]);
    expect(() => c.updateLast(at(30, 9)), throwsArgumentError);
    expect(c.bars.length, 2);
  });

  test('prependBars keeps the same bars on screen', () {
    final all = sampleBars(300);
    final c = TradingChartController()..setBars(all.sublist(100));
    c.viewport.value = const Viewport(barSpacing: 8, rightIndex: 50);
    final timeAtRight = c.bars.time(50);
    c.prependBars(all.sublist(0, 100));
    expect(c.viewport.value.rightIndex, 150);
    expect(c.bars.time(150), timeAtRight);
  });

  test('indicators compute, update live and can be removed', () {
    final c = TradingChartController()..setBars([at(0, 1), at(60, 2), at(120, 3)]);
    c.addIndicator(Sma(2));
    expect(c.indicatorCount, 1);
    expect(c.plotValues(0)[0][2], 2.5);
    c.updateLast(at(120, 5));
    expect(c.plotValues(0)[0][2], 3.5);
    c.updateLast(at(180, 7));
    expect(c.plotValues(0)[0][3], 6);
    expect(c.plotRange(0, 0).query(0, 3).high, 6);
    expect(() => c.addIndicator(Sma(2)), throwsArgumentError);
    c.removeIndicator('sma_2_close');
    expect(c.indicatorCount, 0);
  });

  test('indicator buffers grow with many live bars', () {
    final c = TradingChartController()..setBars([at(0, 1)]);
    c.addIndicator(Ema(3));
    for (var t = 1; t < 1000; t++) {
      c.updateLast(at(t * 60, t.toDouble()));
    }
    expect(c.plotValues(0)[0][999], closeTo(998, 1e-6));
  });

  test('template round trip', () {
    final c = TradingChartController()..setBars(sampleBars(50));
    c.addIndicator(Ema(20));
    c.theme = ChartTheme.light;
    final other = TradingChartController()..setBars(sampleBars(50));
    other.applyTemplate(c.template);
    expect(other.theme, ChartTheme.light);
    expect(other.indicatorAt(0).id, 'ema_20_close');
    expect(() => other.applyTemplate(ChartTemplate(theme: ChartTheme.dark, indicators: [Sma(2), Sma(2)])),
        throwsArgumentError);
    expect(other.indicatorAt(0).id, 'ema_20_close');
  });

  test('notifies listeners on data changes', () {
    final c = TradingChartController();
    var n = 0;
    c.addListener(() => n++);
    c.setBars([at(0, 1)]);
    c.updateLast(at(0, 2));
    c.theme = ChartTheme.light;
    expect(n, 3);
  });

  test('bad precision throws', () {
    expect(() => TradingChartController(pricePrecision: -1), throwsArgumentError);
  });
}
```

- [ ] **Step 3: Run it to verify it fails**

Run: `cd packages/tradingchart && flutter test test/controller_test.dart`
Expected: compile errors, `TradingChartController` not found.

- [ ] **Step 4: Implement**

`packages/tradingchart/lib/tradingchart.dart`:
```dart
/// Fast, customisable financial charts for Flutter.
library;

export 'package:tradingchart_core/tradingchart_core.dart';

export 'src/controller.dart';
```

`packages/tradingchart/lib/src/controller.dart`:
```dart
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

/// One chart's data, indicators, theme and view.
///
/// Listeners of the controller hear data, theme and indicator changes.
/// [viewport] and [crosshair] are separate notifiers, so panning and moving
/// the crosshair never rebuild widgets.
class TradingChartController extends ChangeNotifier {
  TradingChartController({this.pricePrecision = 2, ChartTheme theme = ChartTheme.dark})
      : _theme = theme {
    if (pricePrecision < 0 || pricePrecision > 12) {
      throw ArgumentError.value(pricePrecision, 'pricePrecision', 'must be 0..12');
    }
  }

  final int pricePrecision;
  final BarSeries bars = BarSeries();
  final ValueNotifier<Viewport> viewport = ValueNotifier(const Viewport());

  /// Pointer position in the chart box (local pixels); null when hidden.
  final ValueNotifier<Offset?> crosshair = ValueNotifier(null);

  /// Low/high of every bar, for autoscale.
  final RangeMinMax priceRange = RangeMinMax();

  /// Volume of every bar in `high`, for the volume scale.
  final RangeMinMax volumeRange = RangeMinMax();

  final List<_Active> _active = [];
  int _epoch = 0;
  ChartTheme _theme;

  /// Increments on every [setBars]: a new data set.
  int get epoch => _epoch;

  ChartTheme get theme => _theme;
  set theme(ChartTheme value) {
    if (value == _theme) return;
    _theme = value;
    notifyListeners();
  }

  int get indicatorCount => _active.length;
  Indicator indicatorAt(int k) => _active[k].indicator;

  /// `plotValues(k)[p][i]`: plot p of indicator k at bar i (NaN = none).
  List<Float64List> plotValues(int k) => _active[k].out;
  RangeMinMax plotRange(int k, int p) => _active[k].ranges[p];

  /// Replaces all bars and scrolls to the last one.
  void setBars(List<Bar> list) {
    bars.setAll(list);
    _epoch++;
    _rebuildAll();
    viewport.value = viewport.value.followLast(bars.length);
    notifyListeners();
  }

  /// Adds older bars at the front; the view stays on the same bars.
  void prependBars(List<Bar> list) {
    if (list.isEmpty) return;
    bars.prepend(list);
    _rebuildAll();
    final v = viewport.value;
    viewport.value =
        Viewport(barSpacing: v.barSpacing, rightIndex: v.rightIndex + list.length);
    notifyListeners();
  }

  /// Live update: a bar with the last bar's time replaces it, a newer one is
  /// appended. Throws [ArgumentError] for an older time.
  void updateLast(Bar bar) {
    final n = bars.length;
    if (n > 0 && bar.time == bars.time(n - 1)) {
      bars.updateLast(bar);
    } else {
      final v = viewport.value;
      final following = n == 0 || v.rightIndex >= n - 1;
      bars.append(bar);
      if (following) {
        viewport.value = n == 0
            ? v.followLast(1)
            : Viewport(barSpacing: v.barSpacing, rightIndex: v.rightIndex + 1);
      }
    }
    final i = bars.length - 1;
    priceRange.set(i, bar.low, bar.high);
    volumeRange.set(i, 0, bar.volume);
    for (final a in _active) {
      _update(a, i);
    }
    notifyListeners();
  }

  /// Throws [ArgumentError] if an indicator with the same id is on the chart.
  void addIndicator(Indicator indicator) {
    if (_active.any((a) => a.indicator.id == indicator.id)) {
      throw ArgumentError('indicator "${indicator.id}" is already on the chart');
    }
    final a = _Active(indicator);
    _active.add(a);
    _recompute(a);
    notifyListeners();
  }

  void removeIndicator(String id) {
    _active.removeWhere((a) => a.indicator.id == id);
    notifyListeners();
  }

  void scrollToLast() => viewport.value = viewport.value.followLast(bars.length);

  ChartTemplate get template => ChartTemplate(
      theme: _theme, indicators: [for (final a in _active) a.indicator]);

  /// Replaces theme and indicators. Throws [ArgumentError] (changing nothing)
  /// if two indicators share an id.
  void applyTemplate(ChartTemplate t) {
    final ids = {for (final i in t.indicators) i.id};
    if (ids.length != t.indicators.length) {
      throw ArgumentError('template has duplicate indicator ids');
    }
    _active
      ..clear()
      ..addAll(t.indicators.map(_Active.new));
    _active.forEach(_recompute);
    _theme = t.theme;
    notifyListeners();
  }

  void _rebuildAll() {
    priceRange.build(bars.length, bars.low, bars.high);
    volumeRange.build(bars.length, (_) => 0, bars.volume);
    _active.forEach(_recompute);
  }

  void _recompute(_Active a) {
    final capacity = math.max(256, bars.length * 2);
    a.out = [for (final _ in a.indicator.plots) Float64List(capacity)];
    a.indicator.compute(bars, 0, a.out);
    for (var p = 0; p < a.out.length; p++) {
      final values = a.out[p];
      a.ranges[p].build(bars.length, (i) => values[i], (i) => values[i]);
    }
  }

  void _update(_Active a, int i) {
    if (a.out.isNotEmpty && a.out.first.length <= i) return _recompute(a);
    a.indicator.compute(bars, i, a.out);
    for (var p = 0; p < a.out.length; p++) {
      a.ranges[p].set(i, a.out[p][i], a.out[p][i]);
    }
  }

  @override
  void dispose() {
    viewport.dispose();
    crosshair.dispose();
    super.dispose();
  }
}

class _Active {
  _Active(this.indicator)
      : ranges = [for (final _ in indicator.plots) RangeMinMax()];

  final Indicator indicator;
  final List<RangeMinMax> ranges;
  List<Float64List> out = const [];
}
```

- [ ] **Step 5: Run the tests**

Run: `cd packages/tradingchart && flutter test && flutter analyze --fatal-infos`
Expected: all pass.

- [ ] **Step 6: Commit**

```bash
git add pubspec.yaml pubspec.lock packages/tradingchart
git commit -m "feat: tradingchart package with TradingChartController"
```

---

### Task 8: `ChartFrame`, `Scene` and geometry

**Files:**
- Create: `packages/tradingchart/lib/src/render/frame.dart`, `scene.dart`, `geometry.dart`
- Test: `packages/tradingchart/test/geometry_test.dart`

**Interfaces:**
- Consumes: `TradingChartController` (Task 7), `Viewport`, `PriceScale`.
- Produces: `ChartFrame.of(Size)` with `Rect plot, priceAxis, timeAxis`, constants `priceAxisWidth = 64`, `timeAxisHeight = 24`, `volumeShare = 0.2`. `Scene.compute(TradingChartController, Size)` with `frame`, `viewport`, `({int first, int last})? range`, `PriceScale price`, `double volumeMax`. `int? barIndexAt(TradingChartController c, double x, Size size)` (x in box coordinates). `FloatBuffer` with `clear()`, `line(x1, y1, x2, y2)`, `rect(l, t, r, b)` (two triangles), `int length`, `bool isEmpty`, `Float32List view`. `SeriesGeometry` with buffers `upBodies, downBodies, upWicks, downWicks, upVolume, downVolume` and `build(BarSeries, Scene)`. `void buildLine(FloatBuffer out, Float64List values, Scene scene)`.

- [ ] **Step 1: Write the failing test**

`packages/tradingchart/test/geometry_test.dart`:
```dart
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart/src/render/geometry.dart';
import 'package:tradingchart/src/render/scene.dart';
import 'package:tradingchart/tradingchart.dart';

import 'helpers.dart';

void main() {
  const size = Size(300, 200); // plot is 236 x 176

  TradingChartController three() => TradingChartController()
    ..setBars(const [
      Bar(time: 0, open: 1, high: 2.5, low: 0.5, close: 2, volume: 1), // up
      Bar(time: 60000, open: 2, high: 2.5, low: 0.5, close: 1, volume: 1), // down
      Bar(time: 120000, open: 1.5, high: 2, low: 1, close: 1.5, volume: 1), // doji
    ]);

  test('candles split by colour, positioned by the viewport', () {
    final c = three();
    final g = SeriesGeometry()..build(c.bars, Scene.compute(c, size));
    expect(g.upBodies.length, 24); // up bar + doji, 12 floats per rect
    expect(g.downBodies.length, 12);
    expect(g.upWicks.length, 8);
    expect(g.downWicks.length, 4);
    // rightIndex 7, spacing 8: bar 0 centred at 236 - 7.5 * 8 = 176; half body 3.
    expect(g.upBodies.view[0], 173);
    // Doji body is 1 px tall: floats are l,t,r,t,r,b,l,t,r,b,l,b.
    expect(g.upBodies.view[17] - g.upBodies.view[13], 1);
    expect(g.upVolume.length + g.downVolume.length, 36);
  });

  test('flat market draws 1 px bodies', () {
    final c = TradingChartController()
      ..setBars([for (var i = 0; i < 3; i++) Bar(time: i, open: 1, high: 1, low: 1, close: 1)]);
    final g = SeriesGeometry()..build(c.bars, Scene.compute(c, size));
    final v = g.upBodies.view;
    expect(v.length, 36);
    expect(v[5] - v[1], 1);
    expect(v.every((x) => x.isFinite), isTrue);
  });

  test('compressed mode draws one line per pixel column', () {
    final c = TradingChartController()..setBars(sampleBars(1000));
    c.viewport.value = const Viewport(barSpacing: 0.5, rightIndex: 999);
    final g = SeriesGeometry()..build(c.bars, Scene.compute(c, size));
    expect(g.upBodies.isEmpty && g.downBodies.isEmpty, isTrue);
    final columns = (g.upWicks.length + g.downWicks.length) ~/ 4;
    expect(columns, inInclusiveRange(200, 238));
  });

  test('lines skip NaN gaps', () {
    final c = TradingChartController()..setBars(sampleBars(4));
    final out = FloatBuffer();
    buildLine(out, Float64List.fromList([1, double.nan, 3, 4]), Scene.compute(c, size));
    expect(out.length, 4);
  });

  test('zero size gives no geometry', () {
    final c = three();
    final scene = Scene.compute(c, Size.zero);
    expect(scene.range, isNull);
    final g = SeriesGeometry()..build(c.bars, scene);
    expect(g.upBodies.isEmpty, isTrue);
    expect(barIndexAt(c, 10, Size.zero), isNull);
  });

  test('barIndexAt clamps to the data', () {
    final c = three();
    expect(barIndexAt(c, 176, size), 0);
    expect(barIndexAt(c, -1000, size), 0);
    expect(barIndexAt(c, 235, size), 2);
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

Run: `cd packages/tradingchart && flutter test test/geometry_test.dart`
Expected: compile errors.

- [ ] **Step 3: Implement**

`packages/tradingchart/lib/src/render/frame.dart`:
```dart
import 'dart:math' as math;
import 'dart:ui';

/// Where the plot and the axes go inside the chart box.
final class ChartFrame {
  const ChartFrame._(this.plot, this.priceAxis, this.timeAxis);

  factory ChartFrame.of(Size size) {
    final w = math.max(0.0, size.width - priceAxisWidth);
    final h = math.max(0.0, size.height - timeAxisHeight);
    return ChartFrame._(
      Rect.fromLTWH(0, 0, w, h),
      Rect.fromLTWH(w, 0, size.width - w, h),
      Rect.fromLTWH(0, h, size.width, size.height - h),
    );
  }

  static const priceAxisWidth = 64.0;
  static const timeAxisHeight = 24.0;

  /// Share of the plot height used by volume bars at the bottom.
  static const volumeShare = 0.2;

  final Rect plot;
  final Rect priceAxis;
  final Rect timeAxis;
}
```

`packages/tradingchart/lib/src/render/scene.dart`:
```dart
import 'dart:math' as math;
import 'dart:ui';

import 'package:tradingchart_core/tradingchart_core.dart';

import '../controller.dart';
import 'frame.dart';

/// What the painters share for one frame: layout, visible bars and scales.
final class Scene {
  const Scene._(this.frame, this.viewport, this.range, this.price, this.volumeMax);

  static Scene compute(TradingChartController c, Size size) {
    final frame = ChartFrame.of(size);
    final v = c.viewport.value;
    final range = v.visibleRange(frame.plot.width, c.bars.length);
    var low = double.infinity, high = double.negativeInfinity, volumeMax = 0.0;
    if (range != null) {
      final r = c.priceRange.query(range.first, range.last);
      low = r.low;
      high = r.high;
      for (var k = 0; k < c.indicatorCount; k++) {
        for (var p = 0; p < c.indicatorAt(k).plots.length; p++) {
          final q = c.plotRange(k, p).query(range.first, range.last);
          low = math.min(low, q.low);
          high = math.max(high, q.high);
        }
      }
      volumeMax = c.volumeRange.query(range.first, range.last).high;
    }
    if (!low.isFinite || !high.isFinite) {
      low = 0;
      high = 1;
    }
    final price = PriceScale.fit(
        top: frame.plot.top, bottom: frame.plot.bottom, low: low, high: high);
    return Scene._(frame, v, range, price, volumeMax.isFinite ? volumeMax : 0);
  }

  final ChartFrame frame;
  final Viewport viewport;
  final ({int first, int last})? range;
  final PriceScale price;
  final double volumeMax;

  /// Centre x (box coordinates) of bar [i].
  double xOf(int i) =>
      frame.plot.left + viewport.indexToX(i.toDouble(), frame.plot.width);
}

/// Bar under box x, clamped to the data. Null without bars or plot.
int? barIndexAt(TradingChartController c, double x, Size size) {
  final plot = ChartFrame.of(size).plot;
  if (c.bars.isEmpty || plot.width <= 0) return null;
  return c.viewport.value
      .xToIndex(x - plot.left, plot.width)
      .round()
      .clamp(0, c.bars.length - 1);
}
```

`packages/tradingchart/lib/src/render/geometry.dart`:
```dart
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:tradingchart_core/tradingchart_core.dart';

import 'frame.dart';
import 'scene.dart';

/// Growable float buffer reused across frames, so drawing allocates nothing
/// per bar.
final class FloatBuffer {
  Float32List _data = Float32List(4096);
  int length = 0;

  bool get isEmpty => length == 0;

  /// The filled part, without copying.
  Float32List get view => Float32List.sublistView(_data, 0, length);

  void clear() => length = 0;

  void line(double x1, double y1, double x2, double y2) {
    _room(4);
    _data[length++] = x1;
    _data[length++] = y1;
    _data[length++] = x2;
    _data[length++] = y2;
  }

  /// Two triangles: (l,t) (r,t) (r,b) and (l,t) (r,b) (l,b).
  void rect(double l, double t, double r, double b) {
    _room(12);
    final d = _data;
    var n = length;
    d[n++] = l; d[n++] = t; d[n++] = r; d[n++] = t; d[n++] = r; d[n++] = b;
    d[n++] = l; d[n++] = t; d[n++] = r; d[n++] = b; d[n++] = l; d[n++] = b;
    length = n;
  }

  void _room(int n) {
    if (length + n <= _data.length) return;
    final next = Float32List(math.max(_data.length * 2, length + n));
    next.setRange(0, length, _data);
    _data = next;
  }
}

/// Candle, wick and volume geometry for one frame, split by colour.
final class SeriesGeometry {
  final upBodies = FloatBuffer();
  final downBodies = FloatBuffer();
  final upWicks = FloatBuffer();
  final downWicks = FloatBuffer();
  final upVolume = FloatBuffer();
  final downVolume = FloatBuffer();

  void build(BarSeries bars, Scene scene) {
    for (final b in [upBodies, downBodies, upWicks, downWicks, upVolume, downVolume]) {
      b.clear();
    }
    final range = scene.range;
    if (range == null) return;
    if (scene.viewport.barSpacing < 2) {
      _compressed(bars, scene, range.first, range.last);
      return;
    }
    final s = scene.price;
    final plot = scene.frame.plot;
    final half = math.max(0.5, (scene.viewport.barSpacing * 0.8).floorToDouble() / 2);
    final volHeight = plot.height * ChartFrame.volumeShare;
    for (var i = range.first; i <= range.last; i++) {
      final x = scene.xOf(i);
      final o = bars.open(i), c = bars.close(i);
      final up = c >= o;
      final yo = s.priceToY(o), yc = s.priceToY(c);
      final top = math.min(yo, yc);
      final bottom = math.max(math.max(yo, yc), top + 1);
      (up ? upBodies : downBodies).rect(x - half, top, x + half, bottom);
      (up ? upWicks : downWicks)
          .line(x, s.priceToY(bars.high(i)), x, s.priceToY(bars.low(i)));
      if (scene.volumeMax > 0) {
        final h = bars.volume(i) / scene.volumeMax * volHeight;
        (up ? upVolume : downVolume).rect(x - half, plot.bottom - h, x + half, plot.bottom);
      }
    }
  }

  /// Several bars per pixel: one high-low line per pixel column.
  void _compressed(BarSeries bars, Scene scene, int first, int last) {
    final s = scene.price;
    final plot = scene.frame.plot;
    final volHeight = plot.height * ChartFrame.volumeShare;
    var col = scene.xOf(first).floor();
    var open = bars.open(first), close = bars.close(first);
    var high = bars.high(first), low = bars.low(first), volume = bars.volume(first);

    void flush() {
      final up = close >= open;
      final x = col + 0.5;
      final yh = s.priceToY(high);
      final yl = math.max(s.priceToY(low), yh + 1);
      (up ? upWicks : downWicks).line(x, yh, x, yl);
      if (scene.volumeMax > 0) {
        final h = volume / scene.volumeMax * volHeight;
        (up ? upVolume : downVolume)
            .rect(col.toDouble(), plot.bottom - h, col + 1.0, plot.bottom);
      }
    }

    for (var i = first + 1; i <= last; i++) {
      final c = scene.xOf(i).floor();
      if (c != col) {
        flush();
        col = c;
        open = bars.open(i);
        high = bars.high(i);
        low = bars.low(i);
        volume = bars.volume(i);
      } else {
        high = math.max(high, bars.high(i));
        low = math.min(low, bars.low(i));
        volume = math.max(volume, bars.volume(i));
      }
      close = bars.close(i);
    }
    flush();
  }
}

/// Segments between neighbouring finite values of one plot.
void buildLine(FloatBuffer out, Float64List values, Scene scene) {
  out.clear();
  final range = scene.range;
  if (range == null) return;
  final s = scene.price;
  for (var i = range.first; i < range.last; i++) {
    final a = values[i], b = values[i + 1];
    if (a.isFinite && b.isFinite) {
      out.line(scene.xOf(i), s.priceToY(a), scene.xOf(i + 1), s.priceToY(b));
    }
  }
}
```

- [ ] **Step 4: Run the tests**

Run: `cd packages/tradingchart && flutter test && flutter analyze --fatal-infos`
Expected: all pass. If the `compressed mode` count is outside the range, print `columns` and check that `Scene.compute` with `rightIndex: 999` shows about 472 bars (236 px / 0.5).

- [ ] **Step 5: Commit**

```bash
git add packages/tradingchart
git commit -m "feat: chart frame, scene and batched candle/volume/line geometry"
```

---

### Task 9: Painters, `TradingChart` widget (no gestures yet), goldens

**Files:**
- Create: `packages/tradingchart/lib/src/render/label_cache.dart`, `background_painter.dart`, `series_painter.dart`, `overlay_painter.dart`, `lib/src/legend.dart`, `lib/src/trading_chart.dart`
- Modify: `packages/tradingchart/lib/tradingchart.dart`
- Test: `packages/tradingchart/test/render_test.dart`, `packages/tradingchart/test/goldens/*.png` (generated)

**Interfaces:**
- Consumes: `Scene`, `barIndexAt`, `SeriesGeometry`, `FloatBuffer`, `buildLine`, `ChartFrame`, `priceTicks`, `pickTimeStep`, `timeTickIndices`, `formatTimeLabel`, `formatTimeFull`.
- Produces: `typedef PriceFormatter = String Function(double price)`, `typedef TimeFormatter = String Function(int utcMs)`, `typedef LegendBuilder = Widget Function(BuildContext context, Bar? bar)`, `DefaultLegend({required Bar? bar, required ChartTheme theme, required PriceFormatter formatPrice})`, `TradingChart({required TradingChartController controller, Duration timeZoneOffset = Duration.zero, Future<void> Function(int oldestTime)? onNeedHistory, LegendBuilder? legendBuilder, PriceFormatter? priceFormatter, TimeFormatter? timeFormatter})`. The state class `TradingChartState` is public so Task 10 can add gesture methods in the same file; its painters are created in `initState` and recreated in `didUpdateWidget` when inputs change.

- [ ] **Step 1: Write the failing test**

`packages/tradingchart/test/render_test.dart`:
```dart
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart/tradingchart.dart';

import 'helpers.dart';

void main() {
  Future<TradingChartController> pump(WidgetTester tester,
      {ChartTheme theme = ChartTheme.dark, int bars = 120, Size size = const Size(600, 300)}) async {
    final c = TradingChartController(theme: theme);
    if (bars > 0) c.setBars(sampleBars(bars));
    await tester.pumpWidget(host(TradingChart(controller: c), size: size));
    return c;
  }

  testWidgets('dark', (tester) async {
    await pump(tester);
    await expectLater(find.byType(TradingChart), matchesGoldenFile('goldens/dark.png'));
  });

  testWidgets('light with EMA and crosshair', (tester) async {
    final c = await pump(tester, theme: ChartTheme.light);
    c.addIndicator(Ema(20));
    c.crosshair.value = const Offset(300, 150);
    await tester.pump();
    await expectLater(find.byType(TradingChart), matchesGoldenFile('goldens/light_ema_crosshair.png'));
  });

  testWidgets('compressed', (tester) async {
    final c = await pump(tester, bars: 2000);
    c.viewport.value = const Viewport(barSpacing: 1, rightIndex: 1999);
    await tester.pump();
    await expectLater(find.byType(TradingChart), matchesGoldenFile('goldens/compressed.png'));
  });

  testWidgets('empty', (tester) async {
    await pump(tester, bars: 0);
    await expectLater(find.byType(TradingChart), matchesGoldenFile('goldens/empty.png'));
  });

  testWidgets('zero and tiny sizes do not throw', (tester) async {
    for (final s in [Size.zero, const Size(10, 10), const Size(70, 30)]) {
      final c = await pump(tester, size: s);
      c.crosshair.value = const Offset(5, 5);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('legend shows the hovered bar, else the last bar', (tester) async {
    final c = await pump(tester);
    final last = c.bars[c.bars.length - 1];
    expect(find.textContaining('C ${last.close.toStringAsFixed(2)}'), findsOneWidget);
    c.crosshair.value = const Offset(10, 100);
    await tester.pump();
    expect(find.textContaining('C ${last.close.toStringAsFixed(2)}'), findsNothing);
  });

  testWidgets('custom legend and price formatter', (tester) async {
    final c = TradingChartController()..setBars(sampleBars(10));
    await tester.pumpWidget(host(TradingChart(
      controller: c,
      priceFormatter: (p) => '\$${p.round()}',
      legendBuilder: (context, bar) => Text('custom ${bar!.time}'),
    )));
    expect(find.text('custom ${c.bars[9].time}'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

Run: `cd packages/tradingchart && flutter test test/render_test.dart`
Expected: compile errors, `TradingChart` not found.

- [ ] **Step 3: Implement**

`packages/tradingchart/lib/src/render/label_cache.dart`:
```dart
import 'package:flutter/painting.dart';

/// Laid-out labels reused across frames. Labels not used during a frame are
/// dropped at [endFrame]; a new style drops everything.
final class LabelCache {
  final _live = <String, TextPainter>{};
  final _used = <String>{};
  TextStyle? _style;

  void beginFrame(TextStyle style) {
    if (style != _style) {
      dispose();
      _style = style;
    }
    _used.clear();
  }

  TextPainter get(String text) {
    _used.add(text);
    return _live.putIfAbsent(
        text,
        () => TextPainter(
              text: TextSpan(text: text, style: _style),
              textDirection: TextDirection.ltr,
            )..layout());
  }

  void endFrame() {
    _live.removeWhere((key, painter) {
      final drop = !_used.contains(key);
      if (drop) painter.dispose();
      return drop;
    });
  }

  void dispose() {
    for (final p in _live.values) {
      p.dispose();
    }
    _live.clear();
  }
}
```

`packages/tradingchart/lib/src/legend.dart`:
```dart
import 'package:flutter/widgets.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

typedef PriceFormatter = String Function(double price);

/// Formats a UTC millisecond time for the crosshair label.
typedef TimeFormatter = String Function(int utcMs);

/// Builds the legend for [bar] (the hovered bar, else the last bar; null
/// when there are no bars).
typedef LegendBuilder = Widget Function(BuildContext context, Bar? bar);

/// `O 1.10  H 1.20  L 1.00  C 1.15`, coloured by the bar's direction.
class DefaultLegend extends StatelessWidget {
  const DefaultLegend({
    super.key,
    required this.bar,
    required this.theme,
    required this.formatPrice,
  });

  final Bar? bar;
  final ChartTheme theme;
  final PriceFormatter formatPrice;

  @override
  Widget build(BuildContext context) {
    final b = bar;
    if (b == null) return const SizedBox.shrink();
    return Text(
      'O ${formatPrice(b.open)}  H ${formatPrice(b.high)}  '
      'L ${formatPrice(b.low)}  C ${formatPrice(b.close)}',
      style: TextStyle(
        color: Color(b.close >= b.open ? theme.upColor : theme.downColor),
        fontSize: theme.textSize,
      ),
    );
  }
}
```

`packages/tradingchart/lib/src/render/series_painter.dart`:
```dart
import 'package:flutter/rendering.dart';

import '../controller.dart';
import 'geometry.dart';
import 'scene.dart';

/// Volume, wicks, candle bodies and indicator lines: a few batched draw calls.
class SeriesPainter extends CustomPainter {
  SeriesPainter(this.controller)
      : super(repaint: Listenable.merge([controller, controller.viewport]));

  final TradingChartController controller;
  final _geometry = SeriesGeometry();
  final _lines = <FloatBuffer>[];
  final _fill = Paint()..style = PaintingStyle.fill;
  final _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;

  @override
  void paint(Canvas canvas, Size size) {
    final scene = Scene.compute(controller, size);
    if (scene.range == null) return;
    final t = controller.theme;
    final g = _geometry..build(controller.bars, scene);
    canvas.save();
    canvas.clipRect(scene.frame.plot);
    _vertices(canvas, g.upVolume, t.volumeUpColor);
    _vertices(canvas, g.downVolume, t.volumeDownColor);
    _segments(canvas, g.upWicks, t.upWickColor, 1);
    _segments(canvas, g.downWicks, t.downWickColor, 1);
    _vertices(canvas, g.upBodies, t.upColor);
    _vertices(canvas, g.downBodies, t.downColor);
    var n = 0;
    for (var k = 0; k < controller.indicatorCount; k++) {
      final plots = controller.indicatorAt(k).plots;
      final values = controller.plotValues(k);
      for (var p = 0; p < plots.length; p++) {
        if (_lines.length <= n) _lines.add(FloatBuffer());
        final buffer = _lines[n++];
        buildLine(buffer, values[p], scene);
        _segments(canvas, buffer, plots[p].color, plots[p].width);
      }
    }
    canvas.restore();
  }

  void _vertices(Canvas canvas, FloatBuffer b, int color) {
    if (b.isEmpty) return;
    _fill.color = Color(color);
    canvas.drawVertices(
        Vertices.raw(VertexMode.triangles, b.view), BlendMode.srcOver, _fill);
  }

  void _segments(Canvas canvas, FloatBuffer b, int color, double width) {
    if (b.isEmpty) return;
    _stroke
      ..color = Color(color)
      ..strokeWidth = width;
    canvas.drawRawPoints(PointMode.lines, b.view, _stroke);
  }

  @override
  bool shouldRepaint(SeriesPainter oldDelegate) =>
      oldDelegate.controller != controller;
}
```

`packages/tradingchart/lib/src/render/background_painter.dart`:
```dart
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import '../controller.dart';
import '../legend.dart';
import 'geometry.dart';
import 'label_cache.dart';
import 'scene.dart';

/// Background, grid lines, axis borders and axis labels.
class BackgroundPainter extends CustomPainter {
  BackgroundPainter(this.controller,
      {required this.formatPrice, required this.timeZoneOffset})
      : super(repaint: Listenable.merge([controller, controller.viewport]));

  final TradingChartController controller;
  final PriceFormatter formatPrice;
  final Duration timeZoneOffset;
  final labels = LabelCache();
  final _grid = FloatBuffer();
  final _fill = Paint();
  final _line = Paint()..strokeWidth = 1;

  @override
  void paint(Canvas canvas, Size size) {
    final t = controller.theme;
    _fill.color = Color(t.background);
    canvas.drawRect(Offset.zero & size, _fill);
    final scene = Scene.compute(controller, size);
    final frame = scene.frame;
    final plot = frame.plot;
    if (plot.isEmpty) return;
    labels.beginFrame(TextStyle(color: Color(t.text), fontSize: t.textSize));
    _grid.clear();

    final ticks = priceTicks(
        scene.price.min, scene.price.max, math.max(2, plot.height ~/ 40));
    for (final p in ticks) {
      final y = scene.price.priceToY(p);
      if (y < plot.top || y > plot.bottom) continue;
      _grid.line(plot.left, y, plot.right, y);
      final label = labels.get(formatPrice(p));
      label.paint(canvas, Offset(frame.priceAxis.left + 6, y - label.height / 2));
    }

    final range = scene.range;
    if (range != null) {
      final bars = controller.bars;
      final offset = timeZoneOffset.inMilliseconds;
      final msPerBar = range.last > range.first
          ? (bars.time(range.last) - bars.time(range.first)) /
              (range.last - range.first)
          : 60000.0;
      final step = pickTimeStep(msPerBar / scene.viewport.barSpacing, 80);
      var lastX = double.negativeInfinity;
      for (final i in timeTickIndices(bars, range.first, range.last, step, offset)) {
        final x = scene.xOf(i);
        if (x < plot.left || x > plot.right || x - lastX < 60) continue;
        lastX = x;
        _grid.line(x, plot.top, x, plot.bottom);
        final label = labels.get(formatTimeLabel(bars.time(i).toInt() + offset, step));
        label.paint(canvas, Offset(x - label.width / 2, frame.timeAxis.top + 4));
      }
    }

    _grid.line(plot.right, plot.top, plot.right, plot.bottom);
    _grid.line(plot.left, plot.bottom, plot.right, plot.bottom);
    _line.color = Color(t.grid);
    canvas.drawRawPoints(PointMode.lines, _grid.view, _line);
    labels.endFrame();
  }

  @override
  bool shouldRepaint(BackgroundPainter oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.formatPrice != formatPrice ||
      oldDelegate.timeZoneOffset != timeZoneOffset;

  void dispose() => labels.dispose();
}
```

`packages/tradingchart/lib/src/render/overlay_painter.dart`:
```dart
import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../controller.dart';
import '../legend.dart';
import 'frame.dart';
import 'geometry.dart';
import 'label_cache.dart';
import 'scene.dart';

/// Last-price line and label, crosshair and its axis labels. Only this layer
/// repaints when the crosshair moves.
class OverlayPainter extends CustomPainter {
  OverlayPainter(this.controller,
      {required this.formatPrice, required this.formatTime})
      : super(
            repaint: Listenable.merge(
                [controller, controller.viewport, controller.crosshair]));

  final TradingChartController controller;
  final PriceFormatter formatPrice;
  final TimeFormatter formatTime;
  final labels = LabelCache();
  final _dashes = FloatBuffer();
  final _line = Paint()..strokeWidth = 1;
  final _fill = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final c = controller;
    if (c.bars.isEmpty) return;
    final scene = Scene.compute(c, size);
    final frame = scene.frame;
    final plot = frame.plot;
    if (plot.isEmpty) return;
    final t = c.theme;
    labels.beginFrame(TextStyle(color: Color(t.labelText), fontSize: t.textSize));

    final n = c.bars.length;
    final lastClose = c.bars.close(n - 1);
    final lastColor = lastClose >= c.bars.open(n - 1) ? t.upColor : t.downColor;
    final ly = scene.price.priceToY(lastClose);
    if (ly >= plot.top && ly <= plot.bottom) {
      _line.color = Color(lastColor);
      canvas.drawLine(Offset(plot.left, ly), Offset(plot.right, ly), _line);
      _priceLabel(canvas, frame, ly, formatPrice(lastClose), lastColor);
    }

    final pos = c.crosshair.value;
    if (pos != null && plot.contains(pos)) {
      final i = barIndexAt(c, pos.dx, size)!;
      final x = scene.xOf(i);
      _dashes.clear();
      _dash(plot.left, pos.dy, plot.right, pos.dy);
      _dash(x, plot.top, x, plot.bottom);
      _line.color = Color(t.crosshairColor);
      canvas.drawRawPoints(PointMode.lines, _dashes.view, _line);
      _priceLabel(canvas, frame, pos.dy, formatPrice(scene.price.yToPrice(pos.dy)),
          t.labelBackground);
      _timeLabel(canvas, frame, x, formatTime(c.bars.time(i).toInt()),
          t.labelBackground);
    }
    labels.endFrame();
  }

  void _dash(double x1, double y1, double x2, double y2) {
    const on = 4.0, period = 8.0;
    final length = math.sqrt((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1));
    if (length == 0) return;
    final dx = (x2 - x1) / length, dy = (y2 - y1) / length;
    for (var d = 0.0; d < length; d += period) {
      final e = math.min(d + on, length);
      _dashes.line(x1 + dx * d, y1 + dy * d, x1 + dx * e, y1 + dy * e);
    }
  }

  void _priceLabel(Canvas canvas, ChartFrame frame, double y, String text, int background) {
    final p = labels.get(text);
    final rect = Rect.fromLTWH(frame.priceAxis.left, y - p.height / 2 - 2,
        frame.priceAxis.width, p.height + 4);
    _fill.color = Color(background);
    canvas.drawRect(rect, _fill);
    p.paint(canvas, Offset(rect.left + 6, rect.top + 2));
  }

  void _timeLabel(Canvas canvas, ChartFrame frame, double x, String text, int background) {
    final p = labels.get(text);
    final w = p.width + 12;
    final left = (x - w / 2).clamp(0.0, math.max(0.0, frame.timeAxis.right - w));
    final rect = Rect.fromLTWH(left, frame.timeAxis.top, w, p.height + 6);
    _fill.color = Color(background);
    canvas.drawRect(rect, _fill);
    p.paint(canvas, Offset(rect.left + 6, rect.top + 3));
  }

  @override
  bool shouldRepaint(OverlayPainter oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.formatPrice != formatPrice ||
      oldDelegate.formatTime != formatTime;

  void dispose() => labels.dispose();
}
```

`packages/tradingchart/lib/src/trading_chart.dart`:
```dart
import 'package:flutter/widgets.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'controller.dart';
import 'legend.dart';
import 'render/background_painter.dart';
import 'render/overlay_painter.dart';
import 'render/scene.dart';
import 'render/series_painter.dart';

/// A candlestick chart with volume, indicator overlays, crosshair and legend.
///
/// Give it a bounded size (it falls back to 400 x 300 when unbounded). Pass
/// stable formatter functions: new ones rebuild the painters.
class TradingChart extends StatefulWidget {
  const TradingChart({
    super.key,
    required this.controller,
    this.timeZoneOffset = Duration.zero,
    this.onNeedHistory,
    this.legendBuilder,
    this.priceFormatter,
    this.timeFormatter,
  });

  final TradingChartController controller;

  /// Clock used for labels. Data stays in UTC.
  final Duration timeZoneOffset;

  /// Called (one call at a time) when the user scrolls near the oldest bar.
  /// Load older bars and pass them to [TradingChartController.prependBars].
  /// If a call adds no bars, it is not called again until the next setBars.
  final Future<void> Function(int oldestTime)? onNeedHistory;

  final LegendBuilder? legendBuilder;

  /// Price text everywhere. Default: `toStringAsFixed(pricePrecision)`.
  final PriceFormatter? priceFormatter;

  /// Crosshair time label. Default: `2026-12-21 14:05` in [timeZoneOffset].
  final TimeFormatter? timeFormatter;

  @override
  State<TradingChart> createState() => TradingChartState();
}

class TradingChartState extends State<TradingChart> {
  late BackgroundPainter _background;
  late SeriesPainter _series;
  late OverlayPainter _overlay;
  late PriceFormatter _formatPrice;
  Size _size = Size.zero;

  TradingChartController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _makePainters();
  }

  @override
  void didUpdateWidget(TradingChart old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller ||
        old.priceFormatter != widget.priceFormatter ||
        old.timeFormatter != widget.timeFormatter ||
        old.timeZoneOffset != widget.timeZoneOffset) {
      _disposePainters();
      _makePainters();
    }
  }

  void _makePainters() {
    final precision = _c.pricePrecision;
    final offset = widget.timeZoneOffset.inMilliseconds;
    _formatPrice = widget.priceFormatter ?? (p) => p.toStringAsFixed(precision);
    final formatTime = widget.timeFormatter ?? (t) => formatTimeFull(t + offset);
    _background = BackgroundPainter(_c,
        formatPrice: _formatPrice, timeZoneOffset: widget.timeZoneOffset);
    _series = SeriesPainter(_c);
    _overlay = OverlayPainter(_c, formatPrice: _formatPrice, formatTime: formatTime);
  }

  void _disposePainters() {
    _background.dispose();
    _overlay.dispose();
  }

  @override
  void dispose() {
    _disposePainters();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      _size = Size(
        constraints.hasBoundedWidth ? constraints.maxWidth : 400,
        constraints.hasBoundedHeight ? constraints.maxHeight : 300,
      );
      return SizedBox.fromSize(
        size: _size,
        child: Stack(children: [
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _background))),
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _series))),
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _overlay))),
          Positioned(left: 8, top: 4, child: IgnorePointer(child: _legend())),
        ]),
      );
    });
  }

  Widget _legend() => ListenableBuilder(
        listenable: Listenable.merge([_c, _c.viewport, _c.crosshair]),
        builder: (context, _) {
          final pos = _c.crosshair.value;
          final i = _c.bars.isEmpty
              ? null
              : pos == null
                  ? _c.bars.length - 1
                  : barIndexAt(_c, pos.dx, _size);
          final bar = i == null ? null : _c.bars[i];
          final builder = widget.legendBuilder;
          return builder != null
              ? builder(context, bar)
              : DefaultLegend(bar: bar, theme: _c.theme, formatPrice: _formatPrice);
        },
      );
}
```

Add to `lib/tradingchart.dart`:
```dart
export 'src/legend.dart';
export 'src/trading_chart.dart';
```

- [ ] **Step 4: Generate the goldens and look at them**

Run: `cd packages/tradingchart && flutter test --update-goldens test/render_test.dart`
Then open each PNG in `packages/tradingchart/test/goldens/` (Read tool) and check by eye:
- `dark.png`: dark background, green/red candles, volume at the bottom, grid, price labels on the right, time labels at the bottom, last-price line with a coloured label.
- `light_ema_crosshair.png`: white background, blue EMA line through the candles, dashed crosshair, grey labels on both axes.
- `compressed.png`: thin one-pixel columns, no gaps.
- `empty.png`: background and axes only.
Text shows as boxes (the test font); that is expected. If anything looks wrong, fix the painter and regenerate.

- [ ] **Step 5: Run the tests**

Run: `cd packages/tradingchart && flutter test && flutter analyze --fatal-infos`
Expected: all pass.

- [ ] **Step 6: Commit**

```bash
git add packages/tradingchart
git commit -m "feat: layered painters, TradingChart widget, legend and goldens"
```

---

### Task 10: Gestures and history paging

**Files:**
- Modify: `packages/tradingchart/lib/src/trading_chart.dart`
- Test: `packages/tradingchart/test/gestures_test.dart`

**Interfaces:**
- Consumes: `Viewport.pan/zoom/clamp`, `ChartFrame.of`, `TradingChartController.epoch`, `onNeedHistory`.
- Produces: behaviour only: touch/mouse drag pans, fling, pinch/wheel/trackpad zoom anchored at the pointer, long press (touch) or hover (mouse) crosshair, double tap scrolls to last, `onNeedHistory` when the left edge is within 20 bars of the oldest bar.

- [ ] **Step 1: Write the failing test**

`packages/tradingchart/test/gestures_test.dart`:
```dart
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart/tradingchart.dart';

import 'helpers.dart';

const plotWidth = 800 - 64.0;

void main() {
  Future<TradingChartController> pump(WidgetTester tester,
      {Future<void> Function(int)? onNeedHistory}) async {
    final c = TradingChartController()..setBars(sampleBars(500));
    await tester.pumpWidget(host(TradingChart(controller: c, onNeedHistory: onNeedHistory)));
    return c;
  }

  Future<void> scroll(WidgetTester tester, Offset delta) async {
    await tester.sendEventToBinding(
        PointerScrollEvent(position: const Offset(400, 200), scrollDelta: delta));
    await tester.pump();
  }

  testWidgets('drag right pans into history', (tester) async {
    final c = await pump(tester);
    final before = c.viewport.value.rightIndex;
    await tester.timedDragFrom(const Offset(400, 200), const Offset(100, 0),
        const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(c.viewport.value.rightIndex, lessThan(before - 9));
  });

  testWidgets('mouse wheel zooms around the pointer', (tester) async {
    final c = await pump(tester);
    final v = c.viewport.value;
    final before = v.xToIndex(400, plotWidth);
    await scroll(tester, const Offset(0, -100));
    final after = c.viewport.value;
    expect(after.barSpacing, greaterThan(v.barSpacing));
    expect(after.xToIndex(400, plotWidth), closeTo(before, 1e-6));
  });

  testWidgets('hover shows the crosshair, leaving hides it', (tester) async {
    final c = await pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(100, 100));
    await mouse.moveTo(const Offset(200, 150));
    await tester.pump();
    expect(c.crosshair.value, const Offset(200, 150));
    await mouse.moveTo(const Offset(790, 590)); // outside the chart
    await tester.pump();
    expect(c.crosshair.value, isNull);
    await mouse.removePointer();
  });

  testWidgets('long press shows the crosshair until release', (tester) async {
    final c = await pump(tester);
    final g = await tester.startGesture(const Offset(300, 120));
    await tester.pump(const Duration(milliseconds: 600));
    expect(c.crosshair.value, const Offset(300, 120));
    await g.moveTo(const Offset(320, 130));
    expect(c.crosshair.value, const Offset(320, 130));
    final right = c.viewport.value.rightIndex;
    await g.up();
    expect(c.crosshair.value, isNull);
    expect(c.viewport.value.rightIndex, right); // no pan while scrubbing
  });

  testWidgets('double tap scrolls to the last bar', (tester) async {
    final c = await pump(tester);
    c.viewport.value = const Viewport(barSpacing: 8, rightIndex: 100);
    await tester.tapAt(const Offset(300, 200));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(300, 200));
    await tester.pump();
    expect(c.viewport.value.rightIndex, 504);
  });

  testWidgets('scrolling near the oldest bar loads history once at a time', (tester) async {
    var calls = 0;
    late TradingChartController c;
    final older = sampleBars(600).sublist(0, 100).map((b) => Bar(
        time: b.time - 600 * 60000, open: b.open, high: b.high, low: b.low,
        close: b.close, volume: b.volume)).toList();
    c = await pump(tester, onNeedHistory: (oldest) async {
      calls++;
      expect(oldest, c.bars.time(0).toInt());
      c.prependBars(older);
    });
    await scroll(tester, const Offset(-4000, 0));
    expect(calls, 1);
    expect(c.bars.length, 600);
  });

  testWidgets('empty history stops calls until setBars', (tester) async {
    var calls = 0;
    final c = await pump(tester, onNeedHistory: (_) async => calls++);
    await scroll(tester, const Offset(-4000, 0));
    await scroll(tester, const Offset(-10, 0));
    expect(calls, 1);
    c.setBars(sampleBars(500));
    await tester.pump();
    await scroll(tester, const Offset(-4000, 0));
    expect(calls, 2);
  });

  testWidgets('a failing history call is reported and retried', (tester) async {
    var calls = 0;
    await pump(tester, onNeedHistory: (_) async {
      calls++;
      throw StateError('offline');
    });
    await scroll(tester, const Offset(-4000, 0));
    expect(tester.takeException(), isA<StateError>());
    await scroll(tester, const Offset(-10, 0));
    expect(tester.takeException(), isA<StateError>());
    expect(calls, 2);
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

Run: `cd packages/tradingchart && flutter test test/gestures_test.dart`
Expected: FAIL (no gesture handling yet: viewport and crosshair do not change).

- [ ] **Step 3: Implement**

In `packages/tradingchart/lib/src/trading_chart.dart`:

Replace the imports with:
```dart
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import 'controller.dart';
import 'legend.dart';
import 'render/background_painter.dart';
import 'render/frame.dart';
import 'render/overlay_painter.dart';
import 'render/scene.dart';
import 'render/series_painter.dart';
```

Change the state declaration to:
```dart
class TradingChartState extends State<TradingChart>
    with SingleTickerProviderStateMixin {
```

Add these fields below `Size _size = Size.zero;`:
```dart
  final _pointers = <int, Offset>{};
  VelocityTracker? _velocity;
  Timer? _longPress;
  bool _scrubbing = false;
  bool _moved = false;
  Offset _downPos = Offset.zero;
  double? _pinchDistance;
  double _trackpadScale = 1;
  int _lastTapMs = -1000;
  Offset _lastTapPos = Offset.zero;
  Ticker? _fling;
  FrictionSimulation? _flingSim;
  double _flingX = 0;
  bool _loadingHistory = false;
  int _exhaustedEpoch = -1;
```

Replace `dispose()` with:
```dart
  @override
  void dispose() {
    _longPress?.cancel();
    _fling?.dispose();
    _disposePainters();
    super.dispose();
  }
```

In `build`, wrap the `SizedBox.fromSize(...)` that `LayoutBuilder` returns:
```dart
      return MouseRegion(
        onHover: (e) => _c.crosshair.value = e.localPosition,
        onExit: (_) => _c.crosshair.value = null,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _up,
          onPointerSignal: _signal,
          onPointerPanZoomStart: (_) => _trackpadScale = 1,
          onPointerPanZoomUpdate: _panZoom,
          child: SizedBox.fromSize(
            size: _size,
            child: Stack(children: [ /* unchanged children */ ]),
          ),
        ),
      );
```

Add these methods to the state class:
```dart
  Rect get _plot => ChartFrame.of(_size).plot;
  Viewport get _vp => _c.viewport.value;

  void _setViewport(Viewport v) {
    final plot = _plot;
    _c.viewport.value = v.clamp(_c.bars.length, plot.width);
    _maybeLoadHistory(plot.width);
  }

  void _down(PointerDownEvent e) {
    _fling?.stop();
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length == 1) {
      _moved = false;
      _downPos = e.localPosition;
      _velocity = VelocityTracker.withKind(e.kind)
        ..addPosition(e.timeStamp, e.localPosition);
      if (e.kind == PointerDeviceKind.touch) {
        _longPress = Timer(kLongPressTimeout, () {
          _scrubbing = true;
          _c.crosshair.value = _pointers.values.first;
        });
      }
    } else {
      _longPress?.cancel();
      _velocity = null;
      _pinchDistance = _spread();
    }
  }

  void _move(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length >= 2) {
      final d = _spread(), p = _pinchDistance;
      if (p != null && p > 0 && d > 0) {
        _setViewport(_vp.zoom(d / p, _focal().dx - _plot.left, _plot.width));
      }
      _pinchDistance = d;
      return;
    }
    _velocity?.addPosition(e.timeStamp, e.localPosition);
    if (_scrubbing) {
      _c.crosshair.value = e.localPosition;
      return;
    }
    if ((e.localPosition - _downPos).distance > kTouchSlop) {
      _moved = true;
      _longPress?.cancel();
    }
    if (e.kind == PointerDeviceKind.mouse) _c.crosshair.value = e.localPosition;
    if (_moved) _setViewport(_vp.pan(e.delta.dx));
  }

  void _up(PointerEvent e) {
    _pointers.remove(e.pointer);
    _longPress?.cancel();
    if (_pointers.isNotEmpty) {
      _pinchDistance = _pointers.length >= 2 ? _spread() : null;
      return;
    }
    _pinchDistance = null;
    if (_scrubbing) {
      _scrubbing = false;
      _c.crosshair.value = null;
      return;
    }
    if (e is! PointerUpEvent) return;
    if (!_moved) {
      _tap(e);
      return;
    }
    final v = _velocity?.getVelocity().pixelsPerSecond.dx ?? 0;
    if (v.abs() > 100) _startFling(v);
  }

  void _tap(PointerUpEvent e) {
    final now = e.timeStamp.inMilliseconds;
    if (now - _lastTapMs < 300 && (e.localPosition - _lastTapPos).distance < 20) {
      _c.scrollToLast();
      _lastTapMs = -1000;
    } else {
      _lastTapMs = now;
      _lastTapPos = e.localPosition;
    }
  }

  void _signal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    final d = e.scrollDelta;
    if (d.dy != 0) {
      _setViewport(_vp.zoom(
          math.exp(-d.dy / 300), e.localPosition.dx - _plot.left, _plot.width));
    } else if (d.dx != 0) {
      _setViewport(_vp.pan(-d.dx));
    }
  }

  void _panZoom(PointerPanZoomUpdateEvent e) {
    final ratio = e.scale / _trackpadScale;
    _trackpadScale = e.scale;
    _setViewport(_vp
        .pan(e.panDelta.dx)
        .zoom(ratio, e.localPosition.dx - _plot.left, _plot.width));
  }

  double _spread() {
    final p = _pointers.values.take(2).toList();
    return p.length < 2 ? 0 : (p[0] - p[1]).distance;
  }

  Offset _focal() {
    final p = _pointers.values.take(2).toList();
    return (p[0] + p[1]) / 2;
  }

  void _startFling(double velocity) {
    _flingSim = FrictionSimulation(0.135, 0, velocity);
    _flingX = 0;
    _fling ??= createTicker((elapsed) {
      final t = elapsed.inMicroseconds / 1e6;
      final sim = _flingSim!;
      final x = sim.x(t);
      _setViewport(_vp.pan(x - _flingX));
      _flingX = x;
      if (sim.isDone(t)) _fling!.stop();
    });
    _fling!
      ..stop()
      ..start();
  }

  Future<void> _maybeLoadHistory(double width) async {
    final load = widget.onNeedHistory;
    final c = _c;
    if (load == null || _loadingHistory || c.bars.isEmpty) return;
    if (_exhaustedEpoch == c.epoch) return;
    if (c.viewport.value.xToIndex(0, width) > 20) return;
    _loadingHistory = true;
    final epoch = c.epoch, before = c.bars.length;
    try {
      await load(c.bars.time(0).toInt());
      if (c.epoch == epoch && c.bars.length == before) _exhaustedEpoch = epoch;
    } catch (e, stack) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: e,
        stack: stack,
        library: 'tradingchart',
        context: ErrorDescription('while loading older history'),
      ));
    } finally {
      _loadingHistory = false;
    }
  }
```

- [ ] **Step 4: Run the tests**

Run: `cd packages/tradingchart && flutter test && flutter analyze --fatal-infos`
Expected: all pass, including the Task 9 goldens (gestures change no pixels).

- [ ] **Step 5: Commit**

```bash
git add packages/tradingchart
git commit -m "feat: pan, fling, pinch/wheel/trackpad zoom, crosshair, history paging"
```

---

### Task 11: Example app

**Files:**
- Create: `apps/example/` (via `flutter create`), replace `apps/example/lib/main.dart`, replace `apps/example/test/widget_test.dart`
- Modify: `pubspec.yaml` (workspace member), `apps/example/pubspec.yaml`

**Interfaces:**
- Consumes: the public `tradingchart` API only.
- Produces: `randomWalk(int count, {int seed = 7})` (used again by Task 12, copied there since apps do not share code).

- [ ] **Step 1: Create the app**

```bash
cd /Volumes/external/App/tradingchart
flutter create --no-pub --project-name tradingchart_example \
  --platforms=android,ios,web,macos,windows,linux apps/example
```
Add `- apps/example` to the root `pubspec.yaml` `workspace:` list. In `apps/example/pubspec.yaml` add `resolution: workspace` under `environment:` and add under `dependencies:`:
```yaml
  tradingchart: ^0.1.0
```
Run: `flutter pub get` at the root. Expected: resolves.

- [ ] **Step 2: Write the failing test**

`apps/example/test/widget_test.dart`:
```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart/tradingchart.dart';
import 'package:tradingchart_example/main.dart';

void main() {
  testWidgets('example runs with live ticks', (tester) async {
    await tester.pumpWidget(const ExampleApp());
    expect(find.byType(TradingChart), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Template JSON'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500)); // not pumpAndSettle: the feed timer never settles
    expect(find.textContaining('"type": "template"'), findsOneWidget);
    await tester.pumpWidget(const SizedBox()); // disposes the timer
  });
}
```

- [ ] **Step 3: Run it to verify it fails**

Run: `cd apps/example && flutter test`
Expected: compile error, `ExampleApp` not found.

- [ ] **Step 4: Implement**

`apps/example/lib/main.dart`:
```dart
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:tradingchart/tradingchart.dart';

void main() => runApp(const ExampleApp());

/// Random-walk 1-minute bars standing in for a real feed.
List<Bar> randomWalk(int count, {int seed = 7}) {
  final rng = Random(seed);
  final start = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch;
  var close = 1.1;
  return List.generate(count, (i) {
    final open = close;
    close = open + (rng.nextDouble() - 0.5) * 0.001;
    return Bar(
      time: start + i * 60000,
      open: open,
      high: max(open, close) + rng.nextDouble() * 0.0005,
      low: min(open, close) - rng.nextDouble() * 0.0005,
      close: close,
      volume: 100 + rng.nextDouble() * 900,
    );
  });
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'tradingchart example',
        theme: ThemeData.dark(),
        home: const ChartPage(),
      );
}

class ChartPage extends StatefulWidget {
  const ChartPage({super.key});

  @override
  State<ChartPage> createState() => _ChartPageState();
}

class _ChartPageState extends State<ChartPage> {
  static const pageSize = 2000;
  final _all = randomWalk(50000);
  late int _loadedFrom = _all.length - pageSize;
  final _controller = TradingChartController(pricePrecision: 5);
  final _rng = Random(1);
  late final Timer _timer;
  var _tick = 0;

  @override
  void initState() {
    super.initState();
    _controller
      ..setBars(_all.sublist(_loadedFrom))
      ..addIndicator(Ema(20));
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _onTick());
  }

  /// Fake live feed: moves the last bar, starts a new bar every 20 ticks.
  void _onTick() {
    final last = _controller.bars[_controller.bars.length - 1];
    if (++_tick % 20 == 0) {
      _controller.updateLast(Bar(
          time: last.time + 60000, open: last.close, high: last.close,
          low: last.close, close: last.close));
      return;
    }
    final c = last.close + (_rng.nextDouble() - 0.5) * 0.0002;
    _controller.updateLast(Bar(
        time: last.time, open: last.open, high: max(last.high, c),
        low: min(last.low, c), close: c, volume: last.volume + 5));
  }

  /// Fake history endpoint: 2000 older bars per call until the data runs out.
  Future<void> _loadOlder(int oldestTime) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final from = max(0, _loadedFrom - pageSize);
    _controller.prependBars(_all.sublist(from, _loadedFrom));
    _loadedFrom = from;
  }

  void _toggle(Indicator indicator) {
    final has = Iterable.generate(_controller.indicatorCount)
        .any((k) => _controller.indicatorAt(k).id == indicator.id);
    has ? _controller.removeIndicator(indicator.id) : _controller.addIndicator(indicator);
  }

  void _showTemplate() {
    final json = const JsonEncoder.withIndent('  ').convert(_controller.template.toJson());
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Template JSON'),
        content: SingleChildScrollView(child: SelectableText(json)),
      ),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('EURUSD 1m (fake data)'),
          actions: [
            IconButton(
              tooltip: 'Light / dark',
              icon: const Icon(Icons.brightness_6),
              onPressed: () => _controller.theme =
                  _controller.theme == ChartTheme.dark ? ChartTheme.light : ChartTheme.dark,
            ),
            TextButton(onPressed: () => _toggle(Ema(20)), child: const Text('EMA 20')),
            TextButton(onPressed: () => _toggle(Sma(50)), child: const Text('SMA 50')),
            IconButton(
              tooltip: 'Template JSON',
              icon: const Icon(Icons.data_object),
              onPressed: _showTemplate,
            ),
          ],
        ),
        body: TradingChart(controller: _controller, onNeedHistory: _loadOlder),
      );
}
```

- [ ] **Step 5: Run the test and the builds**

Run:
```bash
cd apps/example && flutter test && flutter build web && flutter build macos
```
Expected: test passes, both builds succeed.

- [ ] **Step 6: Commit**

```bash
git add pubspec.yaml pubspec.lock apps/example
git commit -m "feat: example app with fake live feed, history paging and template JSON"
```

---

### Task 12: Benchmark app

**Files:**
- Create: `apps/benchmark/` (via `flutter create`), replace `apps/benchmark/lib/main.dart`, delete `apps/benchmark/test/widget_test.dart`, create `apps/benchmark/RESULTS.md`
- Modify: `pubspec.yaml` (workspace member), `apps/benchmark/pubspec.yaml`

**Interfaces:**
- Consumes: the public `tradingchart` API only.
- Produces: a `BENCH {json}` line on stdout with `bars`, `frames`, `build_p50/p90/p99`, `raster_p50/p90/p99` in ms.

- [ ] **Step 1: Create the app**

```bash
cd /Volumes/external/App/tradingchart
flutter create --no-pub --project-name tradingchart_benchmark \
  --platforms=android,ios,macos apps/benchmark
rm apps/benchmark/test/widget_test.dart
```
Add `- apps/benchmark` to the root workspace list, `resolution: workspace` and `tradingchart: ^0.1.0` to `apps/benchmark/pubspec.yaml`, then `flutter pub get` at the root.

- [ ] **Step 2: Implement**

`apps/benchmark/lib/main.dart`:
```dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:tradingchart/tradingchart.dart';

const barCount = int.fromEnvironment('BARS', defaultValue: 50000);
const exitWhenDone = bool.fromEnvironment('EXIT');

void main() => runApp(const MaterialApp(home: BenchPage()));

List<Bar> randomWalk(int count, {int seed = 7}) {
  final rng = Random(seed);
  final start = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch;
  var close = 1.1;
  return List.generate(count, (i) {
    final open = close;
    close = open + (rng.nextDouble() - 0.5) * 0.001;
    return Bar(
      time: start + i * 60000,
      open: open,
      high: max(open, close) + rng.nextDouble() * 0.0005,
      low: min(open, close) - rng.nextDouble() * 0.0005,
      close: close,
      volume: 100 + rng.nextDouble() * 900,
    );
  });
}

class BenchPage extends StatefulWidget {
  const BenchPage({super.key});

  @override
  State<BenchPage> createState() => _BenchPageState();
}

/// 5 s of panning, then 5 s of zooming in and out, with 10 ticks a second.
class _BenchPageState extends State<BenchPage> with SingleTickerProviderStateMixin {
  final _controller = TradingChartController(pricePrecision: 5);
  final _timings = <FrameTiming>[];
  late final Ticker _ticker;
  late final Timer _ticks;
  String _result = 'running ($barCount bars)';

  @override
  void initState() {
    super.initState();
    _controller
      ..setBars(randomWalk(barCount))
      ..addIndicator(Ema(20));
    SchedulerBinding.instance.addTimingsCallback(_timings.addAll);
    _ticks = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final last = _controller.bars[_controller.bars.length - 1];
      _controller.updateLast(Bar(
          time: last.time, open: last.open, high: last.high + 0.00001,
          low: last.low, close: last.close + 0.00001, volume: last.volume + 1));
    });
    _ticker = createTicker(_frame)..start();
  }

  void _frame(Duration elapsed) {
    final s = elapsed.inMilliseconds / 1000;
    final width = MediaQuery.sizeOf(context).width - 64;
    final v = _controller.viewport.value;
    if (s < 5) {
      _controller.viewport.value = v.pan(3);
    } else if (s < 10) {
      _controller.viewport.value =
          v.zoom(sin(s * 2) > 0 ? 1.02 : 0.98, width / 2, width);
    } else {
      _finish();
    }
  }

  void _finish() {
    _ticker.stop();
    _ticks.cancel();
    SchedulerBinding.instance.removeTimingsCallback(_timings.addAll);
    double pct(List<double> xs, int p) {
      final s = [...xs]..sort();
      return s.isEmpty ? 0 : s[((p / 100) * (s.length - 1)).round()];
    }

    final build = [for (final t in _timings) t.buildDuration.inMicroseconds / 1000];
    final raster = [for (final t in _timings) t.rasterDuration.inMicroseconds / 1000];
    final report = {
      'bars': barCount,
      'frames': _timings.length,
      for (final p in [50, 90, 99]) ...{
        'build_p$p': pct(build, p),
        'raster_p$p': pct(raster, p),
      },
    };
    stdout.writeln('BENCH ${jsonEncode(report)}');
    setState(() => _result = const JsonEncoder.withIndent('  ').convert(report));
    if (exitWhenDone) exit(0);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _ticks.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          Expanded(child: TradingChart(controller: _controller)),
          Padding(padding: const EdgeInsets.all(8), child: Text(_result)),
        ]),
      );
}
```

Note: two tear-offs of `_timings.addAll` on the same list are equal (`==`) in Dart, so `removeTimingsCallback` removes the callback added earlier. If `flutter analyze` reports `dart:ui` as an unnecessary import, remove it.

- [ ] **Step 3: Run on this Mac**

```bash
cd apps/benchmark
for n in 10000 50000 200000; do
  flutter build macos --profile --dart-define=BARS=$n --dart-define=EXIT=true >/dev/null &&
  ./build/macos/Build/Products/Profile/tradingchart_benchmark.app/Contents/MacOS/tradingchart_benchmark | grep BENCH
done
```
Expected: three `BENCH {...}` lines, each with about 600 frames (10 s at 60 Hz).

- [ ] **Step 4: Record the results**

`apps/benchmark/RESULTS.md`:
```markdown
# Benchmark results

Scenario: 5 s pan + 5 s zoom, EMA 20, 10 ticks/s. Profile mode. Times in ms (build / raster).

| Device | Bars | Frames | p50 | p90 | p99 |
|---|---|---|---|---|---|
| (fill from the BENCH lines: one row per run) | | | | | |

Target (spec): at 50k bars, p90 build + raster under 8 ms on a mid-range Android phone.
Android: `flutter run --profile -d <device> --dart-define=BARS=50000` and read the BENCH line from the console.
```
Fill one row per macOS run from Step 3. The Android rows are added in Task 14 by the user.

- [ ] **Step 5: Commit**

```bash
git add pubspec.yaml pubspec.lock apps/benchmark
git commit -m "feat: frame-time benchmark app and first macOS results"
```

---

### Task 13: Docs, license, CI, publishing

**Files:**
- Create: `LICENSE`, `README.md`, `CONTRIBUTING.md`, `.github/workflows/ci.yml`, `.github/workflows/publish.yml`
- Create (each package): `LICENSE` (copy), `README.md`, `CHANGELOG.md`, `example/README.md`

**Interfaces:**
- Produces: CI that runs format, analyze and all tests on macOS; tag-triggered publishing (`tradingchart_core-v*`, `tradingchart-v*`).

- [ ] **Step 1: License**

```bash
cd /Volumes/external/App/tradingchart
curl -fsSL https://www.apache.org/licenses/LICENSE-2.0.txt -o LICENSE
cp LICENSE packages/tradingchart_core/LICENSE
cp LICENSE packages/tradingchart/LICENSE
head -3 LICENSE
```
Expected: starts with "Apache License" / "Version 2.0, January 2004".

- [ ] **Step 2: READMEs, changelogs, examples, contributing**

`packages/tradingchart/README.md`:
````markdown
# tradingchart

Fast, customisable financial candlestick charts for Flutter.

- Candles, volume, SMA/EMA overlays, crosshair with axis labels, legend, last-price line
- Pan, fling, pinch, mouse wheel and trackpad zoom anchored at the pointer
- Live updates and on-demand history loading
- Themes and templates as plain JSON
- No dependencies besides Flutter; runs on Android, iOS, web, macOS, Windows and Linux

## Quick start

```dart
final controller = TradingChartController(pricePrecision: 5);
controller.setBars(bars);            // List<Bar>, oldest first, UTC ms
controller.addIndicator(Ema(20));

TradingChart(
  controller: controller,
  onNeedHistory: (oldestTime) async =>
      controller.prependBars(await api.barsBefore(oldestTime)),
);

// Live: same time replaces the last bar, a newer time appends.
socket.listen((bar) => controller.updateLast(bar));
```

The package never fetches data: use any REST, WebSocket or other source.

## Templates

```dart
final json = jsonEncode(controller.template.toJson());
controller.applyTemplate(ChartTemplate.fromJson(jsonDecode(json), IndicatorRegistry()));
```

Live demo, guides and benchmarks: https://flutter.tradingchart.dev
````

`packages/tradingchart_core/README.md`:
```markdown
# tradingchart_core

The pure Dart core of [tradingchart](https://pub.dev/packages/tradingchart): columnar bar storage,
viewport and price scale math, segment-tree autoscale, incremental indicators (SMA, EMA) and the
theme/template JSON models. No Flutter, no dependencies. Most apps use `tradingchart`, which
re-exports this package.
```

Both `CHANGELOG.md`:
```markdown
## 0.1.0

- First release.
```

`packages/tradingchart/example/README.md`:
````markdown
# Example

A full example app (fake live feed, history paging, themes, template JSON) lives in
`apps/example` of the repository. Minimal use:

```dart
final controller = TradingChartController(pricePrecision: 5)..setBars(bars);
TradingChart(controller: controller);
```
````

`packages/tradingchart_core/example/README.md`:
````markdown
# Example

```dart
final bars = BarSeries()..setAll(myBars);
final ema = Ema(20);
final out = [Float64List(bars.length)];
ema.compute(bars, 0, out); // out[0][i] is the EMA at bar i (NaN before it starts)
```
````

`README.md` (root):
```markdown
# tradingchart

Flutter financial charting packages, built from scratch for speed and customisation.

| Package | What |
|---|---|
| [tradingchart](packages/tradingchart) | The chart widget (start here) |
| [tradingchart_core](packages/tradingchart_core) | Pure Dart core |

Apps: `apps/example` (demo), `apps/benchmark` (frame times, see `apps/benchmark/RESULTS.md`).

    flutter pub get
    (cd packages/tradingchart_core && dart test)
    (cd packages/tradingchart && flutter test)
    (cd apps/example && flutter run)

Licensed under Apache-2.0.
```

`CONTRIBUTING.md`:
```markdown
# Contributing

Thanks for helping. Before your first pull request is merged you sign the Contributor License
Agreement; the CLA Assistant bot asks you on the pull request.

- Run `dart format .`, `flutter analyze --fatal-infos` and all tests before pushing.
- Golden images are made on macOS: `cd packages/tradingchart && flutter test --update-goldens`.
- `tradingchart_core` must stay free of Flutter and of dependencies.
- Keep pull requests small and focused; add a test for every behaviour change.
```

- [ ] **Step 3: CI and publishing workflows**

`.github/workflows/ci.yml`:
```yaml
name: ci
on:
  push:
  pull_request:
jobs:
  test:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
      - run: flutter pub get
      - run: dart format --output=none --set-exit-if-changed .
      - run: flutter analyze --fatal-infos
      - run: dart test
        working-directory: packages/tradingchart_core
      - run: flutter test
        working-directory: packages/tradingchart
      - run: flutter test
        working-directory: apps/example
```

`.github/workflows/publish.yml`:
```yaml
name: publish
on:
  push:
    tags:
      - 'tradingchart_core-v[0-9]+.[0-9]+.[0-9]+*'
      - 'tradingchart-v[0-9]+.[0-9]+.[0-9]+*'
jobs:
  publish:
    runs-on: ubuntu-latest
    permissions:
      id-token: write # pub.dev OIDC, no stored token
    steps:
      - uses: actions/checkout@v4
      - uses: dart-lang/setup-dart@v1
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
      - run: echo "PKG=${GITHUB_REF_NAME%-v*}" >> "$GITHUB_ENV"
      - run: flutter pub get
      - run: flutter pub publish --force
        working-directory: packages/${{ env.PKG }}
```

- [ ] **Step 4: Format, analyze, dry-run publish, pana**

```bash
cd /Volumes/external/App/tradingchart
dart format . && flutter analyze --fatal-infos
(cd packages/tradingchart_core && dart pub publish --dry-run)
(cd packages/tradingchart && flutter pub publish --dry-run)
dart pub global activate pana
pana --no-warning packages/tradingchart_core | tail -20
pana --no-warning packages/tradingchart | tail -20
```
Expected: dry runs report no errors. The only allowed dry-run warning is the missing `repository` field (added once the GitHub repo exists). Write both pana scores into `tasks/todo.md` under Task 13. Fix every pana item that costs points except the repository field.

- [ ] **Step 5: Commit**

```bash
git add -A
git commit -m "docs: license, READMEs, changelogs, CI and tag publishing"
```

---

### Task 14: Final verification

- [ ] **Step 1: Everything green from a clean state**

```bash
cd /Volumes/external/App/tradingchart
flutter clean >/dev/null; (cd apps/example && flutter clean >/dev/null); (cd apps/benchmark && flutter clean >/dev/null)
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
(cd packages/tradingchart_core && dart test)
(cd packages/tradingchart && flutter test)
(cd apps/example && flutter test && flutter build web)
grep -rn $'\u2014\|\u2013' --include='*.dart' --include='*.md' --include='*.yaml' . | grep -v '/build/' | grep -v '.dart_tool' || echo "no dashes"
```
Expected: every command passes; last line prints `no dashes`.

- [ ] **Step 2: Manual check with the user**

Ask the user to run `cd apps/example && flutter run -d macos` and `flutter run -d chrome`, and check: drag, fling, wheel/trackpad zoom, hover crosshair, double tap, scrolling left loads older bars (every 2000, stops at 50k), live candle moves and a new candle appears every 5 s, theme toggle, EMA/SMA toggle, template dialog. Record any problem as a new task before calling v0.1 done.

- [ ] **Step 3: Android benchmark (user)**

Ask the user to connect a mid-range Android phone and run `cd apps/benchmark && flutter run --profile -d <device> --dart-define=BARS=50000`, then add the BENCH numbers to `apps/benchmark/RESULTS.md`. Compare p90 build + raster with the 8 ms target. If it misses, profile with DevTools before changing code, and plan the fix as a separate task.

- [ ] **Step 4: Mark done**

Tick every item in `tasks/todo.md`, then:
```bash
git add -A && git commit -m "chore: v0.1 verified"
```

---

## After this plan (user steps, not code)

1. `brew install gh`, `gh auth login`; create the GitHub repo (private until release). Add `repository: https://github.com/<owner>/tradingchart` to both package pubspecs.
2. Set up the CLA: copyright-assignment text (Harmony template, lawyer review) in a gist, connect the CLA Assistant app to the repo.
3. pub.dev: create the verified publisher `flutter.tradingchart.dev` (DNS TXT via Google Search Console, added in Cloudflare).
4. First publish by hand: `tradingchart_core` first, then `tradingchart`; move both to the publisher; enable automated publishing with tag patterns `tradingchart_core-v{{version}}` and `tradingchart-v{{version}}`.
5. Separate plans: competitor benchmark runs, then the `flutter.tradingchart.dev` website.
