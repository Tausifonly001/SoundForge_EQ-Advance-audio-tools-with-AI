// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
import 'dart:math' as math;
import 'package:flutter/services.dart';

/// ╔══════════════════════════════════════════════════════════════════════╗
/// ║  CENTRALIZED DEVELOPER SUPPORT CONFIGURATION (ANDROID)              ║
/// ║  Replace the 3 default values below to update payment details.      ║
/// ║  You can also override at build time via --dart-define:             ║
/// ║    --dart-define=SOUNDFORGE_UPI_ID=yourname@bank                    ║
/// ║    --dart-define=SOUNDFORGE_UPI_NAME="Your Name"                    ║
/// ║    --dart-define=SOUNDFORGE_BMC_URL=https://buymeacoffee.com/handle ║
/// ║                                                                     ║
/// ║  Web counterpart: frontend/assets/js/supportConfig.js               ║
/// ║                                                                     ║
/// ║  Distribution note:                                                 ║
/// ║  Pure voluntary tips with ZERO digital rewards, unlocks, ads, or    ║
/// ║  donor badges are designed to stay aligned with Google Play's       ║
/// ║  Payments policy exception for creator tips/support. Always verify  ║
/// ║  against the latest Google Play Console policy before submitting a  ║
/// ║  Play-distributed build.                                            ║
/// ╚══════════════════════════════════════════════════════════════════════╝
const String kDefaultSupportUpiId = '8584893458-2@ibl';
const String kDefaultSupportDisplayName = 'MD TAUSIF ALI ANSARI';
const String kDefaultBuyMeACoffeeUrl = 'https://buymeacoffee.com/mdtausif';

enum SupportRegion {
  india,
  international,
}

enum SupportPaymentStatus {
  idle,
  launching,
  launchedExternal,
  returnedCancelled,
  noAppAvailable,
  failed,
}

final RegExp _kUpiIdPattern = RegExp(
  r'^[a-zA-Z0-9._-]{2,256}@[a-zA-Z][a-zA-Z0-9.-]{1,63}$',
);
final RegExp _kBmcSlugPattern = RegExp(r'^[a-zA-Z0-9_.-]{1,80}$');

const Set<String> _kAllowedBmcHosts = {
  'buymeacoffee.com',
  'www.buymeacoffee.com',
};

const List<String> _kPlaceholderTokens = [
  'placeholder',
  'yourname',
  'your_name',
  'your-name',
  'yourhandle',
  'your_handle',
  'your-handle',
  'yourusername',
  'your_username',
  'your-username',
  'your_upi',
  'your-upi',
  'yourupi',
  'upi_id',
  'example',
  'changeme',
  'replace_me',
  'replace-me',
  'todo',
];

const Set<String> _kExactPlaceholderValues = {
  'yourname@bank',
  'name@upi',
  'test@upi',
  'example@upi',
  'user@bank',
  'user@upi',
  'your name',
  'display name',
  'your display name',
  'handle',
  'username',
  'yourhandle',
  'yourusername',
  'your-username',
};

bool isPlaceholderSupportValue(String raw) {
  final normalized = raw.trim().toLowerCase();
  if (normalized.isEmpty) return true;
  if (_kExactPlaceholderValues.contains(normalized)) return true;
  for (final token in _kPlaceholderTokens) {
    if (normalized.contains(token)) return true;
  }
  return false;
}

/// Public payee configuration (no API keys, secrets, or banking credentials).
class SupportConfig {
  final String upiId;
  final String displayName;
  final String buyMeACoffeeUrl;

  const SupportConfig({
    this.upiId = '',
    this.displayName = '',
    this.buyMeACoffeeUrl = '',
  });

  static const SupportConfig fromEnvironment = SupportConfig(
    upiId: String.fromEnvironment(
      'SOUNDFORGE_UPI_ID',
      defaultValue: kDefaultSupportUpiId,
    ),
    displayName: String.fromEnvironment(
      'SOUNDFORGE_UPI_NAME',
      defaultValue: kDefaultSupportDisplayName,
    ),
    buyMeACoffeeUrl: String.fromEnvironment(
      'SOUNDFORGE_BMC_URL',
      defaultValue: kDefaultBuyMeACoffeeUrl,
    ),
  );

  bool get isUpiPlaceholder => isPlaceholderSupportValue(upiId);

