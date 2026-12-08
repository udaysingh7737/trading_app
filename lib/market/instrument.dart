import 'package:flutter/foundation.dart';

import '../core/money/money.dart';

/// A tradable stock.
@immutable
class Instrument {
  const Instrument({
    required this.symbol,
    required this.name,
    required this.previousClose,
  });

  final String symbol;
  final String name;

  /// Reference price the day's change is measured against.
  final Money previousClose;
}

/// The fixed universe of stocks used throughout the app.
abstract final class Instruments {
  /// NSE minimum price movement: ₹0.05.
  static const Money tickSize = Money.paise(5);

  static const List<Instrument> all = [
    Instrument(symbol: 'RELIANCE', name: 'Reliance Industries', previousClose: Money.paise(128540)),
    Instrument(symbol: 'TCS', name: 'Tata Consultancy Services', previousClose: Money.paise(341275)),
    Instrument(symbol: 'INFY', name: 'Infosys', previousClose: Money.paise(158020)),
    Instrument(symbol: 'HDFCBANK', name: 'HDFC Bank', previousClose: Money.paise(172560)),
    Instrument(symbol: 'ICICIBANK', name: 'ICICI Bank', previousClose: Money.paise(129835)),
    Instrument(symbol: 'SBIN', name: 'State Bank of India', previousClose: Money.paise(81245)),
    Instrument(symbol: 'ITC', name: 'ITC', previousClose: Money.paise(41280)),
    Instrument(symbol: 'LT', name: 'Larsen & Toubro', previousClose: Money.paise(365510)),
    Instrument(symbol: 'BHARTIARTL', name: 'Bharti Airtel', previousClose: Money.paise(189025)),
    Instrument(symbol: 'AXISBANK', name: 'Axis Bank', previousClose: Money.paise(114270)),
  ];

  static final Map<String, Instrument> _bySymbol = {
    for (final instrument in all) instrument.symbol: instrument,
  };

  static Instrument? bySymbol(String symbol) => _bySymbol[symbol];

  static bool isKnown(String symbol) => _bySymbol.containsKey(symbol);

  static List<String> get symbols => [for (final i in all) i.symbol];
}
