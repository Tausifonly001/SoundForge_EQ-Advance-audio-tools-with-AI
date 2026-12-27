// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:soundforge_mobile/dsp_engine.dart';
import 'package:soundforge_mobile/main.dart';
import 'package:soundforge_mobile/studio_theme.dart';
import 'package:soundforge_mobile/support_developer.dart';
import 'package:soundforge_mobile/support_developer_screen.dart';

class _FakeSupportLauncher implements SupportLauncher {
  Uri? lastUpiUri;
  String? lastPackage;
  Uri? lastBmcUri;

  @override
  Future<List<UpiAppInfo>> getInstalledUpiApps() async => const [
        UpiAppInfo(packageName: 'com.google.android.apps.nbu.paisa.user', label: 'GPay'),
        UpiAppInfo(packageName: 'com.phonepe.app', label: 'PhonePe'),
      ];

  @override
  Future<SupportActionOutcome> launchUpiPayment({
    required Uri upiUri,
    String? packageName,
  }) async {
    lastUpiUri = upiUri;
    lastPackage = packageName;
    return const SupportActionOutcome(
      status: SupportPaymentStatus.launchedExternal,
      title: 'Thank You for Visiting Your UPI App',
      message:
          'Payments are handled entirely by your UPI app. SoundForge EQ cannot verify whether a payment was completed — please check your UPI app or bank statement.',
    );
  }

  @override
  Future<SupportActionOutcome> openExternalHttpsUrl(Uri url) async {
    lastBmcUri = url;
    return const SupportActionOutcome(
      status: SupportPaymentStatus.launchedExternal,
      title: 'Opened in External Browser',
      message:
          'Thank you for checking out Buy Me a Coffee. Checkout is handled externally on their secure website — SoundForge EQ does not process or verify payments.',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const configured = SupportConfig.fromEnvironment;

  test('Centralized SupportConfig loads configured values and detects placeholders', () {
    expect(configured.upiId, equals('8584893458-2@ibl'));
    expect(configured.displayName, equals('MD TAUSIF ALI ANSARI'));
    expect(configured.buyMeACoffeeUrl, equals('https://buymeacoffee.com/mdtausif'));
    expect(configured.isUpiConfigured, isTrue);
    expect(configured.isBmcConfigured, isTrue);

    const placeholderCfg = SupportConfig(
      upiId: 'yourname@bank',
      displayName: 'Your Name',
      buyMeACoffeeUrl: 'https://buymeacoffee.com/yourhandle',
    );
    expect(placeholderCfg.isUpiConfigured, isFalse);
    expect(placeholderCfg.isBmcConfigured, isFalse);
    expect(placeholderCfg.parsedBmcUri, isNull);

    expect(isPlaceholderSupportValue('YOUR_UPI_ID'), isTrue);
    expect(isPlaceholderSupportValue('placeholder@okaxis'), isTrue);
    expect(isPlaceholderSupportValue('8584893458-2@ibl'), isFalse);
    expect(isValidUpiId('8584893458-2@ibl'), isTrue);
    expect(isValidUpiId('yourname@bank'), isFalse);
    expect(isValidUpiId('user@bank&am=999'), isFalse);
    expect(isValidUpiId('a@b'), isFalse);

    expect(isValidBmcUrl('https://buymeacoffee.com/mdtausif'), isTrue);
    expect(isValidBmcUrl('https://buymeacoffee.com/yourusername'), isFalse);
    expect(isValidBmcUrl('http://buymeacoffee.com/mdtausif'), isFalse);
    expect(isValidBmcUrl('https://evil.example.com/mdtausif'), isFalse);
    expect(isValidBmcUrl('https://buymeacoffee.com/mdtausif?x=1'), isFalse);
  });

  test('Static UPI URI contains no fixed amount and preserves literal @', () {
    final uri = buildUpiPaymentUri(configured);
    final raw = uri.toString();
    expect(raw, equals('upi://pay?pa=8584893458-2@ibl&pn=MD%20TAUSIF%20ALI%20ANSARI&cu=INR&tn=Support%20SoundForge%20EQ'));
    expect(raw, isNot(contains('am=')));

    expect(
      () => buildUpiPaymentUri(const SupportConfig(upiId: 'yourname@bank', displayName: 'Your Name')),
      throwsArgumentError,
    );
  });

  test('MethodChannelSupportLauncher handles OS confirmations, errors, and never verifies payment', () async {
    const channel = MethodChannel('com.soundforge.eq/support');
    const launcher = MethodChannelSupportLauncher();
    Map<String, dynamic> mockUpiResult = {
      'outcome': 'pending_unverified',
      'verified': false,
      'upiResponseStatus': 'SUCCESS',
    };
    bool launchBool = true;
    PlatformException? throwError;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        final err = throwError;
        if (err != null) throw err;
        if (call.method == 'getInstalledUpiApps') {
          return [
            {'packageName': 'com.google.android.apps.nbu.paisa.user', 'label': 'GPay'},
            {'packageName': 'com.example.otherupi', 'label': 'MyBank UPI'},
          ];
        }
        if (call.method == 'launchUpiPayment') return mockUpiResult;
        if (call.method == 'openExternalHttpsUrl') return launchBool;
        return null;
      },
    );
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    });

