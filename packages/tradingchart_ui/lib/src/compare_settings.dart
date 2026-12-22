import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'basics.dart';
import 'color_picker.dart';
import 'fields.dart';
import 'panel.dart';

/// Opens the settings of compared symbol [id], with buttons to hide and to
/// remove it. Changes show at once.
Future<void> showCompareSettings(BuildContext context,
    {required TradingChartController controller, required String id}) async {
  ComparedSeries? find() =>
      controller.comparison.series.where((s) => s.id == id).firstOrNull;
  bool gone() => find() == null;
  if (gone()) return;
  Widget whileThere(Widget child) =>
      UiCloseWhen(listenable: controller, gone: gone, child: child);
  await showUiPanel<void>(context,
      width: 320,
      builder: (_) => whileThere(StatefulBuilder(builder: (context, set) {
            final s = find();
            if (s == null) return const SizedBox();
            void change({int? color, double? width}) => set(() => controller
                .changeCompared(find()!.copyWith(color: color, width: width)));
            return UiPanelBody(
              title: s.name,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                UiField('Colour',
                    child: UiColorButton(
                        label: 'Colour',
                        color: s.color,
                        wrap: whileThere,
                        onChanged: (v) => change(color: v))),
                UiNumberField(
                    label: 'Line width',
                    value: s.width,
                    min: 1,
                    max: 4,
                    onChanged: (v) => change(width: v)),
                // Not the panel's actions: with little room these take the place
                // of its close button.
                Align(
                    alignment: Alignment.centerRight,
                    child: Wrap(spacing: 8, children: [
                      UiButton(
                          label: s.hidden ? 'Show' : 'Hide',
                          showLabel: true,
                          onTap: () => set(() => controller.changeCompared(
                              find()!.copyWith(hidden: !s.hidden)))),
                      UiButton(
                          label: 'Remove',
                          showLabel: true,
                          onTap: () => controller.removeCompared(id)),
                    ])),
              ]),
            );
          })));
}
