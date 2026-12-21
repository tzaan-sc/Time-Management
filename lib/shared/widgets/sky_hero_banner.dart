import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/cozy_palette.dart';
import 'mochi_mascot.dart';

/// Storybook Day/Night sky banner with interactive cloud sticker Easter egg.
class SkyHeroBanner extends StatefulWidget {
  const SkyHeroBanner({
    super.key,
    required this.greeting,
    required this.dateLabel,
    required this.isNight,
    required this.subtitle,
  });

  final String greeting;
  final String dateLabel;
  final bool isNight;
  final String subtitle;

  @override
  State<SkyHeroBanner> createState() => _SkyHeroBannerState();
}

class _SkyHeroBannerState extends State<SkyHeroBanner>
    with SingleTickerProviderStateMixin {
  int _stickerDropId = 0;
  bool _dropping = false;

  void _tapCloud() {
    setState(() {
      _stickerDropId++;
      _dropping = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.cozy;
    final isNight = widget.isNight;
    final reduced = context.reduceMotion;

    final skyGradient = isNight
        ? const LinearGradient(
            colors: [Color(0xFF39346B), Color(0xFF564F96)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
        : LinearGradient(
            colors: [p.pastelSky, p.pastelHoney],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );
    final fg = isNight ? const Color(0xFFFFF8E8) : p.ink;
    final fgMuted = isNight ? const Color(0xFFDAD5F7) : p.inkMuted;

    return Container(
      decoration: BoxDecoration(
        gradient: skyGradient,
        borderRadius: BorderRadius.circular(CozyRadii.bento),
        border: Border.all(
          color: isNight ? const Color(0xFF28244D) : p.border,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: isNight ? const Color(0xFF28244D) : p.shadowHard,
            offset: const Offset(0, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(CozyRadii.bento - 1.5),
        child: Stack(
          children: [
            // Twinkling stars or cozy sun
            if (isNight)
              Positioned(
                top: 14,
                right: 112,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: const Color(0xFFF9E498).withValues(alpha: 0.9),
                ),
              )
            else
              Positioned(
                top: -18,
                left: -18,
                child: Container(
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    color: p.accentSoft.withValues(alpha: 0.55),
                    shape: BoxShape.circle,
                  ),
                ),
              ),

            // Tappable drifting cloud Easter egg (drops cute stickers!)
            Positioned(
              top: 10,
              right: 12,
              child: GestureDetector(
                onTap: _tapCloud,
                child: Tooltip(
                  message: 'Chạm đám mây thử xem!',
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isNight
                          ? Colors.white.withValues(alpha: 0.16)
                          : Colors.white.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(CozyRadii.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isNight
                              ? Icons.nightlight_round
                              : Icons.cloud_rounded,
                          size: 18,
                          color: isNight
                              ? const Color(0xFFF9E498)
                              : const Color(0xFF7CA7CE),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isNight ? 'Đêm' : 'Ngày',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Falling sticker stars Easter egg
            if (_dropping && !reduced)
              TweenAnimationBuilder<double>(
                key: ValueKey(_stickerDropId),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1100),
                curve: Curves.easeIn,
                builder: (_, t, _) {
                  final angle = t * math.pi;
                  return Stack(
                    children: [
                      for (var i = 0; i < 4; i++)
                        Positioned(
                          right: 16.0 + i * 24.0,
                          top: 24 + (t * (80 + i * 14)),
                          child: Opacity(
                            opacity: (1 - t).clamp(0.0, 1.0),
                            child: Transform.rotate(
                              angle: i.isEven ? angle : -angle,
                              child: Icon(
                                i.isEven
                                    ? Icons.star_rounded
                                    : Icons.favorite_rounded,
                                size: 16,
                                color: i.isEven
                                    ? p.accent
                                    : const Color(0xFFEF6C8A),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),

            Padding(
              padding: const EdgeInsets.fromLTRB(18, 44, 14, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.dateLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: fgMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.greeting,
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w900,
                            color: fg,
                            letterSpacing: -0.5,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.subtitle,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: fgMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InteractiveMochi(
                    size: 76,
                    baseMood: isNight ? MochiMood.sleepy : MochiMood.idle,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
