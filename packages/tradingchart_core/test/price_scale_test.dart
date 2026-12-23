import 'dart:math' as math;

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

  test('log maps equal ratios to equal distances', () {
    const s =
        PriceScale(top: 0, bottom: 100, min: 1, max: 100, mode: ScaleMode.log);
    expect(s.priceToY(10), closeTo(50, 1e-9));
    expect(s.yToPrice(25), closeTo(math.pow(10, 1.5), 1e-9));
  });

  test('inverted flips the mapping', () {
    const s = PriceScale(top: 0, bottom: 100, min: 10, max: 20, inverted: true);
    expect(s.priceToY(10), 0);
    expect(s.priceToY(20), 100);
    expect(s.yToPrice(25), 12.5);
  });

  test('percent and indexed only change what the axis shows', () {
    const p = PriceScale(
        top: 0,
        bottom: 100,
        min: 90,
        max: 110,
        mode: ScaleMode.percent,
        base: 100);
    expect(p.priceToY(100), 50);
    expect(p.display(110), closeTo(10, 1e-9));
    expect(p.fromDisplay(-10), closeTo(90, 1e-9));
    const i = PriceScale(
        top: 0,
        bottom: 100,
        min: 90,
        max: 110,
        mode: ScaleMode.indexed,
        base: 100);
    expect(i.display(110), closeTo(110, 1e-9));
    expect(i.fromDisplay(90), closeTo(90, 1e-9));
    // No usable base: plain prices.
    const n = PriceScale(
        top: 0, bottom: 100, min: 90, max: 110, mode: ScaleMode.percent);
    expect(n.display(110), 110);
  });

  test('fit in log space; log over prices <= 0 falls back to linear', () {
    final s = PriceScale.fit(
        top: 0, bottom: 100, low: 10, high: 1000, mode: ScaleMode.log);
    expect(s.mode, ScaleMode.log);
    expect(s.priceToY(100), closeTo(50, 1e-9));
    expect(s.min, closeTo(math.pow(10, 0.8), 1e-9));
    final z = PriceScale.fit(
        top: 0, bottom: 100, low: -5, high: 5, mode: ScaleMode.log);
    expect(z.mode, ScaleMode.linear);
    expect((z.min, z.max), (-6.0, 6.0));
    expect(z.priceToY(-5).isFinite, isTrue);
    final flat = PriceScale.fit(
        top: 0, bottom: 100, low: 5, high: 5, mode: ScaleMode.log);
    expect(flat.priceToY(5), closeTo(50, 1e-9));
  });

  test('of uses the manual range and keeps log only above zero', () {
    final m = PriceScale.of(const PriceScaleSettings().manual(1, 2),
        top: 0, bottom: 100, low: 0, high: 99);
    expect((m.min, m.max), (1.0, 2.0));
    final z = PriceScale.of(
        const PriceScaleSettings(mode: ScaleMode.log).manual(0, 10),
        top: 0,
        bottom: 100,
        low: 0,
        high: 1);
    expect(z.mode, ScaleMode.linear);
    expect(z.priceToY(0), 100);
    final a = PriceScale.of(
        const PriceScaleSettings(mode: ScaleMode.percent, inverted: true),
        top: 0,
        bottom: 100,
        low: 10,
        high: 20,
        base: 10);
    expect((a.min, a.max), (9.0, 21.0));
    expect((a.mode, a.inverted, a.base), (ScaleMode.percent, true, 10.0));
  });

  test('stretched grows or shrinks the range around its centre', () {
    const s = PriceScale(top: 0, bottom: 100, min: 10, max: 20);
    expect(s.stretched(2), (min: 5.0, max: 25.0));
    const l =
        PriceScale(top: 0, bottom: 100, min: 1, max: 100, mode: ScaleMode.log);
    final r = l.stretched(2);
    expect(r.min, closeTo(0.1, 1e-12));
    expect(r.max, closeTo(1000, 1e-9));
  });

  test('shifted moves what is on the screen by pixels', () {
    for (final mode in [ScaleMode.linear, ScaleMode.log]) {
      for (final inverted in [false, true]) {
        final s = PriceScale(
            top: 0,
            bottom: 100,
            min: 10,
            max: 20,
            mode: mode,
            inverted: inverted);
        final r = s.shifted(25);
        final after = PriceScale(
            top: 0,
            bottom: 100,
            min: r.min,
            max: r.max,
            mode: mode,
            inverted: inverted);
        for (final p in [11.0, 15.0]) {
          expect(after.priceToY(p), closeTo(s.priceToY(p) + 25, 1e-9),
              reason: '$mode $inverted');
        }
      }
    }
  });

  test('locked: a kept range, saved, until automatic or moved', () {
    final s = const PriceScaleSettings().manual(10, 90, locked: true);
    expect((s.locked, s.auto, s.min, s.max), (true, false, 10, 90));
    expect(s.copyWith(inverted: true).locked, isTrue);
    expect(PriceScaleSettings.fromJson(s.toJson()).locked, isTrue);
    expect(s.automatic.locked, isFalse);
    expect(s.manual(0, 100).locked, isFalse);
    expect(const PriceScaleSettings().manual(1, 2).toJson(),
        isNot(contains('locked')));
    expect(
        PriceScaleSettings.fromJson(
            {...const PriceScaleSettings().toJson(), 'locked': true}).locked,
        isFalse,
        reason: 'no range to lock');
  });

  test('settings JSON round trip, validation and helpers', () {
    final s = const PriceScaleSettings(mode: ScaleMode.log, inverted: true)
        .manual(5, 50);
    final back = PriceScaleSettings.fromJson(s.toJson());
    expect((back.mode, back.auto, back.inverted, back.min, back.max),
        (ScaleMode.log, false, true, 5.0, 50.0));
    final a = back.automatic;
    expect((a.mode, a.auto, a.inverted, a.min, a.max),
        (ScaleMode.log, true, true, null, null));
    expect(a.copyWith(mode: ScaleMode.percent).mode, ScaleMode.percent);
    expect(const PriceScaleSettings().check(), isNull);
    expect(const PriceScaleSettings(auto: false).check(), isNotNull);
    expect(const PriceScaleSettings().manual(5, 1).check(), isNotNull);
    expect(const PriceScaleSettings().manual(0, double.nan).check(), isNotNull);
    expect(() => PriceScaleSettings.fromJson(42), throwsFormatException);
    expect(
        () => PriceScaleSettings.fromJson(
            {'mode': 'weird', 'auto': true, 'inverted': false}),
        throwsFormatException);
    expect(
        () => PriceScaleSettings.fromJson({
              'mode': 'linear',
              'auto': false,
              'inverted': false,
              'min': 5,
              'max': 1
            }),
        throwsFormatException);
  });
}
