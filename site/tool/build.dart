// Builds the site from content/*.md into build/site:
//   dart run tool/build.dart
// Needs build/lists.json (flutter test) and build/shots (tool/shots.mjs).
// Stops with a message at a wrong link, API name, picture or repeated title.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:markdown/markdown.dart' as md;
import 'package:yaml/yaml.dart';

import 'highlight.dart';

const origin = 'https://flutter.tradingchart.dev';
const repo = 'https://github.com/tradingchartdev/tradingchart';
const packages = ['core', 'widget', 'indicators', 'ui'];
const out = 'build/site';

final problems = <String>[];

typedef Section = ({String title, List<Page> pages});

/// One Markdown file. [path] is its address: `/`, `/guides/themes`.
class Page {
  Page(this.path, this.title, this.description, this.body, this.head);
  final String path, title, description, body;
  final YamlMap head;

  /// In the menu.
  String get short => head['menu'] as String? ?? title;
  String? get picture => head['picture'] as String?;
  final anchors = <String>{};
  final links = <String>{};
}

void main() async {
  final lists =
      jsonDecode(File('build/lists.json').readAsStringSync())
          as Map<String, dynamic>;
  final api = await Api.load();
  final menu =
      loadYaml(File('content/menu.yaml').readAsStringSync()) as YamlMap;
  final sections = <Section>[
    for (final s in menu['sections'] as YamlList)
      (
        title: s['title'] as String,
        pages: [for (final p in s['pages'] as YamlList) readPage(p as String)],
      ),
  ];
  final pages = [for (final s in sections) ...s.pages];
  checkContent(pages);

  final dir = Directory(out);
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  dir.createSync(recursive: true);

  final pictures = Pictures();
  final maker = Maker(lists, api, pictures, pages);
  final html = <Page, ({String body, String contents, String text})>{};
  for (final p in pages) {
    html[p] = maker.body(p);
  }
  checkLinks(pages);
  if (problems.isNotEmpty) stop();

  for (final (i, p) in pages.indexed) {
    final file = p.path == '/' ? '/index.html' : '${p.path}.html';
    write(
      file,
      layout(
        p,
        html[p]!,
        sections,
        before: i > 1 ? pages[i - 1] : null,
        after: i > 0 && i + 1 < pages.length ? pages[i + 1] : null,
        pictures: pictures,
      ),
    );
  }
  write('/404.html', notFound(sections));
  write(
    '/search.json',
    jsonEncode([
      for (final p in pages)
        {'t': p.title, 'u': p.path, 'd': p.description, 'x': html[p]!.text},
    ]),
  );
  write('/sitemap.xml', sitemap(pages));
  write(
    '/robots.txt',
    'User-agent: *\nAllow: /\n\nSitemap: $origin/sitemap.xml\n',
  );
  write('/llms.txt', forMachines(sections));
  for (final f in Directory('static').listSync().whereType<File>()) {
    f.copySync('$out/${f.uri.pathSegments.last}');
  }
  await pictures.save();
  copyLive();
  checkWords();
  if (problems.isNotEmpty) stop();
  stdout.writeln(
    '${pages.length} pages, ${pictures.used.length} pictures in $out',
  );
}

Never stop() {
  problems.toSet().forEach(stderr.writeln);
  stderr.writeln('${problems.length} problems');
  exit(1);
}

void write(String path, String text) => File('$out$path')
  ..createSync(recursive: true)
  ..writeAsStringSync(text);

Page readPage(String name) {
  final text = File('content/$name.md').readAsStringSync();
  final end = text.indexOf('\n---\n', 4);
  final head = loadYaml(text.substring(4, end)) as YamlMap;
  return Page(
    name == 'index' ? '/' : '/$name',
    head['title'] as String,
    head['description'] as String,
    text.substring(end + 5),
    head,
  );
}

