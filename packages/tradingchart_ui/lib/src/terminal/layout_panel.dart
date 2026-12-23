import 'package:flutter/widgets.dart';

import '../basics.dart';
import '../panel.dart';
import '../ui_theme.dart';
import '../wheel.dart';
import 'layout.dart';
import 'state.dart';

/// How many charts can be read on this device: phones and tablets take fewer,
/// in their browsers too.
int get maxChartsHere => uiIsTouch ? 3 : ChartLayout.maxCharts;

/// Shows the current layout and opens the [LayoutPanel]. A row in the menu of
/// the bottom bar.
class LayoutButton extends StatelessWidget {
  const LayoutButton(
      {super.key,
      required this.layout,
      required this.sync,
      required this.onLayout,
      required this.onSync});

  final ChartLayout layout;
  final SyncSwitches sync;
  final ValueChanged<ChartLayout> onLayout;
  final ValueChanged<SyncSwitches> onSync;

  @override
  Widget build(BuildContext context) => Builder(builder: (context) {
        final picture = _Picture(layout, UiColors.of(context).text);
        void open() => showUiPanel<void>(context,
            anchor: uiRectOf(context),
            width: 430,
            builder: (_) => LayoutPanel(this));
        if (!AtBottom.of(context)) {
          return UiButton(label: 'Layout', onTap: open, child: picture);
        }
        return UiRow(
            label: 'Layout',
            leading: picture,
            onTap: () {
              Navigator.pop(context);
              open();
            });
      });
}

/// All layouts by number of charts, and what the charts have in common.
class LayoutPanel extends StatefulWidget {
  const LayoutPanel(this.button, {super.key});

  final LayoutButton button;

  @override
  State<LayoutPanel> createState() => _LayoutPanelState();
}

class _LayoutPanelState extends State<LayoutPanel> {
  late SyncSwitches _sync = widget.button.sync;

  void _set(SyncSwitches s) {
    setState(() => _sync = s);
    widget.button.onSync(s);
  }

  void _tooMany(BuildContext context) => showUiPanel<void>(context,
      builder: (context) => UiPanelBody(
            title: 'Up to 3 charts here',
            actions: [
              UiButton(
                  label: 'OK',
                  showLabel: true,
                  primary: true,
                  onTap: () => Navigator.pop(context)),
            ],
            child: Text(uiTr(
                context,
                'More charts are too small to read on phones and tablets. '
                'For 4 or 5 charts, open this in a browser on a computer.')),
          ));

  Widget _option(BuildContext context, ChartLayout l) {
    final c = UiColors.of(context);
    final on = l.text == widget.button.layout.text;
    final side = uiIsPhone(context) ? 44.0 : 34.0;
    void pick() {
      if (l.count > maxChartsHere) return _tooMany(context);
      Navigator.pop(context);
      widget.button.onLayout(l);
    }

    final charts =
        uiTr(context, l.count == 1 ? '1 chart' : '${l.count} charts');
    return Semantics(
      key: ValueKey('layout ${l.text}'),
      button: true,
      selected: on,
      label: l.count == 1
          ? charts
          : '$charts, ${uiTr(context, l.rows ? 'rows' : 'columns')} '
              '${l.counts.join(', ')}',
      onTap: pick,
      excludeSemantics: true,
      child: UiPressable(
        onTap: pick,
        builder: (_, active) => Container(
          width: side,
          height: side,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: on
                  ? c.accent
                  : active
                      ? c.hover
                      : null,
              borderRadius: BorderRadius.circular(6)),
          child: _Picture(l, on ? c.onAccent : c.text),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final s = _sync;
    return UiPanelBody(
      title: 'Layout',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final MapEntry(key: n, value: list) in ChartLayout.menu.entries)
          DecoratedBox(
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.border))),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                ExcludeSemantics(
                  child: SizedBox(
                      width: 24,
                      child: Text('$n', style: TextStyle(color: c.faint))),
                ),
                Expanded(
                    child: Wrap(
                        children: [for (final l in list) _option(context, l)])),
              ]),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text(uiTr(context, 'Sync in layout'),
              style: TextStyle(color: c.faint)),
        ),
        for (final (label, value, set) in [
          ('Symbol', s.symbol, (bool v) => s.copyWith(symbol: v)),
          ('Interval', s.interval, (bool v) => s.copyWith(interval: v)),
          ('Crosshair', s.crosshair, (bool v) => s.copyWith(crosshair: v)),
          ('Time', s.time, (bool v) => s.copyWith(time: v)),
          ('Date range', s.range, (bool v) => s.copyWith(range: v)),
        ])
          UiToggle(label: label, value: value, onChanged: (v) => _set(set(v))),
      ]),
    );
  }
}

/// A small drawing of a layout.
class _Picture extends StatelessWidget {
  const _Picture(this.layout, this.color);

  final ChartLayout layout;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: const Size(20, 18), painter: _PicturePainter(layout, color));
}

final class _PicturePainter extends CustomPainter {
  const _PicturePainter(this.layout, this.color);

  final ChartLayout layout;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box =
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    canvas.drawRRect(box, paint);
    for (final r in ChartLayout.parse(layout.text).rects(size)) {
      if (r.right < size.width - 0.1) {
        canvas.drawLine(r.topRight, r.bottomRight, paint);
      }
      if (r.bottom < size.height - 0.1) {
        canvas.drawLine(r.bottomLeft, r.bottomRight, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_PicturePainter old) =>
      old.layout != layout || old.color != color;
}