    final apps = await launcher.getInstalledUpiApps();
    expect(apps.length, equals(2));
    expect(apps[0].shortLabel, equals('Google Pay'));
    expect(apps[1].shortLabel, equals('MyBank UPI'));

    final upiUri = buildUpiPaymentUri(configured);
    final launched = await launcher.launchUpiPayment(upiUri: upiUri);
    expect(launched.status, equals(SupportPaymentStatus.launchedExternal));
    expect(launched.message.toLowerCase(), contains('cannot verify'));

    mockUpiResult = {'outcome': 'returned_cancelled', 'verified': false, 'upiResponseStatus': ''};
    expect((await launcher.launchUpiPayment(upiUri: upiUri)).status, equals(SupportPaymentStatus.returnedCancelled));

    mockUpiResult = {'outcome': 'failed', 'verified': false, 'upiResponseStatus': 'FAILURE'};
    expect((await launcher.launchUpiPayment(upiUri: upiUri)).status, equals(SupportPaymentStatus.failed));

    throwError = PlatformException(code: 'NO_UPI_APP', message: 'No UPI app');
    expect((await launcher.launchUpiPayment(upiUri: upiUri)).status, equals(SupportPaymentStatus.noAppAvailable));

    throwError = null;
    launchBool = false;
    final notConfirmed = await launcher.openExternalHttpsUrl(Uri.parse('https://buymeacoffee.com/mdtausif'));
    expect(notConfirmed.status, equals(SupportPaymentStatus.failed));

    launchBool = true;
    final bmcOk = await launcher.openExternalHttpsUrl(Uri.parse('https://buymeacoffee.com/mdtausif'));
    expect(bmcOk.status, equals(SupportPaymentStatus.launchedExternal));

    final bmcPlaceholder = await launcher.openExternalHttpsUrl(Uri.parse('https://buymeacoffee.com/yourhandle'));
    expect(bmcPlaceholder.status, equals(SupportPaymentStatus.failed));