void checkContent(List<Page> pages) {
  for (final (what, of) in <(String, String Function(Page))>[
    ('title', (p) => p.title),
    ('description', (p) => p.description),
  ]) {
    final seen = <String, Page>{};
    for (final p in pages) {
      final other = seen[of(p)];
      if (other != null) problems.add('${p.path}: same $what as ${other.path}');
      seen[of(p)] = p;
    }
  }
  final listed = {for (final p in pages) p.path};
  for (final f in Directory('content').listSync(recursive: true)) {
    if (!f.path.endsWith('.md')) continue;
    final path = f.path.substring(7, f.path.length - 3);
    if (path != '/index' && !listed.contains(path)) {
      problems.add('$path is not in menu.yaml');
    }
  }
  for (final p in pages) {
    final n = p.description.length;
    if (n < 70 || n > 160) {
      problems.add('${p.path}: description has $n letters, 70 to 160 are good');
    }
    if (RegExp(r'^```dart', multiLine: true).hasMatch(p.body)) {
      problems.add('${p.path}: Dart code must come from a tested sample');
    }
  }
}

void checkLinks(List<Page> pages) {
  final byPath = {for (final p in pages) p.path: p};
  for (final p in pages) {
    for (final link in p.links) {
      final [path, ...rest] = link.split('#');
      if (path.startsWith('/live/')) continue;
      final target = path.isEmpty ? p : byPath[path];
      if (target == null) {
        problems.add('${p.path}: no page $link');
      } else if (rest.isNotEmpty && !target.anchors.contains(rest.single)) {
        problems.add('${p.path}: no heading $link');
      }
    }
  }
}

/// What must never be on this site: dashes that are no hyphens. The words of
/// other projects are checked before it goes online.
void checkWords() {
  final dashes = RegExp('[\u2013\u2014]|&[mn]dash;|&#821[12];');
  for (final f in Directory(out).listSync(recursive: true).whereType<File>()) {
    if (f.path.contains('/live/')) continue;
    if (!RegExp(r'\.(html|txt|json|xml|css|js)$').hasMatch(f.path)) continue;
    if (dashes.hasMatch(f.readAsStringSync())) {
      problems.add('${f.path}: has a long dash');
    }
  }
}

/// The names in the packages, from the API pages on pub.dev.
class Api {
  Api(this._links, this._texts);
  final Map<String, String> _links;
  final Map<String, String> _texts;

  static Future<Api> load() async {
    final links = <String, String>{}, texts = <String, String>{};
    final client = HttpClient();
    for (final p in packages) {
      final file = File('build/api/$p.json');
      if (!file.existsSync()) {
        final url =
            'https://pub.dev/documentation/tradingchart_$p/latest/index.json';
        final answer = await (await client.getUrl(Uri.parse(url))).close();
        if (answer.statusCode != 200) {
          throw StateError('$url: ${answer.statusCode}');
        }
        final text = await utf8.decodeStream(answer);
        file
          ..createSync(recursive: true)
          ..writeAsStringSync(text);
      }
      for (final e in jsonDecode(file.readAsStringSync()) as List) {
        // tradingchart_core.Bar.time: without the library. The first package
        // that has it is where it is made.
        final name = (e['qualifiedName'] as String)
            .split('.')
            .skip(1)
            .join('.');
        if (name.isEmpty) continue;
        links.putIfAbsent(
          name,
          () =>
              'https://pub.dev/documentation/tradingchart_$p/latest/${e['href']}',
        );
        texts.putIfAbsent(name, () => e['desc'] as String? ?? '');
      }
    }
    client.close();
    return Api(links, texts);
  }

  /// The address for `Bar`, `Bar.time` or `setBars()` of the controller; null
  /// when it is not a name of these packages.
  String? link(String code) {
    final name = code.replaceFirst(RegExp(r'\(.*\)$'), '');
    return _links[name] ?? _links['TradingChartController.$name'];
  }

  /// `MagnetMode` for `MagnetMode.strong`: values have no page of their own.
  String? enumOf(String code) {
    final link = _links[code.split('.').first];
    return code.contains('.') && (link?.contains(_enumPage) ?? false)
        ? link
        : null;
  }

  static final _enumPage = RegExp(
    r'/(MagnetMode|IndicatorPlacement|ScaleMode|ChartType|LineDash|BarUnit)\.html$',
  );

