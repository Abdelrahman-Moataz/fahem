import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fahem/books.dart';

const _file = 'Project Gutenberg — Public domain in the USA.\n\n<<<FAHEM:TEXT>>>\n\n'
    'Introduction.\n\nThis is the first real paragraph of the book, long enough to pass the guard.\n\n'
    'And a second paragraph so the reader has something to page through at the smallest width. '
    'It keeps going for a while on purpose, because the app refuses anything that looks like an '
    'empty download and a short stub would trip that guard instead of testing the real path. '
    'The reader splits this on blank lines and pages through it, and the smallest width is where '
    'a long paragraph has to wrap cleanly without clipping or overlapping anything.';

Book _book() => Book(
      id: 'sample',
      title: 'Sample',
      author: 'Nobody',
      died: '',
      lang: 'en',
      track: 'thinking',
      note: '',
      action: '',
      kind: 'gutenberg',
      licence: 'Public domain',
      checked: '٢٦ ديسمبر ٢٠٢٦',
      checkedEn: '26 December 2026',
      gid: 1,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('downloads from the site, drops the licence block, and keeps the text', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    var hits = 0;
    server.listen((req) {
      hits++;
      req.response.headers.contentType = ContentType('text', 'plain', charset: 'utf-8');
      req.response.write(_file);
      req.response.close();
    });
    BookStore.overrideBase = 'http://127.0.0.1:${server.port}/';

    final text = await BookStore.text(_book());
    expect(text.contains('<<<FAHEM:TEXT>>>'), isFalse, reason: 'the marker must not reach the reader');
    expect(text.contains('Public domain'), isFalse, reason: 'the licence block stays in the file, not on screen');
    expect(text, contains('first real paragraph'));
    expect(hits, 1);

    // second open: served from the cache, no second request
    await server.close(force: true);
    final again = await BookStore.text(_book());
    expect(again, text);
    expect(hits, 1);

    // the place he stopped is kept
    await BookStore.savePosition(_book(), 0.42);
    expect(await BookStore.position(_book()), closeTo(0.42, 0.001));

    BookStore.overrideBase = null;
  });

  test('a failed download reports failure instead of an empty book', () async {
    BookStore.overrideBase = 'http://127.0.0.1:1/';
    await expectLater(BookStore.text(_book()), throwsA(isA<Exception>()));
    BookStore.overrideBase = null;
  });

  test('without a site and without the web build the base is refused', () {
    BookStore.overrideBase = null;
    expect(() => BookStore.baseUrl, throwsStateError);
  });
}
