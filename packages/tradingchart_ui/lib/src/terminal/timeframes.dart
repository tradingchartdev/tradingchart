import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import '../basics.dart';
import '../icons.dart';
import '../panel.dart';
import '../ui_theme.dart';
import '../wheel.dart';
import 'loader.dart';

final List<Timeframe> _standard = [
  for (final s in [1, 5, 10, 15, 30, 45]) Timeframe.seconds(s),
  for (final m in [1, 2, 3, 5, 10, 15, 30, 45, 60, 120, 180, 240])
    Timeframe.minutes(m),
  Timeframe(BarUnit.day, 1),
  Timeframe(BarUnit.week, 1),
  for (final m in [1, 3, 6, 12]) Timeframe(BarUnit.month, m),
];

/// The timeframe buttons of the top bar: the favourites on wide screens, and
/// one that opens the [TimeframePanel]. In the bottom bar that one turns
/// through the favourites.
class TimeframeBar extends StatelessWidget {
  const TimeframeBar({
    super.key,
    required this.source,
    required this.current,
    required this.favorites,
    required this.custom,
    required this.onPicked,
    required this.onFavorites,
    required this.onCustom,
  });

  final SymbolSource source;
  final Timeframe? current;
  final List<Timeframe> favorites;

  /// Timeframes the user added.
  final List<Timeframe> custom;
  final ValueChanged<Timeframe> onPicked;
  final ValueChanged<List<Timeframe>> onFavorites;
  final ValueChanged<List<Timeframe>> onCustom;

  @override
  Widget build(BuildContext context) {
    final bottom = AtBottom.of(context);
    final shown = bottom || uiIsPhone(context)
        ? const <Timeframe>[]
        : (ChartLoader.offered(source, favorites)..sort());
    final now = current;
    final wheel = !bottom || now == null
        ? const <Timeframe>[]
        : ([
            ...{...ChartLoader.offered(source, favorites), now}
          ]..sort());
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final t in shown)
        UiButton(
            label: t.label,
            selected: t == current,
            onTap: () => onPicked(t),
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(t.label,
                    style: t == current
                        ? TextStyle(color: UiColors.of(context).accent)
                        : null))),
      Builder(
        builder: (context) => UiButton(
          label: 'Chart interval',
          onTap: () => showUiPanel<void>(context,
              anchor: uiRectOf(context),
              width: 320,
              builder: (_) => TimeframePanel(this)),
          child: wheel.isNotEmpty
              ? UiWheel.labels(
                  labels: [for (final t in wheel) t.label],
                  index: wheel.indexOf(now!),
                  onPicked: (i) => onPicked(wheel[i]))
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: now == null || shown.contains(now)
                      ? UiIcon(UiIcons.down,
                          size: 14, color: UiColors.of(context).text)
                      : Text(now.label),
                ),
        ),
      ),
    ]);
  }
}

/// A grid of timeframes with stars, and a box to find one or add another.
class TimeframePanel extends StatefulWidget {
  const TimeframePanel(this.bar, {super.key});

  final TimeframeBar bar;

  @override
  State<TimeframePanel> createState() => _TimeframePanelState();
}

class _TimeframePanelState extends State<TimeframePanel> {
  late List<Timeframe> _favorites = widget.bar.favorites;
  late List<Timeframe> _custom = widget.bar.custom;
  String _typed = '';
  String? _problem;
  bool _editing = false;

  SymbolSource get _source => widget.bar.source;

  bool _served(Timeframe t) => ChartLoader.offered(_source, [t]).isNotEmpty;

  void _star(Timeframe t) {
    setState(() => _favorites = _favorites.contains(t)
        ? [
            for (final f in _favorites)
              if (f != t) f
          ]
        : [..._favorites, t]);
    widget.bar.onFavorites(_favorites);
  }

  void _remove(Timeframe t) {
    if (_favorites.contains(t)) _star(t);
    setState(() => _custom = [
          for (final c in _custom)
            if (c != t) c
        ]);
    widget.bar.onCustom(_custom);
  }

  void _pick(Timeframe t) {
    if (!_standard.contains(t) && !_custom.contains(t)) {
      widget.bar.onCustom([..._custom, t]);
    }
    widget.bar.onPicked(t);
    Navigator.pop(context);
  }

  void _enter(String text) {
    if (text.trim().isEmpty) return;
    final t = Timeframe.read(text);
    if (t != null && _served(t)) return _pick(t);
    setState(() => _problem = t != null
        ? 'Not available for these prices'
        : RegExp(r'^\d+ ?[smhdwSMHDW]?$').hasMatch(text.trim())
            ? 'Too short or too long'
            : 'Not a timeframe. Try 5m, 2h or 1D');
  }