  bool has(String name) => _links.containsKey(name);
  String text(String name) => _texts[name] ?? '';
}

/// The screenshots that pages use.
class Pictures {
  final used = <String>{};
  final _sizes = <String, (int, int)>{};

  (int, int)? size(String name) {
    final file = File('build/shots/$name.png');
    if (!file.existsSync()) return null;
    used.add(name);
    return _sizes[name] ??= () {
      final head = file.openSync()..setPositionSync(16);
      final data = ByteData.sublistView(head.readSync(8));
      head.closeSync();
      return (data.getUint32(0), data.getUint32(4));
    }();
  }

  Future<void> save() async {
    Directory('$out/img').createSync(recursive: true);
    final queue = [...used];
    Future<void> work() async {
      while (queue.isNotEmpty) {
        final name = queue.removeLast();
        final r = await Process.run('cwebp', [
          ...['-quiet', '-q', '88', '-m', '6', '-sharp_yuv'],
          ...['build/shots/$name.png', '-o', '$out/img/$name.webp'],
        ]);
        if (r.exitCode != 0) problems.add('cwebp $name: ${r.stderr}');
      }
    }

    await Future.wait([for (var i = 0; i < 6; i++) work()]);
  }
}

/// Turns the text of a page into HTML.
class Maker {
  Maker(this.lists, this.api, this.pictures, this.pages);

  final Map<String, dynamic> lists;
  final Api api;
  final Pictures pictures;
  final List<Page> pages;

  late Page _page;
  var _first = true;

  ({String body, String contents, String text}) body(Page p) {
    _page = p;
    _first = true;
    // {{name words}} on a line of its own. Kept out of Markdown's hands.
    final parts = <String>[];
    final text = p.body.replaceAllMapped(
      RegExp(r'^\{\{(\w+) ?(.*)\}\}$', multiLine: true),
      (m) {
        parts.add(_part(m[1]!, m[2]!));
        return '\n<!--part ${parts.length - 1}-->\n';
      },
    );
    final nodes = md.Document(
      extensionSet: md.ExtensionSet.gitHubWeb,
      encodeHtml: false,
    ).parse(text);
    nodes.whereType<md.Element>().forEach((e) => _visit(e));
    var html = md.renderToHtml(nodes);
    html = html.replaceAllMapped(
      RegExp(r'<!--part (\d+)-->'),
      (m) => parts[int.parse(m[1]!)],
    );
    for (final m in RegExp(r' id="([^"]+)"').allMatches(html)) {
      p.anchors.add(m[1]!);
    }
    for (final m in RegExp(r'href="([/#][^"]*)"').allMatches(html)) {
      p.links.add(m[1]!);
    }
    final contents = [
      for (final m in RegExp(
        r'<(h[23]) id="([^"]+)">(.*?)</h[23]>',
      ).allMatches(html))
        if (m[2] != 'next')
          '<li class="${m[1]}"><a href="#${m[2]}">${m[3]!.replaceAll(RegExp('<[^>]+>'), '')}</a></li>',
    ].join();
    if (_page.path != '/' && contents.isEmpty && html.contains('<h2')) {
      problems.add('${_page.path}: headings without a contents list');
    }
    final plain = html
        .replaceAll(RegExp(r'<pre.*?</pre>', dotAll: true), ' ')
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return (body: html, contents: contents, text: plain);
  }

  void _visit(md.Element e) {
    if (e.tag == 'h2' || e.tag == 'h3') {
      e.attributes['id'] = e.generatedId ?? '';
      e.generatedId = null; // or it is written a second time
    }
    if (e.tag == 'pre') {
      // Only shell, yaml, json and plain text: Dart comes from the samples.
      final code = e.children!.single as md.Element;
      final language = (code.attributes['class'] ?? '').replaceFirst(
        'language-',
        '',
      );
      e.attributes['class'] = 'code';
      final text = highlight(_unescape(code.textContent), language);
      if (text.trim().isEmpty) problems.add('${_page.path}: an empty code box');
      code.children!
        ..clear()
        ..add(md.Text(text));
      return;
    }
    for (final (i, child) in (e.children ?? <md.Node>[]).indexed) {
      if (child is! md.Element) continue;
      if (child.tag == 'code' && e.tag != 'a') {
        final link = _apiLink(_unescape(child.textContent));
        if (link != null) {
          e.children![i] = md.Element('a', [child])
            ..attributes['href'] = link
            ..attributes['class'] = 'api';
        }
      } else {
        if (child.tag == 'img') problems.add('${_page.path}: use {{shot}}');
        _visit(child);
      }
    }
  }

