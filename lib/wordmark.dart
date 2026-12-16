import 'package:flutter/material.dart';

import 'wordmark.g.dart' as art;

class SudokuWordmark extends StatelessWidget {
  const SudokuWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'SudoKu',
      header: true,
      child: SizedBox(
        width: 196,
        height: 56,
        child: FittedBox(
          fit: BoxFit.contain,
          child: CustomPaint(
            size: const Size(320, 78),
            painter: _WordmarkPainter(dark),
          ),
        ),
      ),
    );
  }
}

class _WordmarkPainter extends CustomPainter {
  const _WordmarkPainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = dark ? art.wordmarkDark : art.wordmarkLight;
    canvas.drawPath(art.wordmarkInk, paint);
    paint.color = dark ? art.accentDark : art.accentLight;
    canvas.drawPath(art.wordmarkK, paint);
  }

  @override
  bool shouldRepaint(_WordmarkPainter oldDelegate) => oldDelegate.dark != dark;
}
