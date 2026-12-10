import 'package:flutter/foundation.dart';

import '../../core/money/money.dart';

enum MutualFundCategory {
  all('All'),
  equity('Equity'),
  indexFund('Index'),
  midSmall('Mid & Small'),
  taxSaver('ELSS'),
  hybrid('Hybrid');

  const MutualFundCategory(this.label);
  final String label;
}

@immutable
class MutualFund {
  const MutualFund({
    required this.id,
    required this.name,
    required this.amc,
    required this.amcShort,
    required this.category,
    required this.riskLevel,
    required this.nav,
    required this.dayChangePercent,
    required this.cagr1y,
    required this.cagr3y,
    required this.cagr5y,
    required this.expenseRatio,
    required this.minSip,
    required this.minLumpsum,
    required this.aumCrores,
    required this.rating,
    required this.benchmark,
    required this.exitLoad,
  });

  final String id;
  final String name;
  final String amc;
  final String amcShort;
  final MutualFundCategory category;
  final String riskLevel;
  final Money nav;
  final Percent dayChangePercent;
  final Percent cagr1y;
  final Percent cagr3y;
  final Percent cagr5y;
  final String expenseRatio;
  final Money minSip;
  final Money minLumpsum;
  final int aumCrores;
  final int rating;
  final String benchmark;
  final String exitLoad;
}

