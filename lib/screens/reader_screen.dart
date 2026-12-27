import 'package:flutter/material.dart';

import '../books.dart';
import '../theme.dart';

/// Reads one book inside the app. The text is downloaded on first open and
/// kept, and where he stopped is remembered and restored.
class ReaderScreen extends StatefulWidget {
  final Book book;

  /// Test seam: render this text instead of downloading, so the layout can be
  /// checked at the smallest width without the network.
  final String? sampleText;

  const ReaderScreen({super.key, required this.book, this.sampleText});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final _scroll = ScrollController();
  List<String> _paragraphs = const [];
  bool _loading = true;
  bool _failed = false;
  double _saved = 0;
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_remember);
    _open();
  }

  @override
  void dispose() {
    _scroll.removeListener(_remember);
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _open({bool force = false}) async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    _saved = await BookStore.position(widget.book);
    try {
      final text = widget.sampleText ?? await BookStore.text(widget.book, force: force);
      final parts = text
          .split(RegExp(r'\n{2,}'))
          .map((p) => p.replaceAll('\n', ' ').trim())
          .where((p) => p.isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() {
        _paragraphs = parts;
        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _restore());
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _restore() {
    if (_restored || !_scroll.hasClients || _saved <= 0) return;
    _restored = true;
    final max = _scroll.position.maxScrollExtent;
    _scroll.jumpTo((_saved * max).clamp(0, max));
  }

  void _remember() {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    if (max <= 0) return;
    BookStore.savePosition(widget.book, _scroll.offset / max);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.book;
    final rtl = b.lang == 'ar';
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: Icon(rtl ? Icons.arrow_forward : Icons.arrow_back, color: Pal.muted),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(
            b.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, color: Pal.muted),
          ),
        ),
        body: _body(b),
      ),
    );
  }

  Widget _body(Book b) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(height: 14),
            Text(
              'بينزل أول مرة، ثانية واحدة…',
              style: const TextStyle(fontSize: 14, color: Pal.muted),
            ),
          ],
        ),
      );
    }
    if (_failed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'الكتاب مش راضي ينزل. يمكن النت قطع.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15.5, height: 1.8),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => _open(force: true),
                child: const Text('جرّب تاني'),
              ),
            ],
          ),
        ),
      );
    }
    final rtl = b.lang == 'ar';
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      itemCount: _paragraphs.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) return _head(b, rtl);
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(
            _paragraphs[i - 1],
            textAlign: TextAlign.start,
            style: TextStyle(
              fontSize: rtl ? 17 : 16,
              height: rtl ? 2.0 : 1.75,
              color: Pal.text,
            ),
          ),
        );
      },
    );
  }

  Widget _head(Book b, bool rtl) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: rtl ? CrossAxisAlignment.start : CrossAxisAlignment.start,
        children: [
          Text(b.author, style: const TextStyle(fontSize: 13.5, color: Pal.muted)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Pal.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Pal.line),
            ),
            child: Text(
              rtl ? '${b.licence}\nاتفحص: ${b.checked}' : '${b.licence}\nChecked: ${b.checkedEn}',
              style: const TextStyle(fontSize: 11.5, height: 1.7, color: Pal.muted),
            ),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}
