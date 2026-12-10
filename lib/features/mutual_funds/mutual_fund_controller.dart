import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/money/money.dart';
import '../../core/persistence/json_store.dart';
import '../trading/portfolio_controller.dart';
import 'mutual_fund.dart';

/// Manages Mutual Fund holdings, SIPs, redemptions, and Groww/INDmoney-style
/// dashboard aggregates (Invested, Current Value, 1D Return, XIRR).
class MutualFundController extends ChangeNotifier {
  MutualFundController({
    required JsonStore store,
    required PortfolioController portfolio,
    DateTime Function()? clock,
  })  : _store = store,
        _portfolio = portfolio,
        _clock = clock ?? DateTime.now;

  static const storageKey = 'mutual_funds.v1';

  final JsonStore _store;
  final PortfolioController _portfolio;
  final DateTime Function() _clock;

  Map<String, MutualFundHolding> _holdings = const {};
  List<MutualFundSip> _sips = const [];
  List<MutualFundOrder> _orders = const [];
  int _seq = 1;

  List<MutualFundHolding> get holdings =>
      List.unmodifiable(_holdings.values.toList());
  List<MutualFundSip> get sips => _sips;
  List<MutualFundOrder> get orders => _orders;

  MutualFundHolding? holdingOf(String fundId) => _holdings[fundId];

  List<MutualFundOrder> ordersFor(String fundId) => List.unmodifiable([
        for (final o in _orders)
          if (o.fundId == fundId) o,
      ]);

  int get activeSipCount => _sips.where((s) => s.active).length;

  Money get monthlySipTotal {
    var total = Money.zero;
    for (final s in _sips) {
      if (s.active) total += s.amount;
    }
    return total;
  }

  Money get totalInvested {
    var total = Money.zero;
    for (final h in _holdings.values) {
      total += h.invested;
    }
    return total;
  }

  Money get totalCurrentValue {
    var total = Money.zero;
    for (final h in _holdings.values) {
      final fund = MutualFundsCatalog.byId(h.fundId);
      if (fund != null) total += h.currentValue(fund.nav);
    }
    return total;
  }

  Money get totalReturns => totalCurrentValue - totalInvested;

  Percent get totalReturnsPercent =>
      Percent.ratio(totalReturns, totalInvested);

  Money get oneDayReturns {
    var paise = 0;
    for (final h in _holdings.values) {
      final fund = MutualFundsCatalog.byId(h.fundId);
      if (fund == null) continue;
      final cur = h.currentValue(fund.nav).paise;
      paise += (cur * fund.dayChangePercent.hundredths / 10000).round();
    }
    return Money.paise(paise);
  }

  /// Portfolio-wide annualized XIRR approximation weighted by current value.
  Percent get portfolioXirr {
    if (_holdings.isEmpty) return Percent.zero;
    var weightedBps = 0;
    var weightSum = 0;
    for (final h in _holdings.values) {
      final fund = MutualFundsCatalog.byId(h.fundId);
      if (fund == null) continue;
      final w = h.currentValue(fund.nav).paise;
      weightedBps += fund.cagr1y.hundredths * w;
      weightSum += w;
    }
    if (weightSum == 0) return Percent.zero;
    return Percent.hundredths((weightedBps / weightSum).round());
  }

  void load() {
    final json = _store.read(storageKey);
    if (json == null) {
      _seedStarterPortfolio();
      return;
    }
    try {
      final rawHoldings = json['holdings'] as List<dynamic>? ?? const [];
      final rawSips = json['sips'] as List<dynamic>? ?? const [];
      final rawOrders = json['orders'] as List<dynamic>? ?? const [];

      _holdings = Map.unmodifiable({
        for (final item in rawHoldings)
          if (item is Map<String, dynamic> &&
              MutualFundsCatalog.byId(item['fundId'] as String) != null)
            item['fundId'] as String: MutualFundHolding.fromJson(item),
      });
      _sips = List.unmodifiable([
        for (final item in rawSips)
          if (item is Map<String, dynamic>) MutualFundSip.fromJson(item),
      ]);
      _orders = List.unmodifiable([
        for (final item in rawOrders)
          if (item is Map<String, dynamic>) MutualFundOrder.fromJson(item),
      ]);
      notifyListeners();
    } catch (_) {
      _seedStarterPortfolio();
    }
  }

  void _seedStarterPortfolio() {
    final now = _clock();
    _holdings = Map.unmodifiable({
      'PPFAS_FC': const MutualFundHolding(
        fundId: 'PPFAS_FC',
        unitsMilli: 204850, // ~204.850 units -> ₹17,703.14 current vs ₹15,000
        invested: Money.rupees(15000),
        avgNav: Money.paise(7322),
        folioNumber: 'PPF-9048120',
      ),
      'UTI_N50': const MutualFundHolding(
        fundId: 'UTI_N50',
        unitsMilli: 67250, // ~67.250 units -> ₹11,320.87 current vs ₹10,000
        invested: Money.rupees(10000),
        avgNav: Money.paise(14870),
        folioNumber: 'UTI-4419082',
      ),
    });
    _sips = List.unmodifiable([
      MutualFundSip(
        id: 'SIP001',
        fundId: 'PPFAS_FC',
        amount: const Money.rupees(5000),
        dayOfMonth: 5,
        active: true,
        installmentsPaid: 3,
        createdAt: now.subtract(const Duration(days: 90)),
      ),
    ]);
    _orders = List.unmodifiable([
      MutualFundOrder(
        id: 'MFO002',
        fundId: 'PPFAS_FC',
        type: MutualFundOrderType.sip,
        amount: const Money.rupees(5000),
        nav: const Money.paise(8120),
        unitsMilli: 61576,
        executedAt: now.subtract(const Duration(days: 15)),
      ),
      MutualFundOrder(
        id: 'MFO001',
        fundId: 'UTI_N50',
        type: MutualFundOrderType.lumpsum,
        amount: const Money.rupees(10000),
        nav: const Money.paise(14870),
        unitsMilli: 67250,
        executedAt: now.subtract(const Duration(days: 45)),
      ),
    ]);
    _commit();
  }

