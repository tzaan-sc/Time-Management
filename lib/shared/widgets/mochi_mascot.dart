import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/cozy_palette.dart';

enum MochiMood { idle, happy, focus, sleepy, peek, celebrate }

/// Crisp vector round gray cat mascot ("Bé Mochi") with rosy cheeks.
class MochiMascot extends StatelessWidget {
  const MochiMascot({super.key, this.size = 64, this.mood = MochiMood.idle});

  final double size;
  final MochiMood mood;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MochiPainter(mood: mood)),
    );
  }
}

class _MochiPainter extends CustomPainter {
  _MochiPainter({required this.mood});
  final MochiMood mood;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100.0;
    final ink = Paint()
      ..color = const Color(0xFF3A3632)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fur = Paint()..color = const Color(0xFFBFC2C7);
    final furLight = Paint()..color = const Color(0xFFD8DADF);
    final innerEar = Paint()..color = const Color(0xFFF3BAC4);
    final blush = Paint()
      ..color = const Color(0xFFF6A5B4).withValues(alpha: 0.72);
    final nose = Paint()..color = const Color(0xFF4F4640);

    final yOffset = mood == MochiMood.peek ? 16 * s : 0.0;
    canvas.save();
    canvas.translate(0, yOffset);

    // Ears
    final leftEar = Path()
      ..moveTo(22 * s, 40 * s)
      ..lineTo(24 * s, 14 * s)
      ..quadraticBezierTo(31 * s, 12 * s, 42 * s, 27 * s)
      ..close();
    final rightEar = Path()
      ..moveTo(78 * s, 40 * s)
      ..lineTo(76 * s, 14 * s)
      ..quadraticBezierTo(69 * s, 12 * s, 58 * s, 27 * s)
      ..close();
    canvas.drawPath(leftEar, fur);
    canvas.drawPath(rightEar, fur);
    canvas.drawPath(leftEar, ink);
    canvas.drawPath(rightEar, ink);

    final leftInner = Path()
      ..moveTo(27 * s, 33 * s)
      ..lineTo(28 * s, 20 * s)
      ..lineTo(37 * s, 28 * s)
      ..close();
    final rightInner = Path()
      ..moveTo(73 * s, 33 * s)
      ..lineTo(72 * s, 20 * s)
      ..lineTo(63 * s, 28 * s)
      ..close();
    canvas.drawPath(leftInner, innerEar);
    canvas.drawPath(rightInner, innerEar);

    // Head oval
    final headRect = Rect.fromCenter(
      center: Offset(50 * s, 56 * s),
      width: 72 * s,
      height: 58 * s,
    );
    canvas.drawOval(headRect, fur);
    // Soft tummy/muzzle patch
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(50 * s, 66 * s),
        width: 40 * s,
        height: 24 * s,
      ),
      furLight,
    );
    canvas.drawOval(headRect, ink);

    // Forehead tabby stripes
    final stripe = Paint()
      ..color = const Color(0xFF8C9096)
      ..strokeWidth = 3.2 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(44 * s, 31 * s), Offset(45 * s, 37 * s), stripe);
    canvas.drawLine(Offset(50 * s, 30 * s), Offset(50 * s, 39 * s), stripe);
    canvas.drawLine(Offset(56 * s, 31 * s), Offset(55 * s, 37 * s), stripe);

    // Rosy cheeks
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(30 * s, 62 * s),
        width: 13 * s,
        height: 8 * s,
      ),
      blush,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(70 * s, 62 * s),
        width: 13 * s,
        height: 8 * s,
      ),
      blush,
    );

    // Eyes by mood
    if (mood == MochiMood.happy || mood == MochiMood.celebrate) {
      // > < joyful eyes
      final leftEye = Path()
        ..moveTo(31 * s, 48 * s)
        ..lineTo(39 * s, 53 * s)
        ..lineTo(31 * s, 57 * s);
      final rightEye = Path()
        ..moveTo(69 * s, 48 * s)
        ..lineTo(61 * s, 53 * s)
        ..lineTo(69 * s, 57 * s);
      canvas.drawPath(leftEye, ink);
      canvas.drawPath(rightEye, ink);
    } else if (mood == MochiMood.sleepy) {
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(36 * s, 53 * s),
          width: 12 * s,
          height: 8 * s,
        ),
        0,
        math.pi,
        false,
        ink,
      );
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(64 * s, 53 * s),
          width: 12 * s,
          height: 8 * s,
        ),
        0,
        math.pi,
        false,
        ink,
      );
    } else {
      canvas.drawCircle(Offset(36 * s, 52 * s), 4.2 * s, nose);
      canvas.drawCircle(Offset(64 * s, 52 * s), 4.2 * s, nose);
      final sparkle = Paint()..color = Colors.white;
      canvas.drawCircle(Offset(34.5 * s, 50.5 * s), 1.6 * s, sparkle);
      canvas.drawCircle(Offset(62.5 * s, 50.5 * s), 1.6 * s, sparkle);
    }

    // Focus glasses & tiny pencil
    if (mood == MochiMood.focus) {
      final glassPaint = Paint()
        ..color = const Color(0xFF4A5A27)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * s;
      canvas.drawCircle(Offset(36 * s, 52 * s), 10 * s, glassPaint);
      canvas.drawCircle(Offset(64 * s, 52 * s), 10 * s, glassPaint);
      canvas.drawLine(
        Offset(46 * s, 52 * s),
        Offset(54 * s, 52 * s),
        glassPaint,
      );
      // Little honey pencil
      final pencil = Paint()
        ..color = const Color(0xFFEFA53A)
        ..strokeWidth = 6 * s
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(76 * s, 72 * s), Offset(92 * s, 58 * s), pencil);
      canvas.drawCircle(Offset(75 * s, 73 * s), 2.2 * s, nose);
    }

    // Nose & cute w-mouth
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(50 * s, 59 * s),
        width: 6 * s,
        height: 4 * s,
      ),
      nose,
    );
    final mouth = Path()
      ..moveTo(43 * s, 64 * s)
      ..quadraticBezierTo(46.5 * s, 69 * s, 50 * s, 64 * s)
      ..quadraticBezierTo(53.5 * s, 69 * s, 57 * s, 64 * s);
    canvas.drawPath(mouth, ink);

    // Peeking paws
    if (mood == MochiMood.peek) {
      final paw = Paint()..color = const Color(0xFFE6E7EA);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(32 * s, 82 * s),
          width: 16 * s,
          height: 11 * s,
        ),
        paw,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(68 * s, 82 * s),
          width: 16 * s,
          height: 11 * s,
        ),
        paw,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(32 * s, 82 * s),
          width: 16 * s,
          height: 11 * s,
        ),
        ink,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(68 * s, 82 * s),
          width: 16 * s,
          height: 11 * s,
        ),
        ink,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MochiPainter oldDelegate) =>
      oldDelegate.mood != mood;
}

