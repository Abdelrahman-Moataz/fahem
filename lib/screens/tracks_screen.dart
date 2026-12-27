import 'package:flutter/material.dart';

import '../data.dart';
import '../theme.dart';
import 'conversation_screen.dart';
import 'situation_screen.dart';

class TracksScreen extends StatelessWidget {
  final Content content;
  final Progress progress;
  final Future<void> Function() onChanged;

  const TracksScreen({
    super.key,
    required this.content,
    required this.progress,
    required this.onChanged,
  });

  Future<void> _open(BuildContext context, Situation s) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => s.exchange != null
            ? ConversationScreen(situation: s, progress: progress, onChanged: onChanged)
            : SituationScreen(situation: s, progress: progress, onChanged: onChanged),
      ),
    );
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        const Text('أربع مسارات', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text(
          'كل مسار خمس مواقف. مفيش ترتيب، بس اللي بيتكرر عليك أكتر ابدأ بيه.',
          style: TextStyle(fontSize: 15, height: 1.7, color: Pal.muted),
        ),
        const SizedBox(height: 22),
        for (final t in content.tracks) _trackCard(context, t),
      ],
    );
  }

  Widget _trackCard(BuildContext context, Track t) {
    final items = content.ofTrack(t.id);
    final done = items.where((s) => progress.answered(s.id)).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        decoration: BoxDecoration(
          color: Pal.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Pal.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(t.line, style: const TextStyle(fontSize: 13.5, color: Pal.muted)),
                      ],
                    ),
                  ),
                  Text('$done/${items.length}', style: const TextStyle(fontSize: 14, color: Pal.accent)),
                ],
              ),
            ),
            for (final s in items)
              InkWell(
                onTap: () => _open(context, s),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Pal.line)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        progress.answered(s.id) ? Icons.check_circle : Icons.circle_outlined,
                        size: 17,
                        color: progress.answered(s.id) ? Pal.win : Pal.muted,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          s.title,
                          style: TextStyle(
                            fontSize: 15.5,
                            color: progress.answered(s.id) ? Pal.muted : Pal.text,
                          ),
                        ),
                      ),
                      const Icon(Icons.arrow_back_ios_new, size: 11, color: Pal.muted),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}
