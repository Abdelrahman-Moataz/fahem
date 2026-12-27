import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data.dart';
import 'books.dart';
import 'screens/library_screen.dart';
import 'screens/reader_screen.dart';
import 'screens/roleplay_screen.dart';
import 'screens/conversation_screen.dart';
import 'screens/situation_screen.dart';
import 'screens/today_screen.dart';
import 'screens/tracks_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final content = await Content.load();
  final progress = await Progress.load();
  final shelf = await Shelf.load();
  final params = Uri.base.queryParameters;
  runApp(FahemApp(
    content: content,
    progress: progress,
    shelf: shelf,
    startTab: int.tryParse(params['tab'] ?? '') ?? 0,
    openSituation: params['open'],
    openPick: int.tryParse(params['pick'] ?? ''),
    openBook: params['book'],
  ));
}

class FahemApp extends StatefulWidget {
  final Content content;
  final Progress progress;
  final List<Book> shelf;
  final int startTab;
  final String? openSituation;
  final int? openPick;
  final String? openBook;
  const FahemApp({
    super.key,
    required this.content,
    required this.progress,
    required this.shelf,
    this.startTab = 0,
    this.openSituation,
    this.openPick,
    this.openBook,
  });

  @override
  State<FahemApp> createState() => FahemAppState();
}

class FahemAppState extends State<FahemApp> {
  late Progress progress = widget.progress;

  Future<void> save() async {
    await progress.save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'فاهم',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Shell(
        content: widget.content,
        shelf: widget.shelf,
        progress: progress,
        onChanged: save,
        startTab: widget.startTab,
        openSituation: widget.openSituation,
        openPick: widget.openPick,
        openBook: widget.openBook,
      ),
    );
  }
}

class Shell extends StatefulWidget {
  final Content content;
  final List<Book> shelf;
  final Progress progress;
  final Future<void> Function() onChanged;
  final int startTab;
  final String? openSituation;
  final int? openPick;
  final String? openBook;
  const Shell({
    super.key,
    required this.content,
    required this.shelf,
    required this.progress,
    required this.onChanged,
    this.startTab = 0,
    this.openSituation,
    this.openPick,
    this.openBook,
  });

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late int index = widget.startTab;

  @override
  void initState() {
    super.initState();
    final bookId = widget.openBook;
    if (bookId != null) {
      final b = widget.shelf.where((x) => x.id == bookId).firstOrNull;
      if (b != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReaderScreen(book: b)));
        });
      }
    }
    final id = widget.openSituation;
    if (id != null) {
      final s = widget.content.byId(id);
      if (s != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => s.exchange != null
                ? ConversationScreen(
                    situation: s,
                    progress: widget.progress,
                    onChanged: widget.onChanged,
                  )
                : SituationScreen(
                    situation: s,
                    progress: widget.progress,
                    onChanged: widget.onChanged,
                    initialPick: widget.openPick,
                  ),
          ));
        });
      }
    }
  }

  void go(int i) => setState(() => index = i);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: index,
          children: [
            TodayScreen(
              content: widget.content,
              progress: widget.progress,
              onChanged: widget.onChanged,
              onOpenTracks: () => go(1),
              onOpenRoleplay: () => go(2),
            ),
            TracksScreen(
              content: widget.content,
              progress: widget.progress,
              onChanged: widget.onChanged,
            ),
            RoleplayScreen(
              content: widget.content,
              progress: widget.progress,
              onChanged: widget.onChanged,
            ),
            LibraryScreen(books: widget.shelf, content: widget.content),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: go,
        height: 68,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: 'النهاردة'),
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view), label: 'المسارات'),
          NavigationDestination(icon: Icon(Icons.forum_outlined), selectedIcon: Icon(Icons.forum), label: 'الدور'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'مكتبة'),
        ],
      ),
    );
  }
}
