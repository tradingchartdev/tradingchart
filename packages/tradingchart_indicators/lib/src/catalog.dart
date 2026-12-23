import 'package:tradingchart_core/tradingchart_core.dart';

import 'averages.dart';
import 'bill_williams.dart';
import 'oscillators.dart';
import 'trend.dart';
import 'volatility.dart';
import 'volume.dart';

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
  'ama': AdaptiveAverage.fromJson,
  'vidya': Vidya.fromJson,
  'frama': FractalAverage.fromJson,
  'boll': Bollinger.fromJson,
  'keltner': Keltner.fromJson,
  'donchian': Donchian.fromJson,
  'envelopes': Envelopes.fromJson,
  'sar': ParabolicSar.fromJson,
  'supertrend': Supertrend.fromJson,
  'ichimoku': Ichimoku.fromJson,
  'vwap': Vwap.fromJson,
  'adx': Adx.fromJson,
  'alligator': Alligator.fromJson,
  'fractals': Fractals.fromJson,
  'rsi': Rsi.fromJson,
  'macd': Macd.fromJson,
  'stoch': Stochastic.fromJson,
  'stochrsi': StochRsi.fromJson,
  'kdj': Kdj.fromJson,
  'cci': Cci.fromJson,
  'willr': WilliamsR.fromJson,
  'roc': Roc.fromJson,
  'mom': Momentum.fromJson,
  'ao': AwesomeOscillator.fromJson,
  'trix': Trix.fromJson,
  'ac': AcceleratorOscillator.fromJson,
  'gator': Gator.fromJson,
  'bulls': BullsPower.fromJson,
  'bears': BearsPower.fromJson,
  'demarker': DeMarker.fromJson,
  'rvi': RelativeVigor.fromJson,
  'osma': Osma.fromJson,
  'atr': Atr.fromJson,
  'bollb': BollingerPercentB.fromJson,
  'bollw': BollingerWidth.fromJson,
  'stddev': StandardDeviation.fromJson,
  'obv': Obv.fromJson,
  'mfi': Mfi.fromJson,
  'cmf': ChaikinMoneyFlow.fromJson,
  'pvt': Pvt.fromJson,
  'ad': AccumulationDistribution.fromJson,
  'force': ForceIndex.fromJson,
  'chaikin': ChaikinOscillator.fromJson,
  'bwmfi': MarketFacilitation.fromJson,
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
  _own('ama', 'Adaptive moving average (AMA)', 'Averages'),
  _own('vidya', 'Variable index dynamic average (VIDYA)', 'Averages'),
  _own('frama', 'Fractal adaptive moving average (FRAMA)', 'Averages'),
  _own('boll', 'Bollinger bands', 'Trend'),
  _own('keltner', 'Keltner channels', 'Trend'),
  _own('donchian', 'Donchian channels', 'Trend'),
  _own('envelopes', 'Envelopes', 'Trend'),
  _own('sar', 'Parabolic SAR', 'Trend'),
  _own('supertrend', 'Supertrend', 'Trend'),
  _own('ichimoku', 'Ichimoku cloud', 'Trend'),
  _own('vwap', 'VWAP', 'Trend'),
  _own('adx', 'ADX and DMI', 'Trend'),
  _own('alligator', 'Alligator', 'Trend'),
  _own('fractals', 'Fractals', 'Trend'),
  _own('rsi', 'Relative strength index (RSI)', 'Oscillators'),
  _own('macd', 'MACD', 'Oscillators'),
  _own('stoch', 'Stochastic', 'Oscillators'),
  _own('stochrsi', 'Stochastic RSI', 'Oscillators'),
  _own('kdj', 'KDJ', 'Oscillators'),
  _own('cci', 'Commodity channel index (CCI)', 'Oscillators'),
  _own('willr', 'Williams %R', 'Oscillators'),
  _own('roc', 'Rate of change (ROC)', 'Oscillators'),
  _own('mom', 'Momentum', 'Oscillators'),
  _own('ao', 'Awesome oscillator', 'Oscillators'),
  _own('trix', 'TRIX', 'Oscillators'),
  _own('ac', 'Accelerator oscillator', 'Oscillators'),
  _own('gator', 'Gator oscillator', 'Oscillators'),
  _own('bulls', 'Bulls power', 'Oscillators'),
  _own('bears', 'Bears power', 'Oscillators'),
  _own('demarker', 'DeMarker', 'Oscillators'),
  _own('rvi', 'Relative vigor index (RVI)', 'Oscillators'),
  _own('osma', 'Moving average of oscillator (OsMA)', 'Oscillators'),
  _own('atr', 'Average true range (ATR)', 'Volatility'),
  _own('bollb', 'Bollinger %B', 'Volatility'),
  _own('bollw', 'Bollinger band width', 'Volatility'),
  _own('stddev', 'Standard deviation', 'Volatility'),
  _entry('volume', 'Volume', 'Volume', Volume.new),
  _own('obv', 'On balance volume (OBV)', 'Volume'),
  _own('mfi', 'Money flow index (MFI)', 'Volume'),
  _own('cmf', 'Chaikin money flow', 'Volume'),
  _own('pvt', 'Price volume trend', 'Volume'),
  _own('ad', 'Accumulation/distribution', 'Volume'),
  _own('force', 'Force index', 'Volume'),
  _own('chaikin', 'Chaikin oscillator', 'Volume'),
  _own('bwmfi', 'Market facilitation index', 'Volume'),
]);

IndicatorEntry _entry(
        String id, String name, String category, Indicator Function() create) =>
    (id: id, name: name, category: category, create: create);

/// One of this package's, with the defaults of its factory.
IndicatorEntry _own(String id, String name, String category) =>
    _entry(id, name, category, () => catalogFactories[id]!(const {}));