abstract final class MutualFundsCatalog {
  static const List<MutualFund> all = [
    MutualFund(
      id: 'PPFAS_FC',
      name: 'Parag Parikh Flexi Cap Direct Growth',
      amc: 'PPFAS Mutual Fund',
      amcShort: 'PP',
      category: MutualFundCategory.equity,
      riskLevel: 'Very High',
      nav: Money.paise(8642), // ₹86.42
      dayChangePercent: Percent.hundredths(68),
      cagr1y: Percent.hundredths(2415),
      cagr3y: Percent.hundredths(2180),
      cagr5y: Percent.hundredths(2490),
      expenseRatio: '0.63%',
      minSip: Money.rupees(1000),
      minLumpsum: Money.rupees(1000),
      aumCrores: 84520,
      rating: 5,
      benchmark: 'NIFTY 500 TRI',
      exitLoad: '2% within 365 days',
    ),
    MutualFund(
      id: 'NIPPON_SC',
      name: 'Nippon India Small Cap Direct Growth',
      amc: 'Nippon India MF',
      amcShort: 'NI',
      category: MutualFundCategory.midSmall,
      riskLevel: 'Very High',
      nav: Money.paise(17985), // ₹179.85
      dayChangePercent: Percent.hundredths(114),
      cagr1y: Percent.hundredths(3120),
      cagr3y: Percent.hundredths(2940),
      cagr5y: Percent.hundredths(3360),
      expenseRatio: '0.68%',
      minSip: Money.rupees(100),
      minLumpsum: Money.rupees(5000),
      aumCrores: 61480,
      rating: 5,
      benchmark: 'NIFTY Smallcap 250 TRI',
      exitLoad: '1% within 1 year',
    ),
    MutualFund(
      id: 'UTI_N50',
      name: 'UTI Nifty 50 Index Direct Growth',
      amc: 'UTI Mutual Fund',
      amcShort: 'UT',
      category: MutualFundCategory.indexFund,
      riskLevel: 'Very High',
      nav: Money.paise(16834), // ₹168.34
      dayChangePercent: Percent.hundredths(42),
      cagr1y: Percent.hundredths(1785),
      cagr3y: Percent.hundredths(1490),
      cagr5y: Percent.hundredths(1640),
      expenseRatio: '0.18%',
      minSip: Money.rupees(500),
      minLumpsum: Money.rupees(5000),
      aumCrores: 21350,
      rating: 5,
      benchmark: 'NIFTY 50 TRI',
      exitLoad: 'Nil',
    ),
    MutualFund(
      id: 'HDFC_MC',
      name: 'HDFC Mid-Cap Opportunities Direct Growth',
      amc: 'HDFC Mutual Fund',
      amcShort: 'HD',
      category: MutualFundCategory.midSmall,
      riskLevel: 'Very High',
      nav: Money.paise(19210), // ₹192.10
      dayChangePercent: Percent.hundredths(-28),
      cagr1y: Percent.hundredths(2840),
      cagr3y: Percent.hundredths(2710),
      cagr5y: Percent.hundredths(2895),
      expenseRatio: '0.76%',
      minSip: Money.rupees(100),
      minLumpsum: Money.rupees(100),
      aumCrores: 74910,
      rating: 5,
      benchmark: 'NIFTY Midcap 150 TRI',
      exitLoad: '1% within 1 year',
    ),
    MutualFund(
      id: 'QUANT_ELSS',
      name: 'Quant ELSS Tax Saver Direct Growth',
      amc: 'Quant Mutual Fund',
      amcShort: 'QT',
      category: MutualFundCategory.taxSaver,
      riskLevel: 'Very High',
      nav: Money.paise(39840), // ₹398.40
      dayChangePercent: Percent.hundredths(85),
      cagr1y: Percent.hundredths(2650),
      cagr3y: Percent.hundredths(2320),
      cagr5y: Percent.hundredths(3180),
      expenseRatio: '0.71%',
      minSip: Money.rupees(500),
      minLumpsum: Money.rupees(500),
      aumCrores: 10840,
      rating: 4,
      benchmark: 'NIFTY 500 TRI',
      exitLoad: 'Nil (3Y lock-in)',
    ),
    MutualFund(
      id: 'ICICI_BAF',
      name: 'ICICI Pru Balanced Advantage Direct Growth',
      amc: 'ICICI Prudential MF',
      amcShort: 'IC',
      category: MutualFundCategory.hybrid,
      riskLevel: 'High',
      nav: Money.paise(7655), // ₹76.55
      dayChangePercent: Percent.hundredths(24),
      cagr1y: Percent.hundredths(1490),
      cagr3y: Percent.hundredths(1380),
      cagr5y: Percent.hundredths(1425),
      expenseRatio: '0.86%',
      minSip: Money.rupees(100),
      minLumpsum: Money.rupees(500),
      aumCrores: 60120,
      rating: 4,
      benchmark: 'CRISIL Hybrid 50+50',
      exitLoad: '1% above 30% within 1Y',
    ),
    MutualFund(
      id: 'SBI_CONTRA',
      name: 'SBI Contra Direct Growth',
      amc: 'SBI Mutual Fund',
      amcShort: 'SB',
      category: MutualFundCategory.equity,
      riskLevel: 'Very High',
      nav: Money.paise(38420), // ₹384.20
      dayChangePercent: Percent.hundredths(51),
      cagr1y: Percent.hundredths(2740),
      cagr3y: Percent.hundredths(2580),
      cagr5y: Percent.hundredths(2960),
      expenseRatio: '0.61%',
      minSip: Money.rupees(500),
      minLumpsum: Money.rupees(5000),
      aumCrores: 41890,
      rating: 5,
      benchmark: 'BSE 500 TRI',
      exitLoad: '1% within 1 year',
    ),
    MutualFund(
      id: 'MOTILAL_M150',
      name: 'Motilal Oswal Nifty Midcap 150 Index Direct',
      amc: 'Motilal Oswal MF',
      amcShort: 'MO',
      category: MutualFundCategory.indexFund,
      riskLevel: 'Very High',
      nav: Money.paise(3718), // ₹37.18
      dayChangePercent: Percent.hundredths(-15),
      cagr1y: Percent.hundredths(2680),
      cagr3y: Percent.hundredths(2460),
      cagr5y: Percent.hundredths(2610),
      expenseRatio: '0.30%',
      minSip: Money.rupees(500),
      minLumpsum: Money.rupees(500),
      aumCrores: 2040,
      rating: 4,
      benchmark: 'NIFTY Midcap 150 TRI',
      exitLoad: '1% within 15 days',
    ),
  ];

  static MutualFund? byId(String id) {
    for (final f in all) {
      if (f.id == id) return f;
    }
    return null;
  }
}

