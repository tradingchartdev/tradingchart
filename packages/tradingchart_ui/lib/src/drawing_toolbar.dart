import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'icons.dart';
import 'object_tree.dart';
import 'panel.dart';
import 'prefs.dart';
import 'tools.dart';
import 'ui_select.dart';
import 'ui_theme.dart';

/// The drawing tools by family, favourites, and the switches for drawings:
/// a rail beside the chart, or a row under it.
class DrawingToolbar extends StatelessWidget {
  const DrawingToolbar({
    super.key,
    required this.controller,
    required this.prefs,
    this.families = toolFamilies,
    this.axis = Axis.vertical,
    this.onObjectTree,
    this.footer,
  });

  final TradingChartController controller;
  final ValueNotifier<ChartUiPrefs> prefs;

  /// Add a family for the app's own tools: `[...toolFamilies, mine]`.
  final List<ToolFamily> families;
  final Axis axis;

  /// Without it, the object tree button is not shown.
  final VoidCallback? onObjectTree;

  /// The app's own button at the end. The tools scroll, it stays: the toolbar
  /// then needs a bounded length.
  final Widget? footer;

  bool _known(String type) => controller.drawingTools[type] != null;

  void _start(String type) {
    if (controller.activeTool == type) return controller.cancelDrawing();
    controller.startDrawing(type);
    for (final f in families) {
      if (f.tools.contains(type)) {
        prefs.value = prefs.value
            .copyWith(lastTools: {...prefs.value.lastTools, f.name: type});
      }
    }
  }

  /// The tool [f]'s button starts.
  String? _toolOf(ToolFamily f) {
    final last = prefs.value.lastTools[f.name];
    if (last != null && f.tools.contains(last) && _known(last)) return last;
    return f.tools.where(_known).firstOrNull;
  }

  /// A row of a list in a panel.
  Widget _row(BuildContext context, String t) => UiRow(
        label: toolName(t),
        leading: ToolIcon(controller.drawingTools[t]!,
            color: UiColors.of(context).text),
        checked: controller.activeTool == t,
        trailing: [
          StarButton(
              on: prefs.value.favoriteTools.contains(t),
              onTap: () => prefs.value = prefs.value.copyWith(
                  favoriteTools: toggled(prefs.value.favoriteTools, t))),
        ],
        onTap: () {
          Navigator.pop(context);
          if (controller.activeTool != t) _start(t);
        },
      );

  void _list(BuildContext context, ToolFamily f) => showUiPanel<void>(
        context,
        anchor: uiRectOf(context),
        beside: true,
        width: 290,
        builder: (_) => UiPanelBody(
          title: f.name,
          child: ListenableBuilder(
            listenable: prefs,
            builder: (context, _) => Column(children: [
              for (final t in f.tools.where(_known)) _row(context, t),
            ]),
          ),
        ),
      );

