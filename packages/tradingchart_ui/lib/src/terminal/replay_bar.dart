import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import '../basics.dart';
import '../fields.dart';
import '../icons.dart';
import '../panel.dart';
import '../ui_theme.dart';
import 'replay.dart';

/// The buttons of a running [Replay], in a row of their own under the charts.
class ReplayBar extends StatefulWidget {
  const ReplayBar(
      {super.key, required this.replay, required this.timeZoneOffset});

  final Replay replay;
  final Duration timeZoneOffset;

  @override
  State<ReplayBar> createState() => _ReplayBarState();
}

class _ReplayBarState extends State<ReplayBar> {
  Replay get _r => widget.replay;

  /// A message takes the place of the moment for a while.
  Timer? _said;

  /// Milliseconds for one bar: what the button and the menu say.
  static const _speeds = {
    100: ('10x', '10 bars a second'),
    200: ('5x', '5 bars a second'),
    500: ('2x', '2 bars a second'),
    1000: ('1x', 'One bar a second'),
    2000: ('0.5x', 'One bar in 2 seconds'),
    5000: ('0.2x', 'One bar in 5 seconds'),
    10000: ('0.1x', 'One bar in 10 seconds'),
  };

  @override
  void initState() {
    super.initState();
    _r.addListener(_changed);
  }

  @override
  void dispose() {
    _r.removeListener(_changed);
    _said?.cancel();
    super.dispose();
  }

  void _changed() => setState(() {
        _said?.cancel();
        _said = _r.message == null
            ? null
            : Timer(
                const Duration(seconds: 5), () => setState(() => _said = null));
      });

  void _speed(BuildContext context) => showUiMenu(context, items: [
        for (final MapEntry(key: ms, value: (_, name)) in _speeds.entries)
          UiMenuItem(name,
              checked: ms == _r.speed.inMilliseconds,
              onTap: () => _r.speed = Duration(milliseconds: ms)),
      ]);

  void _date(BuildContext context) {
    _r.pause();
    showUiPanel<void>(context,
        anchor: uiRectOf(context),
        builder: (_) => _GoToDate(
            initial: _r.time ?? _r.clock().millisecondsSinceEpoch,
            chart: _r.active().controller,
            timeZoneOffset: widget.timeZoneOffset,
            onGo: _r.goTo));
  }

  void _more(BuildContext context) => showUiMenu(context, items: [
        UiMenuItem('Speed', icon: UiIcons.speed, onTap: () => _speed(context)),
        UiMenuItem('Go to date',
            icon: UiIcons.calendar, onTap: () => _date(context)),
        UiMenuItem('Close replay', icon: UiIcons.close, onTap: _r.stop),
      ]);

  /// What is going on, in place of the moment. Null: the moment shows.
  String? get _note => _said != null
      ? _r.message
      : _r.going
          ? 'Loading'
          : _r.picking
              ? 'Pick a bar to start from'
              : null;

  /// Menus open at the button they belong to.
  static Widget _at(Widget Function(BuildContext context) builder) =>
      Builder(builder: builder);

  Widget _moment(BuildContext context) {
    final note = _note;
    if (note != null) {
      return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Semantics(
              liveRegion: true,
              child: Text(uiTr(context, note),
                  maxLines: 2, overflow: TextOverflow.ellipsis)));
    }
    final text = timeText(
        _r.time!.toDouble(),
        offsetOn(_r.active().controller, _r.time!.toDouble(),
            widget.timeZoneOffset));
    return MergeSemantics(
      child: Semantics(
        value: text,
        child: _at((context) => UiButton(
            label: 'Go to date',
            onTap: () => _date(context),
            child: Flexible(
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(text, maxLines: 1)))))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
          color: c.background,
          border: Border(top: BorderSide(color: c.border))),
      child: LayoutBuilder(builder: (context, box) {
        // Beside an open list there can be as little room as on a phone.
        final tight = box.maxWidth < 480;
        final close = UiButton(
            label: 'Close replay',
            icon: UiIcons.close,
            onTap: _r.picking ? _r.cancelPick : _r.stop);
        final live = _r.time == null;
        return Row(children: [
          if (!live) ...[
            UiButton(
                label: 'Pick a bar', icon: UiIcons.pickBar, onTap: _r.pick),
            UiButton(
                label: 'Step back', icon: UiIcons.stepBack, onTap: _r.stepBack),
            UiButton(
                label: _r.playing ? 'Pause' : 'Play',
                icon: _r.playing ? UiIcons.pause : UiIcons.play,
                onTap: _r.toggle),
            UiButton(
                label: 'Step forward',
                icon: UiIcons.stepForward,
                onTap: _r.stepForward),
            if (!tight)
              _at((context) => UiButton(
                  label: 'Speed',
                  onTap: () => _speed(context),
                  child: Text(_speeds[_r.speed.inMilliseconds]?.$1 ?? ''))),
          ],
          Expanded(
              child: Align(
                  alignment: tight ? Alignment.center : Alignment.centerLeft,
                  child: _moment(context))),
          if (live)
            _at((context) => UiButton(
                label: 'Go to date',
                icon: UiIcons.calendar,
                onTap: () => _date(context))),
          if (tight && !live)
            _at((context) => UiButton(
                label: 'Replay menu',
                icon: UiIcons.more,
                onTap: () => _more(context)))
          else
            close,
        ]);
      }),
    );
  }
}

class _GoToDate extends StatefulWidget {
  const _GoToDate(
      {required this.initial,
      required this.chart,
      required this.timeZoneOffset,
      required this.onGo});

  final int initial;
  final TradingChartController chart;
  final Duration timeZoneOffset;
  final ValueChanged<int> onGo;

  @override
  State<_GoToDate> createState() => _GoToDateState();
}

class _GoToDateState extends State<_GoToDate> {
  late final _first = timeText(widget.initial.toDouble(),
      offsetOn(widget.chart, widget.initial.toDouble(), widget.timeZoneOffset));
  late double? _time = parseTimeOn(widget.chart, _first, widget.timeZoneOffset);

  void _go() {
    final time = _time;
    if (time == null) return;
    Navigator.pop(context);
    widget.onGo(time.round());
  }

  @override
  Widget build(BuildContext context) => UiPanelBody(
        title: 'Go to date',
        child: Row(children: [
          Expanded(
            child: UiTextField(
                label: 'Date',
                initial: _first,
                autofocus: true,
                selectAll: true,
                keyboardType: TextInputType.datetime,
                onChanged: (s) => setState(() => _time =
                    parseTimeOn(widget.chart, s, widget.timeZoneOffset)),
                onSubmitted: (_) => _go()),
          ),
          const SizedBox(width: 8),
          UiButton(
              label: 'Go',
              showLabel: true,
              primary: true,
              onTap: _time == null ? null : _go),
        ]),
      );
}
