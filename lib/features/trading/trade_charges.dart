import 'package:flutter/foundation.dart';

import '../../core/money/money.dart';
import 'order.dart';

/// Statutory and brokerage fee breakdown for NSE Cash / Equity Delivery trades.
///
/// All calculations use exact integer paise ([Money.scale]) with zero doubles:
/// * Brokerage: 0.03% or ₹20 whichever is lower (waived during 3-Month Zero Brokerage)
/// * STT: 0.1% on Buy & Sell
/// * NSE Transaction Charges: 0.00297% on Buy & Sell
/// * Stamp Duty: 0.015% on Buy only
/// * SEBI Charges: 0.0001% on Buy & Sell
/// * IPFT Charges: 0.0001% on Buy & Sell
/// * GST: 18% on (Brokerage + NSE + SEBI + IPFT)
@immutable
class TradeCharges {
  const TradeCharges({
    required this.side,
    required this.tradeValue,
    required this.standardBrokerage,
    required this.brokerage,
    required this.stt,
    required this.nseCharges,
    required this.stampDuty,
    required this.sebiCharges,
    required this.ipftCharges,
    required this.gst,
    required this.zeroBrokerageApplied,
  });

  factory TradeCharges.compute({
    required OrderSide side,
    required Money tradeValue,
    bool zeroBrokerage = true,
  }) {
    if (!tradeValue.isPositive) {
      return TradeCharges(
        side: side,
        tradeValue: Money.zero,
        standardBrokerage: Money.zero,
        brokerage: Money.zero,
        stt: Money.zero,
        nseCharges: Money.zero,
        stampDuty: Money.zero,
        sebiCharges: Money.zero,
        ipftCharges: Money.zero,
        gst: Money.zero,
        zeroBrokerageApplied: zeroBrokerage,
      );
    }

    final rawBrokerage = tradeValue.scale(3, 10000); // 0.03%
    final stdBrokerage = Money.min(rawBrokerage, const Money.rupees(20));
    final actualBrokerage = zeroBrokerage ? Money.zero : stdBrokerage;

    final stt = tradeValue.scale(10, 10000); // 0.1%
    final nse = tradeValue.scale(297, 10000000); // 0.00297%
    final stamp = side == OrderSide.buy
        ? tradeValue.scale(15, 100000) // 0.015% Buy only
        : Money.zero;
    final sebi = tradeValue.scale(1, 1000000); // 0.0001%
    final ipft = tradeValue.scale(1, 1000000); // 0.0001%
    final gstBase = actualBrokerage + nse + sebi + ipft;
    final gst = gstBase.scale(18, 100); // 18%

    return TradeCharges(
      side: side,
      tradeValue: tradeValue,
      standardBrokerage: stdBrokerage,
      brokerage: actualBrokerage,
      stt: stt,
      nseCharges: nse,
      stampDuty: stamp,
      sebiCharges: sebi,
      ipftCharges: ipft,
      gst: gst,
      zeroBrokerageApplied: zeroBrokerage,
    );
  }

  factory TradeCharges.fromJson(Map<String, dynamic> json) {
    final sideName = json['side'] as String? ?? 'buy';
    final side = OrderSide.values.firstWhere(
      (s) => s.name == sideName,
      orElse: () => OrderSide.buy,
    );
    return TradeCharges(
      side: side,
      tradeValue: Money.paise(json['tradeValuePaise'] as int? ?? 0),
      standardBrokerage:
          Money.paise(json['standardBrokeragePaise'] as int? ?? 0),
      brokerage: Money.paise(json['brokeragePaise'] as int? ?? 0),
      stt: Money.paise(json['sttPaise'] as int? ?? 0),
      nseCharges: Money.paise(json['nseChargesPaise'] as int? ?? 0),
      stampDuty: Money.paise(json['stampDutyPaise'] as int? ?? 0),
      sebiCharges: Money.paise(json['sebiChargesPaise'] as int? ?? 0),
      ipftCharges: Money.paise(json['ipftChargesPaise'] as int? ?? 0),
      gst: Money.paise(json['gstPaise'] as int? ?? 0),
      zeroBrokerageApplied: json['zeroBrokerageApplied'] as bool? ?? true,
    );
  }

  final OrderSide side;
  final Money tradeValue;
  final Money standardBrokerage;
  final Money brokerage;
  final Money stt;
  final Money nseCharges;
  final Money stampDuty;
  final Money sebiCharges;
  final Money ipftCharges;
  final Money gst;
  final bool zeroBrokerageApplied;

  Money get brokerageSaved =>
      zeroBrokerageApplied ? standardBrokerage : Money.zero;

  Money get regulatoryTotal =>
      stt + nseCharges + stampDuty + sebiCharges + ipftCharges + gst;

  Money get total => brokerage + regulatoryTotal;

  Map<String, dynamic> toJson() => {
        'side': side.name,
        'tradeValuePaise': tradeValue.paise,
        'standardBrokeragePaise': standardBrokerage.paise,
        'brokeragePaise': brokerage.paise,
        'sttPaise': stt.paise,
        'nseChargesPaise': nseCharges.paise,
        'stampDutyPaise': stampDuty.paise,
        'sebiChargesPaise': sebiCharges.paise,
        'ipftChargesPaise': ipftCharges.paise,
        'gstPaise': gst.paise,
        'zeroBrokerageApplied': zeroBrokerageApplied,
      };
}