  Widget _family(BuildContext context, ToolFamily f, String type) {
    final c = UiColors.of(context);
    final phone = uiIsPhone(context);
    return Builder(builder: (context) {
      final on = f.tools.contains(controller.activeTool);
      final main = UiButton(
        label: f.name,
        selected: on,
        onTap: phone ? () => _list(context, f) : () => _start(type),
        onLongPress: () => _list(context, f),
        onSecondaryTap: () => _list(context, f),
        child: ToolIcon(controller.drawingTools[type]!,
            color: on ? c.accent : c.text),
      );
      if (phone || f.tools.length < 2) return main;
      return Stack(alignment: Alignment.center, children: [
        main,
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          child: ExcludeSemantics(
            child: UiPressable(
              key: ValueKey('more ${f.name}'),
              onTap: () => _list(context, f),
              builder: (_, active) => SizedBox(
                width: 11,
                child: Center(
                  child: UiIcon(UiIcons.left,
                      size: 9, color: active ? c.text : c.faint),
                ),
              ),
            ),
          ),
        ),
      ]);
    });
  }

  /// What the buttons show.
  Object _state() => (
        controller.activeTool,
        controller.magnet,
        controller.stayInDrawingMode,
        controller.lockAll,
        controller.hideAll,
        controller.drawings.value.drawings.isEmpty,
        prefs.value,
      );

  List<Widget> _switches(BuildContext context) {
    final magnet = controller.magnet, stay = controller.stayInDrawingMode;
    final lock = controller.lockAll, hide = controller.hideAll;
    final empty = controller.drawings.value.drawings.isEmpty;
    return [
      UiButton(
        label: 'Magnet: ${magnet.name}',
        icon: UiIcons.magnet,
        selected: magnet != MagnetMode.off,
        onTap: () => controller.magnet =
            MagnetMode.values[(magnet.index + 1) % MagnetMode.values.length],
      ),
      UiButton(
          label: 'Keep drawing',
          icon: UiIcons.pencil,
          selected: stay,
          onTap: () => controller.stayInDrawingMode = !stay),
      UiButton(
          label: 'Lock all drawings',
          icon: lock ? UiIcons.lock : UiIcons.unlock,
          selected: lock,
          onTap: () => controller.lockAll = !lock),
      UiButton(
          label: 'Hide all drawings',
          icon: hide ? UiIcons.eyeOff : UiIcons.eye,
          selected: hide,
          onTap: () => controller.hideAll = !hide),
      if (onObjectTree != null)
        UiButton(label: 'Object tree', icon: UiIcons.tree, onTap: onObjectTree),
      UiButton(
          label: 'Delete all drawings',
          icon: UiIcons.trash,
          onTap: empty ? null : () => askDeleteAll(context, controller)),
    ];
  }

  @override
  Widget build(BuildContext context) => UiSelect(
        listenable: Listenable.merge([controller, prefs]),
        select: _state,
        builder: (context, _) {
          final (active, p) = (controller.activeTool, prefs.value);
          final c = UiColors.of(context);
          final vertical = axis == Axis.vertical;
          final line = Padding(
            padding: EdgeInsets.symmetric(
                vertical: vertical ? 4 : 10, horizontal: vertical ? 10 : 4),
            child: SizedBox(
                width: vertical ? null : 1,
                height: vertical ? 1 : 24,
                child: ColoredBox(color: c.border)),
          );
          final favourites = p.favoriteTools.where(_known).toList();
          final children = [
            UiButton(
                label: 'Pointer',
                icon: UiIcons.pointer,
                selected: active == null,
                onTap: controller.cancelDrawing),
            for (final t in favourites)
              UiButton(
                  label: toolName(t),
                  selected: active == t,
                  onTap: () => _start(t),
                  child: ToolIcon(controller.drawingTools[t]!,
                      color: active == t ? c.accent : c.text)),
            line,
            for (final f in families)
              if (_toolOf(f) case final type?) _family(context, f, type),
            line,
            ..._switches(context),
          ];
          final side = BorderSide(color: c.border);
          final tools = SingleChildScrollView(
            scrollDirection: axis,
            padding: const EdgeInsets.all(4),
            child: vertical
                ? SizedBox(
                    width: 40,
                    child: Column(
                        mainAxisSize: MainAxisSize.min, children: children))
                : Row(mainAxisSize: MainAxisSize.min, children: children),
          );
          return DecoratedBox(
            decoration: BoxDecoration(
                color: c.background,
                border: vertical ? Border(left: side) : Border(top: side)),
            child: SafeArea(
              left: false,
              top: false,
              right: vertical,
              bottom: !vertical,
              child: footer == null
                  ? tools
                  : Flex(direction: axis, children: [
                      Expanded(child: tools),
                      Padding(padding: const EdgeInsets.all(4), child: footer),
                    ]),
            ),
          );
        },
      );
}

