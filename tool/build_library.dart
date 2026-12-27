// Build-time: fetch every hosted book once, clean it, and write it as a static
// file under web/books/. The app then downloads from its own site on first
// open, so there is no CORS and no middleman, and the cleaning happens here
// once instead of on every reader's device.
//
//   dart run tool/build_library.dart
import 'dart:convert';
import 'dart:io';

import 'package:fahem/book_fetch.dart';

const marker = '<<<FAHEM:TEXT>>>';

Future<void> main(List<String> args) async {
  final only = args.isEmpty ? null : args.first; // 'ar' or 'en'
  final raw = File('assets/data/books.json').readAsStringSync();
  final books = (jsonDecode(raw)['books'] as List).cast<Map<String, dynamic>>();
  final dir = Directory('web/books')..createSync(recursive: true);
  var total = 0;
  for (final b in books) {
    final kind = b['kind'] as String;
    if (kind == 'link') continue;
    if (only == 'ar' && b['lang'] != 'ar') continue;
    if (only == 'en' && b['lang'] != 'en') continue;
    final id = b['id'] as String;
    try {
      final file = File('${dir.path}/$id.txt');
      if (kind == 'gutenberg') {
        final rawText = await fetchGutenbergRaw(b['gid'] as int);
        final start = rawText.indexOf('*** START OF THE PROJECT GUTENBERG EBOOK');
        final end = rawText.indexOf('*** END OF THE PROJECT GUTENBERG EBOOK');
        if (start < 0 || end < 0) throw StateError('no gutenberg markers');
        final nl = rawText.indexOf('\n', start);
        final licence = rawText.substring(0, nl).trim();
        final body = rawText.substring(nl + 1, end);
        var paras = unwrap(body).map(stripEmphasis).where((p) => p.trim().isNotEmpty && !isDrawing(p)).toList();
        paras = dropFrontMatter(dropContents(paras));
        file.writeAsStringSync('$licence\n\n$marker\n\n${paras.join('\n\n')}\n');
      } else {
        final chapters = await fetchWikiChapters(b['page'] as String);
        if (chapters.isEmpty) throw StateError('no chapters');
        final buf = StringBuffer();
        for (final c in chapters) {
          buf.writeln('${c.title}\n');
          buf.writeln('${c.text}\n');
        }
        file.writeAsStringSync('${b['licence']}\n\n$marker\n\n$buf');
      }
      final size = file.lengthSync();
      total += size;
      stdout.writeln('$id: ${(size / 1024).toStringAsFixed(0)} KB');
    } catch (e) {
      stdout.writeln('$id FAILED: $e');
    }
    await Future.delayed(const Duration(milliseconds: 300));
  }
  stdout.writeln('total: ${(total / 1024 / 1024).toStringAsFixed(2)} MB');
}
