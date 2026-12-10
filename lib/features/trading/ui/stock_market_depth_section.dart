import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/money/money.dart';
import '../../../market/instrument.dart';
import '../../../market/quote.dart';

/// 5-level live order book depth (`Qty | Bids | Offers | Qty`), matching
/// standard Indian broker detail screens.
class MarketDepthCard extends StatelessWidget {
  const MarketDepthCard({super.key, required this.quote});

  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final seed = quote.symbol.codeUnits.fold<int>(0, (a, b) => a * 31 + b);
    final rng = math.Random(seed + quote.tickCount);

    final bidQtys = <int>[];
    final offerQtys = <int>[];
    for (var i = 0; i < 5; i++) {
      bidQtys.add(150 + rng.nextInt(1450) * 5);
      offerQtys.add(150 + rng.nextInt(1450) * 5);
    }
    final maxBid = bidQtys.reduce(math.max);
    final maxOffer = offerQtys.reduce(math.max);
    final totalBid = bidQtys.reduce((a, b) => a + b);
    final totalOffer = offerQtys.reduce((a, b) => a + b);
    final tick = Instruments.tickSize.paise;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Qty',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'Bids',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Offers',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'Qty',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < 5; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: _DepthQtyCell(
                      qty: bidQtys[i],
                      fraction: bidQtys[i] / maxBid,
                      price: Money.paise(
                        math.max(tick, quote.ltp.paise - (i + 1) * tick),
                      ),
                      isBid: true,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    flex: 2,
                    child: _DepthQtyCell(
                      qty: offerQtys[i],
                      fraction: offerQtys[i] / maxOffer,
                      price: Money.paise(quote.ltp.paise + i * tick),
                      isBid: false,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          const Divider(),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  formatQuantity(totalBid),
                  style: AppText.numeric.copyWith(
                    color: palette.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                'Totals',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Expanded(
                child: Text(
                  formatQuantity(totalOffer),
                  textAlign: TextAlign.end,
                  style: AppText.numeric.copyWith(
                    color: palette.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DepthQtyCell extends StatelessWidget {
  const _DepthQtyCell({
    required this.qty,
    required this.fraction,
    required this.price,
    required this.isBid,
  });

  final int qty;
  final double fraction;
  final Money price;
  final bool isBid;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final barColor = (isBid ? AppColors.gain : AppColors.loss)
        .withValues(alpha: palette.isLight ? 0.16 : 0.22);
    final priceColor = isBid ? palette.gainText : palette.lossText;

    final qtyWidget = Expanded(
      child: Stack(
        alignment: isBid ? Alignment.centerLeft : Alignment.centerRight,
        children: [
          FractionallySizedBox(
            widthFactor: fraction.clamp(0.12, 1.0),
            child: Container(
              height: 22,
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Text(
              formatQuantity(qty),
              style: AppText.numeric.copyWith(
                color: priceColor,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    final priceWidget = Expanded(
      child: Text(
        formatInr(price, symbol: false),
        textAlign: isBid ? TextAlign.end : TextAlign.start,
        style: AppText.numeric.copyWith(
          color: priceColor,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    return Row(
      children: isBid
          ? [qtyWidget, const SizedBox(width: 6), priceWidget]
          : [priceWidget, const SizedBox(width: 6), qtyWidget],
    );
  }
}

/// Upper and lower NSE ±20% circuit limits card.
class CircuitLimitsCard extends StatelessWidget {
  const CircuitLimitsCard({super.key, required this.quote});

  final Quote quote;

  static Money _alignToTick(int paise) {
    final tick = Instruments.tickSize.paise;
    return Money.paise(math.max(tick, (paise / tick).round() * tick));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final upper = _alignToTick((quote.previousClose.paise * 1.20).round());
    final lower = _alignToTick((quote.previousClose.paise * 0.80).round());

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                Text(
                  'Upper Circuit',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  formatInr(upper),
                  style: AppText.numeric.copyWith(
                    color: palette.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Container(width: 1, height: 32, color: palette.border),
          Expanded(
            child: Column(
              children: [
                Text(
                  'Lower Circuit',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  formatInr(lower),
                  style: AppText.numeric.copyWith(
                    color: palette.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Day's price range slider with LTP pill marker + Open / High / Low / Prev. Close.
class DayRangeAndOhlcCard extends StatelessWidget {
  const DayRangeAndOhlcCard({
    super.key,
    required this.quote,
    required this.openPrice,
  });

  final Quote quote;
  final Money openPrice;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final span = math.max(1, quote.high.paise - quote.low.paise);
    final pos = ((quote.ltp.paise - quote.low.paise) / span).clamp(0.0, 1.0);
    final barColor = quote.change.isNegative ? AppColors.loss : AppColors.gain;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              const pillWidth = 68.0;
              final usable = math.max(0.0, constraints.maxWidth - pillWidth);
              final left = usable * pos;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(left: left),
                    child: Container(
                      width: pillWidth,
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: palette.textSecondary.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        formatInr(quote.ltp, symbol: false),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.numeric.copyWith(
                          color: palette.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: SizedBox(
                      height: 5,
                      child: Stack(
                        children: [
                          Container(
                            color: palette.border,
                          ),
                          FractionallySizedBox(
                            widthFactor: pos.clamp(0.06, 1.0),
                            child: Container(color: barColor),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _OhlcCell(
                  label: 'Open',
                  value: formatInr(openPrice, symbol: false),
                  align: CrossAxisAlignment.start,
                ),
              ),
              Expanded(
                child: _OhlcCell(
                  label: 'High',
                  value: formatInr(quote.high, symbol: false),
                  align: CrossAxisAlignment.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _OhlcCell(
                  label: 'Low',
                  value: formatInr(quote.low, symbol: false),
                  align: CrossAxisAlignment.start,
                ),
              ),
              Expanded(
                child: _OhlcCell(
                  label: 'Prev. Close',
                  value: formatInr(quote.previousClose, symbol: false),
                  align: CrossAxisAlignment.end,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OhlcCell extends StatelessWidget {
  const _OhlcCell({
    required this.label,
    required this.value,
    required this.align,
  });

  final String label;
  final String value;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: align,
      children: [
        Text(
          label,
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: AppText.numeric.copyWith(
            color: palette.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// Bottom market stats card (Volume, Avg. Trade Price, Circuit Band, Tick Size).
class MarketStatsCard extends StatelessWidget {
  const MarketStatsCard({
    super.key,
    required this.quote,
    required this.openPrice,
  });

  final Quote quote;
  final Money openPrice;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final seed = quote.symbol.codeUnits.fold<int>(0, (a, b) => a * 17 + b);
    final volume = 240000 + (seed % 900) * 1850 + quote.tickCount * 420;
    final avgPrice = Money.paise(
      ((openPrice.paise + quote.high.paise + quote.low.paise + quote.ltp.paise) /
              4)
          .round(),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          _statRow(palette, 'Volume', formatQuantity(volume)),
          _statRow(palette, 'Avg. Price', formatInr(avgPrice)),
          _statRow(palette, 'Circuit Band', '±20% (NSE EQ)'),
          _statRow(palette, 'Tick Size', formatInr(Instruments.tickSize)),
        ],
      ),
    );
  }

  Widget _statRow(AppPalette palette, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                style: AppText.numeric.copyWith(
                  color: palette.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
