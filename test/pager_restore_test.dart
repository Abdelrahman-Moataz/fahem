import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fahem/book_pages.dart';

String text() {
  const line = 'وكان الملك إذا جلس في مجلسه نظر في أمر رعيته، وقدم من يستحق التقديم، '
      'وأخر من يستحق التأخير، وعرف لكل إنسان قدره فلم يجاوز به منزلته. ';
  return List.filled(120, line).join();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pages saved on one open come back on the next', () {
    const style = TextStyle(fontFamily: 'Tajawal', fontSize: 18, height: 2.05);
    const box = Size(304, 668);
    final body = text();

    final first = BookPager(text: body, style: style, box: box, dir: TextDirection.rtl);
    final texts = <String>[];
    for (var i = 0; i < 25; i++) {
      texts.add(first.textOf(i));
    }
    final starts = first.starts;
    expect(starts.length, 25);

    final second = BookPager(text: body, style: style, box: box, dir: TextDirection.rtl);
    second.restore(starts);
    expect(second.starts.take(25).toList(), starts);

    // The page for a saved offset is found without setting anything.
    expect(second.pageForOffset(starts[17]), 17);
    expect(second.pageForOffset(starts[24]), 24);
    // An offset past what has been set is not claimed as a page.
    expect(second.pageForOffset(body.length), -1);

    // The text of a restored page is the text of the page it came from.
    for (final i in [0, 9, 17, 24]) {
      expect(second.textOf(i).trim(), texts[i].trim());
    }

    // The walk carries on from the last restored page.
    final next = second.textOf(25);
    expect(next, first.textOf(25));
  });
}
