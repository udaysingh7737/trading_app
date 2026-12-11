import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/haptics.dart';
import '../../trading/ui/charges_breakdown_card.dart';
import '../settings_controller.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
      );

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final settings = services.settings;
    final palette = AppPalette.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Account & Settings')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final profile = settings.profile;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              // Profile Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor:
                          AppColors.accentGlow.withValues(alpha: 0.2),
                      child: Text(
                        profile.initials,
                        style: TextStyle(
                          color: palette.accent,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            profile.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'ID: ${profile.investorId} · ${profile.phone}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.numeric.copyWith(
                              color: palette.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => _editProfile(context, settings),
                      child: Text(
                        'Edit',
                        style: TextStyle(
                          color: palette.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              _SectionLabel(label: 'APPEARANCE', palette: palette),
              _SettingsCard(
                palette: palette,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'App theme',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          for (final mode in AppThemeMode.values)
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: mode == AppThemeMode.light ? 0 : 8,
                                ),
                                child: ChoiceChip(
                                  showCheckmark: false,
                                  label: SizedBox(
                                    width: double.infinity,
                                    child: Text(
                                      mode.label,
                                      textAlign: TextAlign.center,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  selected: settings.themeMode == mode,
                                  selectedColor: AppColors.accentGlow
                                      .withValues(alpha: 0.2),
                                  backgroundColor: palette.surfaceElevated,
                                  side: BorderSide(
                                    color: settings.themeMode == mode
                                        ? palette.accent.withValues(alpha: 0.5)
                                        : palette.border,
                                  ),
                                  labelStyle: TextStyle(
                                    color: settings.themeMode == mode
                                        ? palette.accent
                                        : palette.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  onSelected: (_) {
                                    Haptics.selection();
                                    settings.setThemeMode(mode);
                                  },
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              _SectionLabel(label: 'BROKERAGE & PRICING', palette: palette),
              _SettingsCard(
                palette: palette,
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: Icon(
                        LucideIcons.badgePercent,
                        color: palette.accent,
                      ),
                      title: Text(
                        '3-Month Zero Brokerage',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        settings.isZeroBrokerageActive
                            ? '${settings.zeroBrokerageDaysLeft} days remaining · '
                                'Saved ${formatInr(services.portfolio.totalBrokerageSaved)}'
                            : 'Previewing standard 0.03% or ₹20 brokerage',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      value: settings.zeroBrokerageEnabled,
                      onChanged: settings.setZeroBrokerageEnabled,
                    ),
                    const Divider(),
                    ListTile(
                      leading: Icon(
                        LucideIcons.receipt,
                        color: palette.accent,
                      ),
                      title: Text(
                        'Equity delivery charge schedule',
                        style: TextStyle(color: palette.textPrimary),
                      ),
                      subtitle: Text(
                        'STT, NSE/BSE fees, Stamp Duty, SEBI, IPFT & GST',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      trailing: const Icon(LucideIcons.chevronRight, size: 18),
                      onTap: () => PricingScheduleSheet.show(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              _SectionLabel(label: 'NOTIFICATIONS', palette: palette),
              _SettingsCard(
                palette: palette,
                child: Column(
                  children: [
                    SwitchListTile(
                      title: Text(
                        'Price change alerts',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Local & in-app notifications for portfolio & watchlist stocks',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      value: settings.alertsEnabled,
                      onChanged: settings.setAlertsEnabled,
                    ),
                    if (settings.alertsEnabled) ...[
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Trigger threshold',
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final bps in const [50, 100, 200])
                                  ChoiceChip(
                                    showCheckmark: false,
                                    label: Text(
                                      '±${(bps / 100).toStringAsFixed(1)}%',
                                    ),
                                    selected:
                                        settings.alertThresholdBps == bps,
                                    selectedColor: AppColors.accentGlow
                                        .withValues(alpha: 0.2),
                                    backgroundColor: palette.surfaceElevated,
                                    side: BorderSide(
                                      color: settings.alertThresholdBps == bps
                                          ? palette.accent
                                              .withValues(alpha: 0.5)
                                          : palette.border,
                                    ),
                                    labelStyle: TextStyle(
                                      color: settings.alertThresholdBps == bps
                                          ? palette.accent
                                          : palette.textPrimary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    onSelected: (_) =>
                                        settings.setAlertThresholdBps(bps),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    const Divider(),
                    ListTile(
                      leading: Icon(
                        LucideIcons.bellRing,
                        color: palette.accent,
                      ),
                      title: Text(
                        'Send test notification',
                        style: TextStyle(color: palette.textPrimary),
                      ),
                      subtitle: Text(
                        'Verify local OS & in-app alerts',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      onTap: () {
                        services.alerts.sendTestAlert();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Test price alert sent'),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              _SectionLabel(label: 'SECURITY', palette: palette),
              _SettingsCard(
                palette: palette,
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: Icon(
                        LucideIcons.lock,
                        color: palette.accent,
                      ),
                      title: Text(
                        '4-digit App PIN Lock',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        settings.appLockEnabled
                            ? 'Required when launching the app'
                            : 'Protect your portfolio with a PIN',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      value: settings.appLockEnabled,
                      onChanged: (enabled) async {
                        if (enabled) {
                          await _setupPin(context, settings);
                        } else {
                          settings.setPinLock(enabled: false);
                        }
                      },
                    ),
                    if (settings.appLockEnabled) ...[
                      const Divider(),
                      SwitchListTile(
                        secondary: Icon(
                          LucideIcons.fingerprint,
                          color: palette.accent,
                        ),
                        title: Text(
                          'Quick biometric unlock',
                          style: TextStyle(color: palette.textPrimary),
                        ),
                        value: settings.biometricsEnabled,
                        onChanged: settings.setBiometricsEnabled,
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(LucideIcons.keyRound, size: 20),
                        title: Text(
                          'Change PIN',
                          style: TextStyle(color: palette.textPrimary),
                        ),
                        trailing: const Icon(LucideIcons.chevronRight, size: 18),
                        onTap: () => _setupPin(context, settings),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(LucideIcons.lock, size: 20),
                        title: Text(
                          'Lock app now',
                          style: TextStyle(color: palette.textPrimary),
                        ),
                        onTap: () {
                          Haptics.medium();
                          ScaffoldMessenger.of(context).hideCurrentSnackBar();
                          Navigator.popUntil(context, (r) => r.isFirst);
                          settings.lockNow();
                        },
                      ),
                    ],
                    const Divider(),
                    ListTile(
                      leading: Icon(
                        LucideIcons.rotateCcw,
                        color: palette.lossText,
                      ),
                      title: Text(
                        'Reset wallet & portfolio',
                        style: TextStyle(color: palette.lossText),
                      ),
                      subtitle: Text(
                        'Restores ₹10,00,000 cash and clears order history',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      onTap: () => _confirmReset(context, services),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              _SectionLabel(label: 'LEGAL & SUPPORT', palette: palette),
              _SettingsCard(
                palette: palette,
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        LucideIcons.shieldCheck,
                        color: palette.accent,
                      ),
                      title: Text(
                        'Privacy Policy',
                        style: TextStyle(color: palette.textPrimary),
                      ),
                      subtitle: Text(
                        'On-device storage & public market data usage',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      trailing: const Icon(LucideIcons.chevronRight, size: 18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PrivacyPolicyScreen(),
                        ),
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: Icon(
                        LucideIcons.headset,
                        color: palette.accent,
                      ),
                      title: Text(
                        'Help & Support',
                        style: TextStyle(color: palette.textPrimary),
                      ),
                      subtitle: Text(
                        settings.supportTickets.isEmpty
                            ? '24×7 helpline, callback & support tickets'
                            : '${settings.supportTickets.length} submitted '
                                '${settings.supportTickets.length == 1 ? 'ticket' : 'tickets'}',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      trailing: const Icon(LucideIcons.chevronRight, size: 18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SupportFormScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _editProfile(
    BuildContext context,
    SettingsController settings,
  ) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _EditProfileSheet(
          settings: settings,
          hostContext: context,
        ),
      );

  Future<void> _setupPin(
    BuildContext context,
    SettingsController settings,
  ) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _SetupPinSheet(
          settings: settings,
          hostContext: context,
        ),
      );

  Future<void> _confirmReset(BuildContext context, AppServices services) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset portfolio?'),
        content: const Text(
          'This clears all holdings and transaction history and restores '
          '₹10,00,000 starting cash. Watchlists and profile are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      services.portfolio.reset();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Portfolio reset to ₹10,00,000')),
        );
      }
    }
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label, required this.palette});

  final String label;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        label,
        style: TextStyle(
          color: palette.textSecondary,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.palette, required this.child});

  final AppPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Policy')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _PolicySection(
            palette: palette,
            title: '1. Local-first simulated trading',
            body:
                'All watchlists, virtual wallet balances, holdings, order history, '
                'and profile preferences are stored strictly on your device using '
                'SharedPreferences. No personal financial accounts, KYC documents, '
                'or real money transactions are processed.',
          ),
          _PolicySection(
            palette: palette,
            title: '2. Public market quotes & company logos',
            body:
                'To show historical price charts and company logos, the app fetches '
                'publicly accessible stock quote series and company icons over HTTPS. '
                'Only ticker symbols are requested; no personal user data is sent.',
          ),
          _PolicySection(
            palette: palette,
            title: '3. Local notifications',
            body:
                'Price alert notifications for stocks in your portfolio and watchlists '
                'are evaluated locally on your device and delivered through the OS '
                'notification center without push servers or third-party analytics.',
          ),
          _PolicySection(
            palette: palette,
            title: '4. Security & data control',
            body:
                'You can enable a 4-digit App PIN Lock or reset your virtual wallet '
                'and order history at any time from Account & Settings.',
          ),
        ],
      ),
    );
  }
}

class _PolicySection extends StatelessWidget {
  const _PolicySection({
    required this.palette,
    required this.title,
    required this.body,
  });

  final AppPalette palette;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class SupportFormScreen extends StatefulWidget {
  const SupportFormScreen({super.key});

  @override
  State<SupportFormScreen> createState() => _SupportFormScreenState();
}

class _SupportFormScreenState extends State<SupportFormScreen> {
  static const _categories = [
    'Orders & Wallet',
    'Market Data',
    'Alerts & Security',
    'Feedback / Bug',
  ];

  final _subjectCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  String _category = _categories.first;
  bool _includeDiagnostics = true;
  String? _error;

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final subject = _subjectCtrl.text.trim();
    final message = _messageCtrl.text.trim();
    if (subject.length < 4) {
      setState(() => _error = 'Please enter a short subject (4+ characters).');
      return;
    }
    if (message.length < 10) {
      setState(() => _error = 'Please describe your issue (10+ characters).');
      return;
    }

    final settings = AppScope.of(context).settings;
    final ticket = settings.submitSupportTicket(
      category: _category,
      subject: subject,
      message: message,
    );
    _subjectCtrl.clear();
    _messageCtrl.clear();
    setState(() => _error = null);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Support request ${ticket.id} submitted')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final settings = services.settings;
    final palette = AppPalette.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _CustomerCareHelplineCard(settings: settings),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Submit a support request',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final cat in _categories)
                        ChoiceChip(
                          showCheckmark: false,
                          label: Text(cat),
                          selected: _category == cat,
                          selectedColor:
                              AppColors.accentGlow.withValues(alpha: 0.2),
                          backgroundColor: palette.surfaceElevated,
                          side: BorderSide(
                            color: _category == cat
                                ? palette.accent.withValues(alpha: 0.5)
                                : palette.border,
                          ),
                          labelStyle: TextStyle(
                            color: _category == cat
                                ? palette.accent
                                : palette.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) => setState(() => _category = cat),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _subjectCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Subject',
                      hintText: 'e.g. Question about wallet balance',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _messageCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Details',
                      hintText: 'Describe what happened or what you need...',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _includeDiagnostics,
                    onChanged: (v) =>
                        setState(() => _includeDiagnostics = v ?? true),
                    title: Text(
                      'Attach session diagnostics',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: Text(
                      'Holdings: ${services.portfolio.holdings.length} · '
                      'Orders: ${services.portfolio.orders.length}',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: palette.lossText,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accentGlow,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _submit,
                    child: const Text(
                      'Submit request',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            if (settings.supportTickets.isNotEmpty) ...[
              const SizedBox(height: 22),
              _SectionLabel(label: 'RECENT REQUESTS', palette: palette),
              for (final t in settings.supportTickets)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: palette.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            t.id,
                            style: AppText.numeric.copyWith(
                              color: palette.accent,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '· ${t.category}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                formatDateTime(t.createdAt),
                                style: AppText.numeric.copyWith(
                                  color: palette.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        t.subject,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t.message,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CustomerCareHelplineCard extends StatelessWidget {
  const _CustomerCareHelplineCard({required this.settings});

  final SettingsController settings;

  Future<void> _copy(BuildContext context, String label, String value) async {
    Haptics.selection();
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied: $value')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.accent.withValues(alpha: palette.isLight ? 0.12 : 0.16),
            palette.surface,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: palette.accent.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: palette.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  LucideIcons.phoneCall,
                  size: 18,
                  color: palette.accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Customer Care & Helpline',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Dedicated trading & account support',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: palette.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: palette.accent.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  '24×7 Available',
                  style: TextStyle(
                    color: palette.accent,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _HelplineRow(
            icon: LucideIcons.phone,
            title: '24×7 Toll-Free Helpline',
            value: '1800-021-8723',
            subtitle: 'Orders, account & urgent queries',
            onCopy: () => _copy(context, 'Toll-free helpline', '1800-021-8723'),
          ),
          Divider(height: 18, color: palette.border),
          _HelplineRow(
            icon: LucideIcons.clock,
            title: 'Priority Trading Desk',
            value: '+91 22 4890 0210',
            subtitle: 'Mon–Fri · 8:30 AM – 6:00 PM IST',
            onCopy: () => _copy(context, 'Trading desk number', '+91 22 4890 0210'),
          ),
          Divider(height: 18, color: palette.border),
          _HelplineRow(
            icon: LucideIcons.mail,
            title: 'Customer Care Email',
            value: 'care@021trade.in',
            subtitle: 'Typical response under 2 hours',
            onCopy: () => _copy(context, 'Support email', 'care@021trade.in'),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(LucideIcons.messageSquare, size: 16),
              label: const Text('Request Instant Callback'),
              style: OutlinedButton.styleFrom(
                foregroundColor: palette.accent,
                side: BorderSide(color: palette.accent.withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                Haptics.medium();
                settings.submitSupportTicket(
                  category: 'Orders & Wallet',
                  subject: 'Customer Care Callback Request',
                  message:
                      'Requested priority callback from Customer Care Helpline.',
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Callback requested! Our specialist will call within 10 mins.',
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HelplineRow extends StatelessWidget {
  const _HelplineRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.onCopy,
  });

  final IconData icon;
  final String title;
  final String value;
  final String subtitle;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      children: [
        Icon(icon, size: 17, color: palette.textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                style: AppText.numeric.copyWith(
                  color: palette.textPrimary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Copy',
          icon: Icon(
            LucideIcons.copy,
            size: 16,
            color: palette.accent,
          ),
          onPressed: onCopy,
        ),
      ],
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({
    required this.settings,
    required this.hostContext,
  });

  final SettingsController settings;
  final BuildContext hostContext;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _nameCtrl =
      TextEditingController(text: widget.settings.profile.name);
  late final TextEditingController _emailCtrl =
      TextEditingController(text: widget.settings.profile.email);
  late final TextEditingController _phoneCtrl =
      TextEditingController(text: widget.settings.profile.phone);
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (name.isEmpty) {
      Haptics.heavy();
      setState(() => _error = 'Name cannot be empty');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      Haptics.heavy();
      setState(() => _error = 'Enter a valid email');
      return;
    }
    Haptics.medium();
    widget.settings.updateProfile(
      name: name,
      email: email,
      phone: phone.isEmpty ? widget.settings.profile.phone : phone,
    );
    Navigator.pop(context);
    ScaffoldMessenger.of(widget.hostContext).showSnackBar(
      const SnackBar(content: Text('Profile updated')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Update profile',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Full name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone number'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(
                    color: AppPalette.of(context).lossText,
                    fontSize: 12.5,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentGlow,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: _save,
                child: const Text('Save changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SetupPinSheet extends StatefulWidget {
  const _SetupPinSheet({
    required this.settings,
    required this.hostContext,
  });

  final SettingsController settings;
  final BuildContext hostContext;

  @override
  State<_SetupPinSheet> createState() => _SetupPinSheetState();
}

class _SetupPinSheetState extends State<_SetupPinSheet> {
  final TextEditingController _pinCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_pinCtrl.text.length != 4) {
      Haptics.heavy();
      setState(() => _error = 'Enter exactly 4 digits');
      return;
    }
    Haptics.medium();
    widget.settings.setPinLock(enabled: true, pinCode: _pinCtrl.text);
    Navigator.pop(context);
    ScaffoldMessenger.of(widget.hostContext).showSnackBar(
      const SnackBar(content: Text('App PIN Lock enabled')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Set 4-digit security PIN',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'This PIN locks your portfolio and wallet.',
                style: TextStyle(
                  color: AppPalette.of(context).textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _pinCtrl,
                autofocus: true,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _submit(),
                style: AppText.numeric.copyWith(
                  fontSize: 22,
                  letterSpacing: 8,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: '4-digit PIN',
                  errorText: _error,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.accentGlow,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: _submit,
                      child: const Text(
                        'Save PIN',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
