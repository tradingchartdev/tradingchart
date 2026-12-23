import 'package:flutter/widgets.dart';

import '../basics.dart';
import '../panel.dart';
import '../ui_theme.dart';
import 'watch_view.dart';

/// The colours of flags, in the order they are sorted.
const flagColors = [
  ('Red', 0xFFF23645),
  ('Blue', 0xFF2962FF),
  ('Green', 0xFF66BB6A),
  ('Orange', 0xFFFFA726),
  ('Purple', 0xFFAB47BC),
  ('Cyan', 0xFF00BCD4),
  ('Pink', 0xFFF48FB1),
];

/// A row of [flagColors] in a menu. The one that is on takes the flag away.
class FlagPicker extends StatelessWidget {
  const FlagPicker({super.key, required this.current, required this.onPicked});

  final int? current;
  final ValueChanged<int?> onPicked;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Wrap(children: [
          for (final (name, color) in flagColors)
            UiButton(
              label: '$name flag',
              selected: color == current,
              onTap: () {
                Navigator.pop(context);
                onPicked(color == current ? null : color);
              },
              child: SizedBox.square(
                dimension: 18,
                child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: Color(color), shape: BoxShape.circle)),
              ),
            ),
        ]),
      );
}

/// The small flag at the left edge of a row.
class FlagMark extends StatelessWidget {
  const FlagMark(this.color, {super.key});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(9, 12), painter: _FlagPainter(color));
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
      Path()
        ..lineTo(size.width, 0)
        ..lineTo(size.width - 3, size.height / 2)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()..color = color);

  @override
  bool shouldRepaint(_FlagPainter old) => old.color != color;
}

/// Grouping, columns and names of the watchlists. Stays open, to change
/// several things.
class WatchlistViewMenu extends StatefulWidget {
  const WatchlistViewMenu(
      {super.key,
      required this.view,
      required this.groupKeys,
      required this.columns,
      required this.onView});

  final WatchlistView view;

  /// What the source's symbols can be grouped by; '' is their type.
  final List<String> groupKeys;

  /// Those the source has numbers for.
  final List<WatchColumn> columns;
  final ValueChanged<WatchlistView> onView;

  @override
  State<WatchlistViewMenu> createState() => _WatchlistViewMenuState();
}

class _WatchlistViewMenuState extends State<WatchlistViewMenu> {
  late WatchlistView _view = widget.view;

  void _set(WatchlistView v) {
    setState(() => _view = v);
    widget.onView(v);
  }

  static String _label(WatchColumn c) => switch (c) {
        WatchColumn.last => 'Last',
        WatchColumn.change => 'Change',
        WatchColumn.percent => 'Change %',
        WatchColumn.volume => 'Volume',
        WatchColumn.extended => 'Extended hours',
      };

  Widget _title(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: Text(uiTr(context, text),
            style: TextStyle(fontSize: 12, color: UiColors.of(context).faint)),
      );

  Widget _group(String label, WatchGrouping by,
          {String key = '', bool translated = false}) =>
      UiRow(
          label: label,
          translated: translated,
          checked: _view.grouping == by &&
              (by != WatchGrouping.group || _view.groupKey == key),
          onTap: () => _set(_view.copyWith(grouping: by, groupKey: key)));

  @override
  Widget build(BuildContext context) {
    final v = _view;
    return UiPanelBody(
      title: 'Watchlist settings',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _title(context, 'Group by'),
        _group('No group', WatchGrouping.none),
        _group('My sections', WatchGrouping.sections),
        for (final k in widget.groupKeys)
          k.isEmpty
              ? _group('Symbol type', WatchGrouping.type)
              : _group(k, WatchGrouping.group, key: k, translated: true),
        _title(context, 'Columns'),
        for (final c in widget.columns)
          UiRow(
              label: _label(c),
              checked: v.columns.contains(c),
              onTap: () => _set(v.copyWith(
                  columns: v.columns.contains(c)
                      ? v.columns.difference({c})
                      : {...v.columns, c}))),
        _title(context, 'Symbols'),
        UiRow(
            label: 'Logo',
            checked: v.logo,
            onTap: () => _set(v.copyWith(logo: !v.logo))),
        UiRow(
            label: 'Symbol',
            checked: !v.names,
            onTap: () => _set(v.copyWith(names: false))),
        UiRow(
            label: 'Name',
            checked: v.names,
            onTap: () => _set(v.copyWith(names: true))),
      ]),
    );
  }
}
