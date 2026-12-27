import 'data.dart';

/// What a reply is doing, in the coarse way the app can tell without a model.
enum Move { confront, deflect, apologise, ask, joke, escalate, withdraw }

/// The typed reply matched to one of the three written responses.
class Match {
  final int option;
  final Move move;
  final bool sure;
  const Match(this.option, this.move, this.sure);
}

const _moveWords = <Move, List<String>>{
  Move.confront: ['مش هسكت', 'مش هعمل', 'لأ', 'لازم', 'عايز', 'محتاج', 'أنا اللي', 'مش موافق', 'مرفوض', 'مش صح'],
  Move.deflect: ['بعدين', 'مش دلوقتي', 'خلاص', 'معلش', 'مش مهم', 'سيبها', 'مش وقته', 'أجل'],
  Move.apologise: ['آسف', 'اسف', 'حقك علي', 'غلطت', 'معلش أنا', 'أعتذر', 'اعتذر'],
  Move.ask: ['؟', 'ليه', 'إزاي', 'ازاي', 'إيه', 'ايه', 'مين', 'كام', 'امتى', 'فين', 'تحب'],
  Move.joke: ['هه', 'بضحك', 'بمزح', '😂', '😄', 'نكتة'],
  Move.escalate: ['هزعل', 'هطلع', 'هقول', 'هديك', 'برة', 'هسيب', 'هبلغ', 'هشتكي'],
  Move.withdraw: ['ماشي', 'تمام', 'خلاص أنا ماشي', 'سيبني', 'مش عايز أكمل', 'أقوم'],
};

String normalise(String s) => s
    .replaceAll(RegExp(r'[إأآا]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'[^\u0600-\u06FF\s]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

Set<String> _tokens(String s) =>
    normalise(s).split(' ').where((w) => w.length > 1).toSet();

Move moveOf(String text) {
  final n = normalise(text);
  var best = Move.confront;
  var score = 0;
  _moveWords.forEach((move, words) {
    var hits = 0;
    for (final w in words) {
      if (n.contains(normalise(w))) hits++;
    }
    if (hits > score) {
      score = hits;
      best = move;
    }
  });
  return best;
}

/// Which of the three written responses this reply is closest to, by shared
/// words, with the move as a tie-breaker: a confronting reply lands on a
/// confronting option. Deliberately simple and explainable - it says "your
/// reply is closest to ب", it does not pretend to understand the sentence.
Match matchReply(String text, Situation s) {
  final mine = _tokens(text);
  final move = moveOf(text);
  var best = 0;
  var bestScore = -1.0;
  for (var i = 0; i < s.options.length; i++) {
    final theirs = _tokens(s.options[i].text);
    final overlap = mine.intersection(theirs).length.toDouble();
    final prior = _optionMove(s, i) == move ? 0.8 : 0.0;
    final score = overlap + prior;
    if (score > bestScore) {
      bestScore = score;
      best = i;
    }
  }
  return Match(best, move, bestScore >= 1.0);
}

/// The move each written response is closest to, read off its own words.
Move _optionMove(Situation s, int i) => moveOf(s.options[i].text);

const _closings = <Move, String>{
  Move.confront: 'طب ما تهدى شوية، مش كل حاجة خناقة.',
  Move.deflect: 'طيب، سيبها. بس متقولش إني مقدرش.',
  Move.apologise: 'خلاص، متأسفش تاني. أنا مش عايز منك حاجة.',
  Move.ask: 'مش عارف، بصراحة. أنا مش فاهم انت عايز توصل لإيه.',
  Move.joke: 'اضحك، اضحك. أنا شايف إن الموضوع مش مضحك.',
  Move.escalate: 'خلاص كده. أنا مش هكمل الكلام ده.',
  Move.withdraw: 'ماشي، امشي. مش هجري وراك.',
};

String closingFor(Move m) => _closings[m]!;

/// One line back from the other person, plus what the app can say about the
/// reply that caused it. [source] is 'scripted' or 'model', and the screen says
/// which one answered so the app never pretends to be smarter than it is.
class OpponentReply {
  final String text;
  final int? option;
  final String won;
  final String lost;
  final String source;
  const OpponentReply({
    required this.text,
    required this.source,
    this.option,
    this.won = '',
    this.lost = '',
  });
}

/// The seam the model slots into. Everything the conversation screen does goes
/// through this, so swapping the scripted opponent for the model changes one
/// line and no screen.
abstract class Opponent {
  Future<OpponentReply> answer({
    required Situation situation,
    required List<Map<String, String>> history,
    required String message,
    int? pick,
  });
}

class ScriptedOpponent implements Opponent {
  const ScriptedOpponent();

  @override
  Future<OpponentReply> answer({
    required Situation situation,
    required List<Map<String, String>> history,
    required String message,
    int? pick,
  }) async {
    final exchange = situation.exchange!;
    final match = pick != null ? Match(pick, moveOf(message), true) : matchReply(message, situation);
    final first = history.where((t) => t['role'] == 'them').length <= 1;
    if (first) {
      return OpponentReply(
        text: exchange.replies[match.option],
        option: match.option,
        source: 'scripted',
        won: situation.options[match.option].wins,
        lost: situation.options[match.option].costs,
      );
    }
    return OpponentReply(text: closingFor(match.move), option: match.option, source: 'scripted');
  }
}
