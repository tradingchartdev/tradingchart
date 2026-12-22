import 'dart:convert';

import 'package:test/test.dart';
import 'package:tradingchart_core/tradingchart_core.dart';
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

  test('the full catalog', () {
    expect(indicatorCatalog.length, 36);
    expect(catalogFactories.length, 33);
    expect([
      for (final e in indicatorCatalog)
        if (e.category == 'Volatility' || e.category == 'Volume') e.id
    ], [
      'atr', 'bollb', 'bollw', 'volume', 'obv', 'mfi', 'cmf', 'pvt', 'ad' //
    ]);
  });

  test('a template with every indicator survives JSON', () {
    final all = [for (final e in indicatorCatalog) e.create()];
    final json = jsonEncode(
        ChartTemplate(theme: ChartTheme.dark, indicators: all).toJson());
    final back = ChartTemplate.fromJson(jsonDecode(json), registry);
    expect(
        [for (final x in back.indicators) x.id], [for (final x in all) x.id]);
    expect(jsonEncode(back.toJson()), json);
  });

  test('the list and the factories cannot be changed', () {
    expect(() => indicatorCatalog.clear(), throwsUnsupportedError);
    expect(() => catalogFactories.clear(), throwsUnsupportedError);
  });
}
