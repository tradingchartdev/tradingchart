import 'dart:convert';

final _dart = RegExp(
  r"(?<comment>//.*)"
  r"|(?<string>'''[\s\S]*?'''|'(?:\\.|[^'\\\n])*')"
  r'|(?<annotation>@\w+)'
  r'|(?<number>\b(?:0x[0-9A-Fa-f]+|\d[\d_]*(?:\.\d+)?)\b)'
  r'|(?<word>\b[A-Za-z_$][\w$]*)',
);
const _keywords = {
  ...{'abstract', 'as', 'async', 'await', 'break', 'case', 'class', 'const'},
  ...{'continue', 'default', 'else', 'enum', 'extends', 'factory', 'false'},
  ...{'final', 'for', 'get', 'if', 'implements', 'import', 'in', 'is', 'late'},
  ...{'new', 'null', 'required', 'return', 'set', 'static', 'super', 'switch'},
  ...{'this', 'throw', 'true', 'try', 'typedef', 'var', 'void', 'when'},
  ...{'while', 'with', 'yield'},
};
const _types = {'int', 'double', 'num', 'bool', 'dynamic'};
final _shell = RegExp(r'(?<comment>#.*)|(?<string>"[^"\n]*")');
final _json = RegExp(
  r'(?<comment>#.*)|(?<string>"[^"\n]*")|(?<number>-?\b\d[\d.]*\b)'
  r'|(?<annotation>^[ -]*[\w]+(?=:))',
  multiLine: true,
);

/// [code] as HTML with coloured words. [link] gives the page about a type.
String highlight(
  String code,
  String language, [
  String? Function(String name)? link,
]) {
  final pattern = switch (language) {
    'dart' => _dart,
    'yaml' || 'json' => _json,
    _ => _shell,
  };
  const escape = HtmlEscape(HtmlEscapeMode.element);
  final out = StringBuffer();
  var end = 0;
  for (final m in pattern.allMatches(code)) {
    out.write(escape.convert(code.substring(end, m.start)));
    end = m.end;
    final text = m[0]!, html = escape.convert(text);
    var kind = m.groupNames.firstWhere((n) => m.namedGroup(n) != null);
    if (kind == 'word') {
      if (_keywords.contains(text)) {
        kind = 'keyword';
      } else if (_types.contains(text) || RegExp('^_*[A-Z]').hasMatch(text)) {
        kind = 'type';
        if (link?.call(text) case final to?) {
          out.write('<a class="type" href="$to">$html</a>');
          continue;
        }
      } else if (m.end < code.length && code[m.end] == '(') {
        kind = 'call';
      } else {
        out.write(html);
        continue;
      }
    }
    out.write('<span class="$kind">$html</span>');
  }
  out.write(escape.convert(code.substring(end)));
  return out.toString();
}