/// Opens all of a [DrawingToolbar] as one list.
Future<void> showDrawingTools(BuildContext context,
    {required TradingChartController controller,
    required ValueNotifier<ChartUiPrefs> prefs,
    List<ToolFamily> families = toolFamilies}) {
  final bar = DrawingToolbar(
      controller: controller,
      prefs: prefs,
      families: families,
      onObjectTree: () => showObjectTree(context, controller: controller));
  return showUiPanel<void>(
    context,
    anchor: uiRectOf(context),
    width: 320,
    builder: (_) => UiSelect(
      listenable: Listenable.merge([controller, prefs]),
      select: bar._state,
      builder: (context, _) {
        final favourites = prefs.value.favoriteTools.where(bar._known).toList();
        return UiPanelBody(
          title: 'Drawing tools',
          header: Wrap(children: [
            UiButton(
                label: 'Pointer',
                icon: UiIcons.pointer,
                selected: controller.activeTool == null,
                onTap: () {
                  Navigator.pop(context);
                  controller.cancelDrawing();
                }),
            ...bar._switches(context),
          ]),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (name, tools) in [
              ('Favourites', favourites),
              for (final f in families)
                (f.name, f.tools.where(bar._known).toList()),
            ])
              if (tools.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 2),
                  child: Text(uiTr(context, name),
                      style: TextStyle(
                          fontSize: 12, color: UiColors.of(context).faint)),
                ),
                for (final t in tools) bar._row(context, t),
              ],
          ]),
        );
      },
    ),
  );
}

/// A star to mark a favourite.
class StarButton extends StatelessWidget {
  const StarButton({super.key, required this.on, required this.onTap});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => UiButton(
      label: on ? 'Remove from favourites' : 'Add to favourites',
      icon: on ? UiIcons.starred : UiIcons.star,
      selected: on,
      onTap: onTap);
}

/// Deletes all drawings after a question.
Future<void> askDeleteAll(
    BuildContext context, TradingChartController controller) async {
  final epoch = controller.drawingsEpoch;
  final yes = await showUiPanel<bool>(
    context,
    builder: (context) => UiCloseWhen(
      listenable: controller,
      gone: () => controller.drawingsEpoch != epoch,
      child: UiPanelBody(
        title: 'Delete all drawings?',
        actions: [
          UiButton(
              label: 'Cancel',
              showLabel: true,
              onTap: () => Navigator.pop(context)),
          UiButton(
              label: 'Delete',
              showLabel: true,
              primary: true,
              onTap: () => Navigator.pop(context, true)),
        ],
        child: Text(uiTr(context, 'Undo brings them back.')),
      ),
    ),
  );
  if (yes ?? false) controller.removeAllDrawings();
}

/// The look of bars that float over the chart.
BoxDecoration floatingBar(BuildContext context) {
  final c = UiColors.of(context);
  return BoxDecoration(
      color: c.panel,
      border: Border.all(color: c.border),
      borderRadius: BorderRadius.circular(8));
}

/// While a tool is active: its name, how many points are placed, and
/// buttons to finish or cancel.
class PlacingBar extends StatelessWidget {
  const PlacingBar({super.key, required this.controller});

  final TradingChartController controller;

  @override
  Widget build(BuildContext context) => UiSelect(
        listenable: Listenable.merge([controller, controller.placing]),
        select: () => (controller.activeTool, controller.placedAnchors),
        builder: (context, state) {
          final (type, placed) = state;
          final tool = type == null ? null : controller.drawingTools[type];
          if (type == null || tool == null) return const SizedBox.shrink();
          final open =
              tool.anchorCount < 0 && tool.placement == ToolPlacement.clicks;
          return Container(
            decoration: floatingBar(context),
            padding: const EdgeInsets.only(left: 10, right: 4),
            // Large text or a long translation takes a second line.
            child:
                Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(uiTr(context, toolName(type)),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              if (tool.anchorCount > 1)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                      uiTr(context, '{n} of {m}')
                          .replaceAll('{n}', '$placed')
                          .replaceAll('{m}', '${tool.anchorCount}'),
                      style: TextStyle(color: UiColors.of(context).faint)),
                ),
              const SizedBox(width: 4),
              if (open)
                UiButton(
                    label: 'Finish',
                    showLabel: true,
                    onTap: placed >= tool.minAnchors
                        ? controller.finishDrawing
                        : null),
              UiButton(
                  label: 'Cancel',
                  showLabel: true,
                  onTap: controller.cancelDrawing),
            ]),
          );
        },
      );
}
