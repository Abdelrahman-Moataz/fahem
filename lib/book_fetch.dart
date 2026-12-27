import 'dart:convert';

import 'package:http/http.dart' as http;

const _ua = 'FahemReader/0.1 (book caching for a personal reading app)';

/// One chapter of a wikisource book, with the title wikisource gives it.
class Chapter {
  final String title;
  final String text;
  const Chapter(this.title, this.text);
}

/// Raw Gutenberg text: licence header, the book, and the footer, untouched.
Future<String> fetchGutenbergRaw(int id) => _get('https://www.gutenberg.org/cache/epub/$id/pg$id.txt');

/// All chapters of a wikisource book, in reading order.
Future<List<Chapter>> fetchWikiChapters(String page) async {
  final index = await _parse(page);
  final subs = <String>[];
  for (final m in RegExp(r'href="/wiki/([^"#]+)"').allMatches(index)) {
    final t = Uri.decodeComponent(m.group(1)!).replaceAll('_', ' ');
    if (t.startsWith('$page/') && !subs.contains(t)) subs.add(t);
  }
  final titles = subs.isEmpty ? [page] : subs;
  final out = <Chapter>[];
  for (final t in titles) {
    final html = t == page ? index : await _parse(t);
    final text = htmlToText(html);
    if (text.length > 200) {
      out.add(Chapter(t.startsWith('$page/') ? t.substring(page.length + 1) : t, text));
    }
    await Future.delayed(const Duration(milliseconds: 400));
  }
  return out;
}

Future<String> _get(String url) async {
  final r = await http.get(Uri.parse(url), headers: {'User-Agent': _ua}).timeout(const Duration(seconds: 40));
  if (r.statusCode != 200) throw StateError('HTTP ${r.statusCode}');
  return utf8.decode(r.bodyBytes);
}

Future<String> _parse(String page) async {
  final url = 'https://ar.wikisource.org/w/api.php?action=parse&page=${Uri.encodeComponent(page)}'
      '&prop=text&format=json&formatversion=2';
  final body = await _get(url);
  final json = jsonDecode(body) as Map<String, dynamic>;
  return (json['parse'] as Map<String, dynamic>)['text'] as String;
}

/// Wikisource pages arrive as HTML: paragraphs, footnotes and navigation boxes
/// mixed in. Keep the reading text, drop the furniture, and never leave a
/// half-parsed tag in front of the reader.
String htmlToText(String html) {
  var s = html;
  final open = s.indexOf('<div class="mw-parser-output"');
  if (open >= 0) s = s.substring(open);
  s = s.replaceAll(RegExp(r'<style[\s\S]*?</style>'), ' ');
  s = s.replaceAll(RegExp(r'<script[\s\S]*?</script>'), ' ');
  s = s.replaceAll(RegExp(r'<sup[\s\S]*?</sup>'), '');
  s = s.replaceAll(RegExp(r'<table[\s\S]*?</table>'), ' ');
  s = s.replaceAll(RegExp(r'<div[^>]*class="[^"]*(ws-noexport|noprint|reflist)[^"]*"[\s\S]*?</div>'), ' ');
  s = s.replaceAll(RegExp(r'</p\s*>|<br\s*/?>|</div\s*>|</h[1-6]\s*>|</li\s*>'), '\n\n');
  s = s.replaceAll(RegExp(r'<[^>]+>'), '');
  const ents = {
    '&nbsp;': ' ',
    '&quot;': '"',
    '&#39;': "'",
    '&apos;': "'",
    '&lt;': '<',
    '&gt;': '>',
    '&amp;': '&',
    '&mdash;': '—',
    '&ndash;': '–',
  };
  ents.forEach((k, v) => s = s.replaceAll(k, v));
  s = s.replaceAll(RegExp(r'&#(\d+);'), '');
  s = s.replaceAll(RegExp(r'[ \t\u00A0]+'), ' ');
  s = s.replaceAll(RegExp(r' *\n *'), '\n');
  s = s.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return s.trim();
}

/// Gutenberg wraps at 70 columns: join the wrapped lines back into paragraphs.
List<String> unwrap(String body) {
  final out = <String>[];
  final buf = StringBuffer();
  for (final line in body.split('\n')) {
    final t = line.trim();
    if (t.isEmpty) {
      if (buf.isNotEmpty) {
        out.add(buf.toString());
        buf.clear();
      }
    } else {
      if (buf.isNotEmpty) buf.write(' ');
      buf.write(t);
    }
  }
  if (buf.isNotEmpty) out.add(buf.toString());
  return out;
}

/// Emphasis markers (`_word_`, `*word*`, and the multi-word or punctuated
/// forms Gutenberg uses) are markup, not text: take the markers out and keep
/// what they were marking.
String stripEmphasis(String s) {
  var out = s;
  out = out.replaceAllMapped(RegExp(r'\*{1,3}([^*\n]{1,400})\*{1,3}'), (m) => m.group(1)!);
  out = out.replaceAllMapped(RegExp(r'(?<![\w])_{1,3}([^_\n]{1,400})_{1,3}(?![\w])'), (m) => m.group(1)!);
  // What is left of the marks is not emphasis: a lone star is a footnote
  // marker, and the underscores in a scanned book are letter-spacing the
  // scanner kept ("Massa_CHU_setts"). Neither belongs on a printed page.
  out = out.replaceAll('*', '');
  out = out.replaceAll('_', '');
  return out;
}

/// Lines that are rules, letter-spacing blanks or ASCII diagrams are drawing,
/// not prose: an underscore-and-pipe sketch of stress marks means nothing once
/// the type is reflowed into a page.
bool isDrawing(String paragraph) {
  final t = paragraph.trim();
  if (t.length < 8) return false;
  final all = RegExp(r'[_|/\\.\-=+*~<>]').allMatches(t).length;
  return all / t.length > 0.6;
}

/// Drops the front matter Gutenberg keeps at the top (title page, publisher,
/// series adverts) so the book opens on its first real paragraph or heading.
List<String> dropFrontMatter(List<String> paras) {
  final wordCount = RegExp(r'\s+');
  for (var i = 0; i < paras.length - 1; i++) {
    final next = paras[i + 1].trim();
    final t = paras[i].trim();
    final words = t.split(wordCount).length;
    if (next.length > 300 && words <= 12 && !t.contains('Fig.') && !t.contains('Fig,') && !t.contains('Plate')) {
      return paras.sublist(i);
    }
  }
  return paras;
}

/// Drops the table of contents so the book opens on its first real paragraph.
List<String> dropContents(List<String> paras) {
  final start = paras.indexWhere((p) {
    final t = p.trim().toLowerCase();
    return t == 'contents' || t == 'table of contents' || t == 'the contents';
  });
  // Contents entries are the chapter summaries: they start like a heading and
  // run long with dash-separated items. The real heading is short.
  final cleaned = paras.where((p) {
    final t = p.trim();
    if (t.toLowerCase().startsWith('table of contents')) return false;
    if (RegExp(r'^(chap|chapter|book|part)\b', caseSensitive: false).hasMatch(t) && t.length > 300) return false;
    return true;
  }).toList();
  if (start < 0) return cleaned;
  final isHeading = RegExp(r'^(chapter|chap\.|book|part|act|letter|section)\b|^[IVXLC]+\.\s', caseSensitive: false);
  var end = start + 1;
  while (end < paras.length && !isHeading.hasMatch(paras[end].trim())) {
    end++;
  }
  if (end >= paras.length) return paras; // no heading found: leave it alone
  return [...cleaned.sublist(0, start), ...cleaned.sublist(end)];
}
