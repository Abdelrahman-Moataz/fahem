import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The leaf of a book turning over on its spine.
///
/// The sheet is the page itself, swung on the spine edge with a real
/// perspective, so the free edge comes towards the eye and the page behind it
/// shows underneath. When it has gone past halfway we are looking at its back,
/// which is the next page printed faintly on the other side of the paper.
///
/// Everything here is a perspective transform and a gradient: no shader, no
/// image filter, no backdrop filter, no layer mask. Those are the things a
/// browser can quietly skip, and a page that swaps instead of turning is what
/// you get when it does.
class PageTurn extends StatelessWidget {
  const PageTurn({
    super.key,
    required this.progress,
    required this.rtl,
    required this.front,
    required this.back,
    required this.under,
  });

  /// 0 is flat on the page he is on, 1 is fully over on the next one.
  final double progress;
  final bool rtl;

  /// The page being turned, as it reads.
  final Widget front;

  /// The page underneath it, which the turn reveals.
  final Widget back;

  /// What lies below the turning sheet: the next spread already in place.
  final Widget under;

  @override
  Widget build(BuildContext context) {
    final p = progress.clamp(0.0, 1.0);
    final angle = p * math.pi;
    // An Arabic book is hinged on the right, so the sheet swings around its
    // right edge; an English one around its left edge.
    final hinge = rtl ? Alignment.centerRight : Alignment.centerLeft;
    final sign = rtl ? -1.0 : 1.0;
    final showingBack = p > 0.5;

    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        // Past upright the sheet would hang off the spine, over the desk and out
        // of the book. Slide it back over the paper as it comes down, so the
        // second half of the turn lands on the page instead of vanishing.
        final landed = ((p - 0.5) * 2).clamp(0.0, 1.0);
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0015)
          ..rotateY(sign * angle);
        final shift = Matrix4.identity()
          ..translate(sign * landed * width, 0.0, 0.0);

        return Stack(
          children: [
            Positioned.fill(child: under),
            // The shadow the lifted sheet throws across the page below it.
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: (0.42 * math.sin(p * math.pi)).clamp(0.0, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: rtl
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        end: rtl ? Alignment.centerLeft : Alignment.centerRight,
                        colors: const [Color(0x00000000), Color(0x77000000)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Halfway over, the sheet stands straight up and the only part of it
            // still facing him is the thickness of the paper at the spine. Without
            // this the middle of the turn looks like a blank pause.
            Positioned(
              top: 0,
              bottom: 0,
              right: rtl ? 0 : null,
              left: rtl ? null : 0,
              child: IgnorePointer(
                child: Opacity(
                  opacity: (0.9 * math.sin(p * math.pi)).clamp(0.0, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: rtl
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        end: rtl ? Alignment.centerLeft : Alignment.centerRight,
                        colors: const [Color(0xCCFFFFFF), Color(0x22000000)],
                      ),
                    ),
                    child: const SizedBox(width: 3),
                  ),
                ),
              ),
            ),
            // Coming down on the last degree or two, the sheet fades into the
            // page it lands on. They are the same page by then, so the fade is
            // invisible, and it hides the one pixel the rotated copy sits off
            // by: without it the page sharpens with a tiny snap as it lands.
            Positioned.fill(
              child: Opacity(
                opacity: p > 0.985
                    ? (1 - (p - 0.985) / 0.014).clamp(0.0, 1.0)
                    : 1.0,
                child: Transform(
                  alignment: hinge,
                  transform: shift * matrix,
                  child: showingBack
                      // Seen from behind, so it is drawn mirrored: the rotation puts
                      // the print the right way round again.
                      ? Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.diagonal3Values(-1, 1, 1),
                          child: back,
                        )
                      : front,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
