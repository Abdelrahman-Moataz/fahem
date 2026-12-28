import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fahem/books.dart';
import 'package:fahem/screens/reader_screen.dart';
import 'package:fahem/theme.dart';

/// Arabic prose, repeated so the reader has several pages at phone size. No
/// digits in it, so the only numbers on screen are page numbers.
String sample() {
  const line = 'وكان الملك إذا جلس في مجلسه نظر في أمر رعيته، وقدم من يستحق التقديم، '
      'وأخر من يستحق التأخير، وعرف لكل إنسان قدره فلم يجاوز به منزلته. '
      'ومن فعل ذلك سلمت له المملكة ودام له الملك، ومن أهمل ذلك تفرق عنه الناس. ';
  return List.filled(14, line).join();
}

Book book() => const Book(
      id: 'turn-test',
      title: 'التاج في أخلاق الملوك',
      author: 'الجاحظ',
      died: '٨٦٨',
      lang: 'ar',
      track: 'people',
      note: '',
      action: '',
      kind: 'wikisource',
      licence: 'النص ملكية عامة.',
      checked: '٢٧ ديسمبر ٢٠٢٦',
      checkedEn: '27 December 2026',
    );

Widget app() => MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: ReaderScreen(book: book(), sampleText: sample()),
    );

Future<void> openAtPhone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app());
  await settle(tester);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

/// The page lying on the desk is drawn twice, the sheet and the one under it,
/// so a page number appears twice at rest.
void expectPage(WidgetTester tester, int page) {
  if (page == 0) {
    expect(find.text('1'), findsNothing, reason: 'the title page carries no number');
    return;
  }
  expect(find.text('$page'), findsNWidgets(2), reason: 'expected page $page');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a tap in the middle of an Arabic page goes forward', (tester) async {
    await openAtPhone(tester);
    expectPage(tester, 0);
    await tester.tapAt(const Offset(195, 420));
    await settle(tester);
    expectPage(tester, 1);
    await tester.tapAt(const Offset(195, 420));
    await settle(tester);
    expectPage(tester, 2);
  });

  testWidgets('a tap on the title page also goes forward', (tester) async {
    await openAtPhone(tester);
    expectPage(tester, 0);
    await tester.tapAt(const Offset(195, 300));
    await settle(tester);
    expectPage(tester, 1);
  });

  testWidgets('a tap on the spine strip goes back', (tester) async {
    await openAtPhone(tester);
    await tester.tapAt(const Offset(195, 420));
    await settle(tester);
    expectPage(tester, 1);
    await tester.tapAt(const Offset(370, 420));
    await settle(tester);
    expectPage(tester, 0);
  });

  testWidgets('a tap on the dark margin still turns the page', (tester) async {
    await openAtPhone(tester);
    await tester.tapAt(const Offset(4, 420));
    await settle(tester);
    expectPage(tester, 1);
  });

  testWidgets('a short drag does nothing, a long one turns', (tester) async {
    await openAtPhone(tester);
    await tester.dragFrom(const Offset(150, 420), const Offset(30, 0));
    await settle(tester);
    expectPage(tester, 0);
    await tester.dragFrom(const Offset(100, 420), const Offset(220, 0));
    await settle(tester);
    expectPage(tester, 1);
  });

  testWidgets('a drag that starts at the screen edge is left to the browser', (tester) async {
    await openAtPhone(tester);
    await tester.dragFrom(const Offset(6, 420), const Offset(260, 0));
    await settle(tester);
    expectPage(tester, 0);
  });
}
