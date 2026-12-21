import 'package:material_ui/material_ui.dart';

import '../../core/theme/cozy_palette.dart';

/// Tactile 3D "stamp" button with a crisp 3px solid bottom shadow ledge.
class StampButton extends StatefulWidget {
  const StampButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.backgroundColor,
    this.foregroundColor,
    this.shadowColor,
    this.borderColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    this.borderRadius = CozyRadii.button,
    this.expand = false,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? shadowColor;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final bool expand;

  @override
  State<StampButton> createState() => _StampButtonState();
}

class _StampButtonState extends State<StampButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = context.cozy;
    final enabled = widget.onPressed != null;
    final bg = widget.backgroundColor ?? p.nav;
    final fg = widget.foregroundColor ?? p.navOn;
    final ledge = widget.shadowColor ?? Color.lerp(bg, Colors.black, 0.28)!;
    final border = widget.borderColor ?? ledge;
    final isDown = _pressed && enabled;

    final body = AnimatedContainer(
      duration: context.reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 90),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(0, isDown ? 2 : 0, 0),
      padding: widget.padding,
      decoration: BoxDecoration(
        color: enabled ? bg : bg.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(color: enabled ? border : p.border, width: 1.5),
        boxShadow: enabled
            ? [
                BoxShadow(
                  color: ledge,
                  offset: Offset(0, isDown ? 1 : 3),
                  blurRadius: 0,
                ),
              ]
            : const [],
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 14),
        child: IconTheme.merge(
          data: IconThemeData(color: fg, size: 18),
          child: widget.expand
              ? Center(widthFactor: 1, child: widget.child)
              : widget.child,
        ),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
      onTap: widget.onPressed,
      child: Padding(padding: const EdgeInsets.only(bottom: 3), child: body),
    );
  }
}

/// Square tactile stamp icon button that scales slightly on press.
class StampIconButton extends StatefulWidget {
  const StampIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.backgroundColor,
    this.iconColor,
    this.size = 42,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? backgroundColor;
  final Color? iconColor;
  final double size;

  @override
  State<StampIconButton> createState() => _StampIconButtonState();
}

class _StampIconButtonState extends State<StampIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = context.cozy;
    final bg = widget.backgroundColor ?? p.card;
    final fg = widget.iconColor ?? p.ink;
    final btn = GestureDetector(
      onTapDown: widget.onPressed == null
          ? null
          : (_) => setState(() => _pressed = true),
      onTapUp: widget.onPressed == null
          ? null
          : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onPressed == null
          ? null
          : () => setState(() => _pressed = false),
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed ? 0.9 : 1.0,
        duration: context.reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 110),
        curve: kCozySpring,
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: p.border, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: p.shadowHard,
                offset: Offset(0, _pressed ? 1 : 2.5),
                blurRadius: 0,
              ),
            ],
          ),
          child: Icon(widget.icon, color: fg, size: 20),
        ),
      ),
    );
    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: btn);
    }
    return btn;
  }
}

/// Rounded Bento card with warm border and soft crisp bottom ledge.
class BentoCard extends StatelessWidget {
  const BentoCard({
    super.key,
    required this.child,
    this.color,
    this.borderColor,
    this.padding = const EdgeInsets.all(16),
    this.radius = CozyRadii.bento,
    this.onTap,
  });

  final Widget child;
  final Color? color;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.cozy;
    final box = Container(
      decoration: BoxDecoration(
        color: color ?? p.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? p.border, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: p.shadowHard.withValues(alpha: 0.7),
            offset: const Offset(0, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return box;
  }
}

/// Staggered spring entrance animation (honors `MediaQuery.disableAnimations`).
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({super.key, required this.child, this.delayMs = 0});

  final Widget child;
  final int delayMs;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return widget.child;
    return AnimatedSlide(
      offset: _visible ? Offset.zero : const Offset(0, 0.08),
      duration: const Duration(milliseconds: 420),
      curve: kCozySpring,
      child: AnimatedOpacity(
        opacity: _visible ? 1 : 0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
