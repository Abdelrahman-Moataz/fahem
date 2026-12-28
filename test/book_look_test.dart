import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fahem/books.dart';
import 'package:fahem/screens/reader_screen.dart';
import 'package:fahem/theme.dart';

Future<void> loadFonts() async {
  for (final f in ['Tajawal-Regular', 'Tajawal-Medium', 'Tajawal-Bold']) {
    final bytes = File('assets/fonts/$f.ttf').readAsBytesSync();
    final loader = FontLoader('Tajawal')
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

String stripped(String path) {
  final full = File(path).readAsStringSync();
  const m = '<<<FAHEM:TEXT>>>';
  final i = full.indexOf(m);
  return i < 0 ? full : full.substring(i + m.length);
}

Book book() => const Book(
  id: 'taj',
  title: 'التاج في أخلاق الملوك',
  author: 'الجاحظ',
  died: '٨٦٨',
  lang: 'ar',
  track: 'people',
  note: '',
  action: '',
  kind: 'wikisource',
  licence:
      'النص ملكية عامة — الجاحظ توفي ٨٦٨م. النسخة من ويكي مصدر تحت رخصة CC BY-SA 4.0.',
  checked: '٢٧ ديسمبر ٢٠٢٦',
  checkedEn: '27 December 2026',
);

Future<void> shoot(
  WidgetTester tester,
  String name,
  Size size, {
  int? page,
  double? turn,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: ReaderScreen(
        book: book(),
        sampleText: stripped('web/books/taj.txt'),
        debugPage: page,
        debugTurn: turn,
      ),
    ),
  );
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

Book englishBook() => const Book(
  id: 'darwin',
  title: 'The Expression of the Emotions in Man and Animals',
  author: 'Charles Darwin',
  died: '1882',
  lang: 'en',
  track: 'body',
  note: '',
  action: '',
  kind: 'gutenberg',
  licence: 'Project Gutenberg — Public domain in the USA.',
  checked: '٢٧ ديسمبر ٢٠٢٦',
  checkedEn: '27 December 2026',
);

Future<void> shootEn(
  WidgetTester tester,
  String name,
  Size size, {
  int? page,
  double? turn,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: ReaderScreen(
        book: englishBook(),
        sampleText: stripped('web/books/darwin.txt'),
        debugPage: page,
        debugTurn: turn,
      ),
    ),
  );
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('title page', (tester) async {
    await shoot(tester, 'book-title-390', const Size(390, 844));
  });
  testWidgets('a page', (tester) async {
    await shoot(tester, 'book-page-390', const Size(390, 844), page: 4);
  });
  testWidgets('mid turn', (tester) async {
    await shoot(
      tester,
      'book-turn-390',
      const Size(390, 844),
      page: 4,
      turn: 0.42,
    );
  });
  testWidgets('curl early', (tester) async {
    await shoot(
      tester,
      'curl-early-390',
      const Size(390, 844),
      page: 4,
      turn: 0.22,
    );
  });
  testWidgets('curl mid', (tester) async {
    await shoot(
      tester,
      'curl-mid-390',
      const Size(390, 844),
      page: 4,
      turn: 0.5,
    );
  });
  testWidgets('curl late', (tester) async {
    await shoot(
      tester,
      'curl-late-390',
      const Size(390, 844),
      page: 4,
      turn: 0.82,
    );

    // The last frame of a turn is the page it lands on: the sheet a hair
    // before it hands over and the page it hands over to have to be the same
    // picture, or the turn ends with a jolt.
    await shoot(
      tester,
      'settle-end-leaf',
      const Size(390, 844),
      page: 4,
      turn: 0.9995,
    );
    await shoot(
      tester,
      'settle-end-under',
      const Size(390, 844),
      page: 4,
      turn: 1.0,
    );
  });
  testWidgets('spread flat', (tester) async {
    await shoot(tester, 'spread-844', const Size(844, 390), page: 4);
  });
  testWidgets('spread mid turn', (tester) async {
    await shoot(
      tester,
      'spread-turn-844',
      const Size(844, 390),
      page: 4,
      turn: 0.68,
    );
  });
  testWidgets('spread wide', (tester) async {
    await shoot(tester, 'spread-wide-1200', const Size(1200, 800), page: 4);
  });
  testWidgets('english page', (tester) async {
    await shootEn(tester, 'book-en-390', const Size(390, 844), page: 3);
  });
  testWidgets('english mid turn', (tester) async {
    await shootEn(
      tester,
      'book-en-turn-390',
      const Size(390, 844),
      page: 3,
      turn: 0.4,
    );
  });
  testWidgets('at 320', (tester) async {
    await shoot(tester, 'book-page-320', const Size(320, 700), page: 4);
  });
}
