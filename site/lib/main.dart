import 'package:material_ui/material_ui.dart';

import 'gallery.dart';
import 'samples.dart';

/// The samples in the browser: `?sample=first_chart`. The site takes its
/// pictures from here, also of `?indicator=rsi`, `?tool=ray` and `?type=area`.
void main() {
  final ask = Uri.base.queryParameters;
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'tradingchart, live sample',
      theme: ThemeData.dark(),
      home: ask.keys.any(const {'indicator', 'tool', 'type'}.contains)
          ? Picture(
              indicator: ask['indicator'],
              tool: ask['tool'],
              type: ask['type'],
            )
          : samples[ask['sample']] ?? samples['trading_screen'],
    ),
  );
}
