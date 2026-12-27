import 'package:flutter/material.dart';

import '../conversation.dart';
import '../data.dart';
import '../theme.dart';
import '../widgets/analysis.dart';

class _Bubble {
  final bool mine;
  final String text;
  _Bubble(this.mine, this.text);
}

/// A situation played as a scene: he answers in his own words, the other person
/// answers back, and only after the exchange does the analysis open.
class ConversationScreen extends StatefulWidget {
  final Situation situation;
  final Progress progress;
  final Future<void> Function() onChanged;
  final Opponent opponent;
  final bool scripted;

  const ConversationScreen({
    super.key,
    required this.situation,
    required this.progress,
    required this.onChanged,
    this.opponent = const ScriptedOpponent(),
    this.scripted = true,
  });

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Bubble> _chat = [];
  int _stage = 0; // 0 first reply, 1 second reply, 2 analysis
  int? _matched;
  bool _busy = false;
  bool _mission = false;

  @override
  void initState() {
    super.initState();
    final s = widget.situation;
    _mission = widget.progress.missionDone(s.id);
    _chat.add(_Bubble(false, s.exchange!.opening));
    final saved = widget.progress.chosen[s.id];
    if (saved != null) {
      _matched = saved;
      _stage = 2;
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<Map<String, String>> get _history =>
      _chat.map((b) => {'role': b.mine ? 'me' : 'them', 'text': b.text}).toList();

  Future<void> _send({String? text, int? pick}) async {
    final said = (text ?? _input.text).trim();
    if (_busy || (said.isEmpty && pick == null)) return;
    final s = widget.situation;
    final message = said.isEmpty ? s.options[pick!].text : said;
    setState(() {
      _busy = true;
      _chat.add(_Bubble(true, message));
      _input.clear();
    });
    final reply = await widget.opponent.answer(
      situation: s,
      history: _history.sublist(0, _history.length - 1),
      message: message,
      pick: pick,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _matched = reply.option ?? _matched;
      _chat.add(_Bubble(false, reply.text));
      if (_stage == 1) {
        _stage = 2;
        widget.progress.answer(s, _matched ?? 0, DateTime.now());
        widget.onChanged();
      } else {
        _stage = 1;
      }
    });
    _scrollDown();
  }

  Future<void> _toggleMission() async {
    setState(() => _mission = !_mission);
    if (_mission) {
      widget.progress.doMission(widget.situation.id, DateTime.now());
      await widget.onChanged();
    }
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.situation;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward, color: Pal.muted),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(s.title, style: const TextStyle(fontSize: 16, color: Pal.muted)),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Pal.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Pal.line),
                  ),
                  child: Text(s.scene, style: const TextStyle(fontSize: 15.5, height: 1.8, color: Pal.text)),
                ),
                const SizedBox(height: 10),
                Text(
                  'اللي بيلعب: ${s.exchange!.other}',
                  style: const TextStyle(fontSize: 12.5, color: Pal.muted),
                ),
                const SizedBox(height: 14),
                for (final b in _chat) _bubble(b),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Center(
                      child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                  ),
                if (_stage == 2) ..._analysis(s),
              ],
            ),
          ),
          if (_stage < 2) _composer(s),
        ],
      ),
    );
  }

  List<Widget> _analysis(Situation s) {
    final chosen = _matched ?? 0;
    return [
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Pal.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Pal.line),
        ),
        child: Text(
          'ردك كان أقرب لـ (${['أ', 'ب', 'ج'][chosen]}). شوف التلاتة، وقارن.',
          style: const TextStyle(fontSize: 14.5, height: 1.7, color: Pal.muted),
        ),
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < s.options.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: OptionAnalysis(option: s.options[i], index: i, chosen: i == chosen, revealed: true),
        ),
      const SizedBox(height: 8),
      VerdictCard(verdict: s.verdict),
      const SizedBox(height: 12),
      MissionCard(mission: s.mission, done: _mission, onTap: _toggleMission),
      const SizedBox(height: 18),
      Center(
        child: TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('خلصت', style: TextStyle(color: Pal.muted, fontSize: 15)),
        ),
      ),
    ];
  }

  Widget _composer(Situation s) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: Pal.line))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_stage == 0) ...[
            const Text('أو ابدأ بواحد من التلاتة', style: TextStyle(fontSize: 12.5, color: Pal.muted)),
            const SizedBox(height: 8),
            for (var i = 0; i < s.options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _busy ? null : () => _send(text: s.options[i].text, pick: i),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Pal.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Pal.line),
                    ),
                    child: Text(
                      s.options[i].text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, height: 1.6),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 3,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  style: const TextStyle(fontSize: 16),
                  decoration: InputDecoration(
                    hintText: _stage == 0 ? 'ترد إيه بكلامك؟' : 'وبعدين؟',
                    hintStyle: const TextStyle(color: Pal.muted, fontSize: 15),
                    filled: true,
                    fillColor: Pal.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(color: Pal.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(color: Pal.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(color: Pal.accent),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _busy ? null : () => _send(),
                icon: const Icon(Icons.send, size: 18),
                style: IconButton.styleFrom(backgroundColor: Pal.accent, foregroundColor: const Color(0xFF241A0C)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// His line sits on one side, the other person's on the other, with a name
  /// and a track-coloured avatar on every turn, so who said what reads at once.
  Widget _bubble(_Bubble b) {
    final s = widget.situation;
    final tc = trackColor(s.track);
    final label = b.mine ? 'انت' : s.exchange!.other;
    final labelColor = b.mine ? Pal.accent : tc;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: b.mine ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          Padding(
            padding: EdgeInsets.only(bottom: 4, right: b.mine ? 0 : 4, left: b.mine ? 4 : 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!b.mine) ...[
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tc.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                      border: Border.all(color: tc.withValues(alpha: 0.35)),
                    ),
                    child: Icon(Icons.person, size: 13, color: tc),
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, height: 1.3, color: labelColor),
                  ),
                ),
              ],
            ),
          ),
          Container(
            constraints: const BoxConstraints(maxWidth: 296),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
            decoration: BoxDecoration(
              color: b.mine ? Pal.accent.withValues(alpha: 0.16) : Pal.card,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(b.mine ? 6 : 18),
                bottomRight: Radius.circular(b.mine ? 18 : 6),
              ),
              border: Border.all(
                color: b.mine ? Pal.accent.withValues(alpha: 0.3) : tc.withValues(alpha: 0.3),
              ),
            ),
            child: Text(b.text, style: const TextStyle(fontSize: 15.5, height: 1.7)),
          ),
        ],
      ),
    );
  }
}
