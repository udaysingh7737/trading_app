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
    final color = AppColors.forSign(change.paise.sign);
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
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          Text(
            value,
            style: AppText.numeric
                .merge(emphasize ? theme.textTheme.titleMedium : theme.textTheme.bodyMedium)
                .copyWith(
                  color: valueColor,
                  fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
                ),
          ),
        ],
      ),
    );
  }
}
