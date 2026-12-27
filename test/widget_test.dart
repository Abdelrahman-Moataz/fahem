import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fahem/data.dart';
import 'package:fahem/main.dart';

Content contentFromDisk() {
  final raw = File('assets/data/situations.json').readAsStringSync();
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('twenty situations, five per track, three responses each', () {
    final c = contentFromDisk();
    expect(c.situations.length, 20);
    expect(c.tracks.length, 4);
    for (final t in c.tracks) {
      expect(c.ofTrack(t.id).length, 5, reason: t.id);
    }
    for (final s in c.situations) {
      expect(s.options.length, 3, reason: s.id);
      expect(s.strongest, inInclusiveRange(0, 2), reason: s.id);
      expect(s.scene.length, greaterThan(80), reason: s.id);
      expect(s.verdict.length, greaterThan(80), reason: s.id);
      expect(s.mission, isNotEmpty, reason: s.id);
      for (final o in s.options) {
        expect(o.text.length, greaterThan(10), reason: s.id);
        expect(o.wins.length, greaterThan(20), reason: s.id);
        expect(o.costs.length, greaterThan(20), reason: s.id);
      }
    }
  });

  testWidgets('home shows today and the streak', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(FahemApp(content: contentFromDisk(), progress: Progress(), shelf: const []));
    await tester.pumpAndSettle();
    expect(find.text('فاهم'), findsOneWidget);
    expect(find.text('النهاردة'), findsWidgets);
    expect(find.text('افتح الموقف'), findsOneWidget);
  });

  test('answering a situation schedules a review and starts the streak', () {
    final c = contentFromDisk();
    final p = Progress();
    final now = DateTime(2026, 12, 26, 17);
    p.answer(c.situations.first, 1, now);
    expect(p.answered(c.situations.first.id), isTrue);
    expect(p.streak, 1);
    expect(p.reviewsDue(now), isEmpty);
    expect(p.reviewsDue(now.add(const Duration(days: 3))), isNotEmpty);
  });
}