@immutable
class MutualFundHolding {
  const MutualFundHolding({
    required this.fundId,
    required this.unitsMilli,
    required this.invested,
    required this.avgNav,
    required this.folioNumber,
  });

  factory MutualFundHolding.fromJson(Map<String, dynamic> json) =>
      MutualFundHolding(
        fundId: json['fundId'] as String,
        unitsMilli: json['unitsMilli'] as int,
        invested: Money.paise(json['investedPaise'] as int),
        avgNav: Money.paise(json['avgNavPaise'] as int),
        folioNumber: json['folioNumber'] as String,
      );

  final String fundId;
  final int unitsMilli; // 1000 = 1.000 unit
  final Money invested;
  final Money avgNav;
  final String folioNumber;

  double get units => unitsMilli / 1000.0;

  Money currentValue(Money nav) =>
      Money.paise(((unitsMilli * nav.paise) / 1000).round());

  Money pnl(Money nav) => currentValue(nav) - invested;

  Percent pnlPercent(Money nav) => Percent.ratio(pnl(nav), invested);

  Map<String, Object?> toJson() => {
        'fundId': fundId,
        'unitsMilli': unitsMilli,
        'investedPaise': invested.paise,
        'avgNavPaise': avgNav.paise,
        'folioNumber': folioNumber,
      };
}

enum MutualFundOrderType {
  sip('SIP'),
  lumpsum('One-time'),
  redeem('Redeem');

  const MutualFundOrderType(this.label);
  final String label;
}

@immutable
class MutualFundSip {
  const MutualFundSip({
    required this.id,
    required this.fundId,
    required this.amount,
    required this.dayOfMonth,
    required this.active,
    required this.installmentsPaid,
    required this.createdAt,
  });

  factory MutualFundSip.fromJson(Map<String, dynamic> json) => MutualFundSip(
        id: json['id'] as String,
        fundId: json['fundId'] as String,
        amount: Money.paise(json['amountPaise'] as int),
        dayOfMonth: json['dayOfMonth'] as int,
        active: json['active'] as bool,
        installmentsPaid: json['installmentsPaid'] as int,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );

  final String id;
  final String fundId;
  final Money amount;
  final int dayOfMonth;
  final bool active;
  final int installmentsPaid;
  final DateTime createdAt;

  MutualFundSip copyWith({bool? active, int? installmentsPaid}) => MutualFundSip(
        id: id,
        fundId: fundId,
        amount: amount,
        dayOfMonth: dayOfMonth,
        active: active ?? this.active,
        installmentsPaid: installmentsPaid ?? this.installmentsPaid,
        createdAt: createdAt,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'fundId': fundId,
        'amountPaise': amount.paise,
        'dayOfMonth': dayOfMonth,
        'active': active,
        'installmentsPaid': installmentsPaid,
        'createdAt': createdAt.toIso8601String(),
      };
}

@immutable
class MutualFundOrder {
  const MutualFundOrder({
    required this.id,
    required this.fundId,
    required this.type,
    required this.amount,
    required this.nav,
    required this.unitsMilli,
    required this.executedAt,
  });

  factory MutualFundOrder.fromJson(Map<String, dynamic> json) => MutualFundOrder(
        id: json['id'] as String,
        fundId: json['fundId'] as String,
        type: MutualFundOrderType.values.byName(json['type'] as String),
        amount: Money.paise(json['amountPaise'] as int),
        nav: Money.paise(json['navPaise'] as int),
        unitsMilli: json['unitsMilli'] as int,
        executedAt: DateTime.parse(json['executedAt'] as String),
      );

  final String id;
  final String fundId;
  final MutualFundOrderType type;
  final Money amount;
  final Money nav;
  final int unitsMilli;
  final DateTime executedAt;

  Map<String, Object?> toJson() => {
        'id': id,
        'fundId': fundId,
        'type': type.name,
        'amountPaise': amount.paise,
        'navPaise': nav.paise,
        'unitsMilli': unitsMilli,
        'executedAt': executedAt.toIso8601String(),
      };
}