  bool get isDisplayNamePlaceholder => isPlaceholderSupportValue(displayName);

  bool get isUpiConfigured =>
      !isUpiPlaceholder && !isDisplayNamePlaceholder && isValidUpiId(upiId);

  bool get isBmcConfigured => isValidBmcUrl(buyMeACoffeeUrl);

  String get sanitizedPayeeName {
    final cleaned = displayName
        .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '')
        .trim();
    if (cleaned.isEmpty) return '';
    return cleaned.substring(0, math.min(50, cleaned.length));
  }

  Uri? get parsedBmcUri {
    if (!isBmcConfigured) return null;
    return Uri.tryParse(buyMeACoffeeUrl.trim());
  }
}

bool isValidUpiId(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.length > 320) return false;
  if (isPlaceholderSupportValue(trimmed)) return false;
  return _kUpiIdPattern.hasMatch(trimmed);
}

bool isValidBmcUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return false;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return false;
  if (uri.scheme.toLowerCase() != 'https') return false;
  if (uri.hasPort || uri.userInfo.isNotEmpty || uri.hasFragment || uri.hasQuery) {
    return false;
  }
  final host = uri.host.toLowerCase();
  if (!_kAllowedBmcHosts.contains(host)) return false;
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.length != 1) return false;
  final slug = segments.first;
  if (isPlaceholderSupportValue(slug)) return false;
  return _kBmcSlugPattern.hasMatch(slug);
}

/// Builds a static, amount-free `upi://pay` URI so users always enter their own amount
/// inside their chosen UPI app. Preserves literal `@` in `pa` and uses `%20` for spaces.
Uri buildUpiPaymentUri(
  SupportConfig config, {
  String note = 'Support SoundForge EQ',
}) {
  if (!config.isUpiConfigured) {
    throw ArgumentError('Valid non-placeholder UPI ID and display name are required.');
  }
  final safeNote = note.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
  final finalNote = safeNote.isEmpty
      ? 'Support SoundForge EQ'
      : safeNote.substring(0, math.min(50, safeNote.length));

  final parts = <String>[
    'pa=${config.upiId.trim()}',
    'pn=${Uri.encodeComponent(config.sanitizedPayeeName)}',
    'cu=INR',
    'tn=${Uri.encodeComponent(finalNote)}',
  ];
  return Uri.parse('upi://pay?${parts.join('&')}');
}

class UpiAppInfo {
  final String packageName;
  final String label;

  const UpiAppInfo({
    required this.packageName,
    required this.label,
  });

  String get shortLabel {
    final l = packageName.toLowerCase();
    if (l == 'com.google.android.apps.nbu.paisa.user') return 'Google Pay';
    if (l == 'com.phonepe.app') return 'PhonePe';
    if (l == 'net.one97.paytm') return 'Paytm';
    if (l == 'in.org.npci.upiapp') return 'BHIM';
    return label.isNotEmpty ? label : packageName;
  }
}

class SupportActionOutcome {
  final SupportPaymentStatus status;
  final String title;
  final String message;

  const SupportActionOutcome({
    required this.status,
    required this.title,
    required this.message,
  });
}

abstract class SupportLauncher {
  Future<List<UpiAppInfo>> getInstalledUpiApps();

  Future<SupportActionOutcome> launchUpiPayment({
    required Uri upiUri,
    String? packageName,
  });

  Future<SupportActionOutcome> openExternalHttpsUrl(Uri url);
}

class MethodChannelSupportLauncher implements SupportLauncher {
  static const MethodChannel _channel = MethodChannel('com.soundforge.eq/support');

  const MethodChannelSupportLauncher();

