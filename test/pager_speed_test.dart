import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fahem/book_pages.dart';

/// Setting a page must stay cheap: a long book is walked forward page by page
/// to a remembered position, so a slow page is a slow open.
void main() {
  test('a page of a long book sets in a few milliseconds', () {
    final full = File('web/books/bayan.txt').readAsStringSync();
    const m = '<<<FAHEM:TEXT>>>';
    final text = full.substring(full.indexOf(m) + m.length);
    final pager = BookPager(
      text: text,
      style: const TextStyle(fontFamily: 'Tajawal', fontSize: 18, height: 2.05),
      box: const Size(390 - 28 - 58, 844 - 24 - 96),
      dir: TextDirection.rtl,
    );
    final sw = Stopwatch()..start();
    for (var i = 0; i < 60; i++) {
      pager.pageAt(i);
    }
    final perPage = sw.elapsedMilliseconds / 60;
    // ignore: avoid_print
    print('${perPage.toStringAsFixed(1)} ms per page, ${pager.estimate} pages');
    expect(perPage, lessThan(15));
    final first = pager.pageAt(0);
    final second = pager.pageAt(1);
    expect(first.end - first.start, greaterThan(120));
    expect(second.start, greaterThanOrEqualTo(first.end));
  });
}
