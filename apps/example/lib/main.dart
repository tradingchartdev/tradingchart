import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'feed.dart';

/// Runs on generated offline data. Plug in your own [Feed] for real prices.
void main() {
  final feeds = demoFeeds();
  runApp(ExampleApp(feed: feeds.first, more: feeds.sublist(1)));
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key, required this.feed, this.more = const []});

  /// The instrument to start with.
  final Feed feed;

  /// More instruments for the list on the left.
  final List<Feed> more;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'tradingchart example',
    debugShowCheckedModeBanner: false, // it covers the menu button
    theme: ThemeData.dark(),
    home: ChartPage(feeds: [feed, ...more]),
  );
}

typedef Quote = ({double price, double change});

/// What the app keeps for one instrument.
class Instrument {
  Instrument(this.feed);

  final Feed feed;

  /// The feed's bars so far, live ones included. Timeframes are built from
  /// them.
  List<Bar> bars = [];
  DrawingSet drawings = const DrawingSet();
  final quote = ValueNotifier<Quote?>(null);
  StreamSubscription<Tick>? ticks;
  String? error;

  String format(double price) => price.toStringAsFixed(feed.precision);

  void addTick(Tick t) {
    if (bars.isEmpty) return;
    final next = mergeTick(bars.last, t.time, t.price, feed.periodMs);
    next.time == bars.last.time ? bars.last = next : bars.add(next);
    updateQuote();
  }

  /// The last price and its change over the last 24 hours, in percent.
  void updateQuote() {
    if (bars.isEmpty) return;
    final from = bars.last.time - Duration.millisecondsPerDay;
    var i = bars.length - 1;
    while (i > 0 && bars[i - 1].time >= from) {
      i--;
    }
    final price = bars.last.close, then = bars[i].open;
    quote.value = (price: price, change: (price / then - 1) * 100);
  }

  void dispose() {
    ticks?.cancel();
    quote.dispose();
  }
}

class ChartPage extends StatefulWidget {
  const ChartPage({super.key, required this.feeds});

  final List<Feed> feeds;

  @override
  State<ChartPage> createState() => _ChartPageState();
}

class _ChartPageState extends State<ChartPage> {
  static const _timeframes = <ChartTimeframe>[
    (label: '1m', interval: Duration(minutes: 1)),
    (label: '5m', interval: Duration(minutes: 5)),
    (label: '15m', interval: Duration(minutes: 15)),
    (label: '1h', interval: Duration(hours: 1)),
  ];

  final _controller = TradingChartController();
  late final _instruments = [for (final f in widget.feeds) Instrument(f)];
  late Instrument _current = _instruments.first;
  Duration _timeframe = _timeframes.first.interval;

  /// A real app saves them; here they last while it runs.
  ChartUiPrefs _prefs = const ChartUiPrefs();

  @override
  void initState() {
    super.initState();
    _controller
      ..addIndicator(Ema(20))
      ..addIndicator(Rsi(14));
    _show();
    _instruments.forEach(_load);
  }

  Future<void> _load(Instrument x) async {
    try {
      x.bars = [...await x.feed.history()];
    } catch (e) {
      x.error = '$e';
    }
    if (!mounted) return;
    x.updateQuote();
    if (x == _current) setState(_show);
    if (x.error == null) x.ticks = x.feed.ticks().listen((t) => _tick(x, t));
  }

  void _tick(Instrument x, Tick t) {
    x.addTick(t);
    final bars = _controller.bars;
    if (x != _current || bars.isEmpty) return;
    _controller.updateLast(
      mergeTick(
        bars[bars.length - 1],
        t.time,
        t.price,
        _timeframe.inMilliseconds,
      ),
    );
  }

  List<Bar> _bars() => _timeframe.inMilliseconds == _current.feed.periodMs
      ? _current.bars
      : aggregate(_current.bars, _timeframe.inMilliseconds);

  /// Puts the current instrument on the chart; empty until its bars are here.
  void _show() => _controller
    ..interval = _timeframe
    ..setBars(_bars());

  void _select(Instrument x) {
    if (x == _current) return;
    setState(() {
      _current = x;
      _controller.setDrawings(x.drawings);
      _show();
    });
  }

  void _setTimeframe(Duration t) => setState(() {
    _timeframe = t;
    _show();
  });

  Future<void> _loadOlder(int oldestTime) async {
    final x = _current, timeframe = _timeframe;
    if (x.bars.isEmpty) return;
    final older = await x.feed.history(before: x.bars.first.time);
    x.bars = [...older, ...x.bars];
    if (!mounted || x != _current || timeframe != _timeframe) return;
    _controller.prependBars([
      for (final b in _bars())
        if (b.time < oldestTime) b,
    ]);
  }

  void _showTemplate(BuildContext context) {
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
    for (final x in _instruments) {
      x.dispose();
    }
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TradingChartScaffold(
    controller: _controller,
    title: _current.error ?? _current.feed.title,
    timeframes: _timeframes,
    timeframe: _timeframe,
    onTimeframe: _setTimeframe,
    prefs: _prefs,
    onPrefsChanged: (p) => _prefs = p,
    priceFormatter: _current.format,
    onNeedHistory: _loadOlder,
    onDrawingsChanged: (set) => _current.drawings = set,
    leftBuilder: (_, close) => InstrumentList(
      instruments: _instruments,
      current: _current,
      onSelected: (x) {
        _select(x);
        close();
      },
    ),
    actions: [
      UiButton(
        label: 'Template JSON',
        onTap: () => _showTemplate(context),
        child: const Text('{ }'),
      ),
    ],
  );
}

/// The app's own list: every instrument with its last price and change.
class InstrumentList extends StatelessWidget {
  const InstrumentList({
    super.key,
    required this.instruments,
    required this.current,
    required this.onSelected,
  });

  final List<Instrument> instruments;
  final Instrument current;
  final ValueChanged<Instrument> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        for (final x in instruments)
          UiPressable(
            onTap: () => onSelected(x),
            builder: (context, active) => Container(
              color: x == current || active ? c.hover : null,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(child: Text(x.feed.title)),
                  ValueListenableBuilder(
                    valueListenable: x.quote,
                    builder: (context, q, _) => q == null
                        ? Text(x.error == null ? '...' : '-')
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(x.format(q.price)),
                              Text(
                                '${q.change < 0 ? '' : '+'}'
                                '${q.change.toStringAsFixed(2)}%',
                                style: TextStyle(
                                  color: Color(
                                    q.change < 0
                                        ? c.theme.downColor
                                        : c.theme.upColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
