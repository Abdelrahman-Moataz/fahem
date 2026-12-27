import 'package:flutter/material.dart';

import '../data.dart';
import '../theme.dart';
import 'conversation_screen.dart';
import 'situation_screen.dart';

class TodayScreen extends StatelessWidget {
  final Content content;
  final Progress progress;
  final Future<void> Function() onChanged;
  final VoidCallback onOpenTracks;
  final VoidCallback onOpenRoleplay;

  const TodayScreen({
    super.key,
    required this.content,
    required this.progress,
    required this.onChanged,
    required this.onOpenTracks,
    required this.onOpenRoleplay,
  });

  Situation _today(DateTime now) {
    for (final s in content.situations) {
      if (!progress.answered(s.id)) return s;
    }
    final due = progress.reviewsDue(now);
    if (due.isNotEmpty) return content.byId(due.first) ?? content.situations.first;
    return content.situations.first;
  }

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
    final now = DateTime.now();
    final s = _today(now);
    final reviews = progress.reviewsDue(now);
    final done = progress.chosen.length;
    final total = content.situations.length;
    final trackName = {
      'people': 'الناس',
      'body': 'الجسم',
      'situations': 'المواقف',
      'thinking': 'التفكير',
    }[s.track]!;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Row(
          children: [
            const Text('فاهم', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Pal.accent)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Pal.card,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Pal.line),
              ),
              child: Row(
                children: [
                  const Icon(Icons.local_fire_department, size: 16, color: Pal.accent),
                  const SizedBox(width: 6),
                  Text('${progress.streak}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        const Text('النهاردة', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, height: 1.2)),
        const SizedBox(height: 6),
        const Text(
          'موقف واحد، تلات ردود، وتحليل كل واحد فيهم.\nدقيقتين، ومهمة صغيرة تعملها في يومك.',
          style: TextStyle(fontSize: 15.5, height: 1.8, color: Pal.muted),
        ),
        const SizedBox(height: 22),
        InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => _open(context, s),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFF2A2118), Color(0xFF1C1713)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Pal.accent.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Pal.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(trackName, style: const TextStyle(fontSize: 12.5, color: Pal.accent)),
                    ),
                    const Spacer(),
                    Text(
                      progress.answered(s.id) ? 'مراجعة' : 'موقف النهاردة',
                      style: const TextStyle(fontSize: 12.5, color: Pal.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(s.title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, height: 1.3)),
                const SizedBox(height: 10),
                Text(
                  s.scene,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15.5, height: 1.8, color: Pal.muted),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    FilledButton(onPressed: () => _open(context, s), child: const Text('افتح الموقف')),
                    const Spacer(),
                    const Icon(Icons.arrow_back, size: 18, color: Pal.accent),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        _progressRow(done, total),
        if (reviews.isNotEmpty) ...[
          const SizedBox(height: 26),
          const Text('مستنية ترجع لك', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (final id in reviews.take(3))
            if (content.byId(id) != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _open(context, content.byId(id)!),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: Pal.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Pal.line),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.replay, size: 18, color: Pal.muted),
                        const SizedBox(width: 10),
                        Expanded(child: Text(content.byId(id)!.title, style: const TextStyle(fontSize: 15.5))),
                        const Icon(Icons.arrow_back_ios_new, size: 12, color: Pal.muted),
                      ],
                    ),
                  ),
                ),
              ),
        ],
        const SizedBox(height: 26),
        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onOpenRoleplay,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Pal.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Pal.line),
            ),
            child: Row(
              children: [
                const Icon(Icons.forum_outlined, color: Pal.accent),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('موقف حصل لك؟', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
                      SizedBox(height: 4),
                      Text(
                        'اكتبه، والطرف التاني هيلعبه، وهتعرف كل رد كسبك إيه وخسرك إيه.',
                        style: TextStyle(fontSize: 14, height: 1.6, color: Pal.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: TextButton(
            onPressed: onOpenTracks,
            child: const Text('شوف العشرين موقف', style: TextStyle(color: Pal.muted, fontSize: 14)),
          ),
        ),
      ],
    );
  }

  Widget _progressRow(int done, int total) {
    return Container(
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
            children: [
              Text('$done من $total موقف', style: const TextStyle(fontSize: 14.5, color: Pal.text)),
              const Spacer(),
              Text('${(done / total * 100).round()}%', style: const TextStyle(fontSize: 14.5, color: Pal.accent)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: done / total,
              minHeight: 6,
              backgroundColor: Pal.line,
              valueColor: const AlwaysStoppedAnimation(Pal.accent),
            ),
          ),
        ],
      ),
    );
  }
}
