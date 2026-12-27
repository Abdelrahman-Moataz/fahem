import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';


/// A book on the shelf. Hosted books (public domain) can be read inside the
/// app; link books are still in copyright and only carry a note and a link.
class Book {
  final String id;
  final String title;
  final String author;
  final String died;
  final String lang;
  final String track;
  final String note;
  final String action;
  final String kind; // gutenberg | wikisource | link
  final String licence;
  final String checked;
  final String checkedEn;
  final int? gid;
  final String? page;
  final String? url;
  final String? publisher;

  const Book({
    required this.id,
    required this.title,
    required this.author,
    required this.died,
    required this.lang,
    required this.track,
    required this.note,
    required this.action,
    required this.kind,
    required this.licence,
    required this.checked,
    required this.checkedEn,
    this.gid,
    this.page,
    this.url,
    this.publisher,
  });

  bool get hosted => kind == 'gutenberg' || kind == 'wikisource';

  factory Book.fromJson(Map<String, dynamic> j) => Book(
        id: j['id'] as String,
        title: j['title'] as String,
        author: j['author'] as String,
        died: (j['died'] ?? '') as String,
        lang: j['lang'] as String,
        track: j['track'] as String,
        note: j['note'] as String,
        action: j['action'] as String,
        kind: j['kind'] as String,
        licence: j['licence'] as String,
        checked: j['checked'] as String,
        checkedEn: (j['checked_en'] ?? j['checked']) as String,
        gid: j['gid'] as int?,
        page: j['page'] as String?,
        url: j['url'] as String?,
        publisher: j['publisher'] as String?,
      );
}

class Shelf {
  static Future<List<Book>> load() async {
    final raw = await rootBundle.loadString('assets/data/books.json');
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return (map['books'] as List).map((e) => Book.fromJson(e as Map<String, dynamic>)).toList();
  }
}

/// Downloads a book once and keeps it, and remembers where he stopped.
class BookStore {
  static Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  static Future<String?> cached(Book b) async => (await _prefs).getString('fahem.book.${b.id}');

  static Future<double> position(Book b) async => (await _prefs).getDouble('fahem.bookpos.${b.id}') ?? 0;

  static Future<void> savePosition(Book b, double fraction) async =>
      (await _prefs).setDouble('fahem.bookpos.${b.id}', fraction.clamp(0, 1).toDouble());

  /// The whole text, from the cache when it is there, otherwise downloaded
  /// once from the app's own site (static files, so web and APK both work with
  /// no CORS and no middleman).
  static Future<String> text(Book b, {bool force = false}) async {
    if (!force) {
      final hit = await cached(b);
      if (hit != null && hit.trim().length > 500) return hit;
    }
    final full = await _download(b);
    if (full.trim().length < 500) throw StateError('empty');
    await (await _prefs).setString('fahem.book.${b.id}', full);
    return full;
  }

  /// Where the cleaned book files live. On the web build this is the same site
  /// the app is served from; a mobile build passes the site with
  /// --dart-define=BOOKS_BASE.
  /// Set by tests (and by nothing else) so the download path can be exercised
  /// against a local server without a device.
  static String? overrideBase;

  static String get baseUrl {
    final forced = overrideBase;
    if (forced != null) return forced;
    const env = String.fromEnvironment('BOOKS_BASE');
    if (env.isNotEmpty) return env.endsWith('/') ? env : '$env/';
    if (kIsWeb) return Uri.base.resolve('books/').toString();
    throw StateError('BOOKS_BASE not set');
  }

  static Future<String> _download(Book b) async {
    final r = await http
        .get(Uri.parse('${baseUrl}${b.id}.txt'))
        .timeout(const Duration(seconds: 40));
    if (r.statusCode != 200) throw StateError('HTTP ${r.statusCode}');
    final full = utf8.decode(r.bodyBytes);
    const marker = '<<<FAHEM:TEXT>>>';
    final i = full.indexOf(marker);
    // The stored file keeps the licence block above the marker; the reader
    // shows only the text below it.
    return i < 0 ? full : full.substring(i + marker.length);
  }
}
