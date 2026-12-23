import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'drawing_settings.dart';
import 'drawing_toolbar.dart';
import 'icons.dart';
import 'live_drawing.dart';
import 'panel.dart';

/// The right click menu at [at] on the screen, for [TradingChart.onContextMenu]:
/// of drawing [drawingId], which gets selected, or of the chart. [onSettings]
/// opens the chart's settings; null: no such item. [paneId] is the pane there
/// ([ScaleLock.paneAt]), whose scale can be locked.
void showChartMenu(BuildContext context,
    {required TradingChartController controller,
    required Offset at,
    String? drawingId,
    String? paneId,
    Duration timeZoneOffset = Duration.zero,
    VoidCallback? onSettings}) {
  final c = controller;
  void show(Widget Function(BuildContext) menu) => showUiPanel<void>(context,
      anchor: at & Size.zero, width: 220, builder: menu);

  if (drawingId != null && c.drawings.value.byId(drawingId) != null) {
    c.select(drawingId);
    return show((_) => LiveDrawing(
        controller: c,
        id: drawingId,
        builder: (_, d) => UiMenu(items: [
              UiMenuItem('Settings',
                  icon: UiIcons.gear,
                  onTap: () => showDrawingSettings(context,
                      controller: c, id: d.id, timeZoneOffset: timeZoneOffset)),
              ...drawingMenuItems(c, d),
            ])));
  }
  final empty = c.drawings.value.drawings.isEmpty;
  final epoch = c.drawingsEpoch;
  final pane = c.panes.panes.where((p) => p.id == paneId).firstOrNull;
  show((_) => UiCloseWhen(
      listenable: c,
      gone: () => c.drawingsEpoch != epoch,
      child: UiMenu(items: [
        UiMenuItem('Scroll to the last bar',
            icon: UiIcons.right, onTap: c.scrollToLast),
        UiMenuItem('Reset the price scale', icon: UiIcons.scale, onTap: () {
          for (final p in c.panes.panes) {
            if (!p.scale.locked) c.setScale(p.id, p.scale.automatic);
          }
        }),
        if (pane != null)
          UiMenuItem(pane.scale.locked ? 'Unlock scale' : 'Lock scale',
              icon: pane.scale.locked ? UiIcons.unlock : UiIcons.lock,
              onTap: () => c.lockScale(pane.id, !pane.scale.locked)),
        UiMenuItem(c.hideAll ? 'Show all drawings' : 'Hide all drawings',
            icon: c.hideAll ? UiIcons.eye : UiIcons.eyeOff,
            onTap: () => c.hideAll = !c.hideAll),
        UiMenuItem('Delete all drawings',
            icon: UiIcons.trash,
            onTap: empty ? null : () => askDeleteAll(context, c)),
        if (onSettings != null)
          UiMenuItem('Settings', icon: UiIcons.gear, onTap: onSettings),
      ])));
}

/// What can be done with [d], beside its settings.
List<UiMenuItem> drawingMenuItems(TradingChartController c, Drawing d) => [
      UiMenuItem('Bring to front',
          icon: UiIcons.front, onTap: () => c.bringToFront(d.id)),
      UiMenuItem('Send to back',
          icon: UiIcons.back, onTap: () => c.sendToBack(d.id)),
      UiMenuItem(d.locked ? 'Unlock' : 'Lock',
          icon: d.locked ? UiIcons.unlock : UiIcons.lock,
          onTap: () => c.updateDrawing(d.copyWith(locked: !d.locked))),
      UiMenuItem('Hide', icon: UiIcons.eyeOff, onTap: () {
        c.updateDrawing(d.copyWith(hidden: true));
        if (c.selectedDrawing == d.id) c.select(null);
      }),
      UiMenuItem('Delete',
          icon: UiIcons.trash,
          onTap: d.locked || c.lockAll ? null : () => c.removeDrawing(d.id)),
    ];
