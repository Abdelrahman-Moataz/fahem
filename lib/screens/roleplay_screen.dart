import 'package:flutter/material.dart';

import '../ai.dart';
import '../data.dart';
import '../theme.dart';
import 'conversation_screen.dart';

class RoleplayScreen extends StatefulWidget {
  final Content content;
  final Progress? progress;
  final Future<void> Function()? onChanged;
  const RoleplayScreen({super.key, required this.content, this.progress, this.onChanged});

  @override
  State<RoleplayScreen> createState() => _RoleplayScreenState();
}

class _Bubble {
  final bool mine;
  final String text;
  final String won;
  final String lost;
  final String next;
  _Bubble(this.mine, this.text, {this.won = '', this.lost = '', this.next = ''});
}

class _RoleplayScreenState extends State<RoleplayScreen> {
  final _situation = TextEditingController();
  final _other = TextEditingController();
  final _reply = TextEditingController();
  final _scroll = ScrollController();

  final List<_Bubble> _chat = [];
  bool _started = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _situation.dispose();
    _other.dispose();
    _reply.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<Map<String, String>> get _history =>
      _chat.map((b) => {'role': b.mine ? 'me' : 'them', 'text': b.text}).toList();

  Future<void> _send(String message) async {
    if (_busy) return;
    if (message.trim().isEmpty && _started) return;
    setState(() {
      _busy = true;
      _error = null;
      if (message.trim().isNotEmpty) _chat.add(_Bubble(true, message.trim()));
    });
    _reply.clear();
    final res = await Roleplay.send(
      situation: _situation.text.trim(),
      other: _other.text.trim(),
      history: _history,
      message: message.trim(),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res.ok) {
        _started = true;
        _chat.add(_Bubble(false, res.reply!, won: res.won, lost: res.lost, next: res.next));
      } else {
        _error = res.reason;
      }
    });
    _scrollDown();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _reset() {
    setState(() {
      _chat.clear();
      _started = false;
      _error = null;
      _busy = false;
      _situation.clear();
      _other.clear();
    });
  }

  String get _errorText => switch (_error) {
        'no_endpoint' => 'الدور الحر محتاج اتصال، ولسه مش متوصل في النسخة دي.',
        'unreachable' => 'الخدمة مش رادة دلوقتي. جرّب تاني بعد شوية.',
        'empty' => 'رد فاضي. جرّب تاني.',
        _ => 'حصلت مشكلة. جرّب تاني.',
      };

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text('الدور', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
              ),
              if (_started)
                TextButton(onPressed: _reset, child: const Text('من الأول', style: TextStyle(color: Pal.muted))),
            ],
          ),
        ),
        Expanded(
          child: !Roleplay.wired
              ? _offlineView()
              : (_started ? _chatView() : _setupView()),
        ),
      ],
    );
  }

  /// No model yet. Rather than a dead screen, this says what does work and
  /// opens the situations that already run as a conversation.
  Widget _offlineView() {
    final playable = widget.content.situations.where((s) => s.exchange != null).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Pal.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Pal.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'الدور الحر لسه مش متوصل',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Text(
                'النسخة دي بتلعب المواقف اللي في المسارات: انت بتكتب ردك بكلامك، '
                'والطرف التاني بيرد عليك، والمشهد بيكمل دورين قبل التحليل.\n'
                'انما تكتب موقف من عندك من الأول، ده محتاج الذكاء الاصطناعي، وهيتفتح لما يتوصل.',
                style: const TextStyle(fontSize: 15, height: 1.9, color: Pal.text),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const Text('جرّب واحد من دول', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        for (final s in playable)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ConversationScreen(
                    situation: s,
                    progress: widget.progress ?? Progress(),
                    onChanged: widget.onChanged ?? () async {},
                  ),
                ));
                widget.onChanged?.call();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: Pal.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Pal.line),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.forum_outlined, size: 18, color: Pal.accent),
                    const SizedBox(width: 12),
                    Expanded(child: Text(s.title, style: const TextStyle(fontSize: 15.5))),
                    const Icon(Icons.arrow_back_ios_new, size: 12, color: Pal.muted),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _setupView() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        const Text(
          'اكتب موقف حصل لك أو خايف يحصل. هتلعب انت، والطرف التاني هيلعبه الدور، وبعد كل رد بتقوله هتعرف كسبك إيه وخسرك إيه.',
          style: TextStyle(fontSize: 15.5, height: 1.85, color: Pal.muted),
        ),
        const SizedBox(height: 20),
        _field(_situation, 'الموقف', 'مثال: مديري في الاجتماع قال إن التحليل بتاعه، وكل الفريق كان موجود.', 5),
        const SizedBox(height: 14),
        _field(_other, 'مين الطرف التاني؟', 'مديري، صاحبي، عمتي…', 1),
        const SizedBox(height: 22),
        FilledButton(
          onPressed: _busy ? null : () => _send(''),
          child: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('ابدأ الدور'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(_errorText, style: const TextStyle(color: Pal.cost, fontSize: 14)),
        ],
        const SizedBox(height: 26),
        const Text('أمثلة تبدأ بيها', style: TextStyle(fontSize: 14, color: Pal.muted)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            'مديري بياخد فضل شغلي',
            'صاحبي بيرد فلوس متأخرة',
            'حد بيتنمّر عليّ في قعدة',
            'أبويا بيقارنّي بابن خالتي',
          ]
              .map((e) => ActionChip(
                    backgroundColor: Pal.card,
                    side: const BorderSide(color: Pal.line),
                    label: Text(e, style: const TextStyle(fontSize: 13.5)),
                    onPressed: () {
                      _situation.text = e;
                      setState(() {});
                    },
                  ))
              .toList(),
        ),
      ],
    );
  }

  Widget _field(TextEditingController c, String label, String hint, int lines) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 14, color: Pal.muted)),
        const SizedBox(height: 6),
        TextField(
          controller: c,
          minLines: lines,
          maxLines: lines + 2,
          style: const TextStyle(fontSize: 16, height: 1.7),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Pal.muted, fontSize: 14.5),
            filled: true,
            fillColor: Pal.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Pal.line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Pal.line),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Pal.accent),
            ),
          ),
        ),
      ],
    );
  }

  Widget _chatView() {
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              for (final b in _chat) _bubble(b),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(_errorText, style: const TextStyle(color: Pal.cost, fontSize: 14)),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Pal.line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _reply,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (v) => _send(v),
                  style: const TextStyle(fontSize: 16),
                  decoration: InputDecoration(
                    hintText: 'ترد إزاي؟',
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
                onPressed: _busy ? null : () => _send(_reply.text),
                icon: const Icon(Icons.send, size: 18),
                style: IconButton.styleFrom(backgroundColor: Pal.accent, foregroundColor: const Color(0xFF241A0C)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bubble(_Bubble b) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: b.mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 300),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: b.mine ? Pal.accent.withValues(alpha: 0.16) : Pal.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: b.mine ? Pal.accent.withValues(alpha: 0.3) : Pal.line),
            ),
            child: Text(b.text, style: const TextStyle(fontSize: 16, height: 1.7)),
          ),
          if (!b.mine && (b.won.isNotEmpty || b.lost.isNotEmpty))
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(14),
              constraints: const BoxConstraints(maxWidth: 330),
              decoration: BoxDecoration(
                color: Pal.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Pal.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (b.won.isNotEmpty) _analysisLine('كسبت', b.won, Pal.win),
                  if (b.lost.isNotEmpty) _analysisLine('خسرت', b.lost, Pal.cost),
                  if (b.next.isNotEmpty) _analysisLine('أحسن رد', b.next, Pal.accent),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _analysisLine(String label, String body, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(fontFamily: 'Tajawal', fontSize: 14.5, height: 1.7, color: Pal.text),
          children: [
            TextSpan(text: '$label: ', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
            TextSpan(text: body),
          ],
        ),
      ),
    );
  }
}
