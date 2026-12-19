import 'dart:math' as math;

import 'package:flutter/widgets.dart';

class SanqingBell extends StatelessWidget {
  const SanqingBell({
    super.key,
    required this.size,
    required this.color,
    required this.muted,
  });

  final double size;
  final Color color;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final bell = CustomPaint(
      size: Size.square(size),
      painter: _SanqingBellPainter(color, muted),
    );
    if (MediaQuery.disableAnimationsOf(context)) return bell;

    // Starting at the target keeps the bell still on first appearance.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: muted ? 0 : 1),
      duration: muted ? Duration.zero : const Duration(milliseconds: 360),
      child: bell,
      builder: (context, t, child) => Transform.rotate(
        alignment: const Alignment(0, -.4),
        angle: .19 * (1 - t) * math.sin(2 * math.pi * t),
        child: child,
      ),
    );
  }
}

class _SanqingBellPainter extends CustomPainter {
  const _SanqingBellPainter(this.color, this.muted);

  final Color color;
  final bool muted;

  // Three blades join at the grip. The gap above the lip follows its curve.
  static final _bell = Path()
    ..moveTo(12, .25)
    ..lineTo(13.3, 2.75)
    ..lineTo(13, 5.7)
    ..lineTo(14.8, 4.85)
    ..lineTo(15, 3)
    ..lineTo(16.75, 1.2)
    ..lineTo(17.1, 3.6)
    ..lineTo(16.5, 6.35)
    ..lineTo(13.35, 7.85)
    ..lineTo(13.35, 10.3)
    ..cubicTo(18.15, 10.6, 16.15, 14.15, 19.25, 17.5)
    ..quadraticBezierTo(12, 16.6, 4.75, 17.5)
    ..cubicTo(7.85, 14.15, 5.85, 10.6, 10.65, 10.3)
    ..lineTo(10.65, 7.85)
    ..lineTo(7.5, 6.35)
    ..lineTo(6.9, 3.6)
    ..lineTo(7.25, 1.2)
    ..lineTo(9, 3)
    ..lineTo(9.2, 4.85)
    ..lineTo(11, 5.7)
    ..lineTo(10.7, 2.75)
    ..close()
    ..moveTo(4.25, 18.7)
    ..quadraticBezierTo(12, 17.7, 19.75, 18.7)
    ..cubicTo(21, 18.9, 21, 21, 19.55, 20.85)
    ..quadraticBezierTo(12, 19.95, 4.45, 20.85)
    ..cubicTo(3, 21, 3, 18.9, 4.25, 18.7)
    ..close()
    ..moveTo(9.9, 21.45)
    ..lineTo(14.1, 21.45)
    ..cubicTo(14.1, 24.5, 9.9, 24.5, 9.9, 21.45)
    ..close();

  // Cut through the silhouette so the slash stays distinct on any surface.
  static final _mutedBell = Path.combine(
    PathOperation.difference,
    _bell,
    Path()
      ..moveTo(0, -1.25)
      ..lineTo(24, 22.75)
      ..lineTo(24, 28.75)
      ..lineTo(0, 4.75)
      ..close(),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(muted ? _mutedBell : _bell, paint);
    if (muted) {
      paint
        ..strokeWidth = 1.85
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(2.25, 4), const Offset(20.75, 22.5), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SanqingBellPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.muted != muted;
}
