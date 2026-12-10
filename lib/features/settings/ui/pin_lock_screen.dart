import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/haptics.dart';

/// 4-digit PIN & biometric gate shown when App Lock is enabled in Security settings.
class PinLockScreen extends StatefulWidget {
  const PinLockScreen({super.key});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  final LocalAuthentication _localAuth = LocalAuthentication();
  final StringBuffer _digits = StringBuffer();
  String? _error;
  bool _authenticating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybePromptBiometricsOnOpen();
    });
  }

  Future<void> _maybePromptBiometricsOnOpen() async {
    if (!mounted) return;
    final settings = AppScope.of(context).settings;
    if (!settings.biometricsEnabled) return;
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (supported && canCheck && mounted) {
        await _authenticateBiometrics(silentOnUnavailable: true);
      }
    } catch (_) {
      // Ignore in widget tests or platforms without biometric plugins.
    }
  }

  Future<void> _authenticateBiometrics({
    bool silentOnUnavailable = false,
  }) async {
    if (_authenticating || !mounted) return;
    final settings = AppScope.of(context).settings;
    setState(() {
      _authenticating = true;
      _error = null;
    });
    try {
      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Authenticate to unlock 021 Trade',
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      if (!mounted) return;
      if (didAuthenticate) {
        Haptics.medium();
        settings.unlockWithBiometrics();
        return;
      }
      if (!silentOnUnavailable) {
        setState(() {
          _error = 'Biometric check cancelled. Enter PIN or try again.';
        });
      }
    } on PlatformException catch (e) {
      if (!mounted || silentOnUnavailable) return;
      Haptics.heavy();
      setState(() {
        _error = e.message?.isNotEmpty == true
            ? e.message
            : 'Biometric authentication failed. Use your 4-digit PIN.';
      });
    } catch (_) {
      if (!mounted || silentOnUnavailable) return;
      Haptics.heavy();
      setState(() {
        _error = 'Biometrics unavailable on this device. Use PIN or Forgot PIN.';
      });
    } finally {
      if (mounted) {
        setState(() => _authenticating = false);
      }
    }
  }

  void _tapDigit(String d) {
    if (_digits.length >= 4) return;
    Haptics.selection();
    setState(() {
      _error = null;
      _digits.write(d);
    });
    if (_digits.length == 4) {
      _submit();
    }
  }

  void _backspace() {
    if (_digits.isEmpty) return;
    Haptics.light();
    final s = _digits.toString();
    _digits
      ..clear()
      ..write(s.substring(0, s.length - 1));
    setState(() => _error = null);
  }

  void _submit() {
    if (_digits.length < 4) {
      Haptics.heavy();
      setState(() => _error = 'Enter your 4-digit PIN');
      return;
    }
    final settings = AppScope.of(context).settings;
    if (settings.verifyPin(_digits.toString())) {
      Haptics.medium();
      return;
    }
    Haptics.heavy();
    _digits.clear();
    setState(() => _error = 'Incorrect PIN. Try again.');
  }

  void _openForgotPin(BuildContext navContext) {
    Haptics.selection();
    showModalBottomSheet<void>(
      context: navContext,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _ForgotPinSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    final palette = AppPalette.of(context);

    // PinLockScreen renders above MaterialApp's Navigator inside builder, so it
    // provides a local HeroControllerScope.none + Navigator + ScaffoldMessenger
    // for sheets and feedback without sharing MaterialApp's HeroController.
    return HeroControllerScope.none(
      child: Navigator(
        onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (navContext) => ScaffoldMessenger(
          child: Scaffold(
            backgroundColor: Theme.of(navContext).scaffoldBackgroundColor,
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const AppLogo(size: 56),
                            const SizedBox(height: 18),
                            const Text(
                              'Unlock 021 Trade',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              settings.profile.name,
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 22),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(4, (i) {
                                final filled = i < _digits.length;
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 140),
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 8),
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: filled
                                        ? palette.accent
                                        : palette.surfaceElevated,
                                    border: Border.all(
                                      color: filled
                                          ? palette.accent
                                          : palette.border,
                                    ),
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 22,
                              child: _error != null
                                  ? Text(
                                      _error!,
                                      style: TextStyle(
                                        color: palette.lossText,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      textAlign: TextAlign.center,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            for (final row in const [
                              ['1', '2', '3'],
                              ['4', '5', '6'],
                              ['7', '8', '9'],
                            ])
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: row
                                    .map(
                                      (d) => _key(
                                        palette,
                                        d,
                                        () => _tapDigit(d),
                                      ),
                                    )
                                    .toList(),
                              ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (settings.biometricsEnabled)
                                  _iconKey(
                                    palette,
                                    LucideIcons.fingerprint,
                                    () {
                                      Haptics.medium();
                                      _authenticateBiometrics();
                                    },
                                    tooltip: 'Unlock with biometrics',
                                  )
                                else
                                  const SizedBox(width: 92, height: 60),
                                _key(palette, '0', () => _tapDigit('0')),
                                _iconKey(
                                  palette,
                                  LucideIcons.delete,
                                  _backspace,
                                  tooltip: 'Backspace',
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: 240,
                              child: FilledButton(
                                onPressed: _digits.length == 4 ? _submit : null,
                                child: const Text('Unlock'),
                              ),
                            ),
                            if (settings.biometricsEnabled) ...[
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: _authenticating
                                    ? null
                                    : () {
                                        Haptics.medium();
                                        _authenticateBiometrics();
                                      },
                                icon: const Icon(
                                  LucideIcons.fingerprint,
                                  size: 18,
                                ),
                                label: Text(
                                  _authenticating
                                      ? 'Checking biometrics...'
                                      : 'Use Fingerprint / Biometrics',
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            TextButton(
                              onPressed: () => _openForgotPin(navContext),
                              child: const Text('Forgot PIN?'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }

  Widget _key(AppPalette palette, String label, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.all(6),
      child: SizedBox(
        width: 80,
        height: 48,
        child: Material(
          color: palette.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Center(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _iconKey(
    AppPalette palette,
    IconData icon,
    VoidCallback onTap, {
    required String tooltip,
  }) {
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Tooltip(
        message: tooltip,
        child: SizedBox(
          width: 80,
          height: 48,
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Center(
                child: Icon(icon, size: 22, color: palette.textSecondary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ForgotPinSheet extends StatefulWidget {
  const _ForgotPinSheet();

  @override
  State<_ForgotPinSheet> createState() => _ForgotPinSheetState();
}

class _ForgotPinSheetState extends State<_ForgotPinSheet> {
  static const _demoOtp = '482910';

  final _otpCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  bool _otpSent = false;
  String? _error;

  @override
  void dispose() {
    _otpCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  void _sendOtp() {
    Haptics.medium();
    setState(() {
      _otpSent = true;
      _error = null;
    });
  }

  void _resetPin() {
    final otp = _otpCtrl.text.trim();
    final newPin = _pinCtrl.text.trim();
    if (otp != _demoOtp) {
      Haptics.heavy();
      setState(() => _error = 'Enter the 6-digit demo OTP ($_demoOtp).');
      return;
    }
    if (!RegExp(r'^\d{4}$').hasMatch(newPin)) {
      Haptics.heavy();
      setState(() => _error = 'Enter a valid 4-digit numeric PIN.');
      return;
    }
    Haptics.medium();
    final settings = AppScope.of(context).settings;
    Navigator.of(context).pop();
    settings.setPinLock(enabled: true, pinCode: newPin);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final email = AppScope.of(context).settings.profile.email;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 4,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Reset Security PIN',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Send a one-time verification code to $email to set a new 4-digit PIN.',
            style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          if (!_otpSent)
            FilledButton.icon(
              onPressed: _sendOtp,
              icon: const Icon(LucideIcons.mailCheck, size: 18),
              label: const Text('Send OTP'),
            )
          else ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: palette.gainText.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: palette.gainText.withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                'Demo OTP sent to $email: $_demoOtp',
                style: TextStyle(
                  color: palette.gainText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _otpCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: '6-digit OTP',
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _pinCtrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'New 4-digit PIN',
                counterText: '',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: palette.lossText, fontSize: 12),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _resetPin,
              child: const Text('Verify & Reset PIN'),
            ),
          ],
        ],
      ),
    );
  }
}
