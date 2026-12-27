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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('التاج at 320', (tester) async {
    tester.view.physicalSize = const Size(320, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final b = Book(
      id: 'mizan', title: 'ميزان العمل', author: 'أبو حامد الغزالي', died: '١١١١',
      lang: 'ar', track: 'people', note: '', action: '', kind: 'wikisource',
      licence: 'النص ملكية عامة — أبو حامد الغزالي توفي ١١١١م. النسخة من ويكي مصدر تحت رخصة CC BY-SA 4.0.',
      checked: '٢٧ ديسمبر ٢٠٢٦', checkedEn: '27 December 2026',
    );
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: ReaderScreen(book: b, sampleText: (() {
        final full = File('web/books/mizan.txt').readAsStringSync();
        const m = '<<<FAHEM:TEXT>>>';
        final i = full.indexOf(m);
        return i < 0 ? full : full.substring(i + m.length);
      })()),
    ));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/mizan-320.png'));
  });
}
