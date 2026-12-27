import 'package:flutter/material.dart';

import '../data.dart';
import '../theme.dart';

/// One written response and, once the scene is over, what it won and lost.
class OptionAnalysis extends StatelessWidget {
  final Option option;
  final int index;
  final bool chosen;
  final bool revealed;
  const OptionAnalysis({
    super.key,
    required this.option,
    required this.index,
    required this.chosen,
    required this.revealed,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: chosen ? Pal.card : Pal.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: chosen ? Pal.accent : Pal.line, width: chosen ? 1.4 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ['أ', 'ب', 'ج'][index],
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: chosen ? Pal.accent : Pal.muted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(option.text, style: const TextStyle(fontSize: 16.5, height: 1.7))),
            ],
          ),
          if (revealed) ...[
            const SizedBox(height: 12),
            _line('كسبت إيه', option.wins, Pal.win),
            const SizedBox(height: 8),
            _line('خسرت إيه', option.costs, Pal.cost),
          ],
        ],
      ),
    );
  }

  Widget _line(String label, String body, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 7, left: 8),
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(fontFamily: 'Tajawal', fontSize: 15.5, height: 1.75, color: Pal.text),
              children: [
                TextSpan(text: '$label: ', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
                TextSpan(text: body),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class VerdictCard extends StatelessWidget {
  final String verdict;
  const VerdictCard({super.key, required this.verdict});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Pal.accent.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Pal.accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('اللي بيفرق فعلًا', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Pal.accent)),
          const SizedBox(height: 8),
          Text(verdict, style: const TextStyle(fontSize: 16, height: 1.85)),
        ],
      ),
    );
  }
}

class MissionCard extends StatelessWidget {
  final String mission;
  final bool done;
  final VoidCallback onTap;
  const MissionCard({super.key, required this.mission, required this.done, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Pal.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: done ? Pal.win : Pal.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              done ? Icons.check_circle : Icons.radio_button_unchecked,
              color: done ? Pal.win : Pal.muted,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('مهمة النهاردة', style: TextStyle(fontSize: 13, color: Pal.muted, height: 1.6)),
                  const SizedBox(height: 8),
                  Text(
                    mission,
                    style: TextStyle(fontSize: 16, height: 1.7, color: done ? Pal.muted : Pal.text),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
