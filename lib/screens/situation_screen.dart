import 'package:flutter/material.dart';

import '../data.dart';
import '../theme.dart';
import '../widgets/analysis.dart';

class SituationScreen extends StatefulWidget {
  final Situation situation;
  final Progress progress;
  final Future<void> Function() onChanged;
  final int? initialPick;
  const SituationScreen({
    super.key,
    required this.situation,
    required this.progress,
    required this.onChanged,
    this.initialPick,
  });

  @override
  State<SituationScreen> createState() => _SituationScreenState();
}

class _SituationScreenState extends State<SituationScreen> {
  int? selected;
  bool mission = false;

  @override
  void initState() {
    super.initState();
    selected = widget.progress.chosen[widget.situation.id] ?? widget.initialPick;
    mission = widget.progress.missionDone(widget.situation.id);
  }

  Future<void> choose(int i) async {
    setState(() => selected = i);
    widget.progress.answer(widget.situation, i, DateTime.now());
    await widget.onChanged();
  }

  Future<void> toggleMission() async {
    setState(() => mission = !mission);
    if (mission) {
      widget.progress.doMission(widget.situation.id, DateTime.now());
      await widget.onChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.situation;
    final trackName = switch (s.track) {
      'people' => 'الناس',
      'body' => 'الجسم',
      'situations' => 'المواقف',
      _ => 'التفكير',
    };
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward, color: Pal.muted),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(trackName, style: const TextStyle(fontSize: 14, color: Pal.muted)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          Text(s.title, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1.25)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Pal.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Pal.line),
            ),
            child: Text(s.scene, style: const TextStyle(fontSize: 17, height: 1.85, color: Pal.text)),
          ),
          const SizedBox(height: 24),
          Text(s.question, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Pal.accent)),
          const SizedBox(height: 12),
          for (var i = 0; i < s.options.length; i++) _optionCard(i),
          if (selected != null) ...[
            const SizedBox(height: 22),
            _verdictCard(),
            const SizedBox(height: 14),
            _missionCard(),
            const SizedBox(height: 26),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('خلصت', style: TextStyle(color: Pal.muted, fontSize: 15)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _optionCard(int i) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: selected != null ? null : () => choose(i),
        child: OptionAnalysis(
          option: widget.situation.options[i],
          index: i,
          chosen: selected == i,
          revealed: selected != null,
        ),
      ),
    );
  }

  Widget _verdictCard() => VerdictCard(verdict: widget.situation.verdict);

  Widget _missionCard() => MissionCard(
        mission: widget.situation.mission,
        done: mission,
        onTap: toggleMission,
      );
}