  @override
  Future<List<UpiAppInfo>> getInstalledUpiApps() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('getInstalledUpiApps');
      if (raw == null) return const [];
      return raw
          .whereType<Map>()
          .map((m) => UpiAppInfo(
                packageName: m['packageName']?.toString() ?? '',
                label: m['label']?.toString() ?? '',
              ))
          .where((a) => a.packageName.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<SupportActionOutcome> launchUpiPayment({
    required Uri upiUri,
    String? packageName,
  }) async {
    if (upiUri.scheme != 'upi' || upiUri.host != 'pay') {
      return const SupportActionOutcome(
        status: SupportPaymentStatus.failed,
        title: 'Invalid UPI Link',
        message: 'Could not construct a valid UPI payment link.',
      );
    }
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'launchUpiPayment',
        {
          'uri': upiUri.toString(),
          if (packageName != null && packageName.isNotEmpty) 'packageName': packageName,
        },
      );
      final outcome = res?['outcome']?.toString() ?? 'pending_unverified';
      final rawStatus = res?['upiResponseStatus']?.toString() ?? '';

      // Never treat client-side UPI callback strings as verified proof of payment.
      if (outcome == 'returned_cancelled') {
        return const SupportActionOutcome(
          status: SupportPaymentStatus.returnedCancelled,
          title: 'Returned Without Completing',
          message:
              'You returned from your UPI app without completing the transfer. If any amount was debited, check your UPI app or bank statement.',
        );
      }
      if (outcome == 'failed') {
        return SupportActionOutcome(
          status: SupportPaymentStatus.failed,
          title: 'UPI App Reported Failure',
          message: rawStatus.isNotEmpty
              ? 'Your UPI app reported "$rawStatus". You can try again or scan the QR code directly.'
              : 'The UPI app reported a failure. You can try again or scan the QR code directly.',
        );
      }
      return const SupportActionOutcome(
        status: SupportPaymentStatus.launchedExternal,
        title: 'Thank You for Visiting Your UPI App',
        message:
            'Payments are handled entirely by your UPI app. SoundForge EQ cannot verify whether a payment was completed — please check your UPI app or bank statement.',
      );
    } on PlatformException catch (e) {
      if (e.code == 'NO_UPI_APP') {
        return const SupportActionOutcome(
          status: SupportPaymentStatus.noAppAvailable,
          title: 'No Compatible UPI App Found',
          message:
              'No UPI app was detected on this device. You can scan the QR code from another phone or copy the UPI ID instead.',
        );
      }
      if (e.code == 'BUSY') {
        return const SupportActionOutcome(
          status: SupportPaymentStatus.launching,
          title: 'UPI App Already Open',
          message: 'Finish or close the active UPI prompt before trying again.',
        );
      }
      return SupportActionOutcome(
        status: SupportPaymentStatus.failed,
        title: 'Could Not Open UPI App',
        message: e.message ?? 'Unable to launch the selected UPI app.',
      );
    } catch (_) {
      return const SupportActionOutcome(
        status: SupportPaymentStatus.failed,
        title: 'Could Not Open UPI App',
        message: 'Something went wrong while opening the UPI app. You can scan the QR code instead.',
      );
    }
  }

  @override
  Future<SupportActionOutcome> openExternalHttpsUrl(Uri url) async {
    if (!isValidBmcUrl(url.toString())) {
      return const SupportActionOutcome(
        status: SupportPaymentStatus.failed,
        title: 'Invalid Support Link',
        message: 'The configured Buy Me a Coffee URL is missing or invalid.',
      );
    }
    try {
      final launched = await _channel.invokeMethod<bool>(
        'openExternalHttpsUrl',
        {'url': url.toString()},
      );
      if (launched != true) {
        return const SupportActionOutcome(
          status: SupportPaymentStatus.failed,
          title: 'Could Not Open Browser',
          message: 'The operating system did not confirm opening the browser. Copy the link to open it manually.',
        );
      }
      return const SupportActionOutcome(
        status: SupportPaymentStatus.launchedExternal,
        title: 'Opened in External Browser',
        message:
            'Thank you for checking out Buy Me a Coffee. Checkout is handled externally on their secure website — SoundForge EQ does not process or verify payments.',
      );
    } on PlatformException catch (e) {
      if (e.code == 'NO_BROWSER') {
        return const SupportActionOutcome(
          status: SupportPaymentStatus.noAppAvailable,
          title: 'No Browser Found',
          message: 'No browser app was found to open the link. Copy the link and open it on another device.',
        );
      }
      return SupportActionOutcome(
        status: SupportPaymentStatus.failed,
        title: 'Could Not Open Link',
        message: e.message ?? 'Unable to open Buy Me a Coffee right now. Check your internet connection or copy the link.',
      );
    } catch (_) {
      return const SupportActionOutcome(
        status: SupportPaymentStatus.failed,
        title: 'Could Not Open Link',
        message: 'Unable to open the link right now. Check your connection or copy the link.',
      );
    }
  }
}
