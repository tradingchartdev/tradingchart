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

  test('periods get longer with the bars', () {
    TimeStep of(String timeframe) =>
        periodStep(Timeframe.parse(timeframe).duration);
    for (final t in ['30S', '1', '15', '60', '180']) {
      expect(of(t).ms, 86400000, reason: t);
    }
    for (final t in ['240', '480', '720']) {
      expect(of(t).ms, 7 * 86400000, reason: t);
    }
    for (final t in ['1D', '3D', '1W', '2W']) {
      expect(of(t).months, 1, reason: t);
    }
    for (final t in ['1M', '3M', '12M']) {
      expect(of(t).months, 12, reason: t);
    }
  });

  test('month buckets follow the calendar', () {
    const quarter = TimeStep.months(3);
    expect(timeBucket(utc(2026, 3, 31), quarter),
        isNot(timeBucket(utc(2026, 4, 1), quarter)));
    expect(timeBucket(utc(2026, 4, 1), quarter),
        timeBucket(utc(2026, 6, 30), quarter));
  });

  test('tick indices are where a new bucket starts', () {
    final s = BarSeries()
      ..setAll([
        for (var h = 0; h < 6; h++)
          Bar(time: utc(2026, 12, 21, h), open: 1, high: 1, low: 1, close: 1),
      ]);
    expect(timeTickIndices(s, 0, 5, const TimeStep.ms(2 * 3600000), 0), [2, 4]);
  });

  test('bars of whole days belong to the day they are meant for', () {
    // A server whose day starts at 22:00 UTC, in summer at 21:00; one in New
    // York; one in Tokyo.
    expect(tradingDay(utc(2026, 12, 20, 22)), utc(2026, 12, 21));
    expect(tradingDay(utc(2026, 7, 5, 21)), utc(2026, 7, 6));
    expect(tradingDay(utc(2026, 12, 21)), utc(2026, 12, 21));
    expect(tradingDay(utc(2026, 12, 21, 5)), utc(2026, 12, 21));
    expect(tradingDay(utc(2026, 12, 20, 15)), utc(2026, 12, 21));
    final s = BarSeries()
      ..setAll([
        // Friday the 30th of October, Monday the 2nd and Tuesday the 3rd.
        for (final t in [
          utc(2026, 10, 29, 21),
          utc(2026, 11, 1, 22),
          utc(2026, 11, 2, 22)
        ])
          Bar(time: t, open: 1, high: 1, low: 1, close: 1),
      ]);
    const month = TimeStep.months(1);
    for (final offset in [-8, 0, 7]) {
      expect(timeTickIndices(s, 0, 2, month, offset * 3600000, wholeDays: true),
          [1]);
    }
    expect(
        timeTickIndices(s, 0, 2, const TimeStep.ms(7 * 86400000), -28800000,
            wholeDays: true),
        [1]);
  });

  test('seconds', () {
    expect(pickTimeStep(100, 80).ms, 10000); // 1-second bars, 10 px each
    const s15 = TimeStep.ms(15000);
    final t = utc(2026, 12, 21, 14, 5) + 30000;
    expect(formatTimeLabel(t, s15), '14:05:30');
    expect(formatTimeLabel(utc(2026, 12, 21, 14, 5), s15), '14:05');
    expect(formatTimeLabel(utc(2026, 12, 21) + 15000, s15), '00:00:15');
    expect(formatTimeLabel(utc(2026, 12, 21), s15), '21 Dec');
    expect(formatTimeFull(t), '2026-12-21 14:05:30');
  });

  test('labels', () {
    const m15 = TimeStep.ms(15 * 60000);
    expect(formatTimeLabel(utc(2026, 12, 21, 14, 5), m15), '14:05');
    expect(formatTimeLabel(utc(2026, 12, 21), m15), '21 Dec');
    expect(
        formatTimeLabel(utc(2026, 12, 21), const TimeStep.ms(86400000)), '21');
    expect(
        formatTimeLabel(utc(2026, 12, 1), const TimeStep.ms(86400000)), 'Dec');
    expect(formatTimeLabel(utc(2027, 1, 1), const TimeStep.months(1)), '2027');
    expect(formatTimeLabel(utc(2026, 5, 1), const TimeStep.months(1)), 'May');
    expect(formatTimeFull(utc(2026, 12, 21, 14, 5)), '2026-12-21 14:05');
  });
}