  /// A name that looks like ours must exist.
  String? _apiLink(String code) {
    final link = api.link(code) ?? api.enumOf(code);
    if (link == null && RegExp(r'^[A-Z]\w+\.\w+$').hasMatch(code)) {
      if (api.has(code.split('.').first)) {
        problems.add('${_page.path}: no API name $code');
      }
    }
    return link;
  }

  String _part(String name, String words) => switch (name) {
    'shot' => _shot(words),
    'code' => _code(words),
    'sample' => _sample(words),
    'cards' => _cards(words),
    'samples' => _sampleCards(),
    'indicators' => _indicators(),
    'tools' => _tools(),
    'types' => _types(),
    _ => _wrong('{{$name}} is not known'),
  };

  String _wrong(String text) {
    problems.add('${_page.path}: $text');
    return '';
  }

  /// `{{shot name|What it shows}}`
  String _shot(String words) {
    final [name, ...rest] = words.split('|');
    if (rest.isEmpty) return _wrong('picture $name needs a text');
    final text = _escape(rest.first);
    return '<figure>${_img(name, text)}<figcaption>$text</figcaption></figure>';
  }

  String _img(String name, String alt) {
    final size = pictures.size(name);
    if (size == null) return _wrong('no picture $name');
    final (w, h) = size;
    final first = _first;
    _first = false;
    return '<img src="/img/$name.webp" alt="$alt" width="$w" height="$h"'
        '${h > w ? ' class="phone"' : ''}'
        '${first ? ' fetchpriority="high"' : ' loading="lazy"'} decoding="async">';
  }

  /// `{{code first_chart}}` or, for a part of it, `{{code first_chart#build}}`
  String _code(String words) {
    final [name, ...region] = words.split('#');
    final code = _source(name, region.firstOrNull);
    return code == null ? '' : _codeBox(code, '$name.dart');
  }

  String _codeBox(String code, String file) =>
      '<div class="codebox"><div class="file">$file</div>'
      '<pre class="code"><code>${highlight(code, 'dart', api.link)}</code></pre></div>';

  String? _source(String name, [String? region]) {
    final file = File('lib/samples/$name.dart');
    if (!file.existsSync()) {
      _wrong('no sample $name');
      return null;
    }
    var lines = file.readAsLinesSync();
    if (region != null) {
      final start = lines.indexWhere((l) => l.trim() == '// #region $region');
      if (start < 0) {
        _wrong('no region $region in $name');
        return null;
      }
      var deep = 0;
      final part = <String>[];
      for (final line in lines.skip(start + 1)) {
        if (line.trim().startsWith('// #region')) deep++;
        if (line.trim() == '// #endregion' && deep-- == 0) break;
        part.add(line);
      }
      lines = part;
    }
    lines = [
      for (final l in lines)
        if (!l.trim().startsWith('// #region') && l.trim() != '// #endregion')
          l,
    ];
    final indent = lines
        .where((l) => l.trim().isNotEmpty)
        .map((l) => l.length - l.trimLeft().length)
        .fold(99, (a, b) => a < b ? a : b);
    return [
      for (final l in lines) l.length < indent ? l : l.substring(indent),
    ].join('\n').trim();
  }

