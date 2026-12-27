import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fahem/data.dart';
import 'package:fahem/screens/roleplay_screen.dart';
import 'package:fahem/screens/situation_screen.dart';
import 'package:fahem/screens/today_screen.dart';
import 'package:fahem/theme.dart';

Content contentFromDisk() {
  final map = jsonDecode(File('assets/data/situations.json').readAsStringSync()) as Map<String, dynamic>;
  return Content(
    tracks: const [],
    situations: (map['situations'] as List).map((e) => Situation.fromJson(e as Map<String, dynamic>)).toList(),
  );
}

Future<void> loadFonts() async {
  for (final f in ['Tajawal-Regular', 'Tajawal-Medium', 'Tajawal-Bold']) {
    final bytes = File('assets/fonts/$f.ttf').readAsBytesSync();
    final loader = FontLoader('Tajawal')..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

Future<void> shoot(WidgetTester tester, Situation s, int pick, String name) async {
  tester.view.physicalSize = const Size(320, 1900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(),
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: SituationScreen(
      situation: s,
      progress: Progress(),
      onChanged: () async {},
      initialPick: pick,
    ),
  ));
  await tester.pumpAndSettle();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final content = contentFromDisk();
  setUpAll(loadFonts);

  testWidgets('longest mission at 320', (tester) async {
    await shoot(tester, content.byId('street-shout')!, 1, 'street-320');
  });
  testWidgets('longest option at 320', (tester) async {
    await shoot(tester, content.byId('silent-treatment')!, 2, 'silent-320');
  });
  testWidgets('longest win and cost at 320', (tester) async {
    await shoot(tester, content.byId('loan-friend')!, 2, 'loan-320');
  });

  testWidgets('home at 320', (tester) async {
    tester.view.physicalSize = const Size(320, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: SafeArea(
          child: TodayScreen(
            content: content,
            progress: Progress(),
            onChanged: () async {},
            onOpenTracks: () {},
            onOpenRoleplay: () {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/home-320.png'));
  });

  testWidgets('role-play setup at 320', (tester) async {
    tester.view.physicalSize = const Size(320, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: SafeArea(child: RoleplayScreen(content: content))),
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/roleplay-320.png'));
  });
}

// Home and role-play at the narrowest width we care about: a row that
// overflows here fails the test instead of shipping.
