import 'package:tradingchart_widget/tradingchart_widget.dart';

/// What the user set up on the screen itself. The app saves it as JSON.
/// Immutable.
final class ChartUiPrefs {
  const ChartUiPrefs({
    this.favoriteTools = const [],
    this.favoriteIndicators = const [],
    this.lastTools = const {},
    this.leftOpen = true,
    this.leftWidth,
    this.ownColors = const [],
  });

  /// Missing keys take the defaults. Throws [FormatException] for another
  /// version and for wrong types.
  factory ChartUiPrefs.fromJson(Object? json) {
    if (json is! Map<String, Object?> || json['version'] != version) {
      throw const FormatException('not version $version ui prefs');
    }
    List<String> strings(String key) => [
          if (json[key] != null)
            for (final e in readField<List<Object?>>(json, key))
              e is String ? e : throw FormatException('"$key" holds strings')
        ];
    return ChartUiPrefs(
      favoriteTools: strings('favoriteTools'),
      favoriteIndicators: strings('favoriteIndicators'),
      lastTools: {
        if (json['lastTools'] != null)
          for (final MapEntry(:key, :value)
              in readField<Map<String, Object?>>(json, 'lastTools').entries)
            key: value is String
                ? value
                : throw const FormatException('"lastTools" holds strings')
      },
      leftOpen:
          json['leftOpen'] == null ? true : readField<bool>(json, 'leftOpen'),
      leftWidth: json['leftWidth'] == null ? null : readNum(json, 'leftWidth'),
      ownColors: [
        if (json['ownColors'] != null)
          for (final e in readField<List<Object?>>(json, 'ownColors'))
            e is int
                ? e
                : throw const FormatException('"ownColors" holds colours')
      ],
    );
  }

  static const version = 1;

  /// Tool types, in the order they were starred.
  final List<String> favoriteTools;

  /// Indicator picker ids, in the order they were starred.
  final List<String> favoriteIndicators;

  /// The tool each family's button starts, by family name.
  final Map<String, String> lastTools;

  /// Whether the left panel is open on wide screens.
  final bool leftOpen;

  /// Its width there, once the user has dragged its edge. Null: the app's.
  final double? leftWidth;

  /// Colours the user added in the colour picker (ARGB), oldest first.
  final List<int> ownColors;

  ChartUiPrefs copyWith({
    List<String>? favoriteTools,
    List<String>? favoriteIndicators,
    Map<String, String>? lastTools,
    bool? leftOpen,
    double? leftWidth,
    List<int>? ownColors,
  }) =>
      ChartUiPrefs(
        favoriteTools: favoriteTools ?? this.favoriteTools,
        favoriteIndicators: favoriteIndicators ?? this.favoriteIndicators,
        lastTools: lastTools ?? this.lastTools,
        leftOpen: leftOpen ?? this.leftOpen,
        leftWidth: leftWidth ?? this.leftWidth,
        ownColors: ownColors ?? this.ownColors,
      );

  Map<String, Object?> toJson() => {
        'version': version,
        'favoriteTools': favoriteTools,
        'favoriteIndicators': favoriteIndicators,
        'lastTools': lastTools,
        'leftOpen': leftOpen,
        if (leftWidth != null) 'leftWidth': leftWidth,
        if (ownColors.isNotEmpty) 'ownColors': ownColors,
      };
}

/// [list] with [item] removed if it was there, else added at the end.
List<String> toggled(List<String> list, String item) => list.contains(item)
    ? [
        for (final e in list)
          if (e != item) e
      ]
    : [...list, item];
