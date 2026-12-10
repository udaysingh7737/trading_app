import 'package:flutter/foundation.dart';

import '../../core/money/money.dart';

enum NotificationSource {
  portfolio('Portfolio'),
  watchlist('Watchlist'),
  order('Order'),
  wallet('Wallet');

  const NotificationSource(this.label);
  final String label;
}

@immutable
class PriceNotificationItem {
  const PriceNotificationItem({
    required this.id,
    required this.source,
    required this.title,
    required this.body,
    required this.timestamp,
    this.symbol,
    this.price,
    this.changePercent,
    this.isRead = false,
  });

  factory PriceNotificationItem.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String? ?? '';
    final sourceName = json['source'] as String? ?? 'watchlist';
    final title = json['title'] as String? ?? '';
    final body = json['body'] as String? ?? '';
    final ts = DateTime.tryParse(json['timestamp'] as String? ?? '') ??
        DateTime.now();
    final pricePaise = json['pricePaise'];
    final pctHund = json['changePercentHundredths'];

    return PriceNotificationItem(
      id: id,
      source: NotificationSource.values.firstWhere(
        (s) => s.name == sourceName,
        orElse: () => NotificationSource.watchlist,
      ),
      title: title,
      body: body,
      timestamp: ts,
      symbol: json['symbol'] as String?,
      price: pricePaise is int ? Money.paise(pricePaise) : null,
      changePercent: pctHund is int ? Percent.hundredths(pctHund) : null,
      isRead: json['isRead'] as bool? ?? false,
    );
  }

  final String id;
  final NotificationSource source;
  final String title;
  final String body;
  final DateTime timestamp;
  final String? symbol;
  final Money? price;
  final Percent? changePercent;
  final bool isRead;

  PriceNotificationItem copyWith({bool? isRead}) => PriceNotificationItem(
        id: id,
        source: source,
        title: title,
        body: body,
        timestamp: timestamp,
        symbol: symbol,
        price: price,
        changePercent: changePercent,
        isRead: isRead ?? this.isRead,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'source': source.name,
        'title': title,
        'body': body,
        'timestamp': timestamp.toIso8601String(),
        if (symbol != null) 'symbol': symbol,
        if (price != null) 'pricePaise': price!.paise,
        if (changePercent != null)
          'changePercentHundredths': changePercent!.hundredths,
        'isRead': isRead,
      };
}
