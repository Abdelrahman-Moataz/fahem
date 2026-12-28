import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../book_pages.dart';
import '../widgets/page_curl.dart';
import '../books.dart';
import '../theme.dart';

/// Reads one book inside the app, set as pages rather than a scrolling column:
/// paper, margins, a running head, a page number, and a leaf that turns over
/// on its hinge.
///
/// The text is downloaded on first open and kept, and the page he stopped on is
/// remembered and restored.
class ReaderScreen extends StatefulWidget {
  final Book book;

  /// Test seam: render this text instead of downloading, so the layout can be
  /// checked at the smallest width without the network.
  final String? sampleText;

  /// Test seam: open on this page and freeze the leaf part-way through its
  /// turn, so a frame mid-turn can be captured.
  final int? debugPage;
  final double? debugTurn;

  const ReaderScreen({super.key, required this.book, this.sampleText, this.debugPage, this.debugTurn});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _Paper {
  static const sheet = Color(0xFFF4EBD9);
  static const sheetEdge = Color(0xFFE4D6BC);
  static const sheetBack = Color(0xFFEADFC8);
  static const ink = Color(0xFF2B2218);
  static const inkSoft = Color(0xFF6E5F4A);
  static const rule = Color(0xFFC9B695);
}

class _ReaderScreenState extends State<ReaderScreen> with SingleTickerProviderStateMixin {
  // preserve: with "Reduce Motion" on (which iOS Safari reports to Flutter as
  // disableAnimations) a normal controller collapses the turn to about 5% of
  // its length, so the page swapped with no animation at all. The turn is the
  // point of this screen, so it always plays, just shorter when motion is off.
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    animationBehavior: AnimationBehavior.preserve,
  );
  late final Animation<double> _ease = CurvedAnimation(
    parent: _anim,
    curve: Curves.easeInOutCubic,
  );

  String _text = '';
  bool _loading = true;
  bool _failed = false;
  double _saved = 0;

  BookPager? _pager;
  Size _box = Size.zero;
  int _page = 0;
  bool _forward = true;
  bool _dragging = false;
  double _drag = 0;
  int _total = 1;
  bool _spread = false;

  // Where he stopped: the page's character offset and the box it was set in,
  // plus the page starts already laid out for that box.
  String _markSize = '';
  int _markOffset = 0;
  Map<String, List<int>> _startsBySize = {};
  Timer? _startsTimer;
  bool _edgeDrag = false;
  static const _spreadMin = 600.0;

  @override
  void initState() {
    super.initState();
    _anim.addStatusListener(_onTurnDone);
    _open();
  }

  @override
  void dispose() {
    _startsTimer?.cancel();
    _saveStarts();
    _anim.dispose();
    super.dispose();
  }

  String _sizeKey(Size box) => '${box.width.round()}x${box.height.round()}';

  /// Keeps the pages already laid out for this box, so the next open does not
  /// set a long book again from its first page.
  void _saveStarts() {
    final pager = _pager;
    if (pager == null || _box == Size.zero) return;
    _startsBySize[_sizeKey(_box)] = pager.starts;
    BookStore.savePageStarts(widget.book, _startsBySize);
  }

  void _scheduleStartsSave() {
    _startsTimer?.cancel();
    _startsTimer = Timer(const Duration(milliseconds: 1200), _saveStarts);
  }

