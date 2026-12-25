import 'package:flutter/widgets.dart';

import 'samples/bar_replay.dart';
import 'samples/bars_from_json.dart';
import 'samples/chart_colors.dart';
import 'samples/chart_scaffold.dart';
import 'samples/chart_types.dart';
import 'samples/compare_symbols.dart';
import 'samples/custom_indicator.dart';
import 'samples/custom_tool.dart';
import 'samples/draw_with_code.dart';
import 'samples/drawing_tools.dart';
import 'samples/first_chart.dart';
import 'samples/indicators.dart';
import 'samples/live_prices.dart';
import 'samples/load_history.dart';
import 'samples/open_symbol.dart';
import 'samples/own_buttons.dart';
import 'samples/own_labels.dart';
import 'samples/panes.dart';
import 'samples/price_scales.dart';
import 'samples/save_chart.dart';
import 'samples/split_charts.dart';
import 'samples/trading_app.dart';
import 'samples/trading_screen.dart';
import 'samples/translation.dart';
import 'samples/watchlist.dart';

/// Every sample by its file name.
const samples = <String, Widget>{
  'bar_replay': BarReplay(),
  'bars_from_json': BarsFromJson(),
  'chart_colors': ChartColors(),
  'chart_scaffold': ChartScaffoldSample(),
  'chart_types': ChartTypes(),
  'compare_symbols': CompareSymbols(),
  'custom_indicator': CustomIndicator(),
  'custom_tool': CustomTool(),
  'draw_with_code': DrawWithCode(),
  'drawing_tools': DrawingTools(),
  'first_chart': FirstChart(),
  'indicators': Indicators(),
  'live_prices': LivePrices(),
  'load_history': LoadHistory(),
  'open_symbol': OpenSymbol(),
  'own_buttons': OwnButtons(),
  'own_labels': OwnLabels(),
  'panes': Panes(),
  'price_scales': PriceScales(),
  'save_chart': SaveChart(),
  'split_charts': SplitCharts(),
  'trading_app': TradingApp(),
  'trading_screen': TradingScreen(),
  'translation': TranslationSample(),
  'watchlist': WatchlistSample(),
};
