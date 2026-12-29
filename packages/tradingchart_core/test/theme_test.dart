import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

/// Every switch: its key, its default, how to set and how to read it.
final switches =
    <(String, bool, ChartTheme Function(bool), bool Function(ChartTheme))>[
  (
    'showGrid',
    true,
    (v) => ChartTheme.dark.copyWith(showGrid: v),
    (t) => t.showGrid
  ),
  (
    'showPriceLine',
    true,
    (v) => ChartTheme.dark.copyWith(showPriceLine: v),
    (t) => t.showPriceLine
  ),
  (
    'showCountdown',
    true,
    (v) => ChartTheme.dark.copyWith(showCountdown: v),
    (t) => t.showCountdown
  ),
  (
    'showSpread',
    true,
    (v) => ChartTheme.dark.copyWith(showSpread: v),
    (t) => t.showSpread
  ),
  (
    'showEvents',
    true,
    (v) => ChartTheme.dark.copyWith(showEvents: v),
    (t) => t.showEvents
  ),
  (
    'showTitle',
    true,
    (v) => ChartTheme.dark.copyWith(showTitle: v),
    (t) => t.showTitle
  ),
  (
    'showOhlc',
    true,
    (v) => ChartTheme.dark.copyWith(showOhlc: v),
    (t) => t.showOhlc
  ),
  (
    'showChange',
    false,
    (v) => ChartTheme.dark.copyWith(showChange: v),
    (t) => t.showChange
  ),
  (
    'showIndicatorValues',
    true,
    (v) => ChartTheme.dark.copyWith(showIndicatorValues: v),
    (t) => t.showIndicatorValues
  ),
  (
    'showPeriods',
    false,
    (v) => ChartTheme.dark.copyWith(showPeriods: v),
    (t) => t.showPeriods
  ),
];

void main() {
  for (final (key, byDefault, make, read) in switches) {
    test('$key: default, copy, equality and JSON', () {
      expect(read(ChartTheme.dark), byDefault);
      expect(read(ChartTheme.light), byDefault);
      expect(ChartTheme.dark.toJson(), isNot(contains(key)));

      final other = make(!byDefault);
      expect(read(other), !byDefault);
      expect(other, isNot(ChartTheme.dark));
      expect(other.copyWith(), other);
      expect(make(byDefault), ChartTheme.dark);
      expect(ChartTheme.fromJson(other.toJson()), other);
      for (final (key2, _, _, read2) in switches) {
        if (key2 != key) expect(read2(other), read2(ChartTheme.dark));
      }
      expect(ChartTheme.fromJson({...other.toJson(), key: byDefault}),
          ChartTheme.dark);
      expect(() => ChartTheme.fromJson({...other.toJson(), key: 1}),
          throwsFormatException);
    });
  }

  test('the line of the periods: default, copy, equality and JSON', () {
    for (final key in ['periodColor', 'periodWidth', 'periodDash']) {
      expect(ChartTheme.light.toJson(), isNot(contains(key)));
    }
    final other = ChartTheme.dark.copyWith(
        periodColor: 0xFF123456, periodWidth: 3, periodDash: LineDash.dotted);
    expect(other, isNot(ChartTheme.dark));
    expect(other.copyWith(), other);
    expect(ChartTheme.fromJson(other.toJson()), other);
    for (final (key, bad) in [
      ('periodColor', -1),
      ('periodWidth', 0),
      ('periodDash', 'wavy')
    ]) {
      expect(() => ChartTheme.fromJson({...other.toJson(), key: bad}),
          throwsFormatException,
          reason: key);
    }
  });

  test('the line of the bid: default, copy, equality and JSON', () {
    for (final key in ['bidColor', 'bidWidth', 'bidDash']) {
      expect(ChartTheme.light.toJson(), isNot(contains(key)));
    }
    final other = ChartTheme.dark
        .copyWith(bidColor: 0xFF123456, bidWidth: 3, bidDash: LineDash.dotted);
    expect(other, isNot(ChartTheme.dark));
    expect(other.copyWith(), other);
    expect(ChartTheme.fromJson(other.toJson()), other);
    for (final (key, bad) in [
      ('bidColor', -1),
      ('bidWidth', 0),
      ('bidDash', 'wavy')
    ]) {
      expect(() => ChartTheme.fromJson({...other.toJson(), key: bad}),
          throwsFormatException,
          reason: key);
    }
  });

  test('the line of the ask: default, copy, equality and JSON', () {
    for (final key in ['askColor', 'askWidth', 'askDash']) {
      expect(ChartTheme.light.toJson(), isNot(contains(key)));
    }
    final other = ChartTheme.dark
        .copyWith(askColor: 0xFF123456, askWidth: 3, askDash: LineDash.dotted);
    expect(other, isNot(ChartTheme.dark));
    expect(other.copyWith(), other);
    expect(ChartTheme.fromJson(other.toJson()), other);
    for (final (key, bad) in [
      ('askColor', -1),
      ('askWidth', 0),
      ('askDash', 'wavy')
    ]) {
      expect(() => ChartTheme.fromJson({...other.toJson(), key: bad}),
          throwsFormatException,
          reason: key);
    }
  });
}
