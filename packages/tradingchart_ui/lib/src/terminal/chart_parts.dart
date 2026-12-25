import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:tradingchart_core/tradingchart_core.dart';

import '../basics.dart';
import '../icons.dart';
import '../ui_theme.dart';
import 'loader.dart';
import 'symbol_search.dart';

/// What a chart shows: `EURUSD · 1h · Exchange` with the pictures of both.
class ChartTitle extends StatelessWidget {
  const ChartTitle(
      {super.key,
      required this.symbol,
      required this.name,
      required this.timeframe,
      this.logoBuilder,
      this.exchangeLogo});

  final SymbolInfo symbol;
  final String name;
  final String timeframe;
  final LogoBuilder? logoBuilder;
  final Widget? exchangeLogo;

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        ExcludeSemantics(
            child: SymbolLogo(symbol, builder: logoBuilder, size: 18)),
        const SizedBox(width: 6),
        Flexible(
          child: Text([name, timeframe, symbol.exchange]
              .where((s) => s.isNotEmpty)
              .join(' · ')),
        ),
        if (exchangeLogo case final logo?) ...[
          const SizedBox(width: 5),
          ExcludeSemantics(
              child:
                  SizedBox.square(dimension: 14, child: ClipOval(child: logo))),
        ],
      ]);
}

/// The line over one of several charts: what it shows, and a button to make it
/// fill the screen.
class ChartHeader extends StatelessWidget {
  const ChartHeader(
      {super.key,
      required this.name,
      required this.timeframe,
      required this.active,
      required this.maximized,
      required this.onTap,
      required this.onMaximize});

  final String name;
  final String timeframe;
  final bool active;
  final bool maximized;
  final VoidCallback onTap;
  final VoidCallback onMaximize;

  static const _font = 12.0;

  static double heightOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(_font).ceilToDouble() +
      (uiIsTouch ? 18 : 10);
  static double get _button => uiIsTouch ? 44 : 28;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final label = uiTr(context, maximized ? 'Show all charts' : 'Maximize');
    return Stack(fit: StackFit.expand, children: [
      Semantics(
        button: true,
        selected: active,
        label: '$name $timeframe',
        onTap: onTap,
        excludeSemantics: true,
        child: UiPressable(
          onTap: onTap,
          builder: (_, hot) => Container(
            color: hot ? c.panel : c.background,
            alignment: Alignment.centerLeft,
            padding: EdgeInsets.only(left: 8, right: _button),
            child: Text('$name  $timeframe',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: _font, color: active ? c.accent : c.faint)),
          ),
        ),
      ),
      if (active)
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: UiTooltip(
            label,
            child: Semantics(
              button: true,
              label: label,
              onTap: onMaximize,
              excludeSemantics: true,
              child: UiPressable(
                key: const ValueKey('maximize'),
                onTap: onMaximize,
                builder: (_, hot) => Container(
                  width: _button,
                  color: hot ? c.hover : null,
                  alignment: Alignment.center,
                  child: UiIcon(maximized ? UiIcons.restore : UiIcons.maximize,
                      size: 14, color: c.text),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// While the charts take turns: a button for each.
class ChartTabs extends StatefulWidget {
  const ChartTabs(
      {super.key,
      required this.names,
      required this.active,
      required this.onTap});

  final List<String> names;
  final int active;
  final ValueChanged<int> onTap;

  @override
  State<ChartTabs> createState() => _ChartTabsState();
}

class _ChartTabsState extends State<ChartTabs> {
  final _current = GlobalKey();

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(ChartTabs old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _reveal();
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = _current.currentContext;
        if (context != null) Scrollable.ensureVisible(context, alignment: 0.5);
      });

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return DecoratedBox(
      decoration:
          BoxDecoration(border: Border(bottom: BorderSide(color: c.border))),
      child: SizedBox(
        width: double.infinity,
        height: math.max(44, MediaQuery.textScalerOf(context).scale(26)),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (i, name) in widget.names.indexed)
              KeyedSubtree(
                key: i == widget.active ? _current : null,
                child: Semantics(
                  key: ValueKey('chart ${i + 1}'),
                  button: true,
                  selected: i == widget.active,
                  label: '${i + 1} $name',
                  onTap: () => widget.onTap(i),
                  excludeSemantics: true,
                  child: UiPressable(
                    onTap: () => widget.onTap(i),
                    builder: (_, hot) => Container(
                      color: hot ? c.hover : null,
                      constraints: const BoxConstraints(minWidth: 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      child: Text('${i + 1} $name',
                          style: TextStyle(
                              color: i == widget.active ? c.accent : c.text)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Says over the chart why there are no bars.
class StatusSign extends StatefulWidget {
  const StatusSign(
      {super.key,
      required this.status,
      required this.isOut,
      required this.name,
      required this.onRetry});

  final LoadStatus status;

  /// A replay is at a moment before its first bar.
  final bool isOut;
  final String name;
  final VoidCallback onRetry;

  @override
  State<StatusSign> createState() => _StatusSignState();
}

class _StatusSignState extends State<StatusSign> {
  Timer? _timer;

  /// Quick loads show no sign, so switching does not flicker.
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _wait();
  }

  @override
  void didUpdateWidget(StatusSign old) {
    super.didUpdateWidget(old);
    if (old.status != widget.status || old.name != widget.name) _wait();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _wait() {
    _timer?.cancel();
    _slow = false;
    if (widget.status != LoadStatus.loading) return;
    _timer = Timer(
        const Duration(milliseconds: 300), () => setState(() => _slow = true));
  }

  @override
  Widget build(BuildContext context) {
    final text = switch (widget.status) {
      LoadStatus.loading when _slow => uiTr(context, 'Loading'),
      LoadStatus.failed =>
        '${uiTr(context, 'Could not load')} ${widget.name}'.trim(),
      LoadStatus.empty => uiTr(context, 'No data'),
      LoadStatus.ready when widget.isOut =>
        uiTr(context, 'No bars at this moment'),
      _ => null,
    };
    if (text == null) return const SizedBox();
    final c = UiColors.of(context);
    final failed = widget.status == LoadStatus.failed;
    return IgnorePointer(
      ignoring: !failed,
      child: Center(
        // Small charts show it smaller.
        child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 280),
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                  color: c.panel,
                  border: Border.all(color: c.border),
                  borderRadius: BorderRadius.circular(8)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Semantics(
                    liveRegion: true,
                    child: Text(text, textAlign: TextAlign.center)),
                if (failed) ...[
                  const SizedBox(height: 10),
                  UiButton(
                      label: 'Retry',
                      showLabel: true,
                      primary: true,
                      onTap: widget.onRetry),
                ],
              ]),
            )),
      ),
    );
  }
}