  static String _group(Timeframe t) => switch (t.unit) {
        BarUnit.second => 'Seconds',
        BarUnit.minute => t.count % 60 == 0 ? 'Hours' : 'Minutes',
        _ => 'Days',
      };

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final typed = _typed.trim().toLowerCase();
    final all = ChartLoader.offered(_source, {..._standard, ..._custom})
      ..sort();
    final shown = [
      for (final t in all)
        if (t.label.toLowerCase().startsWith(typed)) t
    ];
    final asked = Timeframe.read(_typed);
    final add = asked != null && !all.contains(asked) && _served(asked);
    return UiPanelBody(
      title: 'Chart interval',
      titleActions: [
        UiButton(
            label: 'Edit',
            icon: UiIcons.pencil,
            selected: _editing,
            onTap: () => setState(() => _editing = !_editing)),
      ],
      header: UiTextField(
        label: 'Search or add: 5m, 2h, 1D',
        hint: 'Search or add: 5m, 2h, 1D',
        autofocus: !uiIsPhone(context), // no keyboard over the grid
        onChanged: (s) => setState(() {
          _typed = s;
          _problem = null;
        }),
        onSubmitted: _enter,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_problem case final p?)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(uiTr(context, p),
                  style: TextStyle(color: Color(c.theme.downColor))),
            )
          else if (add)
            Align(
              alignment: Alignment.centerLeft,
              child: UiButton(
                  label: 'Add ${asked.label}',
                  icon: UiIcons.plus,
                  showLabel: true,
                  onTap: () => _pick(asked)),
            )
          else if (shown.isEmpty)
            Text(uiTr(context, 'Nothing found'),
                style: TextStyle(color: c.faint)),
          for (final group in const ['Seconds', 'Minutes', 'Hours', 'Days'])
            ..._grid(context, group, [
              for (final t in shown)
                if (_group(t) == group) t
            ]),
        ],
      ),
    );
  }

  static const _columns = 4;

  List<Widget> _grid(BuildContext context, String group, List<Timeframe> all) {
    if (all.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 2),
        child: Text(uiTr(context, group),
            style: TextStyle(fontSize: 12, color: UiColors.of(context).faint)),
      ),
      for (var i = 0; i < all.length; i += _columns)
        Row(children: [
          for (var k = i; k < i + _columns; k++)
            Expanded(
              child: k >= all.length
                  ? const SizedBox()
                  : TimeframeTile(
                      key: ValueKey('timeframe ${all[k].label}'),
                      timeframe: all[k],
                      current: all[k] == widget.bar.current,
                      starred: _favorites.contains(all[k]),
                      editing: _editing,
                      onTap: () => _editing ? _star(all[k]) : _pick(all[k]),
                      onStar: () => _star(all[k]),
                      onRemove: _custom.contains(all[k])
                          ? () => _remove(all[k])
                          : null,
                    ),
            ),
        ]),
    ];
  }
}

/// One timeframe of the grid, with its star on the corner.
class TimeframeTile extends StatefulWidget {
  const TimeframeTile({
    super.key,
    required this.timeframe,
    required this.current,
    required this.starred,
    required this.editing,
    required this.onTap,
    required this.onStar,
    this.onRemove,
  });

  final Timeframe timeframe;
  final bool current, starred, editing;
  final VoidCallback onTap, onStar;

  /// For the user's own ones.
  final VoidCallback? onRemove;

  @override
  State<TimeframeTile> createState() => _TimeframeTileState();
}

class _TimeframeTileState extends State<TimeframeTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final label = widget.timeframe.label;
    final remove = widget.editing ? widget.onRemove : null;
    final height = uiIsPhone(context) ? 44.0 : 28.0;
    final color = widget.current ? c.background : c.text;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Stack(children: [
        Padding(
          padding: const EdgeInsets.only(top: 6, right: 7),
          child: Semantics(
            button: true,
            selected: widget.current,
            label: label,
            onTap: widget.onTap,
            excludeSemantics: true,
            child: UiPressable(
              onTap: widget.onTap,
              builder: (_, active) => Container(
                height: height,
                alignment: Alignment.center,
                padding:
                    EdgeInsets.only(left: remove == null ? 4 : 26, right: 4),
                decoration: BoxDecoration(
                    color: widget.current
                        ? c.text
                        : active
                            ? c.hover
                            : null,
                    border: Border.all(color: c.border),
                    borderRadius: BorderRadius.circular(6)),
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, style: TextStyle(color: color))),
              ),
            ),
          ),
        ),
        if (remove != null)
          Positioned(
            key: ValueKey('remove $label'),
            left: 0,
            top: 6,
            width: 28,
            height: height,
            child: Semantics(
              button: true,
              label: uiTr(context, 'Remove'),
              child: UiPressable(
                  onTap: remove,
                  builder: (_, active) => Center(
                      child: UiIcon(UiIcons.close, size: 14, color: color))),
            ),
          ),
        if (widget.starred || widget.editing || _hover)
          Positioned(
            key: ValueKey('star $label'),
            right: 0,
            top: 0,
            child: Semantics(
              button: true,
              selected: widget.starred,
              label: uiTr(context, 'Favourite'),
              child: UiPressable(
                onTap: widget.onStar,
                builder: (_, active) => SizedBox.square(
                  dimension: 18,
                  child: Center(
                    child: UiIcon(
                        widget.starred ? UiIcons.starred : UiIcons.star,
                        size: 15,
                        color: widget.starred || active ? c.text : c.faint),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