/// Interactive pat-the-cat Easter egg widget with squish, > < eyes, hearts & quotes.
class InteractiveMochi extends StatefulWidget {
  const InteractiveMochi({
    super.key,
    this.size = 92,
    this.baseMood = MochiMood.idle,
  });

  final double size;
  final MochiMood baseMood;

  @override
  State<InteractiveMochi> createState() => _InteractiveMochiState();
}

class _InteractiveMochiState extends State<InteractiveMochi> {
  static const _quotes = [
    'Cố lên nha, bạn làm tốt lắm!',
    'Mỗi chút một ít thôi~',
    'Uống ngụm nước đi nào!',
    'Meow~ Tự hào về bạn!',
    'Tập trung 25 phút rồi nghỉ nhé!',
    'Hôm nay nhẹ nhàng nhưng chắc chắn!',
  ];

  bool _squished = false;
  bool _happy = false;
  int _quoteIdx = 0;
  int _heartBurstId = 0;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  void _pat() {
    _resetTimer?.cancel();
    setState(() {
      _squished = true;
      _happy = true;
      _quoteIdx = (_quoteIdx + 1) % _quotes.length;
      _heartBurstId++;
    });
    Future<void>.delayed(const Duration(milliseconds: 140), () {
      if (mounted) setState(() => _squished = false);
    });
    _resetTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => _happy = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.cozy;
    final reduced = context.reduceMotion;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _pat,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          AnimatedScale(
            scale: _squished ? 1.08 : 1.0,
            duration: Duration(milliseconds: reduced ? 0 : 180),
            curve: kCozySpring,
            child: Transform.scale(
              scaleX: _squished ? 1.12 : 1.0,
              scaleY: _squished ? 0.86 : 1.0,
              child: MochiMascot(
                size: widget.size,
                mood: _happy ? MochiMood.happy : widget.baseMood,
              ),
            ),
          ),
          if (_happy)
            Positioned(
              right: 0,
              bottom: widget.size + 4,
              child: IgnorePointer(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 190),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: p.card,
                      borderRadius: BorderRadius.circular(CozyRadii.pill),
                      border: Border.all(color: p.border, width: 1.4),
                      boxShadow: [
                        BoxShadow(
                          color: p.shadowHard,
                          offset: const Offset(0, 2),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Text(
                      _quotes[_quoteIdx],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (_happy && !reduced)
            TweenAnimationBuilder<double>(
              key: ValueKey(_heartBurstId),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOut,
              builder: (_, t, _) {
                return Positioned(
                  top: -10 - (t * 28),
                  right: 4,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 1 - t,
                      child: const Icon(
                        Icons.favorite_rounded,
                        color: Color(0xFFEF6C8A),
                        size: 20,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