  /// The picture, a button to run it, and all code.
  String _sample(String words) {
    final [name, ...rest] = words.split('|');
    final shot = _page.picture ?? name;
    final code = _source(name);
    if (code == null) return '';
    final helpers = RegExp(
      r"import '(sample_\w+)\.dart'",
    ).allMatches(code).map((m) => m[1]!).toList();
    if (helpers.contains('sample_source')) helpers.add('sample_data');
    return [
      '<figure><a href="/live/?sample=$name" rel="nofollow">'
          '${_img(shot, _escape(rest.firstOrNull ?? _page.title))}</a></figure>',
      '<p class="actions"><a class="button" href="/live/?sample=$name" rel="nofollow">Run it in your browser</a> '
          '<a class="button quiet" href="$repo/blob/master/site/lib/samples/$name.dart">See it on GitHub</a></p>',
      '<h2 id="all-the-code">All the code</h2>',
      if (helpers.isEmpty)
        '<p>Put this in <code>lib/main.dart</code> of a new app and run it.</p>'
      else
        '<p>Put this in <code>lib/main.dart</code> of a new app. It needs '
            '${helpers.map((h) => '<code>$h.dart</code>').join(' and ')} beside it: '
            '${helpers.length == 1 ? 'that is the file with the made-up prices' : 'those are the files with the made-up symbols and prices'}, below.</p>',
      _codeBox(code, 'main.dart'),
      for (final h in helpers)
        '<details><summary>$h.dart</summary>${_codeBox(_source(h)!, '$h.dart')}</details>',
    ].join('\n');
  }

  /// `{{cards path path}}`: links to other pages.
  String _cards(String words) =>
      '<div class="cards">${words.split(' ').map((path) {
        final p = pages.where((p) => p.path == path).firstOrNull;
        if (p == null) return _wrong('no page $path');
        return '<a class="card" href="$path"><b>${_escape(p.short)}</b><span>${_escape(p.description)}</span></a>';
      }).join()}</div>';

  String _sampleCards() =>
      '<div class="cards pictures">${pages.where((p) => p.path.startsWith('/samples/')).map((p) {
        final name = RegExp(r'\{\{sample (\w+)').firstMatch(p.body)?[1];
        return '<a class="card" href="${p.path}">${_img(p.picture ?? name ?? '', '')}<b>${_escape(p.short)}</b><span>${_escape(p.description)}</span></a>';
      }).join()}</div>';

  String _grid(
    Iterable<({String id, String name, String img, String more})> all,
  ) =>
      '<div class="grid">${all.map((e) => '<div class="item" id="${e.id}">${_img(e.img, _escape('${e.name} on a Flutter chart'))}<h4>${_escape(e.name)}</h4>${e.more}</div>').join()}</div>';

  String _indicators() {
    final all = (lists['indicators'] as List).cast<Map<String, dynamic>>();
    return {for (final e in all) e['category'] as String}.map((category) {
      return '<h2 id="${category.toLowerCase()}">$category</h2>${_grid([for (final e in all)
        if (e['category'] == category) (id: e['id'] as String, name: e['name'] as String, img: 'indicator_${e['id']}', more: _indicator(e))])}';
    }).join();
  }

  String _indicator(Map<String, dynamic> e) {
    final name = e['class'] as String;
    final link = api.link(name);
    if (link == null) return _wrong('no API page for $name');
    final settings = (e['settings'] as Map<String, dynamic>).entries
        .map((s) => '${s.key} ${s.value}')
        .join(', ');
    return '<p>${_escape(api.text(name))}</p>'
        '<p class="small"><a class="api" href="$link"><code>$name</code></a>'
        '${settings.isEmpty ? '' : ' Starts with: ${_escape(settings)}'}</p>';
  }

  String _tools() => (lists['tools'] as List).map((f) {
    final family = f['family'] as String;
    final tools = (f['tools'] as Map<String, dynamic>).cast<String, String>();
    return '<h2 id="${family.toLowerCase()}">$family</h2>${_grid([for (final MapEntry(key: id, value: name) in tools.entries) (id: id, name: name, img: 'tool_$id', more: '<p class="small"><code>$id</code></p>')])}';
  }).join();

  String _types() => _grid([
    for (final t in (lists['types'] as List).cast<String>())
      (
        id: t,
        name: _words(t),
        img: 'type_$t',
        more:
            '<p class="small"><a class="api" href="${api.link('ChartType')}"><code>ChartType.$t</code></a></p>',
      ),
  ]);
}

