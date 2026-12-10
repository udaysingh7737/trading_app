import 'package:flutter/foundation.dart';

import '../core/money/money.dart';

/// A tradable stock.
@immutable
class Instrument {
  const Instrument({
    required this.symbol,
    required this.name,
    required this.previousClose,
    required this.yahooSymbol,
    required this.logoUrl,
  });

  final String symbol;
  final String name;

  /// Fallback reference price when offline; replaced with live previous close
  /// when market data is fetched.
  final Money previousClose;

  /// Yahoo Finance NSE ticker, e.g. `RELIANCE.NS`.
  final String yahooSymbol;

  /// Company logo PNG URL.
  final String logoUrl;
}

/// The fixed universe of stocks used throughout the app.
abstract final class Instruments {
  /// NSE minimum price movement: ₹0.05.
  static const Money tickSize = Money.paise(5);

  static const List<Instrument> all = [
    Instrument(
      symbol: 'RELIANCE',
      name: 'Reliance Industries',
      previousClose: Money.paise(128540),
      yahooSymbol: 'RELIANCE.NS',
      logoUrl: 'https://www.google.com/s2/favicons?domain=ril.com&sz=128',
    ),
    Instrument(
      symbol: 'TCS',
      name: 'Tata Consultancy Services',
      previousClose: Money.paise(341275),
      yahooSymbol: 'TCS.NS',
      logoUrl: 'https://www.google.com/s2/favicons?domain=tata.com&sz=128',
    ),
    Instrument(
      symbol: 'INFY',
      name: 'Infosys',
      previousClose: Money.paise(158020),
      yahooSymbol: 'INFY.NS',
      logoUrl: 'https://www.google.com/s2/favicons?domain=infosys.com&sz=128',
    ),
    Instrument(
      symbol: 'HDFCBANK',
      name: 'HDFC Bank',
      previousClose: Money.paise(172560),
      yahooSymbol: 'HDFCBANK.NS',
      logoUrl: 'https://www.google.com/s2/favicons?domain=hdfcbank.com&sz=128',
    ),
    Instrument(
      symbol: 'ICICIBANK',
      name: 'ICICI Bank',
      previousClose: Money.paise(129835),
      yahooSymbol: 'ICICIBANK.NS',
      logoUrl: 'https://www.google.com/s2/favicons?domain=icicibank.com&sz=128',
    ),
    Instrument(
      symbol: 'SBIN',
      name: 'State Bank of India',
      previousClose: Money.paise(81245),
      yahooSymbol: 'SBIN.NS',
      logoUrl: 'https://www.google.com/s2/favicons?domain=onlinesbi.sbi&sz=128',
    ),
    Instrument(
      symbol: 'ITC',
      name: 'ITC',
      previousClose: Money.paise(41280),
      yahooSymbol: 'ITC.NS',
      logoUrl: 'https://www.google.com/s2/favicons?domain=itcportal.com&sz=128',
    ),
    Instrument(
      symbol: 'LT',
      name: 'Larsen & Toubro',
      previousClose: Money.paise(365510),
      yahooSymbol: 'LT.NS',
      logoUrl: 'https://www.google.com/s2/favicons?domain=larsentoubro.com&sz=128',
    ),
    Instrument(
      symbol: 'BHARTIARTL',
      name: 'Bharti Airtel',
      previousClose: Money.paise(189025),
      yahooSymbol: 'BHARTIARTL.NS',
      logoUrl: 'https://www.google.com/s2/favicons?domain=airtel.in&sz=128',
    ),
    Instrument(
      symbol: 'AXISBANK',
      name: 'Axis Bank',
      previousClose: Money.paise(114270),
      yahooSymbol: 'AXISBANK.NS',
      logoUrl: 'https://www.google.com/s2/favicons?domain=axisbank.com&sz=128',
    ),
  ];

  static final Map<String, Instrument> _bySymbol = {
    for (final instrument in all) instrument.symbol: instrument,
  };

  static Instrument? bySymbol(String symbol) => _bySymbol[symbol];

  static bool isKnown(String symbol) => _bySymbol.containsKey(symbol);

  static List<String> get symbols => [for (final i in all) i.symbol];
}
