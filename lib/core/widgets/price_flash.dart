import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../market/quote.dart';

/// Briefly tints its background green (up-tick) or red (down-tick) whenever
/// [quote] changes, then fades out.
///
/// The animation only repaints this widget's box; [child] is passed through
/// untouched, so the text isn't rebuilt by the animation.
class PriceFlash extends StatefulWidget {
  const PriceFlash({
    super.key,
    required this.quote,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(4)),
  });

  final ValueListenable<Quote> quote;
  final Widget child;
  final BorderRadius borderRadius;

  @override
  State<PriceFlash> createState() => _PriceFlashState();
}

class _PriceFlashState extends State<PriceFlash>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 450);

  late final AnimationController _controller =
      AnimationController(vsync: this, duration: _duration, value: 1);
  Color _color = Colors.transparent;

  @override
  void initState() {
    super.initState();
    widget.quote.addListener(_onQuote);
  }

  @override
  void didUpdateWidget(PriceFlash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quote != widget.quote) {
      // Rebound to another symbol: never carry over the old flash.
      oldWidget.quote.removeListener(_onQuote);
      widget.quote.addListener(_onQuote);
      _controller.value = 1;
    }
  }

  void _onQuote() {
    final direction = widget.quote.value.direction;
    if (direction == PriceDirection.unchanged) return;
    _color = direction == PriceDirection.up ? AppColors.gain : AppColors.loss;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    widget.quote.removeListener(_onQuote);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final strength = 1 - Curves.easeOut.transform(_controller.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            color: _color.withValues(alpha: 0.38 * strength),
            borderRadius: widget.borderRadius,
          ),
          child: child,
        );
      },
    );
  }
}