  /// Invests [amount] as a One-time Lumpsum or initial SIP installment using
  /// the shared wallet balance. Returns `null` on success or an error message.
  String? invest({
    required MutualFund fund,
    required Money amount,
    required bool isSip,
    int sipDay = 5,
  }) {
    final min = isSip ? fund.minSip : fund.minLumpsum;
    if (amount < min) {
      return 'Minimum ${isSip ? 'SIP' : 'one-time'} amount is ₹${(min.paise / 100).toStringAsFixed(0)}';
    }
    if (!_portfolio.debitCash(amount)) {
      return 'Insufficient wallet balance. Top up your wallet to invest.';
    }

    final now = _clock();
    final unitsMilli = ((amount.paise * 1000) / fund.nav.paise).round();
    final existing = _holdings[fund.id];
    final nextUnits = (existing?.unitsMilli ?? 0) + unitsMilli;
    final nextInvested = (existing?.invested ?? Money.zero) + amount;
    final nextAvgNav = nextUnits > 0
        ? Money.paise(((nextInvested.paise * 1000) / nextUnits).round())
        : fund.nav;

    final nextHoldings = Map<String, MutualFundHolding>.from(_holdings);
    nextHoldings[fund.id] = MutualFundHolding(
      fundId: fund.id,
      unitsMilli: nextUnits,
      invested: nextInvested,
      avgNav: nextAvgNav,
      folioNumber: existing?.folioNumber ??
          '${fund.amcShort}-${1000000 + (now.millisecondsSinceEpoch % 8999999)}',
    );
    _holdings = Map.unmodifiable(nextHoldings);

    final order = MutualFundOrder(
      id: _nextId('MF', now),
      fundId: fund.id,
      type: isSip ? MutualFundOrderType.sip : MutualFundOrderType.lumpsum,
      amount: amount,
      nav: fund.nav,
      unitsMilli: unitsMilli,
      executedAt: now,
    );
    _orders = List.unmodifiable([order, ..._orders]);

    if (isSip) {
      final sip = MutualFundSip(
        id: _nextId('SIP', now),
        fundId: fund.id,
        amount: amount,
        dayOfMonth: sipDay.clamp(1, 28),
        active: true,
        installmentsPaid: 1,
        createdAt: now,
      );
      _sips = List.unmodifiable([sip, ..._sips]);
    }
    _commit();
    return null;
  }

  /// Redeems [amount] from a held mutual fund back into the wallet.
  String? redeem({
    required MutualFund fund,
    required Money amount,
  }) {
    final holding = _holdings[fund.id];
    if (holding == null) return 'No units held in ${fund.name}';
    final maxVal = holding.currentValue(fund.nav);
    if (!amount.isPositive) return 'Enter a valid redemption amount';
    if (amount > maxVal) return 'Redemption exceeds current holding value';

    final unitsToRedeem = ((amount.paise * 1000) / fund.nav.paise)
        .round()
        .clamp(1, holding.unitsMilli);
    final remainingUnits = holding.unitsMilli - unitsToRedeem;
    final nextHoldings = Map<String, MutualFundHolding>.from(_holdings);

    if (remainingUnits <= 0) {
      nextHoldings.remove(fund.id);
    } else {
      final remainingInvested = Money.paise(
        ((holding.invested.paise * remainingUnits) / holding.unitsMilli)
            .round(),
      );
      nextHoldings[fund.id] = MutualFundHolding(
        fundId: fund.id,
        unitsMilli: remainingUnits,
        invested: remainingInvested,
        avgNav: holding.avgNav,
        folioNumber: holding.folioNumber,
      );
    }

    final now = _clock();
    _holdings = Map.unmodifiable(nextHoldings);
    _portfolio.creditCash(amount);
    _orders = List.unmodifiable([
      MutualFundOrder(
        id: _nextId('RED', now),
        fundId: fund.id,
        type: MutualFundOrderType.redeem,
        amount: amount,
        nav: fund.nav,
        unitsMilli: unitsToRedeem,
        executedAt: now,
      ),
      ..._orders,
    ]);
    _commit();
    return null;
  }

  void toggleSipActive(String sipId) {
    _sips = List.unmodifiable([
      for (final s in _sips)
        if (s.id == sipId) s.copyWith(active: !s.active) else s,
    ]);
    _commit();
  }

  void cancelSip(String sipId) {
    _sips = List.unmodifiable(_sips.where((s) => s.id != sipId));
    _commit();
  }

  String _nextId(String prefix, DateTime now) {
    _seq = (_seq + 1) % 1000;
    return '$prefix${now.millisecondsSinceEpoch.toRadixString(36).toUpperCase()}'
        '${_seq.toString().padLeft(3, '0')}';
  }

  void _commit() {
    notifyListeners();
    unawaited(
      _store.write(storageKey, {
        'holdings': [for (final h in _holdings.values) h.toJson()],
        'sips': [for (final s in _sips) s.toJson()],
        'orders': [for (final o in _orders.take(50)) o.toJson()],
      }),
    );
  }
}
