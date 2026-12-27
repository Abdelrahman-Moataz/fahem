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
    final loader = FontLoader('Tajawal')..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

Book book(String id, String title, String author, String lang) => Book(
      id: id,
      title: title,
      author: author,
      died: '',
      lang: lang,
      track: lang == 'ar' ? 'people' : 'body',
      note: '',
      action: '',
      kind: 'gutenberg',
      licence: lang == 'ar'
          ? 'النص ملكية عامة — ابن حزم توفي ١٠٦٤م. النسخة من ويكي مصدر تحت رخصة CC BY-SA 4.0.'
          : 'Project Gutenberg — Public domain in the USA.',
      checked: '٢٦ ديسمبر ٢٠٢٦',
      checkedEn: '26 December 2026',
    );

Future<void> shoot(WidgetTester tester, Book b, String fixture, String name) async {
  tester.view.physicalSize = const Size(320, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(),
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: ReaderScreen(book: b, sampleText: File('test/fixtures/$fixture').readAsStringSync()),
  ));
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('reader at 320, Arabic, right to left', (tester) async {
    await shoot(tester, book('tawq', 'طوق الحمامة في الألفة والألاف', 'ابن حزم الأندلسي', 'ar'), 'tawq.txt', 'reader-ar-320');
  });

  testWidgets('reader at 320, English, left to right', (tester) async {
    await shoot(
      tester,
      book('darwin', 'The Expression of the Emotions in Man and Animals', 'Charles Darwin', 'en'),
      'darwin.txt',
      'reader-en-320',
    );
  });
}