    throwError = PlatformException(code: 'NO_BROWSER', message: 'No browser');
    expect(
      (await launcher.openExternalHttpsUrl(Uri.parse('https://buymeacoffee.com/mdtausif'))).status,
      equals(SupportPaymentStatus.noAppAvailable),
    );
  });

  testWidgets('Placeholder config disables actions and hides QR code', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SupportDeveloperScreen(
          palette: StudioPalette.cyanSlate,
          config: const SupportConfig(
            upiId: 'yourname@bank',
            displayName: 'Your Name',
            buyMeACoffeeUrl: 'https://buymeacoffee.com/yourhandle',
          ),
          launcher: _FakeSupportLauncher(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('support-upi-qr')), findsNothing);
    expect(find.text('Open UPI App (Needs Setup)'), findsOneWidget);
    expect(find.text('Open Buy Me a Coffee (Needs Setup)'), findsOneWidget);
  });

  testWidgets('Configured Android screen shows static QR, copies/launches UPI, opens BMC, and renders across themes/sizes', (tester) async {
    final launcher = _FakeSupportLauncher();

    for (final entry in [
      (StudioPalette.cyanSlate, const Size(320, 640)),
      (StudioPalette.amoledDark, const Size(412, 915)),
      (StudioPalette.daylightStudio, const Size(840, 460)),
    ]) {
      tester.view.physicalSize = entry.$2;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: SupportDeveloperScreen(
            palette: entry.$1,
            config: configured,
            launcher: launcher,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('8584893458-2@ibl'), findsOneWidget);
      expect(find.text('MD TAUSIF ALI ANSARI'), findsOneWidget);
      expect(find.text('https://buymeacoffee.com/mdtausif'), findsOneWidget);
    }

    await tester.ensureVisible(find.text('Google Pay'));
    await tester.tap(find.text('Google Pay'));
    await tester.pumpAndSettle();
    expect(launcher.lastPackage, equals('com.google.android.apps.nbu.paisa.user'));
    expect(launcher.lastUpiUri.toString(), isNot(contains('am=')));
    expect(find.text('Thank You for Visiting Your UPI App'), findsOneWidget);

    await tester.ensureVisible(find.text('Open Buy Me a Coffee'));
    await tester.tap(find.text('Open Buy Me a Coffee'));
    await tester.pumpAndSettle();
    expect(launcher.lastBmcUri.toString(), equals('https://buymeacoffee.com/mdtausif'));
    expect(find.text('Opened in External Browser'), findsOneWidget);

    await tester.ensureVisible(find.text('Back to SoundForge EQ'));
    await tester.tap(find.text('Back to SoundForge EQ'));
    await tester.pumpAndSettle();
  });

  testWidgets('Startup Support popup appears on app launch, dismisses cleanly, and header Support button opens screen', (tester) async {
    final dsp = DspController();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      dsp.dispose();
    });

    // Launch real default SoundForgeApp (showStartupSupportDialog defaults to true)
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(SoundForgeApp(dsp: dsp));
    await tester.pumpAndSettle();

    // Startup popup is visible immediately with clear Support + Dismiss actions
    expect(find.byType(SupportDeveloperStartupDialog), findsOneWidget);
    expect(find.byKey(const Key('support-popup-cta')), findsOneWidget);
    expect(find.byKey(const Key('support-popup-later')), findsOneWidget);
    expect(find.byKey(const Key('support-popup-close')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Dismiss via "Maybe Later" proceeds straight into the app
    await tester.tap(find.byKey(const Key('support-popup-later')));
    await tester.pumpAndSettle();
    expect(find.byType(SupportDeveloperStartupDialog), findsNothing);
    expect(find.text('SoundForge EQ'), findsOneWidget);

    // Header "Support" button is immediately visible without opening menus
    expect(find.byKey(const Key('header-support-button')), findsOneWidget);
    expect(find.text('Support'), findsOneWidget);
    await tester.tap(find.byKey(const Key('header-support-button')));
    await tester.pumpAndSettle();
    expect(find.byType(SupportDeveloperScreen), findsOneWidget);
    expect(find.byKey(const Key('support-upi-qr')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Verify popup CTA also navigates straight to SupportDeveloperScreen (landscape + Daylight)
    await tester.tap(find.byTooltip('Back to SoundForge EQ'));
    await tester.pumpAndSettle();
    dsp.setThemeMode(StudioThemeMode.daylightStudio);
    await tester.binding.setSurfaceSize(const Size(840, 480));
    await tester.pumpAndSettle();

    showSupportDeveloperPopup(
      tester.element(find.byType(SoundForgeHomePage)),
      palette: StudioPalette.daylightStudio,
      onOpenSupportScreen: () {
        Navigator.of(tester.element(find.byType(SoundForgeHomePage))).push(
          MaterialPageRoute<void>(
            builder: (_) => const SupportDeveloperScreen(palette: StudioPalette.daylightStudio),
          ),
        );
      },
    );
    await tester.pumpAndSettle();
    expect(find.byType(SupportDeveloperStartupDialog), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('support-popup-cta')));
    await tester.pumpAndSettle();
    expect(find.byType(SupportDeveloperScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
