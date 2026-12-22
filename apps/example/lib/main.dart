import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'feed.dart';

/// Runs on generated offline data. Plug in your own [Feed] for real prices.
void main() => runApp(ExampleApp(feed: FakeFeed()));

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key, required this.feed});

  final Feed feed;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'tradingchart example',
    theme: ThemeData.dark(),
    home: ChartPage(feed: feed),
  );
}

class ChartPage extends StatefulWidget {
  const ChartPage({super.key, required this.feed});

  final Feed feed;

  @override
  State<ChartPage> createState() => _ChartPageState();
}

class _ChartPageState extends State<ChartPage> {
  late final _controller = TradingChartController(
    pricePrecision: widget.feed.precision,
  );
  StreamSubscription<Tick>? _ticks;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller.addIndicator(Ema(20));
    _start();
  }

  Future<void> _start() async {
    try {
      _controller.setBars(await widget.feed.history());
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
      return;
    }
    if (!mounted) return;
    _ticks = widget.feed.ticks().listen((t) {
      final bars = _controller.bars;
      if (bars.isEmpty) return;
      _controller.updateLast(
        mergeTick(bars[bars.length - 1], t.time, t.price, widget.feed.periodMs),
      );
    });
  }

  Future<void> _loadOlder(int oldestTime) async =>
      _controller.prependBars(await widget.feed.history(before: oldestTime));

  void _toggle(Indicator indicator) {
    final has = Iterable.generate(
      _controller.indicatorCount,
    ).any((k) => _controller.indicatorAt(k).id == indicator.id);
    has
        ? _controller.removeIndicator(indicator.id)
        : _controller.addIndicator(indicator);
  }

  void _toggleVolumePane() {
    if (_controller.indexOfIndicator('volume') < 0) return;
    _controller.panes.main.indicatorIds.contains('volume')
        ? _controller.moveIndicator('volume', newPane: true)
        : _controller.moveIndicator('volume', toPane: PaneLayout.mainId);
  }

  void _showTemplate() {
    final json = const JsonEncoder.withIndent(
      '  ',
    ).convert(_controller.template.toJson());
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
    _ticks?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_error ?? widget.feed.title),
      actions: [
        IconButton(
          tooltip: 'Light / dark',
          icon: const Icon(Icons.brightness_6),
          onPressed: () =>
              _controller.theme = _controller.theme == ChartTheme.dark
              ? ChartTheme.light
              : ChartTheme.dark,
        ),
        PopupMenuButton<ChartType>(
          tooltip: 'Chart type',
          icon: const Icon(Icons.candlestick_chart),
          onSelected: (t) => _controller.chartType = t,
          itemBuilder: (_) => [
            for (final t in ChartType.values)
              CheckedPopupMenuItem(
                value: t,
                checked: _controller.chartType == t,
                child: Text(t.name),
              ),
          ],
        ),
        PopupMenuButton<void Function()>(
          tooltip: 'Indicators',
          onSelected: (f) => f(),
          itemBuilder: (_) => [
            CheckedPopupMenuItem(
              value: () => _toggle(Ema(20)),
              checked: _controller.indexOfIndicator('ema_20_close') >= 0,
              child: const Text('EMA 20'),
            ),
            CheckedPopupMenuItem(
              value: () => _toggle(Sma(50)),
              checked: _controller.indexOfIndicator('sma_50_close') >= 0,
              child: const Text('SMA 50'),
            ),
            CheckedPopupMenuItem(
              value: _toggleVolumePane,
              checked: !_controller.panes.main.indicatorIds.contains('volume'),
              child: const Text('Volume in its own pane'),
            ),
          ],
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('Indicators'),
          ),
        ),
        PopupMenuButton<PriceScaleSettings>(
          tooltip: 'Price scale',
          icon: const Icon(Icons.straighten),
          onSelected: (s) => _controller.setScale(PaneLayout.mainId, s),
          itemBuilder: (_) {
            final s = _controller.panes.main.scale;
            return [
              for (final m in ScaleMode.values)
                CheckedPopupMenuItem(
                  value: s.copyWith(mode: m),
                  checked: s.mode == m,
                  child: Text(m.name),
                ),
              CheckedPopupMenuItem(
                value: s.copyWith(inverted: !s.inverted),
                checked: s.inverted,
                child: const Text('inverted'),
              ),
              CheckedPopupMenuItem(
                value: s.automatic,
                checked: s.auto,
                child: const Text('auto'),
              ),
            ];
          },
        ),
        PopupMenuButton<void Function()>(
          tooltip: 'Draw',
          icon: const Icon(Icons.edit),
          onSelected: (f) => f(),
          itemBuilder: (_) => [
            PopupMenuItem(value: _controller.undo, child: const Text('Undo')),
            PopupMenuItem(value: _controller.redo, child: const Text('Redo')),
            PopupMenuItem(
              value: _controller.removeAllDrawings,
              child: const Text('Delete all drawings'),
            ),
            for (final (family, tools) in _toolFamilies) ...[
              PopupMenuItem(enabled: false, child: Text(family)),
              for (final t in tools)
                PopupMenuItem(
                  value: () => _controller.startDrawing(t.type),
                  child: Text(t.type),
                ),
            ],
          ],
        ),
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

const _toolFamilies = [
  ('Lines', lineTools),
  ('Channels', channelTools),
  ('Pitchforks', pitchforkTools),
  ('Fibonacci', fibonacciTools),
  ('Gann', gannTools),
  ('Patterns', patternTools),
  ('Shapes', shapeTools),
  ('Text', textTools),
  ('Measure', measureTools),
  ('Icon', [iconTool]),
];
