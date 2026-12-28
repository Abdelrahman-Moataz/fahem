import 'package:flutter/widgets.dart';

/// Splits one book's text into pages that fit a fixed box, the way a printed
/// page is set: measure with the real style, fill the height, break between
/// words.
///
/// Pages are computed lazily, in order, as the reader reaches them. A 1.4 MB
/// book would take seconds to set in full, and the reader only ever shows one
/// page at a time; jumping backwards just walks forward from the start again.
class BookPager {
  BookPager({
    required this.text,
    required this.style,
    required this.box,
    required this.dir,
    this.textScaler = TextScaler.noScaling,
  });

  final String text;
  final TextStyle style;
  final Size box;
  final TextDirection dir;
  final TextScaler textScaler;

  final List<TextRange> _pages = [];

  /// Where each computed page starts in the text. Persisted by the reader so a
  /// long book does not have to be laid out from the first page again.
  List<int> get starts => _pages.map((r) => r.start).toList();

  /// Rebuilds the pages from starts saved on an earlier visit. Only the starts
  /// are kept, so a page's end is the next page's start: the reader shows the
  /// same text, with the whitespace between pages left at the end of the page.
  /// The last restored page is set again with the real style so the walk can
  /// carry on from it.
  void restore(List<int> starts) {
    if (starts.isEmpty) return;
    _pages.clear();
    for (var i = 0; i < starts.length; i++) {
      final start = starts[i];
      if (start < 0 || start > text.length) {
        _pages.clear();
        return;
      }
      if (i > 0 && start <= starts[i - 1]) {
        _pages.clear();
        return;
      }
    }
    for (var i = 0; i < starts.length - 1; i++) {
      _pages.add(TextRange(start: starts[i], end: starts[i + 1]));
    }
    final last = starts.last;
    _pages.add(TextRange(start: last, end: last >= text.length ? text.length : _fit(last)));
  }

  /// The page holding this character offset, or -1 when it is past the pages
  /// computed so far.
  int pageForOffset(int offset) {
    var lo = 0;
    var hi = _pages.length - 1;
    var found = -1;
    while (lo <= hi) {
      final mid = (lo + hi) ~/ 2;
      if (_pages[mid].start <= offset) {
        found = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    if (found < 0) return -1;
    return offset < _pages[found].end ? found : -1;
  }

  int get computed => _pages.length;
  bool get exhausted => _pages.isNotEmpty && _pages.last.end >= text.length;

  /// A page worth of text, computing pages up to [i] if needed.
  TextRange pageAt(int i) {
    while (_pages.length <= i) {
      _setNext();
      if (_pages.length > i && _pages.last.start >= text.length) break;
    }
    return _pages[i];
  }

  String textOf(int i) {
    final r = pageAt(i);
    return text.substring(r.start, r.end);
  }

  /// Rough page count for a scrollbar-free reader: an estimate is enough to
  /// size the page stack, and [exhausted] corrects it at the end.
  int get estimate {
    if (_pages.isEmpty) pageAt(0);
    final perPage = _pages.first.end - _pages.first.start;
    if (perPage <= 0) return 1;
    return (text.length / perPage).ceil().clamp(1, 100000);
  }

  void _setNext() {
    var start = _pages.isEmpty ? 0 : _pages.last.end;
    while (start < text.length && (text[start] == '\n' || text[start] == ' ')) {
      start++;
    }
    if (start >= text.length) {
      _pages.add(TextRange(start: text.length, end: text.length));
      return;
    }
    _pages.add(TextRange(start: start, end: _fit(start)));
  }

  int _fit(int start) {
    // One layout of a generous window, then ask the painter which character
    // sits at the bottom edge of the page. That is far cheaper than a binary
    // search per page, which matters when a 3,000-page book has to be walked
    // forward to a remembered page.
    var windowEnd = (start + 1600).clamp(0, text.length);
    var tp = _layout(text.substring(start, windowEnd));
    while (windowEnd < text.length && tp.height <= box.height) {
      windowEnd = (windowEnd + 1600).clamp(0, text.length);
      tp = _layout(text.substring(start, windowEnd));
    }
    if (tp.height <= box.height) return text.length;

    final probe = tp.getPositionForOffset(Offset(dir == TextDirection.rtl ? 0 : box.width, box.height));
    var end = (start + probe.offset).clamp(start + 1, windowEnd);
    if (end < text.length) {
      var cut = end;
      while (cut > start && text[cut] != ' ' && text[cut] != '\n') {
        cut--;
      }
      // Only break at a word if that leaves a real page; a single unbroken
      // word longer than the page keeps its overflow instead of looping.
      if (cut > start + 30) end = cut;
    }
    return end;
  }

  TextPainter _layout(String s) => TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: dir,
        textScaler: textScaler,
      )..layout(maxWidth: box.width);

  double _height(String s) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: dir,
      textScaler: textScaler,
    )..layout(maxWidth: box.width);
    return tp.height;
  }
}
