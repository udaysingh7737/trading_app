import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../money/inr_format.dart';
import '../money/money.dart';

/// `+12.30 (+0.96%)` coloured by sign.
class ChangeText extends StatelessWidget {
  const ChangeText({
    super.key,
    required this.change,
    required this.percent,
    this.style,
    this.showRupeeSymbol = false,
    this.textAlign = TextAlign.end,
  });

  final Money change;
  final Percent percent;
  final TextStyle? style;
  final bool showRupeeSymbol;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final sign = change.paise.sign;
    final color = sign > 0
        ? palette.gainText
        : (sign < 0 ? palette.lossText : palette.textSecondary);
    return Text(
      '${formatInr(change, signed: true, symbol: showRupeeSymbol)} '
      '(${formatPercent(percent)})',
      textAlign: textAlign,
      maxLines: 1,
      overflow: TextOverflow.fade,
      softWrap: false,
      style: AppText.numeric.merge(style).copyWith(color: color),
    );
  }
}

/// Pill badge `▲ +2.25 (+0.13%)` or `▼ -4.55 (-0.35%)` matching the dark
/// trading UI.
class ChangeBadge extends StatelessWidget {
  const ChangeBadge({
    super.key,
    required this.change,
    required this.percent,
    this.showRupeeSymbol = false,
    this.fontSize = 11,
  });

  final Money change;
  final Percent percent;
  final bool showRupeeSymbol;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final sign = change.paise.sign;
    final bgColor = AppColors.forSign(sign);
    final fgColor = sign > 0
        ? palette.gainText
        : (sign < 0 ? palette.lossText : palette.textSecondary);
    final arrow = sign > 0 ? '▲ ' : (sign < 0 ? '▼ ' : '');
    final text =
        '$arrow${formatInr(change, signed: true, symbol: showRupeeSymbol)} '
        '(${formatPercent(percent)})';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor.withValues(alpha: palette.isLight ? 0.14 : 0.16),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: AppText.numeric.copyWith(
          color: fgColor,
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          height: 1.25,
        ),
      ),
    );
  }
}

/// Rounded-square icon button used in screen headers (search, filters, alerts).
class CircleActionButton extends StatelessWidget {
  const CircleActionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final radius = BorderRadius.circular(11);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? palette.accent.withValues(alpha: palette.isLight ? 0.14 : 0.16)
            : palette.surfaceElevated.withValues(
                alpha: palette.isLight ? 0.85 : 0.65,
              ),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: active
                ? palette.accent.withValues(alpha: 0.45)
                : palette.border,
          ),
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: radius,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              icon,
              size: 18,
              color: active ? palette.accent : palette.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Seamless header container that integrates naturally into the screen background.
class BlendedHeader extends StatelessWidget {
  const BlendedHeader({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.accent.withValues(
              alpha: palette.isLight ? 0.04 : 0.045,
            ),
            palette.background.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.9],
        ),
      ),
      child: SafeArea(bottom: false, child: child),
    );
  }
}

/// Glowing status dot for LIVE / PAUSED indicators.
class LiveDot extends StatelessWidget {
  const LiveDot({super.key, required this.live});

  final bool live;

  @override
  Widget build(BuildContext context) {
    final color = live ? AppPalette.of(context).accent : Colors.amber;
    return Container(
      width: 16,
      height: 16,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.2),
      ),
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
        ),
      ),
    );
  }
}

/// Friendly placeholder for empty lists.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.outline),
            const SizedBox(height: 16),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            if (action != null) ...[
              const SizedBox(height: 20),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// A small label/value pair used in summaries and order details.
class LabeledValue extends StatelessWidget {
  const LabeledValue({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.large = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final CrossAxisAlignment crossAxisAlignment;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.numeric
              .merge(large ? theme.textTheme.titleMedium : theme.textTheme.bodyMedium)
              .copyWith(color: valueColor, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

/// A row of `label ........ value` for detail lists.
class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                style: AppText.numeric
                    .merge(emphasize
                        ? theme.textTheme.titleMedium
                        : theme.textTheme.bodyMedium)
                    .copyWith(
                      color: valueColor,
                      fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
