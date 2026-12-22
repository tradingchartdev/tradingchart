import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'color_picker.dart';
import 'drawing_settings.dart';
import 'drawing_toolbar.dart';
import 'icons.dart';
import 'live_drawing.dart';
import 'panel.dart';
import 'style_parts.dart';
import 'ui_float.dart';
import 'ui_select.dart';
import 'ui_theme.dart';

/// Look and actions of the selected drawing; empty without one. Put it in a
/// [UiFloat] to make it movable.
class DrawingStyleBar extends StatelessWidget {
  const DrawingStyleBar(
      {super.key,
      required this.controller,
      this.timeZoneOffset = Duration.zero});

  final TradingChartController controller;

  /// For the times in the settings: the chart's.
  final Duration timeZoneOffset;

  Drawing? get _selected => switch (controller.selectedDrawing) {
        final id? => controller.drawings.value.byId(id),
        null => null,
      };

  @override
  Widget build(BuildContext context) => UiSelect(
        listenable: Listenable.merge([controller, controller.selection]),
        // Not the anchors: a drag must not rebuild the bar.
        select: () {
          final d = _selected;
          return (
            d?.id,
            d?.style,
            d?.props,
            d?.locked,
            controller.lockAll,
            controller.drawingsEpoch,
          );
        },
        builder: (context, _) {
          final d = _selected;
          final tool = d == null ? null : controller.drawingTools[d.tool];
          if (d == null || tool == null) return const SizedBox.shrink();
          return _bar(context, d, partsOf(tool, d, controller.bars));
        },
      );

  Widget _bar(BuildContext context, Drawing d, Set<StylePart> parts) {
    final id = d.id;
    void style(DrawingStyle Function(DrawingStyle) change) {
      final now = controller.drawings.value.byId(id);
      if (now != null) {
        controller.dragDrawing(now.copyWith(style: change(now.style)));
      }
    }

    Widget color(String label, UiIconData icon, int color,
            DrawingStyle Function(DrawingStyle, int) change) =>
        UiColorButton(
          label: label,
          color: color,
          wrap: (panel) => LiveDrawing(
              controller: controller, id: id, builder: (_, __) => panel),
          onStart: controller.beginDrag,
          onChanged: (v) => style((s) => change(s, v)),
          onEnd: controller.endDrag,
          child: UiIcon(icon, size: 16, color: UiColors.of(context).text),
        );

    return Container(
      decoration: floatingBar(context),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const UiFloatHandle(),
          if (parts.contains(StylePart.line))
            color('Line colour', UiIcons.pencil, d.style.lineColor,
                (s, v) => s.copyWith(lineColor: v)),
          if (parts.contains(StylePart.fill))
            color('Fill colour', UiIcons.fill, d.style.fillColor,
                (s, v) => s.copyWith(fillColor: v)),
          if (parts.contains(StylePart.text))
            color('Text colour', UiIcons.text, d.style.textColor,
                (s, v) => s.copyWith(textColor: v)),
          if (parts.contains(StylePart.stroke))
            Builder(
              builder: (context) => UiButton(
                label: 'Line style',
                icon: UiIcons.list,
                onTap: () => showUiPanel<void>(context,
                    anchor: globalRect(context),
                    width: 240,
                    builder: (_) => LiveDrawing(
                        controller: controller,
                        id: id,
                        builder: (_, d) => UiPanelBody(
                            title: 'Line style',
                            child: StrokeFields(
                                style: d.style,
                                onStart: controller.beginDrag,
                                onChanged: (s) => style((_) => s),
                                onEnd: controller.endDrag)))),
              ),
            ),
          UiButton(
              label: d.locked ? 'Unlock' : 'Lock',
              icon: d.locked ? UiIcons.lock : UiIcons.unlock,
              selected: d.locked,
              onTap: () => _update((d) => d.copyWith(locked: !d.locked))),
          UiButton(
              label: 'Settings',
              icon: UiIcons.gear,
              onTap: () => showDrawingSettings(context,
                  controller: controller,
                  id: id,
                  timeZoneOffset: timeZoneOffset)),
          Builder(
            builder: (context) => UiButton(
                label: 'More',
                icon: UiIcons.more,
                onTap: () => _more(context, id)),
          ),
          UiButton(
              label: 'Delete',
              icon: UiIcons.trash,
              onTap: d.locked || controller.lockAll
                  ? null
                  : () => controller.removeDrawing(id)),
        ]),
      ),
    );
  }

  void _update(Drawing Function(Drawing) change) {
    final d = _selected;
    if (d != null) controller.updateDrawing(change(d));
  }

  void _more(BuildContext context, String id) => showUiPanel<void>(
        context,
        anchor: globalRect(context),
        width: 200,
        builder: (_) => LiveDrawing(
          controller: controller,
          id: id,
          builder: (_, __) => UiMenu(items: [
            UiMenuItem('Bring to front',
                icon: UiIcons.front, onTap: () => controller.bringToFront(id)),
            UiMenuItem('Send to back',
                icon: UiIcons.back, onTap: () => controller.sendToBack(id)),
            UiMenuItem('Hide', icon: UiIcons.eyeOff, onTap: () {
              _update((d) => d.copyWith(hidden: true));
              controller.select(null);
            }),
          ]),
        ),
      );
}

/// Width and dash of a line. [onStart] and [onEnd] wrap each change.
class StrokeFields extends StatelessWidget {
  const StrokeFields(
      {super.key,
      required this.style,
      this.onStart,
      required this.onChanged,
      this.onEnd});

  final DrawingStyle style;
  final VoidCallback? onStart;
  final ValueChanged<DrawingStyle> onChanged;
  final VoidCallback? onEnd;

  static const _names = {
    LineDash.solid: 'Solid',
    LineDash.dashed: 'Dashed',
    LineDash.dotted: 'Dotted',
  };

  @override
  Widget build(BuildContext context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
                '${tr(context, 'Line width')}  '
                '${style.lineWidth.toStringAsFixed(1)}',
                style: TextStyle(color: UiColors.of(context).faint)),
            UiSlider(
              label: 'Line width',
              value: style.lineWidth,
              min: 0.5,
              max: 20,
              onStart: onStart,
              // Half pixels are fine enough.
              onChanged: (v) =>
                  onChanged(style.copyWith(lineWidth: (v * 2).round() / 2)),
              onEnd: onEnd,
            ),
            Wrap(children: [
              for (final MapEntry(key: dash, value: name) in _names.entries)
                UiButton(
                    label: name,
                    showLabel: true,
                    selected: style.dash == dash,
                    onTap: () {
                      onStart?.call();
                      onChanged(style.copyWith(dash: dash));
                      onEnd?.call();
                    }),
            ]),
          ]);
}
