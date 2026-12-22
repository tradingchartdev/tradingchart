/// Reads [key] as a [T] or throws [FormatException].
T readField<T>(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v is! T) {
    throw FormatException('"$key" must be a $T, got ${v.runtimeType}');
  }
  return v;
}

int readInt(Map<String, Object?> json, String key) => readField<int>(json, key);

double readNum(Map<String, Object?> json, String key) =>
    readField<num>(json, key).toDouble();

/// Reads [key] as the name of one of [values].
E readEnum<E extends Enum>(
    Map<String, Object?> json, String key, List<E> values) {
  final name = readField<String>(json, key);
  return values.firstWhere((e) => e.name == name,
      orElse: () => throw FormatException('unknown $key "$name"'));
}

/// Reads [key] as an int, or null when absent or null.
int? readOptInt(Map<String, Object?> json, String key) =>
    json[key] == null ? null : readInt(json, key);

/// Reads [key] as a number, or null when absent or null.
double? readOptNum(Map<String, Object?> json, String key) =>
    json[key] == null ? null : readNum(json, key);
