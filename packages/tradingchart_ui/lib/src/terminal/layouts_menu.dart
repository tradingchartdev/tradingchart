import 'package:flutter/widgets.dart';

import '../basics.dart';
import '../icons.dart';
import '../panel.dart';
import '../ui_theme.dart';
import '../wheel.dart';
import 'state.dart';

/// The name of the open layout; a press asks for the menu of layouts. A row in
/// the menu of the bottom bar.
class LayoutsButton extends StatelessWidget {
  const LayoutsButton({super.key, required this.name, required this.onTap});

  final String name;

  /// Gets where the button is.
  final ValueChanged<Rect> onTap;

  @override
  Widget build(BuildContext context) => Builder(builder: (context) {
        final c = UiColors.of(context);
        if (AtBottom.of(context)) {
          return UiRow(
              label: 'Saved layouts',
              leading: UiIcon(UiIcons.list, color: c.text),
              onTap: () {
                final at = uiRectOf(context);
                Navigator.pop(context);
                onTap(at);
              });
        }
        return UiButton(
          label: 'Saved layouts',
          onTap: () => onTap(uiRectOf(context)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              // A tablet has no room for it.
              if (MediaQuery.sizeOf(context).width >= 1000) ...[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child:
                      Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(width: 4),
              ],
              UiIcon(UiIcons.down, size: 14, color: c.text),
            ]),
          ),
        );
      });
}

/// What the user can do with layouts.
typedef LayoutActions = ({
  VoidCallback onCopy,
  VoidCallback onRename,
  VoidCallback onNew,
  ValueChanged<SavedLayout> onOpen,

  /// Null: the open one.
  ValueChanged<SavedLayout?> onDelete,
});

/// [open] is the open layout, [others] are the rest, last used first. [about]
/// says what a layout shows.
void showLayoutsMenu(BuildContext context,
        {required Rect anchor,
        required SavedLayout open,
        required List<SavedLayout> others,
        required String Function(SavedLayout) about,
        required LayoutActions actions}) =>
    showUiPanel<void>(context, anchor: anchor, width: 260, builder: (panel) {
      final c = UiColors.of(panel);
      Widget row(String label, UiIconData icon, VoidCallback? onTap) => UiRow(
          label: label,
          leading: UiIcon(icon, color: c.text),
          onTap: onTap == null
              ? null
              : () {
                  Navigator.pop(panel);
                  onTap();
                });
      final line = Container(
          height: 1,
          margin: const EdgeInsets.symmetric(vertical: 4),
          color: c.border);
      return SingleChildScrollView(
        padding: EdgeInsets.only(
            top: 4,
            bottom: 4 +
                (uiIsPhone(panel) ? MediaQuery.paddingOf(panel).bottom : 0)),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              row('Make a copy', UiIcons.front, actions.onCopy),
              row('Rename', UiIcons.pencil, actions.onRename),
              row('Delete', UiIcons.trash,
                  others.isEmpty ? null : () => actions.onDelete(null)),
              line,
              row('New layout', UiIcons.plus, actions.onNew),
              line,
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
                child: Text(uiTr(panel, 'Recently used'),
                    style: TextStyle(fontSize: 11, color: c.faint)),
              ),
              _LayoutRow(open, about: about, open: true, onTap: () {
                Navigator.pop(panel);
              }),
              for (final l in others.take(4))
                _LayoutRow(l, about: about, onTap: () {
                  Navigator.pop(panel);
                  actions.onOpen(l);
                }),
              line,
              row(
                  'Open layout',
                  UiIcons.search,
                  () => showUiPanel<void>(context,
                      width: 360,
                      builder: (_) => _AllLayouts(open, others,
                          about: about, actions: actions))),
            ]),
      );
    });

class _LayoutRow extends StatelessWidget {
  const _LayoutRow(this.layout,
      {required this.about,
      this.open = false,
      required this.onTap,
      this.onDelete});

  final SavedLayout layout;
  final String Function(SavedLayout) about;
  final bool open;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final text = about(layout);
    return UiRow(
        label: text.isEmpty ? layout.name : '${layout.name}\n$text',
        translated: true,
        checked: open,
        onTap: onTap,
        trailing: [
          if (onDelete != null)
            UiButton(
                label: 'Delete ${layout.name}',
                icon: UiIcons.trash,
                onTap: onDelete)
        ]);
  }
}

/// All layouts, with a search.
class _AllLayouts extends StatefulWidget {
  const _AllLayouts(this.open, this.others,
      {required this.about, required this.actions});

  final SavedLayout open;
  final List<SavedLayout> others;
  final String Function(SavedLayout) about;
  final LayoutActions actions;

  @override
  State<_AllLayouts> createState() => _AllLayoutsState();
}

class _AllLayoutsState extends State<_AllLayouts> {
  String _typed = '';

  @override
  Widget build(BuildContext context) {
    final typed = _typed.trim().toLowerCase();
    final found = [
      for (final l in [widget.open, ...widget.others])
        if ('${l.name} ${widget.about(l)}'.toLowerCase().contains(typed)) l
    ];
    return UiPanelBody(
      title: 'Open layout',
      header: UiTextField(
          label: 'Search',
          hint: 'Search',
          autofocus: !uiIsTouch,
          onChanged: (s) => setState(() => _typed = s)),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final l in found)
              _LayoutRow(l, about: widget.about, open: l == widget.open,
                  onTap: () {
                Navigator.pop(context);
                if (l != widget.open) widget.actions.onOpen(l);
              },
                  onDelete: widget.others.isEmpty
                      ? null
                      : () {
                          Navigator.pop(context);
                          widget.actions.onDelete(l == widget.open ? null : l);
                        }),
            if (found.isEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(uiTr(context, 'Nothing found')),
              ),
          ]),
    );
  }
}
