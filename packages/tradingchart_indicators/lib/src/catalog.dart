import 'package:tradingchart_core/tradingchart_core.dart';

import 'averages.dart';
import 'trend.dart';

/// A row of an indicator picker. [id] is stable, for favourites; [create]
/// makes the indicator with its first settings.
typedef IndicatorEntry = ({
  String id,
  String name,
  String category,
  Indicator Function() create,
});

/// Rebuilds this package's indicators from JSON:
/// `IndicatorRegistry(catalogFactories)`, or
/// `IndicatorRegistry({...catalogFactories, 'mine': Mine.fromJson})`.
final Map<String, IndicatorFactory> catalogFactories = Map.unmodifiable({
  'wma': Wma.fromJson,
  'hma': Hma.fromJson,
  'rma': Rma.fromJson,
  'dema': Dema.fromJson,
  'tema': Tema.fromJson,
  'vwma': Vwma.fromJson,
  'boll': Bollinger.fromJson,
  'keltner': Keltner.fromJson,
  'donchian': Donchian.fromJson,
  'sar': ParabolicSar.fromJson,
  'supertrend': Supertrend.fromJson,
  'ichimoku': Ichimoku.fromJson,
  'vwap': Vwap.fromJson,
  'adx': Adx.fromJson,
});

/// Every indicator: this package's and the three in tradingchart_core.
final List<IndicatorEntry> indicatorCatalog = List.unmodifiable([
  _entry('sma', 'Simple moving average', 'Averages', () => Sma(20)),
  _entry('ema', 'Exponential moving average', 'Averages', () => Ema(20)),
  _own('wma', 'Weighted moving average', 'Averages'),
  _own('hma', 'Hull moving average', 'Averages'),
  _own('rma', 'Smoothed moving average', 'Averages'),
  _own('dema', 'Double EMA', 'Averages'),
  _own('tema', 'Triple EMA', 'Averages'),
  _own('vwma', 'Volume weighted moving average', 'Averages'),
  _own('boll', 'Bollinger bands', 'Trend'),
  _own('keltner', 'Keltner channels', 'Trend'),
  _own('donchian', 'Donchian channels', 'Trend'),
  _own('sar', 'Parabolic SAR', 'Trend'),
  _own('supertrend', 'Supertrend', 'Trend'),
  _own('ichimoku', 'Ichimoku cloud', 'Trend'),
  _own('vwap', 'VWAP', 'Trend'),
  _own('adx', 'ADX and DMI', 'Trend'),
  _entry('volume', 'Volume', 'Volume', Volume.new),
]);

IndicatorEntry _entry(
        String id, String name, String category, Indicator Function() create) =>
    (id: id, name: name, category: category, create: create);

/// One of this package's, with the defaults of its factory.
IndicatorEntry _own(String id, String name, String category) =>
    _entry(id, name, category, () => catalogFactories[id]!(const {}));
