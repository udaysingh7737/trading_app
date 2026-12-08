import 'package:flutter/foundation.dart';

import '../../core/money/money.dart';
import '../../market/price_store.dart';
import '../trading/holding.dart';
import '../trading/portfolio_controller.dart';

enum HoldingsSortField {
  pnl('P&L'),
  currentValue('Value'),
  symbol('Symbol');

  const HoldingsSortField(this.label);
  final String label;

  /// Natural first direction when the user picks this field.
  bool get defaultDescending => this != HoldingsSortField.symbol;
}

/// Orders holdings by [field]. Ties are broken by symbol so the order is
/// stable and rows don't flicker when values are equal.
List<String> sortHoldings(
  Iterable<Holding> holdings, {
  required Money Function(String symbol) ltpOf,
  required HoldingsSortField field,
  required bool descending,
}) {
  int key(Holding a, Holding b) => switch (field) {
        HoldingsSortField.pnl =>
          a.pnl(ltpOf(a.symbol)).compareTo(b.pnl(ltpOf(b.symbol))),
        HoldingsSortField.currentValue => a
            .currentValue(ltpOf(a.symbol))
            .compareTo(b.currentValue(ltpOf(b.symbol))),
        HoldingsSortField.symbol => a.symbol.compareTo(b.symbol),
      };

  final sorted = holdings.toList()
    ..sort((a, b) {
      final primary = descending ? key(b, a) : key(a, b);
      return primary != 0 ? primary : a.symbol.compareTo(b.symbol);
    });
  return [for (final h in sorted) h.symbol];
}

/// Aggregate totals across all holdings at one instant.
@immutable
class PortfolioTotals {
  const PortfolioTotals({required this.invested, required this.currentValue});

  factory PortfolioTotals.compute(
    Iterable<Holding> holdings,
    Money Function(String symbol) ltpOf,
  ) {
    var invested = Money.zero;
    var current = Money.zero;
    for (final h in holdings) {
      invested += h.invested;
      current += h.currentValue(ltpOf(h.symbol));
    }
    return PortfolioTotals(invested: invested, currentValue: current);
  }

  final Money invested;
  final Money currentValue;

  Money get pnl => currentValue - invested;
  Percent get pnlPercent => Percent.ratio(pnl, invested);
}

/// Drives the Holdings screen.
///
/// * Exposes [order] (the sorted list of symbols). It notifies **only when
///   the order actually changes** — e.g. a row crossing from loss to gain —
///   so ordinary ticks don't rebuild the list; each row repaints itself.
/// * Exposes [priceChanges], a listenable over just the held symbols, for the
///   summary header.
class HoldingsViewModel extends ChangeNotifier {
  HoldingsViewModel({required this.portfolio, required this.prices}) {
    portfolio.addListener(_onPortfolioChanged);
    _subscribeToPrices();
    _recompute(force: true);
  }

  final PortfolioController portfolio;
  final PriceStore prices;

  HoldingsSortField _field = HoldingsSortField.pnl;
  bool _descending = true;
  List<String> _order = const [];
  Listenable _priceChanges = Listenable.merge(const []);

  HoldingsSortField get field => _field;
  bool get descending => _descending;
  List<String> get order => _order;
  Listenable get priceChanges => _priceChanges;

  /// Selecting the active field flips direction; a new field starts in its
  /// natural direction.
  void sortBy(HoldingsSortField field) {
    if (field == _field) {
      _descending = !_descending;
    } else {
      _field = field;
      _descending = field.defaultDescending;
    }
    _recompute(force: true);
  }

  PortfolioTotals totals() =>
      PortfolioTotals.compute(portfolio.holdings.values, _ltpOf);

  Money _ltpOf(String symbol) => prices.quoteOf(symbol).ltp;

  void _onPortfolioChanged() {
    _subscribeToPrices();
    // Holdings changed (qty/avg/new/removed): rows need their new data.
    _recompute(force: true);
  }

  void _subscribeToPrices() {
    _priceChanges.removeListener(_onPriceTick);
    _priceChanges = prices.watchAll(portfolio.holdings.keys);
    _priceChanges.addListener(_onPriceTick);
  }

  void _onPriceTick() {
    if (_field == HoldingsSortField.symbol) return; // order can't change
    _recompute();
  }

  void _recompute({bool force = false}) {
    final next = sortHoldings(
      portfolio.holdings.values,
      ltpOf: _ltpOf,
      field: _field,
      descending: _descending,
    );
    if (force || !listEquals(next, _order)) {
      _order = next;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _priceChanges.removeListener(_onPriceTick);
    portfolio.removeListener(_onPortfolioChanged);
    super.dispose();
  }
}
