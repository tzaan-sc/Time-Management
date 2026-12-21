import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/cozy_palette.dart';
import 'mochi_mascot.dart';

/// Cozy mug whose honey/matcha liquid waves rise with daily goal %.
class FocusCupMeter extends StatefulWidget {
  const FocusCupMeter({
    super.key,
    required this.progress,
    required this.label,
    required this.sublabel,
    this.size = 112,
  });

  final double progress;
  final String label;
  final String sublabel;
  final double size;

  @override
  State<FocusCupMeter> createState() => _FocusCupMeterState();
}

class _FocusCupMeterState extends State<FocusCupMeter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveController;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.cozy;
    final clamped = widget.progress.clamp(0.0, 1.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: widget.size,
          height: widget.size * 0.92,
          child: context.reduceMotion
              ? CustomPaint(
                  painter: _CupPainter(
                    progress: clamped,
                    phase: 0,
                    liquidColor: p.accent,
                    liquidTop: p.accentSoft,
                    rimColor: p.ink,
                    cupBg: p.card,
                  ),
                )
              : AnimatedBuilder(
                  animation: _waveController,
                  builder: (_, _) => CustomPaint(
                    painter: _CupPainter(
                      progress: clamped,
                      phase: _waveController.value * math.pi * 2,
                      liquidColor: p.accent,
                      liquidTop: p.accentSoft,
                      rimColor: p.ink,
                      cupBg: p.card,
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 6),
        Text(
          widget.label,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: p.ink,
          ),
        ),
        Text(
          widget.sublabel,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: p.inkMuted,
          ),
        ),
      ],
    );
  }
}

class _CupPainter extends CustomPainter {
  _CupPainter({
    required this.progress,
    required this.phase,
    required this.liquidColor,
    required this.liquidTop,
    required this.rimColor,
    required this.cupBg,
  });

  final double progress;
  final double phase;
  final Color liquidColor;
  final Color liquidTop;
  final Color rimColor;
  final Color cupBg;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outline = Paint()
      ..color = rimColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Mug handle
    final handle = Rect.fromLTWH(w * 0.68, h * 0.30, w * 0.24, h * 0.42);
    canvas.drawArc(handle, -math.pi / 2, math.pi, false, outline);

    // Mug body path
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.14, h * 0.18, w * 0.60, h * 0.72),
      topLeft: const Radius.circular(8),
      topRight: const Radius.circular(8),
      bottomLeft: const Radius.circular(24),
      bottomRight: const Radius.circular(24),
    );
    canvas.drawRRect(body, Paint()..color = cupBg);

    // Clipped animated liquid wave
    canvas.save();
    canvas.clipRRect(body);
    final fillHeight = (h * 0.68) * progress;
    final surfaceY = (h * 0.88) - fillHeight;
    if (progress > 0.01) {
      final wave = Path()..moveTo(0, h);
      wave.lineTo(0, surfaceY);
      for (double x = 0; x <= w; x += 4) {
        final y = surfaceY + math.sin((x / w) * math.pi * 2.2 + phase) * 3.5;
        wave.lineTo(x, y);
      }
      wave.lineTo(w, h);
      wave.close();
      canvas.drawPath(wave, Paint()..color = liquidColor);

      final crest = Path()..moveTo(0, surfaceY);
      for (double x = 0; x <= w; x += 4) {
        final y = surfaceY + math.sin((x / w) * math.pi * 2.2 + phase) * 3.5;
        crest.lineTo(x, y);
      }
      canvas.drawPath(
        crest,
        Paint()
          ..color = liquidTop
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
    }
    canvas.restore();

    canvas.drawRRect(body, outline);

    // Percentage stamp inside cup
    final tp = TextPainter(
      text: TextSpan(
        text: '${(progress * 100).round()}%',
        style: TextStyle(
          color: rimColor,
          fontSize: 15,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(w * 0.44 - tp.width / 2, h * 0.50 - tp.height / 2));

    // Tiny steam wisps when cup has progress
    if (progress > 0.1) {
      final steam = Paint()
        ..color = rimColor.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      for (final xFactor in [0.33, 0.44, 0.55]) {
        final x = w * xFactor;
        final drift = math.sin(phase + xFactor * 8) * 2.5;
        final pth = Path()
          ..moveTo(x, h * 0.13)
          ..quadraticBezierTo(x + drift, h * 0.08, x - drift, h * 0.03);
        canvas.drawPath(pth, steam);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CupPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.phase != phase ||
      oldDelegate.liquidColor != liquidColor;
}

/// 7-day focus clothesline with 7 little pennant flags.
class StreakClothesline extends StatelessWidget {
  const StreakClothesline({
    super.key,
    required this.activeDays,
    required this.dayLabels,
  });

  /// 7 booleans from oldest day to today.
  final List<bool> activeDays;
  final List<String> dayLabels;

  @override
  Widget build(BuildContext context) {
    final p = context.cozy;
    final count = activeDays.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomPaint(
          size: const Size(double.infinity, 18),
          painter: _RopePainter(color: p.inkMuted),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            for (var i = 0; i < count; i++)
              Transform.rotate(
                angle: ((i % 2 == 0) ? -1 : 1) * 0.05,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 30,
                      height: 36,
                      decoration: BoxDecoration(
                        color: activeDays[i] ? p.accent : p.paper,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                          bottom: Radius.circular(14),
                        ),
                        border: Border.all(
                          color: activeDays[i] ? p.ink : p.border,
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: p.shadowHard,
                            offset: const Offset(0, 2),
                            blurRadius: 0,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Icon(
                          activeDays[i]
                              ? Icons.star_rounded
                              : Icons.circle_outlined,
                          size: activeDays[i] ? 15 : 9,
                          color: activeDays[i] ? p.card : p.border,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      i < dayLabels.length ? dayLabels[i] : '',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: i == count - 1
                            ? FontWeight.w900
                            : FontWeight.w700,
                        color: i == count - 1 ? p.nav : p.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _RopePainter extends CustomPainter {
  _RopePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(0, 4)
      ..quadraticBezierTo(size.width / 2, size.height, size.width, 4);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _RopePainter oldDelegate) => false;
}

/// Progress bar with a cute Mochi cat head riding along the active tip.
class MochiProgressBar extends StatelessWidget {
  const MochiProgressBar({
    super.key,
    required this.value,
    this.color,
    this.height = 12,
  });

  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.cozy;
    final clamped = value.clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        const headSize = 26.0;
        final headLeft = (maxW * clamped - headSize / 2).clamp(
          0.0,
          math.max(0.0, maxW - headSize),
        );
        return SizedBox(
          height: headSize + 4,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: height,
                width: maxW,
                decoration: BoxDecoration(
                  color: p.paper,
                  borderRadius: BorderRadius.circular(CozyRadii.pill),
                  border: Border.all(color: p.border, width: 1.4),
                ),
              ),
              AnimatedContainer(
                duration: context.reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 350),
                curve: kCozySpring,
                height: height,
                width: math.max<double>(height, maxW * clamped),
                decoration: BoxDecoration(
                  color: color ?? p.accent,
                  borderRadius: BorderRadius.circular(CozyRadii.pill),
                ),
              ),
              Positioned(
                left: headLeft.toDouble(),
                child: const MochiMascot(size: headSize, mood: MochiMood.idle),
              ),
            ],
          ),
        );
      },
    );
  }
}
