// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'studio_theme.dart';
import 'support_developer.dart';

class SupportDeveloperScreen extends StatefulWidget {
  final StudioPalette palette;
  final SupportConfig config;
  final SupportLauncher launcher;

  const SupportDeveloperScreen({
    super.key,
    required this.palette,
    this.config = SupportConfig.fromEnvironment,
    this.launcher = const MethodChannelSupportLauncher(),
  });

  @override
  State<SupportDeveloperScreen> createState() => _SupportDeveloperScreenState();
}

class _SupportDeveloperScreenState extends State<SupportDeveloperScreen> {
  bool _busy = false;
  List<UpiAppInfo> _upiApps = const [];
  bool _appsLoaded = false;
  SupportActionOutcome? _outcome;

  StudioPalette get _p => widget.palette;
  SupportConfig get _cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _loadUpiApps();
  }

  Future<void> _loadUpiApps() async {
    if (!_cfg.isUpiConfigured) {
      if (mounted) setState(() => _appsLoaded = true);
      return;
    }
    final apps = await widget.launcher.getInstalledUpiApps();
    if (!mounted) return;
    setState(() {
      _upiApps = apps;
      _appsLoaded = true;
    });
  }

  Uri? get _staticUpiUri {
    if (!_cfg.isUpiConfigured) return null;
    return buildUpiPaymentUri(_cfg);
  }

  void _copyText(String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied')),
    );
  }

  Future<void> _launchUpi({String? packageName}) async {
    final uri = _staticUpiUri;
    if (uri == null || _busy) return;
    setState(() {
      _busy = true;
      _outcome = const SupportActionOutcome(
        status: SupportPaymentStatus.launching,
        title: 'Launching UPI App...',
        message: 'Waiting for Android to open your UPI app.',
      );
    });
    final res = await widget.launcher.launchUpiPayment(
      upiUri: uri,
      packageName: packageName,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _outcome = res;
    });
  }

  Future<void> _openBuyMeACoffee() async {
    final uri = _cfg.parsedBmcUri;
    if (uri == null || _busy) return;
    setState(() {
      _busy = true;
      _outcome = const SupportActionOutcome(
        status: SupportPaymentStatus.launching,
        title: 'Opening Browser...',
        message: 'Waiting for Android to open Buy Me a Coffee externally.',
      );
    });
    final res = await widget.launcher.openExternalHttpsUrl(uri);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _outcome = res;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: p.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: p.isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: p.navBg,
        systemNavigationBarIconBrightness: p.isDark ? Brightness.light : Brightness.dark,
      ),
      child: Theme(
        data: p.toThemeData(),
        child: Scaffold(
          backgroundColor: p.bgCanvas,
          appBar: AppBar(
            backgroundColor: p.cardBg,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: p.borderLine),
            ),
            leading: IconButton(
              tooltip: 'Back to SoundForge EQ',
              icon: Icon(Icons.arrow_back_rounded, color: p.textPrimary),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Text(
              'Support the Developer',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textPrimary),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildIntroCard(p),
                      const SizedBox(height: 12),
                      if (_outcome != null) ...[
                        _buildOutcomeBanner(p, _outcome!),
                        const SizedBox(height: 12),
                      ],
                      LayoutBuilder(
                        builder: (context, constraints) {
                          if (constraints.maxWidth >= 600) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildIndiaUpiCard(p)),
                                const SizedBox(width: 12),
                                Expanded(child: _buildInternationalCard(p)),
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildIndiaUpiCard(p),
                              const SizedBox(height: 12),
                              _buildInternationalCard(p),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      _buildAdditionalInfo(p),
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton.icon(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(Icons.arrow_back_rounded, size: 16, color: p.textMuted),
                          label: Text(
                            'Back to SoundForge EQ',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: p.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIntroCard(StudioPalette p) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: p.cardDecoration(elevated: true, radius: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: p.cyanAccent.withValues(alpha: p.isDark ? 0.14 : 0.11),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.cyanAccent.withValues(alpha: 0.3)),
            ),
            child: Icon(Icons.favorite_outline_rounded, size: 20, color: p.cyanAccent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Support the Developer',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Enjoying SoundForge EQ? Your support helps me continue developing, maintaining, and improving the application. Every contribution, big or small, makes a difference.',
                  style: TextStyle(fontSize: 12.4, height: 1.45, color: p.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOutcomeBanner(StudioPalette p, SupportActionOutcome outcome) {
    final Color accent = switch (outcome.status) {
      SupportPaymentStatus.launchedExternal => p.skyAccent,
      SupportPaymentStatus.returnedCancelled => p.amberWarn,
      SupportPaymentStatus.noAppAvailable => p.amberWarn,
      SupportPaymentStatus.failed => p.coralPeak,
      SupportPaymentStatus.launching => p.cyanAccent,
      SupportPaymentStatus.idle => p.textMuted,
    };
    final IconData icon = switch (outcome.status) {
      SupportPaymentStatus.launchedExternal => Icons.info_outline_rounded,
      SupportPaymentStatus.returnedCancelled => Icons.undo_rounded,
      SupportPaymentStatus.noAppAvailable => Icons.smartphone_rounded,
      SupportPaymentStatus.failed => Icons.error_outline_rounded,
      SupportPaymentStatus.launching => Icons.hourglass_top_rounded,
      SupportPaymentStatus.idle => Icons.info_outline_rounded,
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: p.isDark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  outcome.title,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.textPrimary),
                ),
                const SizedBox(height: 3),
                Text(
                  outcome.message,
                  style: TextStyle(fontSize: 11.6, height: 1.4, color: p.textMuted),
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            icon: Icon(Icons.close_rounded, size: 16, color: p.textMuted),
            onPressed: () => setState(() => _outcome = null),
          ),
        ],
      ),
    );
  }

  Widget _buildIndiaUpiCard(StudioPalette p) {
    final upiUri = _staticUpiUri;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: p.cardDecoration(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.qr_code_2_rounded, size: 18, color: p.cyanAccent),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Support from India',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text('Direct UPI • Static QR (any amount)', style: p.sectionLabelStyle),
          const SizedBox(height: 12),
          if (!_cfg.isUpiConfigured || upiUri == null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.amberWarn.withValues(alpha: p.isDark ? 0.1 : 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.amberWarn.withValues(alpha: 0.4)),
              ),
              child: Text(
                'UPI payment details need configuration. Replace kDefaultSupportUpiId and kDefaultSupportDisplayName in mobile-app/lib/support_developer.dart (or pass --dart-define values) before enabling UPI.',
                style: TextStyle(fontSize: 11.6, height: 1.42, color: p.textPrimary),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: null,
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Open UPI App (Needs Setup)', style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w700)),
            ),
          ] else ...[
            Center(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: p.borderLine),
                ),
                child: QrImageView(
                  key: const Key('support-upi-qr'),
                  data: upiUri.toString(),
                  version: QrVersions.auto,
                  size: 188,
                  backgroundColor: Colors.white,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                  gapless: true,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _cfg.sanitizedPayeeName,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              'Scan with Google Pay, PhonePe, Paytm, or BHIM and enter any contribution amount you wish.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.4, height: 1.4, color: p.textMuted),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: p.bgCanvas,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.borderLine),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _cfg.upiId.trim(),
                      overflow: TextOverflow.ellipsis,
                      style: studioMonoStyle(fontSize: 11.5, color: p.textPrimary),
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => _copyText(_cfg.upiId.trim(), 'UPI ID'),
                    icon: Icon(Icons.copy_rounded, size: 15, color: p.cyanAccent),
                    label: Text('Copy UPI ID', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: p.cyanAccent)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_upiApps.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final app in _upiApps.take(6))
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: p.bgCanvas,
                        foregroundColor: p.textPrimary,
                        side: BorderSide(color: p.borderLine),
                      ),
                      onPressed: _busy ? null : () => _launchUpi(packageName: app.packageName),
                      icon: Icon(Icons.account_balance_wallet_outlined, size: 15, color: p.cyanAccent),
                      label: Text(app.shortLabel, style: const TextStyle(fontSize: 11.8, fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: p.cyanAccent,
                foregroundColor: p.onAccent,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: _busy ? null : () => _launchUpi(),
              icon: const Icon(Icons.open_in_new_rounded, size: 17),
              label: Text(
                _upiApps.isEmpty && _appsLoaded ? 'Open UPI App' : 'Open UPI App',
                style: const TextStyle(fontSize: 12.8, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _upiApps.isEmpty && _appsLoaded
                  ? 'No UPI app detected on this device. Scan the QR from another phone or copy the UPI ID.'
                  : 'You choose your own amount inside your UPI app. No fixed amount is encoded.',
              style: TextStyle(fontSize: 10.6, height: 1.38, color: p.textMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInternationalCard(StudioPalette p) {
    final bmcUri = _cfg.parsedBmcUri;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: p.cardDecoration(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.public_rounded, size: 18, color: p.skyAccent),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Support from Around the World',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text('BUY ME A COFFEE • EXTERNAL HTTPS PAGE', style: p.sectionLabelStyle),
          const SizedBox(height: 12),
          if (bmcUri == null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.amberWarn.withValues(alpha: p.isDark ? 0.1 : 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.amberWarn.withValues(alpha: 0.4)),
              ),
              child: Text(
                'The Buy Me a Coffee link needs configuration. Replace kDefaultBuyMeACoffeeUrl in mobile-app/lib/support_developer.dart (or pass --dart-define=SOUNDFORGE_BMC_URL=...) before enabling.',
                style: TextStyle(fontSize: 11.6, height: 1.42, color: p.textPrimary),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: null,
              icon: const Icon(Icons.coffee_outlined, size: 17),
              label: const Text('Open Buy Me a Coffee (Needs Setup)', style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w700)),
            ),
          ] else ...[
            Text(
              'You will be redirected to a secure external Buy Me a Coffee page in your browser. No Indian UPI account, app login, or recurring subscription is required.',
              style: TextStyle(fontSize: 12, height: 1.45, color: p.textMuted),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: p.bgCanvas,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.borderLine),
              ),
              child: Row(
                children: [
                  Icon(Icons.link_rounded, size: 16, color: p.skyAccent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      bmcUri.toString(),
                      overflow: TextOverflow.ellipsis,
                      style: studioMonoStyle(fontSize: 10.8, color: p.textPrimary),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy link',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    icon: Icon(Icons.copy_rounded, size: 15, color: p.cyanAccent),
                    onPressed: () => _copyText(bmcUri.toString(), 'Support link'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFFDD00),
                foregroundColor: const Color(0xFF0F172A),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: _busy ? null : _openBuyMeACoffee,
              icon: const Icon(Icons.coffee_rounded, size: 18),
              label: const Text(
                'Open Buy Me a Coffee',
                style: TextStyle(fontSize: 12.8, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Choose any one-time amount and supported currency directly on Buy Me a Coffee. SoundForge EQ never sees or stores payment details.',
              style: TextStyle(fontSize: 10.6, height: 1.38, color: p.textMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAdditionalInfo(StudioPalette p) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.subtleSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.borderLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Supporting SoundForge EQ is completely optional. The application remains free, and every feature will continue to be available to everyone regardless of whether they contribute.',
            style: TextStyle(fontSize: 11.6, height: 1.44, color: p.textPrimary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            'Voluntary contributions are personal developer tips, not tax-deductible charitable donations, and unlock no special perks. Payments happen externally via your UPI app or Buy Me a Coffee — SoundForge EQ never stores card details, UPI PINs, or bank credentials and cannot verify payment completion.',
            style: TextStyle(fontSize: 10.6, height: 1.4, color: p.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Prominent, user-friendly startup popup inviting voluntary developer support.
/// Always easily dismissible (barrier tap, close icon, or "Maybe Later") so users
/// can proceed straight into SoundForge EQ with zero friction.
Future<void> showSupportDeveloperPopup(
  BuildContext context, {
  required StudioPalette palette,
  required VoidCallback onOpenSupportScreen,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => SupportDeveloperStartupDialog(
      palette: palette,
      onDismiss: () => Navigator.of(ctx).pop(),
      onSupport: () {
        Navigator.of(ctx).pop();
        onOpenSupportScreen();
      },
    ),
  );
}

class SupportDeveloperStartupDialog extends StatelessWidget {
  final StudioPalette palette;
  final VoidCallback onDismiss;
  final VoidCallback onSupport;

  const SupportDeveloperStartupDialog({
    super.key,
    required this.palette,
    required this.onDismiss,
    required this.onSupport,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Dialog(
      backgroundColor: p.cardBg,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: p.cyanAccent.withValues(alpha: 0.35)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          p.coralPeak.withValues(alpha: p.isDark ? 0.24 : 0.16),
                          p.cyanAccent.withValues(alpha: p.isDark ? 0.20 : 0.12),
                        ],
                      ),
                      border: Border.all(
                        color: p.coralPeak.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Icon(
                      Icons.favorite_rounded,
                      size: 23,
                      color: p.coralPeak,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Support the Developer',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Optional • App stays 100% free',
                            style: studioMonoStyle(
                              fontSize: 9.8,
                              color: p.cyanAccent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('support-popup-close'),
                    tooltip: 'Close',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded, size: 20, color: p.textMuted),
                    onPressed: onDismiss,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Enjoying SoundForge EQ? Every EQ engine, Gaming Mode tool, and AI tuner remains completely free. If this app improves your audio or gaming experience, a voluntary tip helps keep development going.',
                style: TextStyle(
                  fontSize: 12.6,
                  height: 1.45,
                  color: p.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: p.bgCanvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.borderLine),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.qr_code_2_rounded, size: 16, color: p.cyanAccent),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'India UPI / QR',
                              style: TextStyle(
                                fontSize: 11.2,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: p.bgCanvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.borderLine),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.coffee_rounded, size: 16, color: p.amberWarn),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Buy Me a Coffee',
                              style: TextStyle(
                                fontSize: 11.2,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                key: const Key('support-popup-cta'),
                style: FilledButton.styleFrom(
                  backgroundColor: p.cyanAccent,
                  foregroundColor: p.onAccent,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: onSupport,
                icon: const Icon(Icons.favorite_rounded, size: 17),
                label: const Text(
                  'Support the Developer',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                key: const Key('support-popup-later'),
                style: TextButton.styleFrom(
                  foregroundColor: p.textMuted,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                ),
                onPressed: onDismiss,
                child: const Text(
                  'Maybe Later',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
