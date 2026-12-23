import 'package:flutter/widgets.dart';

import '../basics.dart';
import '../panel.dart';
import '../ui_theme.dart';

/// Asks for a name that is not one of [taken].
void askName(BuildContext context, String title, String initial,
        ValueChanged<String> onDone, {Set<String> taken = const {}}) =>
    showUiPanel<void>(context,
        builder: (_) => _NamePanel(
            title: title, initial: initial, taken: taken, onDone: onDone));

/// Asks whether to delete what is called [name].
void askDelete(BuildContext context, String title, String name,
        VoidCallback onDelete) =>
    showUiPanel<void>(context,
        builder: (context) => UiPanelBody(
              title: title,
              actions: [
                UiButton(
                    label: 'Cancel',
                    showLabel: true,
                    onTap: () => Navigator.pop(context)),
                UiButton(
                    label: 'Delete',
                    showLabel: true,
                    primary: true,
                    onTap: () {
                      Navigator.pop(context);
                      onDelete();
                    }),
              ],
              child: Text(name),
            ));

/// Asks for a name that is not empty and not [taken].
class _NamePanel extends StatefulWidget {
  const _NamePanel(
      {required this.title,
      required this.initial,
      required this.taken,
      required this.onDone});

  final String title;
  final String initial;
  final Set<String> taken;
  final ValueChanged<String> onDone;

  @override
  State<_NamePanel> createState() => _NamePanelState();
}

class _NamePanelState extends State<_NamePanel> {
  late String _name = widget.initial;

  bool get _taken => widget.taken.contains(_name.trim());
  bool get _ok => _name.trim().isNotEmpty && !_taken;

  void _done() {
    if (!_ok) return;
    Navigator.pop(context);
    widget.onDone(_name.trim());
  }

  @override
  Widget build(BuildContext context) => UiPanelBody(
        title: widget.title,
        actions: [
          UiButton(
              label: 'Cancel',
              showLabel: true,
              onTap: () => Navigator.pop(context)),
          UiButton(
              label: 'OK',
              showLabel: true,
              primary: true,
              onTap: _ok ? _done : null),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            UiTextField(
                label: 'Name',
                hint: 'Name',
                initial: widget.initial,
                autofocus: true,
                selectAll: true,
                onChanged: (s) => setState(() => _name = s),
                onSubmitted: (_) => _done()),
            if (_taken)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(uiTr(context, 'This name is taken'),
                    style: TextStyle(
                        color: Color(UiColors.of(context).theme.downColor))),
              ),
          ],
        ),
      );
}
