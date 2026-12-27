import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A sheet of paper turning over on its hinge, the way a page in a real book
/// turns: the free edge lifts first, the sheet bends along a moving fold, its
/// back comes over, and the fold runs to the hinge.
///
/// The geometry is a mirror around the fold line. Everything in front of the
/// fold is the page still lying flat, seen with a shadow gathering on it; the
/// strip behind the fold is the same sheet mirrored, which is what the back of
/// a turning page is. The fold edge is drawn as a slight curve so the sheet
/// reads as paper rather than a card.
///
/// The widget is built for a right-hand hinge (Arabic). For a left-hand hinge
/// the whole thing is mirrored, and the page content is mirrored inside it, so
/// the type still reads the right way round.
/// The paper tone of the back of a turning sheet.
const Color _backPaper = Color(0xFFF4EBD9);

class PageCurl extends StatelessWidget {
  const PageCurl({
    super.key,
    required this.progress,
    required this.rtl,
    required this.front,
    required this.back,
  });

  /// 0 is flat on the desk, 1 is fully turned.
  final double progress;
  final bool rtl;

  /// The page as it reads.
  final Widget front;

  /// The same page seen from behind: paper with the ink showing faintly.
  final Widget back;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final h = c.maxHeight;
      final p = progress.clamp(0.0, 1.0);
      final fw = w * p; // how much of the sheet has come over
      final bow = math.min(18.0, w * 0.05);
      // The lifted part curves away from the eye, so only this much of its back
      // is facing us.
      final backW = math.min(fw * 0.85, (w - fw) * 1.9);

      Widget maybeFlip(Widget child) => rtl
          ? child
          : Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(-1, 1, 1),
              child: child,
            );

      final stack = Stack(
        children: [
          // The part still lying flat, in front of the fold.
          Positioned.fill(
            child: ClipPath(
              clipper: _InFrontOfFold(width: w, fold: fw + bow),
              child: maybeFlip(front),
            ),
          ),
          // The shadow the lifted sheet throws on the page below it.
          if (p > 0.02 && p < 0.98)
            Positioned(
              left: math.max(0, 2 * fw - w),
              top: 0,
              bottom: 0,
              width: math.min(fw, w - math.max(0, 2 * fw - w)),
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Color.fromRGBO(0, 0, 0, 0.34 * p),
                        Color.fromRGBO(0, 0, 0, 0.02),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          // The back of the sheet. The paper is the parent of the print, so
          // nothing behind it can show through: solid stock, the reverse page
          // printed faintly on it, then light gathering towards the fold.
          if (fw > 1)
            Positioned(
              left: math.max(0, fw - backW),
              top: 0,
              width: math.min(backW, fw) + bow,
              height: h,
              child: ClipPath(
                clipper: _BackEdge(bow: bow),
                child: ColoredBox(
                  color: _backPaper,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Transform(
                        alignment: Alignment.centerRight,
                        transform: Matrix4.diagonal3Values(
                            (math.min(backW, fw) + bow) / w, 1, 1),
                        child: Opacity(
                          opacity: 0.34,
                          child: Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.diagonal3Values(-1, 1, 1),
                            child: maybeFlip(back),
                          ),
                        ),
                      ),
                      IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                Color.fromRGBO(255, 255, 255, 0.06),
                                Color.fromRGBO(0, 0, 0, 0.03),
                                Color.fromRGBO(0, 0, 0, 0.22),
                              ],
                              stops: const [0.0, 0.5, 1.0],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          // The fold itself: a lit edge, then the shadow that curls under it.
          if (fw > 1 && fw < w)
            Positioned(
              left: fw - 14,
              top: 0,
              bottom: 0,
              width: 28,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Color.fromRGBO(0, 0, 0, 0.0),
                        Color.fromRGBO(0, 0, 0, 0.16),
                        Color.fromRGBO(255, 255, 255, 0.30),
                        Color.fromRGBO(0, 0, 0, 0.20),
                        Color.fromRGBO(0, 0, 0, 0.0),
                      ],
                      stops: const [0.0, 0.42, 0.5, 0.58, 1.0],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );

      if (rtl) return stack;

      // Left-hand hinge: mirror the whole thing, and the content is mirrored
      // back inside it (see [maybeFlip]) so the type still reads forward.
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(-1, 1, 1),
        child: stack,
      );
    });
  }
}

/// Everything at or beyond the fold stays; the strip that has lifted is cut
/// away along a gently bowed fold line.
class _InFrontOfFold extends CustomClipper<Path> {
  _InFrontOfFold({required this.width, required this.fold});

  final double width;
  final double fold;

  @override
  Path getClip(Size size) {
    final bow = math.min(18.0, size.width * 0.05);
    final path = Path()
      ..moveTo(fold, 0)
      ..quadraticBezierTo(fold - bow, size.height / 2, fold, size.height)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(_InFrontOfFold old) => old.fold != fold || old.width != width;
}

/// The edge of the back strip: the same bow as the fold, on the far side.
class _BackEdge extends CustomClipper<Path> {
  _BackEdge({required this.bow});

  final double bow;

  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width - bow, 0)
      ..quadraticBezierTo(size.width, size.height / 2, size.width - bow, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_BackEdge old) => old.bow != bow;
}
