import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'prefs.dart';

/// The open panels of a screen, to close them together: when the chart they
/// are about is replaced or removed.
final class UiPanels {
  final _open = <VoidCallback>{};

  void add(VoidCallback close) => _open.add(close);
  void remove(VoidCallback close) => _open.remove(close);

  /// Closes them after this frame, so it can be called while building.
  void closeAll() => WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final close in [..._open]) {
          close();
        }
      });
}

/// Gives the controls below it their colours, taken from the chart's theme,
/// and the translation of their texts.
class UiTheme extends StatelessWidget {
  const UiTheme(
      {super.key,
      required this.chart,
      this.translate,
      this.panels,
      this.fontFamily,
      this.ownColors,
      this.prefs,
      required this.child});

  final ChartTheme chart;

  /// Turns this package's English labels into the app's language. Numbers
  /// come as `{n}`, such as "Hide level {n}".
  final String Function(String english)? translate;

  /// Gets every panel that is opened from below this widget.
  final UiPanels? panels;

  /// The font of all texts, one that the app has in its pubspec. Default: the
  /// platform's.
  final String? fontFamily;

  /// The colours the user added in the colour picker. Default: kept until the
  /// app closes.
  final ValueNotifier<List<int>>? ownColors;

  /// Where the looks and templates of indicators are. Default: kept until the
  /// app closes.
  final ValueNotifier<ChartUiPrefs>? prefs;
  final Widget child;

  static _UiScope _scope(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_UiScope>() ??
      (throw FlutterError('No UiTheme above this widget'));

  static final _sessionColors = ValueNotifier<List<int>>(const []);

  static ValueNotifier<List<int>> ownColorsOf(BuildContext context) =>
      _scope(context).ownColors ?? _sessionColors;

  static final _sessionPrefs = ValueNotifier(const ChartUiPrefs());

  static ValueNotifier<ChartUiPrefs> prefsOf(BuildContext context) =>
      _scope(context).prefs ?? _sessionPrefs;

  static UiPanels? panelsOf(BuildContext context) => _scope(context).panels;

  /// Wraps a widget in the theme of [context], for overlays and routes.
  static Widget Function(Widget child) carrier(BuildContext context) {
    final s = _scope(context);
    return (child) => UiTheme(
        chart: s.chart,
        translate: s.translate,
        panels: s.panels,
        fontFamily: s.fontFamily,
        ownColors: s.ownColors,
        prefs: s.prefs,
        child: child);
  }

  @override
  Widget build(BuildContext context) => _UiScope(
        chart: chart,
        translate: translate,
        panels: panels,
        fontFamily: fontFamily,
        ownColors: ownColors,
        prefs: prefs,
        child: DefaultTextStyle(
          style: TextStyle(
              inherit: false,
              color: UiColors(chart).text,
              fontFamily: fontFamily,
              fontSize: 13,
              textBaseline: TextBaseline.alphabetic),
          child: child,
        ),
      );
}

class _UiScope extends InheritedWidget {
  const _UiScope(
      {required this.chart,
      required this.translate,
      required this.panels,
      required this.fontFamily,
      required this.ownColors,
      required this.prefs,
      required super.child});

  final ChartTheme chart;
  final String Function(String)? translate;
  final UiPanels? panels;
  final String? fontFamily;
  final ValueNotifier<List<int>>? ownColors;
  final ValueNotifier<ChartUiPrefs>? prefs;

  @override
  bool updateShouldNotify(_UiScope old) =>
      old.chart != chart ||
      old.translate != translate ||
      old.panels != panels ||
      old.fontFamily != fontFamily ||
      old.ownColors != ownColors ||
      old.prefs != prefs;
}

/// [english] in the app's language. A number in it reaches the translation
/// as `{n}`: "Hide level 3" as "Hide level {n}".
String uiTr(BuildContext context, String english) {
  final translate = UiTheme._scope(context).translate;
  if (translate == null) return english;
  final n = RegExp(r'\d+').firstMatch(english)?[0];
  return n == null
      ? translate(english)
      : translate(english.replaceFirst(n, '{n}')).replaceFirst('{n}', n);
}

/// A phone or tablet, in its browser too: its keyboard is on the screen.
bool get uiIsTouch =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// Whether [theme] has a dark background.
bool isDarkLook(ChartTheme theme) =>
    UiColors(theme).background.computeLuminance() < 0.5;

/// Whether the screen is narrower than 600 px.
bool uiIsPhone(BuildContext context) => MediaQuery.sizeOf(context).width < 600;

/// The controls' colours, from a [ChartTheme].
extension type UiColors(ChartTheme theme) {
  factory UiColors.of(BuildContext context) =>
      UiColors(UiTheme._scope(context).chart);

  Color get background => Color(theme.background);
  Color get text => Color(theme.text);
  Color get faint => text.withValues(alpha: 0.6);
  Color get accent => Color(theme.lineColor);
  Color get border => _mix(0.16);
  Color get hover => _mix(0.1);

  /// Menus and dialogs: a little lighter or darker than the chart.
  Color get panel => _mix(0.04);

  /// Text on [accent].
  Color get onAccent => accent.computeLuminance() > 0.4
      ? const Color(0xFF000000)
      : const Color(0xFFFFFFFF);

  Color _mix(double t) => Color.lerp(background, text, t)!;
}