/// `hollowCandles` to `Hollow candles`.
String _words(String name) {
  if (name == 'hlcArea') return 'HLC area';
  final text = name.replaceAllMapped(
    RegExp('[A-Z]'),
    (m) => ' ${m[0]!.toLowerCase()}',
  );
  return text[0].toUpperCase() + text.substring(1);
}

String _escape(String s) => const HtmlEscape().convert(s);
String _unescape(String s) => s
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&amp;', '&');

String layout(
  Page p,
  ({String body, String contents, String text}) html,
  List<Section> sections, {
  Page? before,
  Page? after,
  required Pictures pictures,
}) {
  final home = p.path == '/';
  final section = sections.firstWhere((s) => s.pages.contains(p));
  final url = '$origin${p.path}';
  final title = home ? p.title : '${p.title} | tradingchart for Flutter';
  final data = {
    '@context': 'https://schema.org',
    '@graph': home
        ? _aboutSite(p)
        : _aboutPage(p, html.body, section, pictures),
  };
  return page(
    title: title,
    head:
        '''
<meta name="description" content="${_escape(p.description)}">
<link rel="canonical" href="$url">
<meta property="og:type" content="${home ? 'website' : 'article'}">
<meta property="og:site_name" content="tradingchart for Flutter">
<meta property="og:title" content="${_escape(p.title)}">
<meta property="og:description" content="${_escape(p.description)}">
<meta property="og:url" content="$url">
<meta property="og:image" content="$origin/share.png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta name="twitter:card" content="summary_large_image">
<script type="application/ld+json">${jsonEncode(data).replaceAll('</', r'<\/')}</script>''',
    kind: home ? 'home' : 'doc',
    path: p.path,
    sections: sections,
    main: home
        ? '<main id="main">${html.body}</main>'
        : '''
<main id="main">
<nav class="crumbs" aria-label="Where you are"><a href="/">Home</a> <span>/</span> ${p.path.split('/').length < 3 ? _escape(p.short) : '<a href="${section.pages.first.path}">${_escape(section.title)}</a> <span>/</span> ${_escape(p.short)}'}</nav>
<header class="top"><h1>${_escape(p.title)}</h1><p>${_escape(p.description)}</p></header>
${html.contents.isEmpty ? '' : '<details class="toc-small"><summary>On this page</summary><ul>${html.contents}</ul></details>'}
<article>${html.body}</article>
<nav class="next" aria-label="More pages">
${before == null ? '<span></span>' : '<a href="${before.path}"><small>Before</small>${_escape(before.short)}</a>'}
${after == null ? '<span></span>' : '<a class="after" href="${after.path}"><small>Next</small>${_escape(after.short)}</a>'}
</nav>
<p class="small edit"><a href="$repo/blob/master/site/content${p.path}.md">Improve this page on GitHub</a></p>
</main>
<aside class="toc">${html.contents.isEmpty ? '' : '<b>On this page</b><ul>${html.contents}</ul>'}</aside>''',
  );
}

const _maker = {'@id': '$origin/#maker'};

/// What search engines read (JSON-LD, https://schema.org).
List<Map<String, Object?>> _aboutSite(Page p) => [
  {
    '@type': 'Organization',
    '@id': '$origin/#maker',
    'name': 'tradingchart',
    'url': '$origin/',
    'logo': '$origin/logo.png',
    'sameAs': [repo, 'https://pub.dev/packages/tradingchart_ui'],
  },
  {
    '@type': 'WebSite',
    '@id': '$origin/#site',
    'name': 'tradingchart for Flutter',
    'url': '$origin/',
    'inLanguage': 'en',
    'publisher': _maker,
  },
  {
    '@type': 'SoftwareSourceCode',
    'name': 'tradingchart',
    'description': p.description,
    'url': '$origin/',
    'image': '$origin/share.png',
    'codeRepository': repo,
    'programmingLanguage': 'Dart',
    'runtimePlatform': 'Flutter',
    'license': 'https://www.apache.org/licenses/LICENSE-2.0',
    'isAccessibleForFree': true,
    'author': _maker,
  },
];

