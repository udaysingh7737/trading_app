import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../app/theme.dart';
import '../../core/persistence/json_store.dart';

@immutable
class UserProfile {
  const UserProfile({
    this.name = 'Trader',
    this.email = 'trader@example.com',
    this.phone = '+91 98765 43210',
    this.investorId = 'EQ-2026-8412',
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        name: (json['name'] as String?)?.trim().isNotEmpty == true
            ? (json['name'] as String).trim()
            : 'Trader',
        email: (json['email'] as String?)?.trim().isNotEmpty == true
            ? (json['email'] as String).trim()
            : 'trader@example.com',
        phone: (json['phone'] as String?)?.trim().isNotEmpty == true
            ? (json['phone'] as String).trim()
            : '+91 98765 43210',
        investorId: (json['investorId'] as String?)?.trim().isNotEmpty == true
            ? (json['investorId'] as String).trim()
            : 'EQ-2026-8412',
      );

  final String name;
  final String email;
  final String phone;
  final String investorId;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'T';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  UserProfile copyWith({
    String? name,
    String? email,
    String? phone,
  }) =>
      UserProfile(
        name: name ?? this.name,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        investorId: investorId,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'email': email,
        'phone': phone,
        'investorId': investorId,
      };
}

@immutable
class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.category,
    required this.subject,
    required this.message,
    required this.createdAt,
  });

  factory SupportTicket.fromJson(Map<String, dynamic> json) => SupportTicket(
        id: json['id'] as String? ?? 'SUP-000',
        category: json['category'] as String? ?? 'General',
        subject: json['subject'] as String? ?? '',
        message: json['message'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
      );

  final String id;
  final String category;
  final String subject;
  final String message;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'subject': subject,
        'message': message,
        'createdAt': createdAt.toIso8601String(),
      };
}

/// Manages persisted user profile, theme mode, price alert preferences,
/// security PIN lock, and support ticket submissions.
class SettingsController extends ChangeNotifier {
  SettingsController(this._store);

  static const storageKey = 'settings.v1';
  static const int zeroBrokeragePromoDays = 90;

  final JsonStore _store;

  UserProfile _profile = const UserProfile();
  AppThemeMode _themeMode = AppThemeMode.dark;
  bool _alertsEnabled = true;
  int _alertThresholdBps = 50; // 0.50%
  bool _appLockEnabled = false;
  String? _pinCode;
  bool _biometricsEnabled = true;
  bool _unlocked = true;
  bool _zeroBrokerageEnabled = true;
  DateTime _accountCreatedAt = DateTime.now();
  List<SupportTicket> _supportTickets = const [];

  UserProfile get profile => _profile;
  AppThemeMode get themeMode => _themeMode;
  bool get alertsEnabled => _alertsEnabled;
  int get alertThresholdBps => _alertThresholdBps;
  bool get appLockEnabled => _appLockEnabled;
  bool get hasPin => _pinCode != null && _pinCode!.length == 4;
  bool get biometricsEnabled => _biometricsEnabled;
  bool get isLocked => _appLockEnabled && hasPin && !_unlocked;
  bool get zeroBrokerageEnabled => _zeroBrokerageEnabled;
  DateTime get accountCreatedAt => _accountCreatedAt;
  int get zeroBrokerageDaysLeft => (zeroBrokeragePromoDays -
          DateTime.now().difference(_accountCreatedAt).inDays)
      .clamp(0, zeroBrokeragePromoDays);
  bool get isZeroBrokerageActive =>
      _zeroBrokerageEnabled && zeroBrokerageDaysLeft > 0;
  List<SupportTicket> get supportTickets => _supportTickets;

