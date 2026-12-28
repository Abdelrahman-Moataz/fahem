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
  const line =
      'وكان الملك إذا جلس في مجلسه نظر في أمر رعيته، وقدم من يستحق التقديم، '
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

/// At rest the sheet on top shows one page number and the page already lying
/// under it shows the next one.
void expectAt(WidgetTester tester, int page) {
  if (page == 0) {
    // The title page carries no number; page 1 is waiting underneath it.
    expect(
      find.text('1'),
      findsOneWidget,
      reason: 'page 1 is under the title page',
    );
    expect(find.text('2'), findsNothing);
    return;
  }
  expect(
    find.text('$page'),
    findsOneWidget,
    reason: 'expected page $page on top',
  );
  expect(
    find.text('${page + 1}'),
    findsOneWidget,
    reason: 'page ${page + 1} waits underneath',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a tap in the middle of an Arabic page goes forward', (
    tester,
  ) async {
    await openAtPhone(tester);
    expectAt(tester, 0);
    await tester.tapAt(const Offset(195, 420));
    await settle(tester);
    expectAt(tester, 1);
    await tester.tapAt(const Offset(195, 420));
    await settle(tester);
    expectAt(tester, 2);
  });

  testWidgets('a tap on the title page also goes forward', (tester) async {
    await openAtPhone(tester);
    expectAt(tester, 0);
    await tester.tapAt(const Offset(195, 300));
    await settle(tester);
    expectAt(tester, 1);
  });

  testWidgets('a tap anywhere turns the page forward, spine strip too', (
    tester,
  ) async {
    await openAtPhone(tester);
    await tester.tapAt(const Offset(195, 420));
    await settle(tester);
    expectAt(tester, 1);
    await tester.tapAt(const Offset(370, 420));
    await settle(tester);
    expectAt(tester, 2);
  });

  testWidgets('a tap that wobbles a few pixels still turns the page', (
    tester,
  ) async {
    await openAtPhone(tester);
    await tester.dragFrom(const Offset(195, 420), const Offset(3, 1));
    await settle(tester);
    expectAt(tester, 1);
  });

  testWidgets('a tap on the dark margin still turns the page', (tester) async {
    await openAtPhone(tester);
    await tester.tapAt(const Offset(4, 420));
    await settle(tester);
    expectAt(tester, 1);
  });

  testWidgets('a short drag does nothing, a long one turns', (tester) async {
    await openAtPhone(tester);
    await tester.dragFrom(const Offset(150, 420), const Offset(30, 0));
    await settle(tester);
    expectAt(tester, 0);
    await tester.dragFrom(const Offset(100, 420), const Offset(220, 0));
    await settle(tester);
    expectAt(tester, 1);
  });

  testWidgets('a fast flick turns the page though it is short', (tester) async {
    await openAtPhone(tester);
    await tester.flingFrom(const Offset(100, 420), const Offset(60, 0), 1800);
    await settle(tester);
    expectAt(tester, 1);
  });

  testWidgets('a slow short drag falls back where it came from', (
    tester,
  ) async {
    await openAtPhone(tester);
    await tester.timedDragFrom(
      const Offset(100, 420),
      const Offset(60, 0),
      const Duration(seconds: 1),
    );
    await settle(tester);
    expectAt(tester, 0);
  });

  testWidgets('a fast flick back returns to the page before', (tester) async {
    await openAtPhone(tester);
    await tester.tapAt(const Offset(195, 420));
    await settle(tester);
    expectAt(tester, 1);
    await tester.flingFrom(const Offset(300, 420), const Offset(-60, 0), 1800);
    await settle(tester);
    expectAt(tester, 0);
  });

  testWidgets('a drag backwards on the first page does not fall forward', (
    tester,
  ) async {
    await openAtPhone(tester);
    await tester.flingFrom(const Offset(300, 420), const Offset(-80, 0), 1800);
    await settle(tester);
    expectAt(tester, 0);
  });

  testWidgets('a drag that starts at the screen edge is left to the browser', (
    tester,
  ) async {
    await openAtPhone(tester);
    await tester.dragFrom(const Offset(6, 420), const Offset(260, 0));
    await settle(tester);
    expectAt(tester, 0);
  });
}