List<Map<String, Object?>> _aboutPage(
  Page p,
  String body,
  Section section,
  Pictures pictures,
) {
  final url = '$origin${p.path}';
  final picture = RegExp(r'<img src="(/img/[^"]+)"').firstMatch(body)?[1];
  final sample = p.path.startsWith('/samples/');
  final about = {
    'description': p.description,
    'url': url,
    'image': '$origin${picture ?? '/share.png'}',
    'inLanguage': 'en',
    'isAccessibleForFree': true,
    'isPartOf': {'@id': '$origin/#site'},
    'author': {
      '@type': 'Organization',
      'name': 'tradingchart',
      'url': '$origin/',
    },
  };
  return [
    if (p.path == '/help/questions')
      {
        '@type': 'FAQPage',
        ...about,
        'name': p.title,
        'mainEntity': [
          for (final m in RegExp(
            r'<h2 id="[^"]*">(.*?)</h2>(.*?)(?=<h2|$)',
            dotAll: true,
          ).allMatches(body))
            {
              '@type': 'Question',
              'name': _plain(m[1]!),
              'acceptedAnswer': {'@type': 'Answer', 'text': _plain(m[2]!)},
            },
        ],
      }
    else if (sample)
      {
        '@type': 'SoftwareSourceCode',
        ...about,
        'name': p.title,
        'codeRepository': repo,
        'codeSampleType': 'full solution',
        'programmingLanguage': 'Dart',
        'runtimePlatform': 'Flutter',
        'license': 'https://www.apache.org/licenses/LICENSE-2.0',
      }
    else
      {
        '@type': 'TechArticle',
        ...about,
        'headline': p.title,
        'proficiencyLevel': 'Beginner',
        'dependencies': 'Flutter',
      },
    if (p.path.startsWith('/lists/'))
      {
        '@type': 'ItemList',
        'name': p.title,
        'itemListElement': [
          for (final (i, m) in RegExp(
            r'<div class="item" id="([^"]+)">.*?<h4>(.*?)</h4>',
            dotAll: true,
          ).allMatches(body).indexed)
            {
              '@type': 'ListItem',
              'position': i + 1,
              'name': _plain(m[2]!),
              'url': '$url#${m[1]}',
            },
        ],
      },
    {
      '@type': 'BreadcrumbList',
      'itemListElement': [
        for (final (i, (name, item)) in [
          ('Home', '$origin/'),
          (section.title, '$origin${section.pages.first.path}'),
          if (section.pages.first != p) (p.short, url),
        ].indexed)
          {'@type': 'ListItem', 'position': i + 1, 'name': name, 'item': item},
      ],
    },
  ];
}

/// The words of a piece of HTML.
String _plain(String html) => _unescape(
  html
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAllMapped(RegExp(r' ([.,?:;)])'), (m) => m[1]!)
      .trim(),
);

String notFound(List<Section> sections) => page(
  title: 'Page not found | tradingchart for Flutter',
  head: '<meta name="robots" content="noindex">',
  kind: 'doc',
  path: '',
  sections: sections,
  main:
      '<main id="main"><header class="top"><h1>This page does not exist</h1>'
      '<p>The address may be old or have a typing mistake.</p></header>'
      '<article><p>Go to the <a href="/">home page</a>, to '
      '<a href="/start/first-chart">your first chart</a> or to '
      '<a href="/samples">the samples</a>.</p></article></main>',
);

