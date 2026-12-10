import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../market/instrument.dart';

/// Displays the company's real logo fetched from the internet and cached
/// in memory and on disk via [CachedNetworkImage], with a monogram fallback
/// when offline or in headless widget tests.
class CompanyLogo extends StatelessWidget {
  const CompanyLogo({
    super.key,
    required this.symbol,
    this.size = 34,
  });

  final String symbol;
  final double size;

  @override
  Widget build(BuildContext context) {
    final instrument = Instruments.bySymbol(symbol);
    final url = instrument?.logoUrl;
    final radius = size * 0.3;
    final cachePx = (size * MediaQuery.devicePixelRatioOf(context)).round();

    final palette = AppPalette.of(context);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: url == null
          ? _MonogramFallback(symbol: symbol, size: size)
          : CachedNetworkImage(
              imageUrl: url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              memCacheWidth: cachePx,
              memCacheHeight: cachePx,
              fadeInDuration: const Duration(milliseconds: 120),
              placeholder: (_, __) =>
                  _MonogramFallback(symbol: symbol, size: size),
              errorWidget: (_, __, ___) =>
                  _MonogramFallback(symbol: symbol, size: size),
            ),
    );
  }
}

class _MonogramFallback extends StatelessWidget {
  const _MonogramFallback({required this.symbol, required this.size});

  final String symbol;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final letters = symbol.length >= 2 ? symbol.substring(0, 2) : symbol;
    return Container(
      width: size,
      height: size,
      color: palette.surfaceElevated,
      alignment: Alignment.center,
      child: Text(
        letters,
        style: TextStyle(
          color: palette.accent,
          fontSize: size * 0.36,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}
