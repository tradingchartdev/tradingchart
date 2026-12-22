import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'icons.dart';
import 'live_drawing.dart';
import 'panel.dart';
import 'tools.dart';
import 'ui_select.dart';
import 'ui_theme.dart';

/// Opens the [ObjectTree].
Future<void> showObjectTree(BuildContext context,
        {required TradingChartController controller}) =>
    showUiPanel<void>(context,
        width: 380,
        fullOnPhone: true,
        builder: (_) => UiPanelBody(
            title: 'Object tree',
            scrolls: false,
            child: ObjectTree(controller: controller)));

/// Every pane with its drawings and indicators, the top one first.
class ObjectTree extends StatelessWidget {
  const ObjectTree({super.key, required this.controller});

  final TradingChartController controller;

  /// The rows: a [Pane], then its [Drawing]s, then its [Indicator]s.
  List<Object> _rows() {
    final c = controller;
    final drawings = _bottomToTop().reversed;
    return [
      for (final p in c.panes.panes) ...[
        p,
        ...drawings.where((d) => d.paneId == p.id),
        for (final id in p.indicatorIds.reversed)
          c.indicatorAt(c.indexOfIndicator(id)),
      ]
    ];
  }

  /// As the chart draws them: equal z in the order they were added.
  List<Drawing> _bottomToTop() {
    final all = controller.drawings.value.drawings.indexed.toList()
      ..sort((a, b) =>
          a.$2.z != b.$2.z ? a.$2.z.compareTo(b.$2.z) : a.$1.compareTo(b.$1));
    return [for (final (_, d) in all) d];
  }

  void _move(int from, int to) {
    final rows = _rows();
    final moved = rows.removeAt(from);
    // [to] counts the row before it is taken out.
    rows.insert(to > from ? to - 1 : to, moved);
    if (moved is Drawing) _restack(moved, rows);
    if (moved is Indicator) _moveIndicator(moved, rows);
  }

  /// A drawing stays in its pane; there it takes its place among the others.
  void _restack(Drawing moved, List<Object> rows) {
    final all = _bottomToTop();
    final next = [
      for (final r in rows.reversed)
        if (r is Drawing && r.paneId == moved.paneId) r.id
    ].iterator;
    final ids = [
      for (final d in all)
        d.paneId == moved.paneId ? (next..moveNext()).current : d.id
    ];
    if (all.indexed.any((e) => e.$2.id != ids[e.$1])) {
      controller.reorderDrawings(ids);
    }
  }

  void _moveIndicator(Indicator moved, List<Object> rows) {
    final at = rows.indexOf(moved);
    final pane = rows.take(at).whereType<Pane>().lastOrNull ??
        controller.panes.panes.first;
    final below = rows
        .skip(at + 1)
        .takeWhile((r) => r is! Pane)
        .whereType<Indicator>()
        .length;
    if (pane.indicatorIds.indexOf(moved.id) == below) return;
    controller.moveIndicator(moved.id, toPane: pane.id, index: below);
  }

