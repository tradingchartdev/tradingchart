import 'package:test/test.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';

import 'checks.dart';

void main() {
  test('entries: unique ids equal to their type, names, categories', () {
    final ids = [for (final e in indicatorCatalog) e.id];
    expect(ids.toSet().length, ids.length);
    for (final e in indicatorCatalog) {
      final x = e.create();
      expect(x.toJson()['type'], e.id);
      expect(e.id, matches(r'^[a-z0-9]+$'));
      expect(e.name, isNotEmpty);
      expect([
        'Averages',
        'Trend',
        'Oscillators',
        'Volatility',
        'Volume'
      ], contains(e.category), reason: e.id);
      expect(registry.fromJson(x.toJson()).id, x.id);
    }
    expect(ids, containsAll(['sma', 'ema', 'volume']));
  });

  test('trend entries', () {
    expect([
      for (final e in indicatorCatalog)
        if (e.category == 'Trend') e.id
    ], [
      'boll',
      'keltner',
      'donchian',
      'sar',
      'supertrend',
      'ichimoku',
      'vwap',
      'adx'
    ]);
  });

  test('oscillator entries', () {
    expect([
      for (final e in indicatorCatalog)
        if (e.category == 'Oscillators') e.id
    ], [
      'rsi',
      'macd',
      'stoch',
      'stochrsi',
      'kdj',
      'cci',
      'willr',
      'roc',
      'mom',
      'ao',
      'trix'
    ]);
  });

  test('the list and the factories cannot be changed', () {
    expect(() => indicatorCatalog.clear(), throwsUnsupportedError);
    expect(() => catalogFactories.clear(), throwsUnsupportedError);
  });
}
