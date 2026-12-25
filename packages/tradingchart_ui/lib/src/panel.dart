import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'basics.dart';
import 'icons.dart';
import 'ui_theme.dart';

/// Opens [builder] over the screen. Wide screens: under [anchor] (next to it
/// with [beside]), or centred without one. Phones: a sheet at the bottom,
/// above the keyboard, or the whole screen with [fullOnPhone]. The barrier,
/// Esc and the back button close it with null.
Future<T?> showUiPanel<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  Rect? anchor,
  bool beside = false,
  double width = 280,
  bool fullOnPhone = false,
}) {
  final themed = UiTheme.carrier(context);
  final closeLabel = uiTr(context, 'Close');
  final dim = uiIsPhone(context) || anchor == null;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: closeLabel,
    barrierColor: dim ? const Color(0x66000000) : const Color(0x00000000),
    transitionDuration: const Duration(milliseconds: 120),
    transitionBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (_, __, ___) =>
        themed(_Registered(child: Builder(builder: (context) {
      final c = UiColors.of(context);
      final phone = uiIsPhone(context);
      final full = phone && fullOnPhone;
      final media = MediaQuery.of(context);
      final insets = EdgeInsets.fromLTRB(
          media.padding.left,
          media.padding.top,
          media.padding.right,
          math.max(media.padding.bottom, media.viewInsets.bottom));
      final body = Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            color: c.panel,
            border: full ? null : Border.all(color: c.border),
            borderRadius: full
                ? null
                : phone
                    ? const BorderRadius.vertical(top: Radius.circular(12))
                    : BorderRadius.circular(8)),
        child: Builder(builder: builder),
      );
      if (phone) {
        final room = media.size.height - insets.vertical;
        return Padding(
          padding:
              EdgeInsets.only(top: insets.top, bottom: media.viewInsets.bottom),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: full ? double.infinity : 0,
                  maxHeight: full ? double.infinity : room * 0.9),
              child: body,
            ),
          ),
        );
      }
      final box = SizedBox(width: width, child: body);
      if (anchor == null) {
        return Padding(
            padding: insets +
                EdgeInsets.all(
                    media.size.height - insets.vertical < _short ? 4 : 16),
            child: Center(child: box));
      }
      return CustomSingleChildLayout(
          delegate: AnchoredLayout(anchor, beside: beside, insets: insets),
          child: box);
    }))),
  );
}

/// Below this height, such as on a phone on its side with the keyboard open,
/// a panel saves room for its content.
const _short = 280.0;

/// Tells the [UiPanels] around it about its panel.
class _Registered extends StatefulWidget {
  const _Registered({required this.child});

  final Widget child;

  @override
  State<_Registered> createState() => _RegisteredState();
}

class _RegisteredState extends State<_Registered> {
  UiPanels? _panels;

  void _close() => closeUiPanel(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _panels?.remove(_close);
    _panels = UiTheme.panelsOf(context)?..add(_close);
  }

  @override
  void dispose() {
    _panels?.remove(_close);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Closes the panel [context] is in, also when another one is on top of it.
void closeUiPanel(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route != null && route.isActive) Navigator.of(context).removeRoute(route);
}

/// Closes the panel it is in once [gone] is true after [listenable] fires:
/// what the panel is about does not exist any more.
class UiCloseWhen extends StatefulWidget {
  const UiCloseWhen(
      {super.key,
      required this.listenable,
      required this.gone,
      required this.child});

  final Listenable listenable;
  final bool Function() gone;
  final Widget child;

  @override
  State<UiCloseWhen> createState() => _UiCloseWhenState();
}

class _UiCloseWhenState extends State<UiCloseWhen> {
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_changed);
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (_closed || !widget.gone()) return;
    _closed = true;
    closeUiPanel(context);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The inside of a panel: a title with a close button, a scrolling [child]
/// and a row of [actions].
class UiPanelBody extends StatelessWidget {
  const UiPanelBody({
    super.key,
    required this.title,
    required this.child,
    this.header,
    this.titleActions = const [],
    this.actions = const [],
    this.scrolls = true,
  });

  /// English, or a name that is not translated.
  final String title;

  /// Stays under the title while [child] scrolls.
  final Widget? header;
  final Widget child;

  /// Next to the close button.
  final List<Widget> titleActions;
  final List<Widget> actions;

  /// False when [child] scrolls by itself.
  final bool scrolls;

  @override
  Widget build(BuildContext context) {
    final bottom =
        uiIsPhone(context) && MediaQuery.viewInsetsOf(context).bottom == 0
            ? MediaQuery.paddingOf(context).bottom
            : 0.0;
    const side = EdgeInsets.symmetric(horizontal: 12);
    return LayoutBuilder(builder: (context, box) {
      final short = box.maxHeight < _short;
      // With little room the header scrolls along, if the child does not
      // scroll by itself, and the actions take the close button's place.
      final head = header == null
          ? null
          : Padding(
              key: const ValueKey('header'), padding: side, child: header);
      final scrollHead = short && scrolls;
      return Padding(
        padding: EdgeInsets.only(
            top: short ? 2 : 6, bottom: (short ? 2 : 8) + bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.only(left: 12, right: 6),
            child: Row(children: [
              Expanded(
                child: Text(uiTr(context, title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600)),
              ),
              ...titleActions,
              if (short && actions.isNotEmpty)
                ...actions
              else
                UiButton(
                    label: 'Close',
                    icon: UiIcons.close,
                    onTap: () => Navigator.pop(context)),
            ]),
          ),
          if (head != null && !scrollHead) head,
          // The keys keep a field's focus when the keyboard takes the room.
          Flexible(
            key: const ValueKey('body'),
            child: scrolls
                ? SingleChildScrollView(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                        if (head != null && scrollHead) head,
                        Padding(
                            key: const ValueKey('child'),
                            padding: side +
                                EdgeInsets.symmetric(vertical: short ? 2 : 8),
                            child: child),
                      ]))
                : child,
          ),
          if (actions.isNotEmpty && !short)
            Padding(
              padding: side + const EdgeInsets.only(top: 6),
              child: Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(spacing: 8, children: actions)),
            ),
        ]),
      );
    });
  }
}

