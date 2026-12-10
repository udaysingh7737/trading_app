import 'dart:async';

import 'package:flutter/services.dart';

/// Consistent tactile feedback helpers for key user actions.
abstract final class Haptics {
  static void selection() => unawaited(HapticFeedback.selectionClick());

  static void light() => unawaited(HapticFeedback.lightImpact());

  static void medium() => unawaited(HapticFeedback.mediumImpact());

  static void heavy() => unawaited(HapticFeedback.heavyImpact());
}
