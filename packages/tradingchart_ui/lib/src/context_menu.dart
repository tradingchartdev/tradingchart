import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'drawing_settings.dart';
import 'drawing_toolbar.dart';
import 'icons.dart';
import 'indicator_settings.dart';
import 'live_drawing.dart';
import 'object_tree.dart';
import 'panel.dart';
import 'templates.dart';
import 'ui_theme.dart';
import 'visible_on.dart';

/// The app's own items for the menu of drawing [d], at its top.
typedef DrawingMenuBuilder = List<UiMenuItem> Function(
    BuildContext context, Drawing d);

/// The app's own items for the menu of the chart, at its top. [price] is that at
/// the place of the click; null outside the prices.
typedef ChartMenuBuilder = List<UiMenuItem> Function(
    BuildContext context, double? price);

/// The app's own items for the menu of [indicator], at its top.
typedef IndicatorMenuBuilder = List<UiMenuItem> Function(
    BuildContext context, Indicator indicator);

/// The right click menu at [at] on the screen, for [TradingChart.onContextMenu]:
/// of drawing [drawingId], which gets selected, or of the chart. [onSettings]
/// opens the chart's settings; null: no such item. [paneId] is the pane there
/// ([ScaleLock.paneAt]), whose scale can be locked. [price] is that there, for
/// [chartMenu].
void showChartMenu(BuildContext context,
    {required TradingChartController controller,
    required Offset at,
    String? drawingId,
    String? paneId,
    double? price,
    Duration timeZoneOffset = Duration.zero,
    DrawingMenuBuilder? drawingMenu,
    ChartMenuBuilder? chartMenu,
    VoidCallback? onSettings}) {
  final c = controller;
  void show(Widget Function(BuildContext) menu) => showUiPanel<void>(context,
      anchor: at & Size.zero, width: 220, builder: menu);

  if (drawingId != null && c.drawings.value.byId(drawingId) != null) {
    c.select(drawingId);
    return showDrawingMenu(context,
        controller: c,
        id: drawingId,
        anchor: at & Size.zero,
        timeZoneOffset: timeZoneOffset,
        own: drawingMenu);
  }
  final empty = c.drawings.value.drawings.isEmpty;
  final epoch = c.drawingsEpoch;
  final pane = c.panes.panes.where((p) => p.id == paneId).firstOrNull;
  final mine = chartMenu?.call(context, price) ?? const [];
  show((_) => UiCloseWhen(
      listenable: c,
      gone: () => c.drawingsEpoch != epoch,
      child: UiMenu(items: [
        ...mine,
        UiMenuItem('Scroll to the last bar',
            icon: UiIcons.right,
            section: mine.isNotEmpty,
            onTap: c.scrollToLast),
        UiMenuItem('Reset the price scale', icon: UiIcons.scale, onTap: () {
          for (final p in c.panes.panes) {
            if (!p.scale.locked) c.setScale(p.id, p.scale.automatic);
          }
        }),
        if (c.canPaste)
          UiMenuItem('Paste', icon: UiIcons.copy, onTap: c.pasteDrawing),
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

/// Opens the menu of indicator [id] at [at] on the screen, for
/// [TradingChart.onIndicatorMenu], with the app's [own] items. [registry] is
/// as in [showIndicatorSettings].
void showIndicatorMenu(BuildContext context,
    {required TradingChartController controller,
    required String id,
    required Offset at,
    IndicatorRegistry? registry,
    IndicatorMenuBuilder? own}) {
  final c = controller, k = c.indexOfIndicator(id), pane = c.panes.paneOf(id);
  if (k < 0 || pane == null) return;
  final mine = own?.call(context, c.indicatorAt(k)) ?? const [];
  final hidden = pane.hidden.contains(id), locked = pane.scale.locked;
  showUiPanel<void>(context,
      anchor: at & Size.zero,
      width: 220,
      builder: (_) => UiCloseWhen(
          listenable: c,
          gone: () => c.indexOfIndicator(id) < 0,
          child: UiMenu(items: [
            ...mine,
            UiMenuItem('Object tree',
                icon: UiIcons.tree,
                section: mine.isNotEmpty,
                onTap: () => showObjectTree(context, controller: c)),
            // Over the prices it is the scale of the prices.
            if (pane.id != PaneLayout.mainId)
              UiMenuItem(locked ? 'Unlock scale' : 'Lock scale',
                  icon: locked ? UiIcons.unlock : UiIcons.lock,
                  onTap: () => c.lockScale(pane.id, !locked)),
            UiMenuItem(hidden ? 'Show' : 'Hide',
                icon: hidden ? UiIcons.eye : UiIcons.eyeOff,
                onTap: () => c.setIndicatorHidden(id, !hidden)),
            UiMenuItem('Delete',
                icon: UiIcons.trash, onTap: () => c.removeIndicator(id)),
            UiMenuItem('Settings',
                icon: UiIcons.gear,
                section: true,
                onTap: () => showIndicatorSettings(context,
                    controller: c, id: id, registry: registry)),
          ])));
}

/// Opens the menu of drawing [id] at [anchor], with the app's [own] items.
void showDrawingMenu(BuildContext context,
        {required TradingChartController controller,
        required String id,
        required Rect anchor,
        Duration timeZoneOffset = Duration.zero,
        DrawingMenuBuilder? own}) =>
    _show(
        context,
        controller,
        id,
        anchor,
        (d) => _drawingItems(context, controller, d, anchor,
            timeZoneOffset: timeZoneOffset, own: own));

void _show(BuildContext context, TradingChartController c, String id,
        Rect anchor, List<UiMenuItem> Function(Drawing d) items) =>
    showUiPanel<void>(context,
        anchor: anchor,
        width: 230,
        builder: (_) => LiveDrawing(
            controller: c, id: id, builder: (_, d) => UiMenu(items: items(d))));

List<UiMenuItem> _drawingItems(
    BuildContext context, TradingChartController c, Drawing d, Rect anchor,
    {required Duration timeZoneOffset, DrawingMenuBuilder? own}) {
  final [front, back, ...rest] = drawingMenuItems(c, d);
  void settings([DrawingSettingsTab? tab]) => showDrawingSettings(context,
      controller: c, id: d.id, tab: tab, timeZoneOffset: timeZoneOffset);
  void open(List<UiMenuItem> Function(Drawing d) items) =>
      _show(context, c, d.id, anchor, items);
  final mine = own?.call(context, d) ?? const [];
  return [
    ...mine,
    UiMenuItem('Template',
        icon: UiIcons.star,
        section: mine.isNotEmpty,
        opens: true,
        onTap: () => _templates(context, c, d.id, anchor)),
    UiMenuItem('Visual order',
        icon: UiIcons.front,
        opens: true,
        onTap: () => open((_) => [front, back])),
    UiMenuItem('Visibility on intervals',
        icon: UiIcons.eye,
        opens: true,
        onTap: () => open((d) => _intervalItems(
            c, d, () => settings(DrawingSettingsTab.visibility)))),
    UiMenuItem('Object tree',
        icon: UiIcons.tree,
        onTap: () => showObjectTree(context, controller: c)),
    UiMenuItem('Clone',
        icon: UiIcons.copy, section: true, onTap: () => c.cloneDrawing(d.id)),
    UiMenuItem('Copy', icon: UiIcons.copy, onTap: () => c.copyDrawing(d.id)),
    for (final (k, i) in rest.indexed)
      UiMenuItem(i.label, icon: i.icon, section: k == 0, onTap: i.onTap),
    UiMenuItem('Settings', icon: UiIcons.gear, section: true, onTap: settings),
  ];
}

/// Where [d] shows: everywhere, or from or up to the chart's interval.
List<UiMenuItem> _intervalItems(
    TradingChartController c, Drawing d, VoidCallback onCustom) {
  final now = c.interval;
  UiMenuItem item(String label, List<TimeframeRange>? on) => UiMenuItem(label,
      checked: on != null &&
          '${[for (final r in on) r.toJson()]}' ==
              '${[for (final r in d.visibleOn) r.toJson()]}',
      onTap:
          on == null ? null : () => c.updateDrawing(d.copyWith(visibleOn: on)));
  return [
    item('All intervals', const []),
    item('Current interval only', now == null ? null : rangesAt(now)),
    item('Current interval and above',
        now == null ? null : rangesAt(now, above: true)),
    item('Current interval and below',
        now == null ? null : rangesAt(now, below: true)),
    UiMenuItem('Custom', section: true, onTap: onCustom),
  ];
}

void _templates(
    BuildContext context, TradingChartController c, String id, Rect anchor) {
  final prefs = UiTheme.prefsOf(context);
  Drawing? now() => c.drawings.value.byId(id);
  final d = now();
  if (d == null) return;
  showTemplates(context,
      anchor: anchor,
      all: () => prefs.value.drawingTemplates,
      keep: (next) =>
          prefs.value = prefs.value.copyWith(drawingTemplates: next),
      settings: () {
        final from = now() ?? d;
        return {
          'type': from.tool,
          'style': from.style.toJson(),
          // Not what the user wrote in it.
          'props': {...from.props}..remove('text'),
        };
      },
      onLoad: (settings) {
        final to = now();
        if (to == null) return;
        c.updateDrawing(to.copyWith(
            style: DrawingStyle.fromJson(settings['style']),
            props: {
              ...to.props,
              ...settings['props']! as Map<String, Object?>
            }));
      },
      live: (child) =>
          LiveDrawing(controller: c, id: id, builder: (_, __) => child));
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
