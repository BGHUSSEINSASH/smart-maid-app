import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/tokens.dart';

/// Staggered entrance for a widget that appears once.
///
/// `index` drives the delay so a list reads top-to-bottom instead of appearing
/// as one block. Collapses to the child alone when the platform requests
/// reduced animation.
class Reveal extends StatelessWidget {
  final Widget child;
  final int index;
  final double offset;
  final Curve curve;

  const Reveal({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 0.06,
    this.curve = AppMotion.decelerate,
  });

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return child;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      // Entrance is delayed, never shortened: the total stay must still fit
      // inside the emphasis budget so a long list does not finish animating
      // after the user has already scrolled past it.
      duration: AppMotion.emphasis + AppMotion.staggerDelay(index),
      curve: curve,
      builder: (context, value, child) => FractionalTranslation(
        translation: Offset(0, (1 - value) * offset),
        child: Opacity(opacity: value.clamp(0, 1), child: child),
      ),
      child: child,
    );
  }
}

/// Scale-on-press wrapper: the tactile half of a tap.
///
/// Uses `Transform.scale` only — no size change — so pressing never triggers a
/// relayout of the row it sits in.
class PressableScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;

  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.975,
  });

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  void _tap() {
    if (widget.onTap == null) return;
    HapticFeedback.selectionClick();
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    // Reduced motion: the press scale is decoration; the tap and its
    // haptic still work, but nothing animates.
    final anim = !context.reduceMotion;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? _tap : null,
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              HapticFeedback.mediumImpact();
              widget.onLongPress!();
            },
      onTapDown: enabled ? (_) => _setPressed(true) : null,
      onTapUp: enabled ? (_) => _setPressed(false) : null,
      onTapCancel: enabled ? () => _setPressed(false) : null,
      child: anim
          ? AnimatedScale(
              scale: _pressed ? widget.pressedScale : 1,
              duration: context.dur(AppMotion.fast),
              curve: AppMotion.standard,
              child: widget.child,
            )
          : widget.child,
    );
  }
}

/// A pulsing presence dot — used for live availability, never for decoration.
///
/// `animate: false` renders a static dot. Lists use that: a repeating ticker
/// per card keeps the vsync alive for no added meaning, and colour alone
/// already encodes availability.
class PresenceDot extends StatefulWidget {
  final Color color;
  final double size;
  final bool animate;

  const PresenceDot({
    super.key,
    required this.color,
    this.size = 10,
    this.animate = true,
  });

  @override
  State<PresenceDot> createState() => _PresenceDotState();
}

class _PresenceDotState extends State<PresenceDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    duration: const Duration(milliseconds: 1600),
    vsync: this,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Starting in initState would read MediaQuery before the element is ready;
    // this also lets the dot react when the user toggles reduce-motion.
    if (widget.animate && !MediaQuery.disableAnimationsOf(context)) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate || MediaQuery.disableAnimationsOf(context)) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return SizedBox(
          width: widget.size * 2,
          height: widget.size * 2,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: widget.size + widget.size * t,
                height: widget.size + widget.size * t,
                decoration: BoxDecoration(
                  color: widget.color.withValues(alpha: 0.28 * (1 - t)),
                  shape: BoxShape.circle,
                ),
              ),
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  color: widget.color,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