  void load() {
    final json = _store.read(storageKey);
    if (json == null) {
      _accountCreatedAt = DateTime.now();
      _commit();
      return;
    }

    final createdAtStr = json['accountCreatedAt'];
    final parsedCreated =
        createdAtStr is String ? DateTime.tryParse(createdAtStr) : null;
    if (parsedCreated != null) {
      _accountCreatedAt = parsedCreated;
    }

    if (json['zeroBrokerageEnabled'] is bool) {
      _zeroBrokerageEnabled = json['zeroBrokerageEnabled'] as bool;
    }

    final profileMap = json['profile'];
    if (profileMap is Map<String, dynamic>) {
      _profile = UserProfile.fromJson(profileMap);
    }

    final themeName = json['themeMode'];
    if (themeName is String) {
      _themeMode = AppThemeMode.values.firstWhere(
        (m) => m.name == themeName,
        orElse: () => AppThemeMode.dark,
      );
    }

    if (json['alertsEnabled'] is bool) {
      _alertsEnabled = json['alertsEnabled'] as bool;
    }
    if (json['alertThresholdBps'] is int) {
      final bps = json['alertThresholdBps'] as int;
      if (bps >= 10 && bps <= 1000) _alertThresholdBps = bps;
    }
    if (json['appLockEnabled'] is bool) {
      _appLockEnabled = json['appLockEnabled'] as bool;
    }
    if (json['pinCode'] is String) {
      final pin = json['pinCode'] as String;
      if (pin.length == 4) _pinCode = pin;
    }
    if (json['biometricsEnabled'] is bool) {
      _biometricsEnabled = json['biometricsEnabled'] as bool;
    }
    if (_appLockEnabled && hasPin) {
      _unlocked = false;
    }

    final tickets = json['supportTickets'];
    if (tickets is List) {
      _supportTickets = List.unmodifiable([
        for (final t in tickets)
          if (t is Map<String, dynamic>) SupportTicket.fromJson(t),
      ]);
    }
    notifyListeners();
  }

  void updateProfile({
    required String name,
    required String email,
    required String phone,
  }) {
    _profile = _profile.copyWith(
      name: name.trim(),
      email: email.trim(),
      phone: phone.trim(),
    );
    _commit();
  }

  void setThemeMode(AppThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    _commit();
  }

  void setAlertsEnabled(bool enabled) {
    if (_alertsEnabled == enabled) return;
    _alertsEnabled = enabled;
    _commit();
  }

  void setAlertThresholdBps(int bps) {
    if (_alertThresholdBps == bps) return;
    _alertThresholdBps = bps;
    _commit();
  }

  void setPinLock({required bool enabled, String? pinCode}) {
    if (pinCode != null && pinCode.length == 4) {
      _pinCode = pinCode;
    }
    _appLockEnabled = enabled && hasPin;
    if (!_appLockEnabled) {
      _unlocked = true;
    } else {
      _unlocked = true; // Stay unlocked in current session when setting up.
    }
    _commit();
  }

  void setBiometricsEnabled(bool enabled) {
    _biometricsEnabled = enabled;
    _commit();
  }

  void setZeroBrokerageEnabled(bool enabled) {
    if (_zeroBrokerageEnabled == enabled) return;
    _zeroBrokerageEnabled = enabled;
    _commit();
  }

  bool verifyPin(String candidate) {
    if (_pinCode != null && candidate == _pinCode) {
      _unlocked = true;
      notifyListeners();
      return true;
    }
    return false;
  }

  void unlockWithBiometrics() {
    _unlocked = true;
    notifyListeners();
  }

  void lockNow() {
    if (_appLockEnabled && hasPin) {
      _unlocked = false;
      notifyListeners();
    }
  }

  SupportTicket submitSupportTicket({
    required String category,
    required String subject,
    required String message,
  }) {
    final now = DateTime.now();
    final ticket = SupportTicket(
      id: 'SUP-${now.millisecondsSinceEpoch.toString().substring(7)}',
      category: category,
      subject: subject.trim(),
      message: message.trim(),
      createdAt: now,
    );
    _supportTickets = List.unmodifiable([ticket, ..._supportTickets].take(30));
    _commit();
    return ticket;
  }

  void _commit() {
    notifyListeners();
    unawaited(_store.write(storageKey, {
      'accountCreatedAt': _accountCreatedAt.toIso8601String(),
      'zeroBrokerageEnabled': _zeroBrokerageEnabled,
      'profile': _profile.toJson(),
      'themeMode': _themeMode.name,
      'alertsEnabled': _alertsEnabled,
      'alertThresholdBps': _alertThresholdBps,
      'appLockEnabled': _appLockEnabled,
      if (_pinCode != null) 'pinCode': _pinCode,
      'biometricsEnabled': _biometricsEnabled,
      'supportTickets': [for (final t in _supportTickets) t.toJson()],
    }));
  }
}