  @override
  Widget build(BuildContext context) => UiSelect(
        listenable: Listenable.merge([controller, controller.selection]),
        select: () => (
          controller.panes,
          controller.drawings.value,
          controller.selectedDrawing,
          controller.lockAll,
        ),
        builder: (context, _) {
          final rows = _rows();
          final themed = UiTheme.carrier(context);
          final panel = UiColors.of(context).panel;
          return ReorderableList(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 4),
            itemCount: rows.length,
            // onReorderItem needs Flutter 3.41; we support 3.29.
            // ignore: deprecated_member_use
            onReorder: _move,
            proxyDecorator: (child, _, __) =>
                themed(ColoredBox(color: panel, child: child)),
            itemBuilder: (context, i) => switch (rows[i]) {
              final Pane p => _pane(context, p),
              final Drawing d => _drawing(context, d, i),
              final Indicator x => _indicator(x, i),
              _ => throw StateError('no such row'),
            },
          );
        },
      );

  Widget _pane(BuildContext context, Pane p) {
    final n = controller.panes.panes.indexOf(p) + 1;
    return Padding(
      key: ValueKey('pane ${p.id}'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Text(uiTr(context, p.id == PaneLayout.mainId ? 'Main' : 'Pane $n'),
          style: TextStyle(color: UiColors.of(context).faint)),
    );
  }

  Widget _row(String id, int index,
          {required Widget child, bool selected = false}) =>
      Builder(
        key: ValueKey('object $id'),
        builder: (context) {
          final c = UiColors.of(context);
          return ColoredBox(
            color: selected ? c.hover : const Color(0x00000000),
            child: Row(children: [
              ReorderableDragStartListener(
                index: index,
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: SizedBox(
                      key: const ValueKey('reorder'),
                      width: uiIsPhone(context) ? 32 : 24,
                      height: uiIsPhone(context) ? 44 : 34,
                      child: Center(
                          child:
                              UiIcon(UiIcons.drag, size: 18, color: c.faint))),
                ),
              ),
              Expanded(child: child),
            ]),
          );
        },
      );

  /// Changes the drawing as it is now, not as it was built.
  void _update(String id, Drawing Function(Drawing) change) {
    final d = controller.drawings.value.byId(id);
    if (d != null) controller.updateDrawing(change(d));
  }

  Widget _drawing(BuildContext context, Drawing d, int index) {
    final c = UiColors.of(context);
    final tool = controller.drawingTools[d.tool];
    return _row(
      d.id,
      index,
      selected: d.id == controller.selectedDrawing,
      child: UiRow(
        label: d.name ?? toolName(d.tool),
        translated: d.name != null,
        leading: tool == null ? null : ToolIcon(tool, color: c.text),
        onTap: () => controller.select(d.id),
        trailing: [
          UiButton(
              label: 'Rename',
              icon: UiIcons.pencil,
              onTap: () => _rename(context, d)),
          _eye(d.hidden,
              () => _update(d.id, (d) => d.copyWith(hidden: !d.hidden))),
          UiButton(
              label: d.locked ? 'Unlock' : 'Lock',
              icon: d.locked ? UiIcons.lock : UiIcons.unlock,
              selected: d.locked,
              onTap: () => _update(d.id, (d) => d.copyWith(locked: !d.locked))),
          UiButton(
              label: 'Delete',
              icon: UiIcons.trash,
              onTap: d.locked || controller.lockAll
                  ? null
                  : () => controller.removeDrawing(d.id)),
        ],
      ),
    );
  }

  Widget _indicator(Indicator x, int index) {
    final hidden = controller.panes.paneOf(x.id)!.hidden.contains(x.id);
    return _row(
      x.id,
      index,
      child: UiRow(
        label: x.title,
        translated: true,
        leading: Builder(
            builder: (context) => UiIcon(UiIcons.indicators,
                size: 22, color: UiColors.of(context).text)),
        onTap: () {},
        trailing: [
          _eye(hidden, () => controller.setIndicatorHidden(x.id, !hidden)),
          UiButton(
              label: 'Delete',
              icon: UiIcons.trash,
              onTap: () => controller.removeIndicator(x.id)),
        ],
      ),
    );
  }

  Widget _eye(bool hidden, VoidCallback onTap) => UiButton(
      label: hidden ? 'Show' : 'Hide',
      icon: hidden ? UiIcons.eyeOff : UiIcons.eye,
      onTap: onTap);

  void _rename(BuildContext context, Drawing d) {
    var name = d.name ?? '';
    showUiPanel<void>(
      context,
      builder: (_) => LiveDrawing(
        controller: controller,
        id: d.id,
        builder: (context, now) {
          void done() {
            Navigator.pop(context);
            if (name.trim() != (now.name ?? '')) {
              controller.updateDrawing(now.copyWith(name: name.trim()));
            }
          }

          return UiPanelBody(
            title: 'Rename',
            actions: [
              UiButton(
                  label: 'Cancel',
                  showLabel: true,
                  onTap: () => Navigator.pop(context)),
              UiButton(
                  label: 'OK', showLabel: true, primary: true, onTap: done),
            ],
            child: UiTextField(
                label: 'Name',
                hint: toolName(d.tool),
                initial: name,
                autofocus: true,
                selectAll: true,
                onChanged: (s) => name = s,
                onSubmitted: (_) => done()),
          );
        },
      ),
    );
  }
}