String page({
  required String title,
  required String head,
  required String kind,
  required String path,
  required List<Section> sections,
  required String main,
}) {
  final menu = sections.skip(1).map((s) {
    final here = s.pages.any((p) => p.path == path);
    return '<details${here || path == '' || path == '/' ? ' open' : ''}><summary>${_escape(s.title)}</summary><ul>'
        '${s.pages.map((p) => '<li><a href="${p.path}"${p.path == path ? ' aria-current="page"' : ''}>${_escape(p.short)}</a></li>').join()}'
        '</ul></details>';
  }).join();
  String tab(String to, String text) =>
      '<a href="$to"${path.isNotEmpty && path != '/' && path.split('/')[1] == to.split('/')[1] ? ' class="here"' : ''}>$text</a>';
  return '''
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${_escape(title)}</title>
$head
<link rel="icon" href="/favicon.svg" type="image/svg+xml">
<meta name="theme-color" content="#ffffff" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#121317" media="(prefers-color-scheme: dark)">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Google+Sans+Flex:opsz,wght@6..72,400..700&amp;family=Google+Sans+Code:wght@400..700&amp;display=swap">
<link rel="stylesheet" href="/site.css">
<script>try{const t=localStorage.getItem('look');if(t)document.documentElement.dataset.look=t}catch(e){}</script>
<script src="/site.js" defer></script>
</head>
<body class="$kind">
<a class="skip" href="#main">Go to the text</a>
<header class="bar">
<button class="menu-button" aria-label="Menu" aria-expanded="false"><svg viewBox="0 0 24 24"><path d="M3 6h18M3 12h18M3 18h18"/></svg></button>
<a class="brand" href="/"><img src="/favicon.svg" alt="" width="28" height="28">tradingchart</a>
<nav class="tabs" aria-label="Main">
${tab('/start/what-is-tradingchart', 'Start')}
${tab('/tutorial/trading-app', 'Tutorial')}
${tab('/guides/live-prices', 'Guides')}
${tab('/samples', 'Samples')}
${tab('/packages/overview', 'Packages')}
</nav>
<div class="tools">
<button class="search-button" aria-label="Search"><svg viewBox="0 0 24 24"><circle cx="10.5" cy="10.5" r="6.5"/><path d="M15.5 15.5 21 21"/></svg></button>
<button class="look-button" aria-label="Light or dark"><svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="4.5"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9 7 7M17 17l2.1 2.1M4.9 19.1 7 17M17 7l2.1-2.1"/></svg></button>
<a class="gh" href="$repo" aria-label="GitHub">GitHub</a>
</div>
</header>
<dialog class="search"><form method="dialog"><input type="search" placeholder="Search this site" aria-label="Search this site" autocomplete="off"><button aria-label="Close">Close</button></form><ul></ul></dialog>
<div class="columns">
<nav class="side" aria-label="All pages">$menu</nav>
$main
</div>
<footer>
<div><b>tradingchart</b><p>Free, open source charts for Flutter. Apache 2.0 license.</p></div>
<div><a href="/start/first-chart">Your first chart</a><a href="/samples">Samples</a><a href="/lists/indicators">All indicators</a><a href="/lists/drawing-tools">All drawing tools</a></div>
<div><a href="https://hello.tradingchart.dev">See it in a real app</a><a href="$repo">GitHub</a><a href="https://pub.dev/packages/tradingchart_ui">pub.dev</a><a href="$repo/issues">Report a problem</a></div>
<p class="legal">tradingchart is an independent project. It is not made by, or connected with, Google or the Flutter team. All prices on this site are made up. Nothing here is financial advice.</p>
</footer>
</body>
</html>
''';
}

String sitemap(List<Page> pages) =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
    '${pages.map((p) => '<url><loc>$origin${p.path}</loc></url>\n').join()}'
    '</urlset>\n';

/// See https://llmstxt.org.
String forMachines(List<Section> sections) => [
  '# tradingchart for Flutter',
  '',
  '> ${sections.first.pages.first.description}',
  for (final s in sections.skip(1)) ...[
    '',
    '## ${s.title}',
    '',
    for (final p in s.pages)
      '- [${p.title}]($origin${p.path}): ${p.description}',
  ],
  '',
].join('\n');

/// The samples that run in the browser.
void copyLive() {
  final from = Directory('build/web');
  if (!from.existsSync()) {
    problems.add('no build/web: flutter build web --base-href /live/');
    return;
  }
  for (final f in from.listSync(recursive: true).whereType<File>()) {
    final path = f.path.substring(from.path.length);
    if (path.endsWith('.map') ||
        path.endsWith('.symbols') ||
        path.startsWith('/.')) {
      continue;
    }
    File('$out/live$path').createSync(recursive: true);
    f.copySync('$out/live$path');
  }
}
