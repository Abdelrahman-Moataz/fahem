import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every book on the shelf is read inside the app: no entry may point outside
/// it, and every one of them has its text sitting next to the app so the
/// reader can open it.
void main() {
  test('every shelf book is read inside the app', () {
    final raw = File('assets/data/books.json').readAsStringSync();
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final books = (json['books'] as List).cast<Map<String, dynamic>>();
    expect(books.length, greaterThan(20));

    final outside = books.where((b) => b['kind'] == 'link').toList();
    expect(outside, isEmpty, reason: 'these still open outside: $outside');

    final missing = <String>[];
    for (final b in books) {
      final f = File('web/books/${b['id']}.txt');
      if (!f.existsSync() || f.lengthSync() < 50000) missing.add(b['id'] as String);
      final text = f.existsSync() ? f.readAsStringSync() : '';
      if (!text.contains('<<<FAHEM:TEXT>>>')) missing.add('${b['id']} (no text marker)');
    }
    expect(missing, isEmpty, reason: 'no readable text for: $missing');
  });
}
