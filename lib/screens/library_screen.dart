import 'package:flutter/material.dart';

import '../books.dart';
import '../data.dart';
import '../theme.dart';
import 'reader_screen.dart';

/// The library: books tied to the tracks. Every one of them opens inside the
/// reader, so the shelf never sends him out of the app.
class LibraryScreen extends StatelessWidget {
  final List<Book> books;
  final Content content;
  const LibraryScreen({super.key, required this.books, required this.content});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
      children: [
        const Text(
          'مكتبة',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text(
          'كتب كل واحدة فيها حاجة تتعمل، مش قايمة مشهورين. اللي مكتوب عليه «جوه التطبيق» بيتقرا هنا وانت أوفلاين.',
          style: TextStyle(fontSize: 14, height: 1.8, color: Pal.muted),
        ),
        const SizedBox(height: 22),
        for (final t in content.tracks) ..._track(context, t),
      ],
    );
  }

  List<Widget> _track(BuildContext context, Track t) {
    final items = books.where((b) => b.track == t.id).toList();
    if (items.isEmpty) return const [];
    return [
      Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: trackColor(t.id),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            t.name,
            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 8),
          Text(
            '${items.length}',
            style: const TextStyle(fontSize: 13, color: Pal.muted),
          ),
        ],
      ),
      const SizedBox(height: 12),
      for (final b in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _card(context, b, t.id),
        ),
      const SizedBox(height: 14),
    ];
  }

  Widget _card(BuildContext context, Book b, String track) {
    final tc = trackColor(track);
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _open(context, b),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Pal.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Pal.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    b.title,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: tc.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    b.lang == 'ar' ? 'عربي' : 'EN',
                    style: TextStyle(fontSize: 11, color: tc),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              b.died.isEmpty ? b.author : '${b.author} · ${b.died}',
              style: const TextStyle(fontSize: 12.5, color: Pal.muted),
            ),
            const SizedBox(height: 10),
            Text(b.note, style: const TextStyle(fontSize: 14.5, height: 1.85)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Pal.card,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 3),
                    child: Icon(Icons.play_arrow, size: 15, color: Pal.accent),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      b.action,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.8,
                        color: Pal.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.menu_book_outlined, size: 14, color: tc),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'جوه التطبيق · بينزل أول مرة',
                    style: TextStyle(fontSize: 12, color: tc),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, Book b) async {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ReaderScreen(book: b)));
  }
}
