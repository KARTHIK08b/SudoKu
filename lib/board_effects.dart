import 'dart:math';
import 'package:flutter/material.dart';
import 'puzzle.dart';

// A single transparent layer paints the wave without rebuilding the grid.
class BoardWave {
  final Map<int, double> delays = {};
  final bool finalWave;
  static const pulseMs = 655.0;
  late final double durationMs;

  BoardWave(Game game, int origin, Set<Completion> groups)
      : finalWave = groups.contains(Completion.puzzle) {
    for (final i in cells) {
      final dx = (col(i) - col(origin)).abs();
      final dy = (row(i) - row(origin)).abs();
      if (!finalWave &&
          groups.contains(Completion.digit) &&
          game.values[i] == game.values[origin]) {
        delays[i] = 0;
      } else if (finalWave ||
          (groups.contains(Completion.row) && dy == 0) ||
          (groups.contains(Completion.column) && dx == 0) ||
          (groups.contains(Completion.box) && box(i) == box(origin))) {
        delays[i] = sqrt(dx * dx + dy * dy) * (finalWave ? 42 : 48);
      }
    }
    durationMs = delays.values.fold(0.0, max) + pulseMs + (finalWave ? 360 : 0);
  }
}

class WavePainter extends CustomPainter {
  final Animation<double> progress;
  final BoardWave wave;
  final List<int> values;
  final TextStyle style;
  WavePainter(this.progress, this.wave, this.values, this.style)
      : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value * wave.durationMs;
    final cell = size.width / 9;
    final paint = Paint();
    final digits = <int, TextPainter>{};
    for (final entry in wave.delays.entries) {
      final age = t - entry.value;
      if (age <= 0 || age >= BoardWave.pulseMs) continue;
      final amount = min(1.0, min(age / 165, (BoardWave.pulseMs - age) / 165));
      final scale = Curves.easeOutCubic.transform(amount);
      final i = entry.key;
      final center = Offset((col(i) + .5) * cell, (row(i) + .5) * cell);
      final bounds = Rect.fromCenter(center: center, width: cell, height: cell)
          .deflate(.35 + cell * .32 * (1 - scale));
      paint.color = const Color(0xff345eaa).withAlpha((255 * scale).round());
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              bounds, Radius.circular(cell * .28 * (1 - scale))),
          paint);
      final digit = digits.putIfAbsent(
          values[i],
          () => TextPainter(
                text: TextSpan(
                    text: '${values[i]}',
                    style: style.copyWith(
                        color: Colors.white, fontSize: cell * .68, height: 1)),
                textDirection: TextDirection.ltr,
              )..layout());
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(scale);
      digit.paint(canvas, Offset(-digit.width / 2, -digit.height / 2));
      canvas.restore();
    }
    for (final digit in digits.values) {
      digit.dispose();
    }
  }

  @override
  bool shouldRepaint(WavePainter old) =>
      old.wave != wave || old.progress != progress || old.style != style;
}

class ToolPainter extends CustomPainter {
  final bool eraser;
  final Color color;
  ToolPainter({required this.eraser, required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32, size.height / 32);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    if (eraser) {
      canvas.drawPath(
          Path()
            ..moveTo(4, 19)
            ..lineTo(18, 5)
            ..quadraticBezierTo(20, 3, 22, 5)
            ..lineTo(28, 11)
            ..quadraticBezierTo(30, 13, 28, 15)
            ..lineTo(15, 28)
            ..lineTo(9, 28)
            ..lineTo(4, 23)
            ..quadraticBezierTo(2, 21, 4, 19)
            ..close()
            ..moveTo(11, 12)
            ..lineTo(21, 22)
            ..moveTo(20, 28)
            ..lineTo(30, 28),
          pen);
    } else {
      canvas.drawPath(
          Path()
            ..moveTo(3, 29)
            ..lineTo(5, 20)
            ..lineTo(21, 4)
            ..quadraticBezierTo(23, 2, 25, 4)
            ..lineTo(28, 7)
            ..quadraticBezierTo(30, 9, 28, 11)
            ..lineTo(12, 27)
            ..close()
            ..moveTo(5, 20)
            ..lineTo(12, 27)
            ..moveTo(18, 7)
            ..lineTo(25, 14)
            ..moveTo(9, 23)
            ..lineTo(21, 11)
            ..moveTo(17, 29)
            ..lineTo(29, 29),
          pen);
    }
  }

  @override
  bool shouldRepaint(ToolPainter old) =>
      old.eraser != eraser || old.color != color;
}
