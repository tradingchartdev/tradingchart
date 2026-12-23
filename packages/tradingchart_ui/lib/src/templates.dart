import 'package:flutter/widgets.dart';

import 'basics.dart';
import 'icons.dart';
import 'panel.dart';
import 'prefs.dart';
import 'terminal/ask.dart';
import 'ui_theme.dart';

/// Opens the templates of one `type` at [anchor], with a row to save
/// [settings] as one. [all] and [keep] read and write those of every type;
/// [live] closes the panel when what it is about is gone.
void showTemplates(BuildContext context,
    {required Rect anchor,
    required List<SettingsTemplate> Function() all,
    required void Function(List<SettingsTemplate> next) keep,
    required Map<String, Object?> Function() settings,
    required void Function(Map<String, Object?> settings) onLoad,
    required Widget Function(Widget child) live}) {
  final type = settings()['type'];
  bool mine(SettingsTemplate t) => t.settings['type'] == type;
  showUiPanel<void>(context, anchor: anchor, width: 240, builder: (panel) {
    final c = UiColors.of(panel);
    return live(SingleChildScrollView(
      padding: EdgeInsets.only(
          top: 4,
          bottom:
              4 + (uiIsPhone(panel) ? MediaQuery.paddingOf(panel).bottom : 0)),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            UiRow(
                label: 'Save as template',
                leading: UiIcon(UiIcons.plus, color: c.text),
                onTap: () {
                  Navigator.pop(panel);
                  final now = settings();
                  askName(context, 'Save as template', '',
                      (name) => keep([...all(), (name: name, settings: now)]),
                      taken: {for (final t in all().where(mine)) t.name});
                }),
            if (all().any(mine)) const UiMenuLine(),
            for (final t in all().where(mine))
              UiRow(
                  label: t.name,
                  translated: true,
                  onTap: () {
                    Navigator.pop(panel);
                    onLoad(t.settings);
                  },
                  trailing: [
                    UiButton(
                        label: 'Delete ${t.name}',
                        icon: UiIcons.trash,
                        onTap: () {
                          Navigator.pop(panel);
                          askDelete(context, 'Delete template', t.name,
                              () => keep([...all().where((o) => o != t)]));
                        })
                  ]),
          ]),
    ));
  });
}
