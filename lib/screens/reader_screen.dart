import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../book_pages.dart';
import '../widgets/page_turn.dart';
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

  const ReaderScreen({
    super.key,
    required this.book,
    this.sampleText,
    this.debugPage,
    this.debugTurn,
  });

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

class _ReaderScreenState extends State<ReaderScreen>
    with SingleTickerProviderStateMixin {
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
  bool _dragging = false;
  double _drag = 0;
  // The leaf on screen while it turns: the page being turned, the one it
  // reveals, and how far over it has gone (0 flat, 1 fully turned).
  int _leafFront = 0;
  int _leafBack = 1;
  double _turn = 0;
  double _from = 0;
  double _to = 0;
  int _total = 1;
  bool _spread = false;

  // Where he stopped: the page's character offset and the box it was set in,
  // plus the page starts already laid out for that box.
  String _markSize = '';
  int _markOffset = 0;
  Map<String, List<int>> _startsBySize = {};
  Timer? _startsTimer;
  bool _edgeDrag = false;
  // Where the finger landed, so a drag is measured from its start even when
  // the browser sends one big move instead of a trail of small ones.
  double _dragStartX = 0;
  Duration? _dragStartTs;
  Duration _dragLastTs = Duration.zero;
  // How fast a finger has to be going for a short swipe to count as a flick.
  static const _flickSpeed = 300.0;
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

  /// How far the finger has travelled from where it landed, positive in the
  /// direction the book reads.
  double _dragOf(double x) => _rtl ? _dragStartX - x : x - _dragStartX;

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
      final text =
          widget.sampleText ?? await BookStore.text(widget.book, force: force);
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
    _leafFront = spread ? _page + 1 : _page;
    _leafBack = _leafFront + (spread ? 2 : 1);
  }

  /// How far the leaf has come over: 0 flat, 1 fully turned. It follows the
  /// finger while he drags, and the animation once he lets go.
  double get _turnProgress {
    // While the settle runs, and on the frame it finishes, the leaf keeps the
    // place the animation left it, so the handover to the settled page never
    // flashes the page he was leaving.
    if (_anim.isAnimating || _anim.value > 0) {
      return _from + (_to - _from) * _ease.value;
    }
    return _dragging ? _turn : 0;
  }

  /// Picks the two pages the leaf shows and where the turn starts and ends.
  void _arm({required bool forward, required double from, required double to}) {
    final step = _spread ? 2 : 1;
    if (forward) {
      _leafFront = _spread ? _page + 1 : _page;
      _leafBack = _leafFront + step;
    } else {
      _leafBack = _spread ? _page + 1 : _page;
      _leafFront = _leafBack - step;
    }
    _from = from;
    _to = to;
  }

  void _commit() {
    setState(() {
      if (_to == 1) {
        _page = _spread ? _leafBack - 1 : _leafBack;
      } else {
        _page = _spread ? _leafFront - 1 : _leafFront;
      }
      if (_page < 0) _page = 0;
      _anim.value = 0;
      _from = 0;
      _to = 0;
      _turn = 0;
      _total = math.max(_total, _page + 1);
      _leafFront = _spread ? _page + 1 : _page;
      _leafBack = _leafFront + (_spread ? 2 : 1);
    });
    _remember();
  }

  void _go({required bool forward, bool animate = true}) {
    if (_anim.isAnimating) return;
    final step = _spread ? 2 : 1;
    if (!forward && _page - step < 0) return;
    if (forward &&
        _pager != null &&
        _pager!.exhausted &&
        _page >= _pager!.computed - 1)
      return;
    _arm(forward: forward, from: forward ? 0.0 : 1.0, to: forward ? 1.0 : 0.0);
    if (!animate) {
      _commit();
      return;
    }
    // A shorter turn when the phone asks for less motion, never no turn.
    final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _anim.duration = Duration(milliseconds: calm ? 200 : 380);
    setState(() {});
    _anim.forward(from: 0);
  }

  void _onTurnDone(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _commit();
  }

  void _remember() {
    final last = math.max(1, _total - 1);
    BookStore.savePosition(widget.book, (_page / last).clamp(0.0, 1.0));
    final pager = _pager;
    if (pager == null) return;
    final offset = pager.pageAt(_page).start;
    _markOffset = offset;
    _markSize = _sizeKey(_box);
    BookStore.saveBookmark(
      widget.book,
      BookMark(size: _markSize, offset: offset),
    );
    _scheduleStartsSave();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: Icon(
              _rtl ? Icons.arrow_forward : Icons.arrow_back,
              color: Pal.muted,
            ),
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
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(height: 14),
            Text(
              'بينزل أول مرة، ثانية واحدة…',
              style: TextStyle(fontSize: 14, color: Pal.muted),
            ),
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
              FilledButton(
                onPressed: () => _open(force: true),
                child: const Text('جرّب تاني'),
              ),
            ],
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        // The paper sits on the dark desk with a margin; a wide window opens the
        // book to two pages, the way a real book lies open.
        const desk = EdgeInsets.fromLTRB(14, 6, 14, 18);
        final paperW = c.maxWidth - desk.horizontal;
        final paperH = c.maxHeight - desk.vertical;
        final spread = paperW >= _spreadMin;
        final halfW = spread ? (paperW - 1) / 2 : paperW;
        final inner = Size(halfW - 58, paperH - 96);
        _ensurePager(inner, spread);

        final turn = widget.debugTurn ?? _turnProgress;

        // The whole body takes the gesture, margin included, so a tap or a drag
        // that starts on the dark desk still turns the page.
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (_) {
            // A tap anywhere on the page turns it forward, the same turn the
            // finger makes. Going back is the drag, or the arrow at the top.
            _go(forward: true);
          },
          onHorizontalDragDown: (d) {
            // A finger that lands in the first 24 px of the screen belongs to
            // the browser's own back gesture, not to the book. This is the
            // pointer down, before the drag has moved anywhere.
            _edgeDrag = d.globalPosition.dx < 24;
          },
          onHorizontalDragStart: (d) => setState(() {
            _dragging = true;
            _drag = 0;
            _dragStartX = d.globalPosition.dx;
            _dragStartTs = d.sourceTimeStamp;
            _dragLastTs = d.sourceTimeStamp ?? Duration.zero;
            _turn = 0;
          }),
          onHorizontalDragUpdate: (d) {
            setState(() {
              // Measured from where the finger landed, not added up move by
              // move: a quick flick sends one or two moves, and adding them up
              // loses most of the swipe.
              _dragLastTs = d.sourceTimeStamp ?? _dragLastTs;
              _drag = _dragOf(d.globalPosition.dx).clamp(-paperW, paperW);
              final p = (_drag.abs() / paperW).clamp(0.0, 1.0);
              final forward = _rtl ? _drag < 0 : _drag > 0;
              final step = _spread ? 2 : 1;
              if (forward) {
                _leafFront = _spread ? _page + 1 : _page;
                _leafBack = _leafFront + step;
                _turn = p;
              } else if (_page - step >= 0) {
                _leafBack = _spread ? _page + 1 : _page;
                _leafFront = _leafBack - step;
                _turn = 1 - p;
              } else {
                _turn = 0;
              }
              _from = _turn;
              _to = _turn;
            });
          },
          onHorizontalDragEnd: (d) {
            _drag = _dragOf(d.globalPosition.dx).clamp(-paperW, paperW);
            final p = (_drag.abs() / paperW).clamp(0.0, 1.0);
            final forward = _rtl ? _drag < 0 : _drag > 0;
            // A flick is short but fast: his hand means it even though the
            // finger never crossed a quarter of the paper.
            final speed = _rtl
                ? -(d.primaryVelocity ?? 0)
                : (d.primaryVelocity ?? 0);
            // A short swipe that took under a quarter of a second is a flick
            // even if the browser reported a slow speed for it.
            final elapsed =
                (_dragLastTs - (_dragStartTs ?? _dragLastTs)).inMilliseconds;
            final quick = p >= 0.03 && elapsed <= 400;
            final flick = speed.abs() >= _flickSpeed || quick;
            final edge = _edgeDrag;
            final start = _turn;
            final step = _spread ? 2 : 1;
            // A drag backwards on the first page has nowhere to go: drop it
            // rather than let the settle fall forward onto the next page.
            if (!forward && _page - step < 0) {
              setState(() {
                _dragging = false;
                _drag = 0;
                _turn = 0;
                _from = 0;
                _to = 0;
              });
              return;
            }
            if (edge) {
              setState(() {
                _dragging = false;
                _drag = 0;
                _edgeDrag = false;
                _turn = 0;
              });
              return;
            }
            // A finger that barely moved is a tap that wobbled, not a drag: play
            // the same turn a tap plays instead of dropping it.
            if (p < 0.02 && !flick) {
              setState(() {
                _dragging = false;
                _drag = 0;
                _turn = 0;
              });
              _go(forward: true);
              return;
            }
            // Past a quarter of the page the turn finishes; short of that it
            // settles back where it came from. The animation starts in the same
            // build that drops the drag, so no frame lands on a flat page in
            // between and the leaf picks up exactly where his finger left it.
            final over = flick || p > 0.25;
            final target = over ? (forward ? 1.0 : 0.0) : (forward ? 0.0 : 1.0);
            final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
            // The settle takes about as long as his hand was moving: a flick
            // finishes the turn quickly, a slow drag lets it fall into place.
            final remaining = (target - start).abs();
            final ms =
                (remaining * paperW / speed.abs().clamp(500.0, 4000.0) * 1000)
                    .clamp(calm ? 90.0 : 130.0, calm ? 220.0 : 320.0);
            setState(() {
              _dragging = false;
              _drag = 0;
              _from = start;
              _to = target;
              _anim.duration = Duration(milliseconds: ms.round());
              _anim.forward(from: 0);
            });
          },
          child: Padding(
            padding: desk,
            child: spread ? _spreadView(turn: turn) : _singleView(turn: turn),
          ),
        );
      },
    );
  }

  /// One page at a time, for a phone held upright: the leaf turns on the spine
  /// and the page it reveals is already underneath it.
  Widget _singleView({required double turn}) {
    final outer = _rtl ? 'left' : 'right';
    final revealed = _leaf(page: _leafBack, outer: outer);
    return PageTurn(
      progress: turn,
      rtl: _rtl,
      front: _leaf(page: _leafFront, outer: outer),
      back: revealed,
      under: revealed,
    );
  }

  /// Two pages side by side, for a wide window: the first page stays put and
  /// the second is the leaf that turns over the spine.
  Widget _spreadView({required double turn}) {
    final firstOuter = _rtl ? 'right' : 'left';
    final secondOuter = _rtl ? 'left' : 'right';
    final staticHalf = _leaf(page: _page, outer: firstOuter);
    final revealed = _leaf(page: _leafBack, outer: secondOuter);
    final leafHalf = PageTurn(
      progress: turn,
      rtl: _rtl,
      front: _leaf(page: _leafFront, outer: secondOuter),
      back: revealed,
      under: revealed,
    );
    return Stack(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _rtl ? leafHalf : staticHalf),
            Expanded(child: _rtl ? staticHalf : leafHalf),
          ],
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
          BoxShadow(
            color: Color(0x77000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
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
                  begin: outer == 'right'
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  end: outer == 'right'
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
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
            style: const TextStyle(
              fontSize: 10.5,
              color: _Paper.inkSoft,
              letterSpacing: 0.4,
            ),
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
            alignment: outer == 'right'
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: Text(
              number,
              style: const TextStyle(
                fontSize: 11.5,
                color: _Paper.inkSoft,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _titlePage() {
    final b = widget.book;
    final licence = _rtl
        ? '${b.licence}\nاتفحص: ${b.checked}'
        : '${b.licence}\nChecked: ${b.checkedEn}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 40, 30, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Spacer(flex: 2),
          Text(
            b.title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: _rtl ? 26 : 23,
              height: 1.5,
              fontWeight: FontWeight.w700,
              color: _Paper.ink,
            ),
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
            style: const TextStyle(
              fontSize: 10.5,
              height: 1.8,
              color: _Paper.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}