/// One row of a menu.
final class UiMenuItem {
  const UiMenuItem(this.label,
      {this.icon,
      this.leading,
      this.checked,
      this.translated = false,
      this.opens = false,
      this.section = false,
      required this.onTap});

  final String label;

  /// [label] is a name of the app's: do not translate it.
  final bool translated;
  final UiIconData? icon;

  /// Shown in place of [icon].
  final Widget? leading;

  /// Shows a tick when true.
  final bool? checked;

  /// Shows an arrow: [onTap] opens another menu.
  final bool opens;

  /// Starts a new part of the menu, with a line above it.
  final bool section;

  /// Null: disabled.
  final VoidCallback? onTap;
}

/// The line between two parts of a menu.
class UiMenuLine extends StatelessWidget {
  const UiMenuLine({super.key});

  @override
  Widget build(BuildContext context) => Container(
      height: 1,
      margin: const EdgeInsets.symmetric(vertical: 4),
      color: UiColors.of(context).border);
}

/// Opens a menu under [context]'s widget, or at [anchor]. A long one needs a
/// [title], see [UiMenu.title].
Future<void> showUiMenu(BuildContext context,
        {required List<UiMenuItem> items,
        String? title,
        Rect? anchor,
        bool beside = false,
        double width = 220}) =>
    showUiPanel<void>(context,
        anchor: anchor ?? uiRectOf(context),
        beside: beside,
        width: width,
        builder: (_) => UiMenu(title: title, items: items));

class UiMenu extends StatelessWidget {
  const UiMenu(
      {super.key, this.title, required this.items, this.more = const []});

  /// On phones: shown above the menu with a close button, and the menu takes
  /// half of the screen at most, so a long one leaves room to tap beside it.
  final String? title;

  final List<UiMenuItem> items;

  /// The app's own, under [items].
  final List<Widget> more;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    if (title == null || !uiIsPhone(context)) return _list(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
          maxHeight: math.max(320, MediaQuery.sizeOf(context).height / 2)),
      child: UiPanelBody(
        title: title,
        scrolls: false,
        // The body keeps clear of the edge of the screen.
        child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: Builder(builder: _list)),
      ),
    );
  }

  Widget _list(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.only(
            top: 4,
            bottom: 4 +
                (uiIsPhone(context)
                    ? MediaQuery.paddingOf(context).bottom
                    : 0)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final i in items) ...[
            if (i.section) const UiMenuLine(),
            UiRow(
              label: i.label,
              translated: i.translated,
              leading: i.leading ??
                  (i.icon == null
                      ? null
                      : UiIcon(i.icon!, color: UiColors.of(context).text)),
              checked: i.checked,
              opens: i.opens,
              onTap: i.onTap == null
                  ? null
                  : () {
                      Navigator.pop(context);
                      i.onTap!();
                    },
            ),
          ],
          if (more.isNotEmpty)
            SizedBox(width: double.infinity, child: Wrap(children: more)),
        ]),
      );
}

/// A full-width row to press: menu rows, list rows.
class UiRow extends StatelessWidget {
  const UiRow({
    super.key,
    required this.label,
    this.translated = false,
    this.badge,
    this.leading,
    this.trailing = const [],
    this.checked,
    this.opens = false,
    required this.onTap,
  });

  final String label;

  /// [label] is a name of the user's or the app's: do not translate it.
  final bool translated;

  /// A short mark after [label], such as NEW.
  final String? badge;
  final Widget? leading;
  final List<Widget> trailing;
  final bool? checked;

  /// As in [UiMenuItem.opens].
  final bool opens;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = UiColors.of(context);
    final text = translated ? label : uiTr(context, label);
    return Row(children: [
      Expanded(
        child: Semantics(
          button: true,
          enabled: onTap != null,
          checked: checked,
          label: badge == null ? text : '$text, $badge',
          onTap: onTap,
          excludeSemantics: true,
          child: Opacity(
            opacity: onTap == null ? 0.4 : 1,
            child: UiPressable(
              onTap: onTap,
              builder: (_, active) => Container(
                color: active ? c.hover : null,
                constraints:
                    BoxConstraints(minHeight: uiIsPhone(context) ? 46 : 34),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Row(children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 10)],
                  Expanded(
                    child: Row(children: [
                      Flexible(
                          child: Text(text,
                              maxLines: 2, overflow: TextOverflow.ellipsis)),
                      if (badge case final mark?)
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                              color: c.accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(4)),
                          child: Text(mark,
                              style: TextStyle(
                                  color: c.accent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600)),
                        ),
                    ]),
                  ),
                  if (checked ?? false) UiIcon(UiIcons.check, color: c.accent),
                  if (opens) UiIcon(UiIcons.right, size: 14, color: c.faint),
                ]),
              ),
            ),
          ),
        ),
      ),
      ...trailing,
    ]);
  }
}
