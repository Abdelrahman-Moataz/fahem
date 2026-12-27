import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

class Option {
  final String text;
  final String wins;
  final String costs;
  const Option({required this.text, required this.wins, required this.costs});

  factory Option.fromJson(Map<String, dynamic> j) =>
      Option(text: j['text'] as String, wins: j['wins'] as String, costs: j['costs'] as String);
}

/// A situation that runs as a conversation: the other person opens it, and
/// each of the written responses has the line he answers with. The typed reply
/// is matched to the closest one, so the scene continues before any analysis.
class Exchange {
  final String other;
  final String opening;
  final List<String> replies;
  const Exchange({required this.other, required this.opening, required this.replies});

  factory Exchange.fromJson(Map<String, dynamic> j) => Exchange(
        other: j['other'] as String,
        opening: j['opening'] as String,
        replies: (j['replies'] as List).map((e) => e as String).toList(),
      );
}

class Situation {
  final String id;
  final String track;
  final String title;
  final String scene;
  final String question;
  final List<Option> options;
  final int strongest;
  final String verdict;
  final String mission;
  final Exchange? exchange;

  const Situation({
    required this.id,
    required this.track,
    required this.title,
    required this.scene,
    required this.question,
    required this.options,
    required this.strongest,
    required this.verdict,
    required this.mission,
    this.exchange,
  });

  factory Situation.fromJson(Map<String, dynamic> j) => Situation(
        id: j['id'] as String,
        track: j['track'] as String,
        title: j['title'] as String,
        scene: j['scene'] as String,
        question: j['question'] as String,
        options: (j['options'] as List).map((e) => Option.fromJson(e as Map<String, dynamic>)).toList(),
        strongest: j['strongest'] as int,
        verdict: j['verdict'] as String,
        mission: j['mission'] as String,
        exchange: j['exchange'] == null ? null : Exchange.fromJson(j['exchange'] as Map<String, dynamic>),
      );
}

class Track {
  final String id;
  final String name;
  final String line;
  const Track({required this.id, required this.name, required this.line});
}

class Content {
  final List<Track> tracks;
  final List<Situation> situations;
  const Content({required this.tracks, required this.situations});

  static Future<Content> load() async {
    final raw = await rootBundle.loadString('assets/data/situations.json');
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return Content(
      tracks: (map['tracks'] as List).map((e) {
        final t = e as Map<String, dynamic>;
        return Track(id: t['id'] as String, name: t['name'] as String, line: t['line'] as String);
      }).toList(),
      situations: (map['situations'] as List)
          .map((e) => Situation.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  List<Situation> ofTrack(String id) => situations.where((s) => s.track == id).toList();
  Situation? byId(String id) {
    for (final s in situations) {
      if (s.id == id) return s;
    }
    return null;
  }
}

/// What the app remembers between runs: what he answered, what he did, and
/// when each situation comes back for a second look.
class Progress {
  static const _key = 'fahem.progress.v1';
  static const List<int> intervals = [1, 3, 7, 21, 45];

  final Map<String, int> chosen; // situation id -> option index
  final Map<String, int> box; // situation id -> repetition box 0..4
  final Map<String, DateTime> due; // situation id -> review date
  final Map<String, DateTime> missions; // situation id -> done at
  final Set<String> days; // yyyy-mm-dd with any activity
  int streak;

  Progress({
    Map<String, int>? chosen,
    Map<String, int>? box,
    Map<String, DateTime>? due,
    Map<String, DateTime>? missions,
    Set<String>? days,
    this.streak = 0,
  })  : chosen = chosen ?? {},
        box = box ?? {},
        due = due ?? {},
        missions = missions ?? {},
        days = days ?? {};

  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  bool answered(String id) => chosen.containsKey(id);
  bool missionDone(String id) => missions.containsKey(id);

  /// Situations answered once and due again today or earlier.
  List<String> reviewsDue(DateTime now) {
    final out = <String>[];
    due.forEach((id, when) {
      if (!when.isAfter(now)) out.add(id);
    });
    out.sort((a, b) => due[a]!.compareTo(due[b]!));
    return out;
  }

  void answer(Situation s, int option, DateTime now) {
    final first = !chosen.containsKey(s.id);
    chosen[s.id] = option;
    final b = box[s.id] ?? 0;
    if (first) {
      box[s.id] = 1;
      due[s.id] = now.add(Duration(days: intervals[1]));
    } else {
      final nb = b >= intervals.length - 1 ? b : b + 1;
      box[s.id] = nb;
      due[s.id] = now.add(Duration(days: intervals[nb]));
    }
    touchDay(now);
  }

  void doMission(String id, DateTime now) {
    missions[id] = now;
    touchDay(now);
  }

  /// Streak counts a day once, and only carries over from yesterday or today.
  void touchDay(DateTime now) {
    final key = dayKey(now);
    if (days.contains(key)) return;
    final yesterday = dayKey(now.subtract(const Duration(days: 1)));
    streak = days.contains(yesterday) ? streak + 1 : 1;
    days.add(key);
  }

  Map<String, dynamic> toJson() => {
        'chosen': chosen,
        'box': box,
        'due': due.map((k, v) => MapEntry(k, v.millisecondsSinceEpoch)),
        'missions': missions.map((k, v) => MapEntry(k, v.millisecondsSinceEpoch)),
        'days': days.toList(),
        'streak': streak,
      };

  static Progress fromJson(Map<String, dynamic> j) {
    DateTime? dt(dynamic v) => v == null ? null : DateTime.fromMillisecondsSinceEpoch(v as int);
    return Progress(
      chosen: (j['chosen'] as Map?)?.map((k, v) => MapEntry(k as String, v as int)) ?? {},
      box: (j['box'] as Map?)?.map((k, v) => MapEntry(k as String, v as int)) ?? {},
      due: (j['due'] as Map?)?.map((k, v) => MapEntry(k as String, dt(v)!)) ?? {},
      missions: (j['missions'] as Map?)?.map((k, v) => MapEntry(k as String, dt(v)!)) ?? {},
      days: ((j['days'] as List?) ?? const []).map((e) => e as String).toSet(),
      streak: (j['streak'] as int?) ?? 0,
    );
  }

  static Future<Progress> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return Progress();
    try {
      return Progress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return Progress();
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(toJson()));
  }
}