  Future<void> _open({bool force = false}) async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    _saved = await BookStore.position(widget.book);
    try {
      final text = widget.sampleText ?? await BookStore.text(widget.book, force: force);
      final mark = await BookStore.bookmark(widget.book);
      final starts = await BookStore.pageStarts(widget.book);
      if (!mounted) return;
      setState(() {
        _text = text;
        _startsBySize = starts;
        if (mark != null) {
          _markSize = mark.size;
          _markOffset = mark.offset;
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  bool get _rtl => widget.book.lang == 'ar';

  TextStyle get _bodyStyle => TextStyle(
        fontFamily: 'Tajawal',
        fontSize: _rtl ? 18 : 17,
        height: _rtl ? 2.05 : 1.85,
        color: _Paper.ink,
        letterSpacing: _rtl ? 0 : 0.1,
      );

  /// Lays the book out for this box, once per size.
  void _ensurePager(Size box, bool spread) {
    if (_pager != null && _box == box && _spread == spread) return;
    _box = box;
    _spread = spread;
    final key = _sizeKey(box);
    final pager = BookPager(
      text: _text,
      style: _bodyStyle,
      box: box,
      dir: _rtl ? TextDirection.rtl : TextDirection.ltr,
    );
    // Pages already laid out for this box come back from the store, so a long
    // book opens on the page he left instead of setting every page before it.
    final saved = _startsBySize[key];
    if (saved != null && saved.isNotEmpty) pager.restore(saved);
    pager.pageAt(0);
    _pager = pager;
    _total = math.max(1, pager.estimate);
    if (widget.debugPage != null) {
      _page = widget.debugPage!.clamp(0, _total - 1);
    } else if (_markSize == key && _markOffset > 0) {
      final hit = pager.pageForOffset(_markOffset);
      if (hit >= 0) {
        _page = hit;
      } else {
        // The pages set for this box are gone (storage cleared, or a first open
        // here): set them forward to the bookmark, so he still lands on the
        // page he left even though it costs the walk.
        var i = 0;
        while (i < 200000 && pager.pageAt(i).start < _markOffset) {
          i++;
        }
        _page = i;
      }
    } else if (_saved > 0) {
      _page = ((_saved * (_total - 1)).round()).clamp(0, _total - 1);
    }
    if (spread && _page.isOdd) _page -= 1;
  }

  void _go({required bool forward, bool animate = true}) {
    if (_anim.isAnimating) return;
    // A shorter turn when the phone asks for less motion, never no turn.
    final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _anim.duration = Duration(milliseconds: calm ? 170 : 340);
    final step = _spread ? 2 : 1;
    final target = forward ? _page + step : _page - step;
    if (target < 0) return;
    if (forward && _pager != null && _pager!.exhausted && _page >= _pager!.computed - 1) return;
    _forward = forward;
    if (!animate) {
      setState(() => _page = target);
      _remember();
      return;
    }
    setState(() {});
    _anim.forward(from: 0);
  }

  void _onTurnDone(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    setState(() {
      _page += _forward ? (_spread ? 2 : 1) : -(_spread ? 2 : 1);
      if (_page < 0) _page = 0;
      _anim.value = 0;
      _total = math.max(_total, _page + 1);
    });
    _remember();
  }

  void _remember() {
    final last = math.max(1, _total - 1);
    BookStore.savePosition(widget.book, (_page / last).clamp(0.0, 1.0));
    final pager = _pager;
    if (pager == null) return;
    final offset = pager.pageAt(_page).start;
    _markOffset = offset;
    _markSize = _sizeKey(_box);
    BookStore.saveBookmark(widget.book, BookMark(size: _markSize, offset: offset));
    _scheduleStartsSave();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: Icon(_rtl ? Icons.arrow_forward : Icons.arrow_back, color: Pal.muted),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(
            widget.book.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, color: Pal.muted),
          ),
        ),
        body: _body(),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(height: 14),
            Text('بينزل أول مرة، ثانية واحدة…', style: TextStyle(fontSize: 14, color: Pal.muted)),
          ],
        ),
      );
    }
    if (_failed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'الكتاب مش راضي ينزل. يمكن النت قطع.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15.5, height: 1.8),
              ),
              const SizedBox(height: 14),
              FilledButton(onPressed: () => _open(force: true), child: const Text('جرّب تاني')),
            ],
          ),
        ),
      );
    }
    return LayoutBuilder(builder: (context, c) {
      // The paper sits on the dark desk with a margin; a wide window opens the
      // book to two pages, the way a real book lies open.
      const desk = EdgeInsets.fromLTRB(14, 6, 14, 18);
      final paperW = c.maxWidth - desk.horizontal;
      final paperH = c.maxHeight - desk.vertical;
      final spread = paperW >= _spreadMin;
      final halfW = spread ? (paperW - 1) / 2 : paperW;
      final inner = Size(halfW - 58, paperH - 96);
      _ensurePager(inner, spread);

      final animating = _anim.isAnimating || _dragging || widget.debugTurn != null;
      final turn = widget.debugTurn ?? (animating ? _ease.value : 0.0);

      // The whole body takes the gesture, margin included, so a tap or a drag
      // that starts on the dark desk still turns the page.
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final x = d.localPosition.dx - desk.left;
          // A tap anywhere goes forward. Only the strip along the spine goes
          // back, the way the two sides of a paper page behave.
          final back = _rtl ? x >= paperW * 0.75 : x <= paperW * 0.25;
          _go(forward: !back);
        },
        onHorizontalDragDown: (d) {
          // A finger that lands in the first 24 px of the screen belongs to
          // the browser's own back gesture, not to the book. This is the
          // pointer down, before the drag has moved anywhere.
          _edgeDrag = d.globalPosition.dx < 24;
        },
        onHorizontalDragStart: (_) => setState(() {
          _dragging = true;
          _drag = 0;
        }),
        onHorizontalDragUpdate: (d) {
          setState(() {
            _drag += _rtl ? -d.delta.dx : d.delta.dx;
            _drag = _drag.clamp(-paperW, paperW);
          });
        },
        onHorizontalDragEnd: (_) {
          final p = (_drag.abs() / paperW).clamp(0.0, 1.0);
          final forward = _rtl ? _drag < 0 : _drag > 0;
          final edge = _edgeDrag;
          setState(() {
            _dragging = false;
            _drag = 0;
            _edgeDrag = false;
          });
          if (!edge && p > 0.15) _go(forward: forward);
        },
        child: Padding(
          padding: desk,
          child: spread
              ? _spreadView(turn: animating ? (_forward ? turn : 1 - turn) : 0, animating: animating)
              : _singleView(turn: animating ? (_forward ? turn : 1 - turn) : 0, animating: animating),
        ),
      );
    });
  }

  /// One page at a time, for a phone held upright.
  Widget _singleView({required double turn, required bool animating}) {
    final outer = _rtl ? 'left' : 'right';
    final under = _leaf(page: animating && _forward ? _page + 1 : _page, outer: outer);
    final leaf = animating
        ? _curl(turn: turn, front: _page, back: _page + 1, outer: outer)
        : _leaf(page: _page, outer: outer);
    return Stack(
      children: [
        Positioned.fill(child: under),
        Positioned.fill(child: leaf),
      ],
    );
  }

  /// Two pages side by side, for a wide window: the first page on the right in
  /// Arabic, and the whole leaf turning over the spine.
  Widget _spreadView({required double turn, required bool animating}) {
    final first = _page;
    final second = _page + 1;
    final next = _page + 2;

    final firstOuter = _rtl ? 'right' : 'left';
    final secondOuter = _rtl ? 'left' : 'right';

    final staticPage = _leaf(page: first, outer: firstOuter);
    final underPage = _leaf(page: animating ? next + 1 : second, outer: secondOuter);
    final leaf = animating
        ? _curl(turn: turn, front: second, back: next, outer: secondOuter)
        : _leaf(page: second, outer: secondOuter);

    return Stack(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [Expanded(child: staticPage), Expanded(child: underPage)],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [Expanded(child: staticPage), Expanded(child: leaf)],
        ),
        // The spine: a soft dark gutter where the two pages meet.
        Center(
          child: IgnorePointer(
            child: Container(
              width: 96,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0x00000000),
                    Color(0x0D000000),
                    Color(0x33000000),
                    Color(0x8A000000),
                    Color(0xB0000000),
                    Color(0x8A000000),
                    Color(0x33000000),
                    Color(0x0D000000),
                    Color(0x00000000),
                  ],
                  stops: [0.0, 0.18, 0.34, 0.46, 0.5, 0.54, 0.66, 0.82, 1.0],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The turning leaf with its back showing, used in both views.
  Widget _curl({required double turn, required int front, required int back, required String outer}) {
    final frontSheet = _sheet(front, outer);
    // The back of the leaf is its own printed page: solid paper, its ink a
    // touch lighter, with the sheet's own edge so it never looks see-through.
    final backSheet = Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: _Paper.sheet)),
        Positioned.fill(child: Opacity(opacity: 0.42, child: _sheet(back, outer))),
      ],
    );
    return PageCurl(progress: turn, rtl: _rtl, front: frontSheet, back: backSheet);
  }

  /// One sheet of paper lying on the desk, with the block of pages under it.
  Widget _leaf({required int page, required String outer}) {
    final sheet = _sheet(page, outer);

    final edgesOnRight = _rtl ? outer == 'right' : outer == 'left';
    final edges = SizedBox(
      width: 8,
      child: Stack(
        children: [
          for (var i = 2; i >= 0; i--)
            Positioned(
              top: 2.6 * (i + 1),
              bottom: 2.6 * (i + 1),
              left: edgesOnRight ? null : 2.6 * i,
              right: edgesOnRight ? 2.6 * i : null,
              width: 5,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: i.isEven ? _Paper.sheetEdge : _Paper.sheetBack,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
        ],
      ),
    );

    // In a right-to-left row the first child is the rightmost one.
    final edgesFirst = _rtl ? edgesOnRight : !edgesOnRight;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: edgesFirst
          ? [edges, Expanded(child: sheet)]
          : [Expanded(child: sheet), edges],
    );
  }

  Widget _sheet(int page, String outer) {
    return Container(
      decoration: BoxDecoration(
        color: _Paper.sheet,
        borderRadius: BorderRadius.circular(3),
        boxShadow: const [
          BoxShadow(color: Color(0x77000000), blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(child: _pageContent(page, outer)),
          Positioned(
            left: outer == 'right' ? 0 : null,
            right: outer == 'left' ? 0 : null,
            top: 0,
            bottom: 0,
            width: 26,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: outer == 'right' ? Alignment.centerLeft : Alignment.centerRight,
                  end: outer == 'right' ? Alignment.centerRight : Alignment.centerLeft,
                  colors: const [Color(0x44000000), Color(0x00000000)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pageContent(int page, String outer) {
    final b = widget.book;
    if (page == 0) return _titlePage();
    final pager = _pager!;
    final body = pager.textOf(page);
    final number = page.toString();
    return Padding(
      padding: const EdgeInsets.fromLTRB(26, 22, 26, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            b.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: outer == 'right' ? TextAlign.right : TextAlign.left,
            style: const TextStyle(fontSize: 10.5, color: _Paper.inkSoft, letterSpacing: 0.4),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: ClipRect(
              child: Text(
                body,
                textAlign: TextAlign.justify,
                style: _bodyStyle,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: outer == 'right' ? Alignment.centerRight : Alignment.centerLeft,
            child: Text(
              number,
              style: const TextStyle(fontSize: 11.5, color: _Paper.inkSoft, letterSpacing: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _titlePage() {
    final b = widget.book;
    final licence = _rtl ? '${b.licence}\nاتفحص: ${b.checked}' : '${b.licence}\nChecked: ${b.checkedEn}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 40, 30, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Spacer(flex: 2),
          Text(
            b.title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: _rtl ? 26 : 23, height: 1.5, fontWeight: FontWeight.w700, color: _Paper.ink),
          ),
          const SizedBox(height: 14),
          Text(
            b.died.isEmpty ? b.author : '${b.author} · ${b.died}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: _Paper.inkSoft),
          ),
          const SizedBox(height: 22),
          Container(width: 54, height: 1, color: _Paper.rule),
          const Spacer(flex: 3),
          Text(
            licence,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10.5, height: 1.8, color: _Paper.inkSoft),
          ),
        ],
      ),
    );
  }
}
