// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soundforge_mobile/ai_sound_tuner.dart';
import 'package:soundforge_mobile/autoeq_catalog.dart';
import 'package:soundforge_mobile/dsp_engine.dart';
import 'package:soundforge_mobile/eq_curve_widget.dart';
import 'package:soundforge_mobile/main.dart';
import 'package:soundforge_mobile/studio_theme.dart';

void main() {
  test('Default session mode, finite math validation, consoles, Bass Tuner & Volume Boost', () async {
    final dsp = DspController();
    expect(dsp.globalMixMode, isFalse);

    // Pre-v5 saved state must not silently enable deprecated Session 0
    await dsp.applyConfigMap({'version': 4, 'globalMixMode': true});
    expect(dsp.globalMixMode, isFalse);
    // Explicit v5 opt-in is preserved
    await dsp.applyConfigMap({'version': 5, 'globalMixMode': true});
    expect(dsp.globalMixMode, isTrue);
    await dsp.setGlobalMixMode(false);

    expect(safeFiniteDouble(double.nan, -24.0, 24.0, 1.5), equals(1.5));
    expect(safeFiniteDouble(double.infinity, -24.0, 24.0, 1.5), equals(1.5));
    expect(safeFiniteDouble(double.negativeInfinity, -24.0, 24.0, 1.5), equals(1.5));
    expect(safeFiniteDouble(99.0, -24.0, 24.0, 0.0), equals(24.0));
    expect(safeFiniteDouble(-99.0, -24.0, 24.0, 0.0), equals(-24.0));

    dsp.setConsoleMode(EqConsoleMode.band7);
    expect(dsp.parametricBands.length, equals(7));
    dsp.updateBand(dsp.parametricBands[0].id, gain: 8.5);
    expect(dsp.evaluateCompositeDb(63), closeTo(8.5, 0.25));

    dsp.setConsoleMode(EqConsoleMode.band12);
    expect(dsp.parametricBands.length, equals(12));
    dsp.updateBand(dsp.parametricBands[1].id, gain: -6.0);
    expect(dsp.evaluateCompositeDb(45), closeTo(-6.0, 0.25));

    dsp.setConsoleMode(EqConsoleMode.custom);
    final initialCount = dsp.parametricBands.length;
    dsp.addBand(freq: 3500, gain: 6.0);
    expect(dsp.parametricBands.length, equals(initialCount + 1));

    dsp.resetActiveConsoleFlat();
    dsp.setBassTuner(enabled: true, gainDb: 18.0, cutoffHz: 80.0, shape: 'shelf');
    expect(dsp.bassGainDb, equals(18.0));
    expect(dsp.bassCutoffHz, equals(80.0));
    expect(dsp.evaluateCompositeDb(35), greaterThan(15.0));

    dsp.setBassTuner(gainDb: -24.0);
    expect(dsp.evaluateCompositeDb(35), lessThan(-18.0));

    dsp.setVolumeBoost(15.0);
    expect(dsp.volumeBoostDb, equals(15.0));
    expect(dsp.computePreEqGains().length, equals(DspController.preEqBandCount));
  });

  test('Headroom clipping detection, auto-preamp compensation, A/B ghost & Band Solo', () async {
    final dsp = DspController();
    dsp.setLimiterEnabled(false);
    dsp.updateBand(dsp.parametricBands[1].id, gain: 10.0);

    expect(dsp.computeMaxCurveBoostDb(), greaterThan(9.0));
    expect(dsp.computeEstimatedPeakDb(), greaterThan(9.0));
    expect(dsp.hasClippingRisk, isTrue);

    dsp.autoCompensatePreamp();
    expect(dsp.preampDb, lessThan(-8.5));
    expect(dsp.hasClippingRisk, isFalse);

    dsp.setPreamp(0.0);
    dsp.setLimiterEnabled(true);
    dsp.setVolumeBoost(12.0);
    expect(dsp.hasHeavyLimitingRisk, isTrue);

    // Band Solo audition notches out-of-band gains
    final midBand = dsp.parametricBands[5]; // 1000 Hz
    dsp.toggleSoloBand(midBand.id);
    expect(dsp.soloBandId, equals(midBand.id));
    final soloedGains = dsp.computePreEqGains();
    expect(soloedGains.first, lessThan(-15.0));
    dsp.toggleSoloBand(midBand.id);
    expect(dsp.soloBandId, isNull);

    // A/B slot round-trip & ghost difference
    final aController = DspController();
    await aController.init();
    aController.updateBand(aController.parametricBands[0].id, gain: 6.0);
    expect(aController.hasGhostSlotCurve, isTrue);
    await aController.switchToSlot('B');
    expect(aController.activeSlot, equals('B'));
    expect(aController.parametricBands[0].gain, equals(0.0));
    aController.updateBand(aController.parametricBands[0].id, gain: -4.5);
    await aController.switchToSlot('A');
    expect(aController.activeSlot, equals('A'));
    expect(aController.parametricBands[0].gain, equals(6.0));
  });

  test('Independent L/R Channel EQ split and offline AutoEQ catalog search', () async {
    final dsp = DspController();
    dsp.setChannelSplitMode(true);
    expect(dsp.channelSplitMode, isTrue);
    expect(dsp.editingChannel, equals('L'));

    dsp.setEditingChannel('R');
    dsp.updateBand(dsp.parametricBands[5].id, gain: -7.5);
    expect(dsp.evaluateCompositeDb(1000, useRightChannel: true), closeTo(-7.5, 0.3));
    expect(dsp.evaluateCompositeDb(1000, useRightChannel: false), closeTo(0.0, 0.2));
    expect(dsp.computePreEqGains()[13], closeTo(0.0, 0.3));
    expect(dsp.computePreEqGainsRight()[13], lessThan(-4.0));

    final xm5 = searchAutoEqCatalog('sony xm5');
    expect(xm5.isNotEmpty, isTrue);
    expect(xm5.first.displayName, contains('WH-1000XM5'));
    await dsp.applyConfigMap(xm5.first.toDspConfig(), preserveRoutingPrefs: true, presetName: xm5.first.displayName);
    expect(dsp.consoleMode, equals(EqConsoleMode.custom));
    expect(dsp.activePresetName, equals('Sony WH-1000XM5'));
    expect(dsp.preampDb, closeTo(-5.8, 0.05));
  });

  test('Preset management, bounded import validation, and device/product route precedence', () async {
    final dsp = DspController();
    await dsp.init();

    await dsp.saveCurrentAsPreset('Late Night');
    expect(dsp.savedPresets.map((p) => p.name), contains('Late Night'));

    await dsp.renamePreset(0, 'Studio Late Night');
    expect(dsp.savedPresets.first.name, equals('Studio Late Night'));

    await dsp.duplicatePreset(0);
    expect(dsp.savedPresets.length, equals(2));
    expect(dsp.savedPresets[1].name, equals('Studio Late Night (Copy)'));

    await dsp.deletePreset(1);
    expect(dsp.savedPresets.length, equals(1));

    // Reject oversized / malformed imports
    final oversized = '#' * (512 * 1024 + 32);
    await expectLater(dsp.importTextProfile(oversized), throwsException);
    await expectLater(dsp.importTextProfile(''), throwsException);
    await expectLater(dsp.importTextProfile('{"foo": "bar"}'), throwsException);

    await dsp.importTextProfile('Preamp: -4.2 dB\nFilter 1: ON LSC Fc 105 Hz Gain 5.0 dB Q 0.70\nFilter 2: ON PK Fc 2400 Hz Gain -3.0 dB Q 2.10');
    expect(dsp.consoleMode, equals(EqConsoleMode.custom));
    expect(dsp.parametricBands.length, equals(2));
    expect(dsp.preampDb, closeTo(-4.2, 0.01));

    // Precedence: Manual Override > Exact Device Product > Route Category > Fallback
    dsp.setFallbackProfile('Loud & Clear Boost');
    dsp.setAutoSwitchByRoute(true);
    await Future<void>.delayed(Duration.zero);
    expect(dsp.activeProfileSource, contains('Loud & Clear Boost'));

    dsp.setRouteBinding('speaker', 'Vocal & Acoustic');
    await Future<void>.delayed(Duration.zero);
    expect(dsp.activeProfileSource, contains('Vocal & Acoustic'));
    expect(dsp.consoleMode, equals(EqConsoleMode.band7));

    // Simulate connected device product match overriding category binding
    dsp.routeCategory = 'bluetooth';
    dsp.routeProductKey = 'Galaxy Buds2 Pro';
    dsp.setRouteBinding('bluetooth', 'Loud & Clear Boost');
    dsp.setDeviceBinding('Galaxy Buds2 Pro', 'Harman Target');
    await Future<void>.delayed(Duration.zero);
    expect(dsp.activeProfileSource, contains('Galaxy Buds2 Pro'));
    expect(dsp.activePresetName, equals('Harman Target'));

    dsp.setManualOverride(true);
    expect(dsp.activeProfileSource, equals('Manual Override'));
    dsp.setRouteBinding('bluetooth', 'Deep Bass Club');
    await Future<void>.delayed(Duration.zero);
    expect(dsp.activePresetName, equals('Harman Target'));
  });

  testWidgets('SoundForgeApp renders themes, 5 tabs, L/R split, AutoEQ DB & landscape layout', (WidgetTester tester) async {
    await tester.pumpWidget(const SoundForgeApp(showStartupSupportDialog: false));
    await tester.pump();

    expect(find.text('SoundForge EQ'), findsOneWidget);
    expect(find.text('EQ'), findsOneWidget);
    expect(find.text('Bass'), findsOneWidget);
    expect(find.text('Dynamics'), findsOneWidget);
    expect(find.text('Routes'), findsOneWidget);
    expect(find.text('Presets'), findsOneWidget);
    expect(find.text('Presets & AI'), findsNothing);
    expect(find.text('7-Band'), findsOneWidget);
    expect(find.text('10-Band'), findsOneWidget);
    expect(find.text('12-Band'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'Hz EQ Band')), findsWidgets);

    // Toggle L/R split in EQ tab
    await tester.tap(find.text('L/R'));
    await tester.pumpAndSettle();
    expect(find.text('Left (L)'), findsOneWidget);
    expect(find.text('Right (R)'), findsOneWidget);

    // Navigate to Routes & Lab tab
    await tester.tap(find.text('Routes'));
    await tester.pumpAndSettle();
    expect(find.text('Studio Theme Appearance'), findsOneWidget);
    expect(find.text('AMOLED'), findsOneWidget);
    expect(find.text('Daylight'), findsOneWidget);
    await tester.tap(find.text('Daylight'));
    await tester.pumpAndSettle();
    final mat = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(mat.theme?.brightness, equals(Brightness.light));
    await tester.tap(find.text(StudioThemeMode.cyanSlate.label));
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.text('App-Aware Auto Profiles'),
      find.byType(ListView).last,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(find.text('App-Aware Auto Profiles'), findsOneWidget);

    await tester.dragUntilVisible(
      find.text('Truthful Audio Diagnostics Lab'),
      find.byType(ListView).last,
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    expect(find.text('Truthful Audio Diagnostics Lab'), findsOneWidget);
    expect(find.text('Opt-In Live FFT Spectrum Overlay'), findsOneWidget);
    expect(find.text('Ear Calibration Wizard (L/R)'), findsOneWidget);
    expect(find.text('20Hz-20kHz Sweep'), findsOneWidget);
    expect(find.text('Polarity Check'), findsOneWidget);

    await tester.tap(find.text('Ear Calibration Wizard (L/R)'));
    await tester.pumpAndSettle();
    expect(find.text('Ear Calibration Wizard'), findsOneWidget);
    expect(find.text('Step 1 / 14'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Navigate to Bass tab and Dynamics tab for new studio controls
    await tester.tap(find.text('Bass'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('Equal-Loudness (ISO 226)'),
      find.byType(ListView).last,
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    expect(find.text('Equal-Loudness (ISO 226)'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Hardware Virtualizer'),
      find.byType(ListView).last,
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hardware Virtualizer'), findsOneWidget);

    await tester.tap(find.text('Dynamics'));
    await tester.pumpAndSettle();
    expect(find.text('3-Band Multiband Compressor'), findsOneWidget);
    expect(find.text('Sub / Bass'), findsOneWidget);
    expect(find.text('Mids'), findsOneWidget);
    expect(find.text('Highs'), findsOneWidget);
    await tester.tap(find.text('Mids'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('Mid-High Crossover'),
      find.byType(ListView).last,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mid-High Crossover'), findsOneWidget);

    // Navigate to Presets tab and test Offline AutoEQ Headphone Finder (PostEQ Stack + Backup)
    await tester.tap(find.text('Presets'));
    await tester.pumpAndSettle();
    expect(find.text('Export .txt'), findsOneWidget);
    expect(find.text('Backup Studio'), findsOneWidget);
    expect(find.text('Restore'), findsOneWidget);
    await tester.tap(find.text('Headphone DB'));
    await tester.pumpAndSettle();
    expect(find.text('Offline AutoEQ Headphone Finder'), findsOneWidget);
    expect(find.text('PostEQ Correction Stack'), findsOneWidget);
    expect(find.text('Main EQ Console'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Moondrop Chu');
    await tester.pumpAndSettle();
    expect(find.text('Moondrop Chu II'), findsOneWidget);
    await tester.tap(find.text('Stack').first);
    await tester.pumpAndSettle();
    expect(find.text('Offline AutoEQ Headphone Finder'), findsNothing);
    expect(find.textContaining('Moondrop Chu II'), findsWidgets);

    // Landscape viewport check (side-by-side EQ studio layout & 31-Band pill)
    await tester.tap(find.text('EQ'));
    await tester.pumpAndSettle();
    expect(find.text(EqConsoleMode.band31.label), findsOneWidget);
    await tester.binding.setSurfaceSize(const Size(840, 480));
    await tester.pumpAndSettle();
    expect(find.text('SoundForge EQ'), findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });

  test('Dual-Stage PostEQ Stack, Equal-Loudness, 31-Band ISO, Virtualizer & Audiogram L/R', () async {
    final dsp = DspController();
    await dsp.init();

    // 31-Band ISO 1/3-octave console
    dsp.setConsoleMode(EqConsoleMode.band31);
    expect(dsp.parametricBands.length, equals(31));
    dsp.updateBand(dsp.parametricBands.last.id, gain: 4.5);
    expect(dsp.evaluateCompositeDb(20000), closeTo(4.5, 0.3));

    // Apply AutoEQ target onto separate PostEQ stack without wiping Main EQ
    dsp.setConsoleMode(EqConsoleMode.band10);
    dsp.updateBand(dsp.parametricBands[0].id, gain: 3.0);
    final xm5 = searchAutoEqCatalog('sony xm5').first;
    await dsp.applyToCorrectionLayer(xm5.displayName, xm5.toDspConfig());
    expect(dsp.postEqEnabled, isTrue);
    expect(dsp.postEqName, equals('Sony WH-1000XM5'));
    expect(dsp.postEqBands.isNotEmpty, isTrue);
    expect(dsp.parametricBands[0].gain, closeTo(3.0, 0.01));
    expect(dsp.computePostEqGains().length, equals(DspController.preEqBandCount));

    // Volume-reactive ISO 226 Equal-Loudness Contour
    dsp.setEqualLoudness(enabled: true, strength: 1.0, refRatio: 0.8);
    dsp.musicVolumeRatio = 0.25;
    expect(dsp.evaluateEqualLoudnessDb(40), greaterThan(3.0));
    expect(dsp.evaluateEqualLoudnessDb(12000), greaterThan(1.0));
    expect(dsp.evaluateEqualLoudnessDb(1000).abs(), lessThan(0.5));
    dsp.musicVolumeRatio = 0.90;
    expect(dsp.evaluateEqualLoudnessDb(40), equals(0.0));

    // Virtualizer state & range clamping
    dsp.setVirtualizer(enabled: true, strengthPct: 68.0);
    expect(dsp.virtualizerEnabled, isTrue);
    expect(dsp.virtualizerStrengthPct, equals(68.0));

    // L/R Audiogram calibration
    await dsp.applyAudiogramCalibration(
      const [0.0, 0.0, 0.0, 2.0, 4.0, 6.0, 3.0],
      const [0.0, 0.0, 0.0, -1.0, 0.0, 1.0, 0.0],
    );
    expect(dsp.channelSplitMode, isTrue);
    expect(
      dsp.evaluateCompositeDb(8000, useRightChannel: false),
      greaterThan(dsp.evaluateCompositeDb(8000, useRightChannel: true)),
    );
  });

  test('Per-Band MBC crossovers, App-Aware switching, 25-step Undo/Redo & Full Studio Backup', () async {
    final dsp = DspController();
    await dsp.init();

    // Per-Band MBC controls & crossover minimum guard (min 150 Hz separation)
    dsp.setMbcBand(0, enabled: true, cutoffHz: 280.0, thresholdDb: -22.0, ratio: 5.5, noiseGateDb: -60.0, expanderRatio: 2.0, postGainDb: 3.0);
    dsp.setMbcBand(1, cutoffHz: 4200.0, thresholdDb: -16.0);
    expect(dsp.mbcBands[0].thresholdDb, equals(-22.0));
    expect(dsp.mbcBands[0].noiseGateDb, equals(-60.0));
    expect(dsp.mbcBands[1].cutoffHz, equals(4200.0));
    dsp.setMbcBand(0, cutoffHz: 6000.0);
    expect(dsp.mbcBands[0].cutoffHz, lessThanOrEqualTo(4200.0 - 150.0));

    // 25-Step Undo & Redo
    dsp.setPreamp(-3.5);
    expect(dsp.canUndo, isTrue);
    await dsp.undo();
    expect(dsp.preampDb, equals(0.0));
    expect(dsp.canRedo, isTrue);
    await dsp.redo();
    expect(dsp.preampDb, equals(-3.5));

    // Bounded history at 25 steps max
    for (int i = 1; i <= 30; i++) {
      dsp.setBassTuner(enabled: true, gainDb: (i % 12).toDouble());
    }
    int undoCount = 0;
    while (dsp.canUndo && undoCount < 35) {
      await dsp.undo();
      undoCount++;
    }
    expect(undoCount, lessThanOrEqualTo(25));

    // App-aware rule priority (< Device Product)
    dsp.setAutoSwitchByRoute(false);
    dsp.setAutoSwitchByApp(true);
    dsp.setManualOverride(false);
    dsp.activeAppPackage = 'com.spotify.music';
    dsp.setAppBinding('com.spotify.music', 'Harman Target');
    await Future<void>.delayed(Duration.zero);
    expect(dsp.activePresetName, equals('Harman Target'));

    dsp.setAutoSwitchByRoute(true);
    dsp.routeProductKey = 'Galaxy Buds2 Pro';
    dsp.setDeviceBinding('Galaxy Buds2 Pro', 'Vocal & Acoustic');
    await Future<void>.delayed(Duration.zero);
    expect(dsp.activePresetName, equals('Vocal & Acoustic'));

    // Full studio backup export / restore round-trip
    dsp.setMbcBand(0, enabled: true, thresholdDb: -22.0, noiseGateDb: -60.0);
    await dsp.saveCurrentAsPreset('Studio Rig 1');
    final backupJson = dsp.exportFullStudioBackupJson();
    final restored = DspController();
    await restored.init();
    await restored.importFullStudioBackup(backupJson);
    expect(restored.savedPresets.map((p) => p.name), contains('Studio Rig 1'));
    expect(restored.mbcBands[0].thresholdDb, equals(-22.0));
    expect(restored.mbcBands[0].noiseGateDb, equals(-60.0));
    expect(restored.appBindings['com.spotify.music'], equals('Harman Target'));
  });

  test('BYOK OpenAI-compatible AI Tuner: URLs, clamping, headroom shield, secret isolation & Undo', () async {
    expect(
      normalizeChatCompletionsUrl('https://openrouter.ai/api/v1')?.toString(),
      equals('https://openrouter.ai/api/v1/chat/completions'),
    );
    expect(
      normalizeChatCompletionsUrl('https://api.groq.com/openai/v1/')?.toString(),
      equals('https://api.groq.com/openai/v1/chat/completions'),
    );
    expect(
      normalizeChatCompletionsUrl('https://generativelanguage.googleapis.com/v1beta/openai')?.toString(),
      equals('https://generativelanguage.googleapis.com/v1beta/openai/chat/completions'),
    );
    expect(
      normalizeChatCompletionsUrl('https://opencode.ai/zen/v1/chat/completions')?.toString(),
      equals('https://opencode.ai/zen/v1/chat/completions'),
    );
    expect(
      normalizeChatCompletionsUrl('http://localhost:11434/v1')?.toString(),
      equals('http://localhost:11434/v1/chat/completions'),
    );
    expect(normalizeChatCompletionsUrl('http://remote-insecure.example.com/v1'), isNull);
    expect(
      normalizeModelsUrl('https://openrouter.ai/api/v1/chat/completions')?.toString(),
      equals('https://openrouter.ai/api/v1/models'),
    );

    Uri? lastUri;
    Map<String, String>? lastHeaders;
    Map<String, dynamic>? lastPayload;
    int fakeStatus = 200;

    final triedModels = <String>[];
    final dsp = DspController(
      aiHttpExchange: ({required method, required uri, required headers, body}) async {
        lastUri = uri;
        lastHeaders = headers;
        if (method == 'GET' && uri.path.endsWith('/models')) {
          return const AiHttpResponse(
            statusCode: 200,
            body: '{"data":[{"id":"allam-2-7b"},{"id":"whisper-large-v3"},{"id":"llama-guard-3-8b"},{"id":"gemma2-9b-it"},{"id":"openai/gpt-oss-120b"},{"id":"openai/gpt-oss-20b"},{"id":"qwen/qwen3.8-27b"}]}',
          );
        }
        if (fakeStatus != 200) {
          return const AiHttpResponse(
            statusCode: 401,
            body: '{"error":{"message":"Invalid key provided"}}',
          );
        }
        lastPayload = jsonDecode(body!) as Map<String, dynamic>;
        final model = lastPayload!['model']?.toString() ?? '';
        triedModels.add(model);
        // Simulate first auto-selected model unavailable (404) so auto-fallback switches to next healthy model
        if (model == 'openrouter/free') {
          return const AiHttpResponse(
            statusCode: 404,
            body: '{"error":{"message":"Model openrouter/free unavailable right now"}}',
          );
        }
        // Simulate Groq / strict-JSON 400 rejection on first response_format attempt
        if (lastPayload!.containsKey('response_format')) {
          return const AiHttpResponse(
            statusCode: 400,
            body: '{"error":{"message":"Failed to generate JSON. Please adjust your prompt. See \'failed_generation\' for more details."}}',
          );
        }
        const llmJson = '''
<think>User asked in Hinglish for heavy deep bass with clear vocals.</think>
```json
{
  "summary": "Deep bass +10dB @ 70Hz, vocal lift +4dB @ 2kHz, safe preamp lagaya",
  "presetName": "Hinglish Bass Studio",
  "preampDb": 4.0,
  "volumeBoostDb": 19.0,
  "bassEnabled": true,
  "bassGainDb": 22.0,
  "bassCutoffHz": 72,
  "bassShape": "punch",
  "subRumbleGuard": true,
  "virtualizerEnabled": true,
  "virtualizerStrengthPct": 45,
  "equalLoudnessEnabled": true,
  "mbcEnabled": true,
  "mbcBands": [
    {"enabled": true, "cutoffHz": 4500, "thresholdDb": -20, "ratio": 4.0},
    {"enabled": true, "cutoffHz": 3200, "thresholdDb": -16, "ratio": 3.0},
    {"enabled": true, "cutoffHz": 20000, "thresholdDb": -18, "ratio": 2.5}
  ],
  "limiterEnabled": false,
  "bands": [
    {"freq": 32, "gain": 24.0, "Q": 1.4},
    {"freq": 2000, "gain": 4.5, "Q": 1.4},
    {"freq": 8000, "gain": -2.0, "Q": 1.4}
  ]
}
```''';
        return AiHttpResponse(
          statusCode: 200,
          body: jsonEncode({
            'choices': [
              {
                'message': {'role': 'assistant', 'content': llmJson},
              },
            ],
          }),
        );
      },
    );
    await dsp.init();

    // Legacy saved vault on Groq allam-2-7b heals automatically to autoSelectModel + openai/gpt-oss-120b
    final migratedGroq = AiProviderConfig.fromJson({
      'providerId': 'groq',
      'baseUrl': 'https://api.groq.com/openai/v1',
      'model': 'allam-2-7b',
      'apiKey': 'gsk_legacy',
    });
    expect(migratedGroq.autoSelectModel, isTrue);
    expect(migratedGroq.model, equals('openai/gpt-oss-120b'));

    await dsp.saveAiConfig(
      const AiProviderConfig(
        providerId: 'openrouter',
        baseUrl: 'https://openrouter.ai/api/v1',
        apiKey: 'sk-secret-test-key',
      ),
    );

    final models = await dsp.fetchAiModels();
    expect(models, isNot(contains('whisper-large-v3')));
    expect(models, isNot(contains('llama-guard-3-8b')));
    expect(models.first, equals('openai/gpt-oss-120b'));
    expect(models.last, equals('allam-2-7b'));

    // Deprecated Groq models migrate even when manually selected and persist via vault
    final groqPreset = findAiProviderPreset('groq');
    expect(groqPreset.defaultModel, equals('openai/gpt-oss-120b'));
    expect(
      groqPreset.suggestedModels,
      equals(['openai/gpt-oss-120b', 'openai/gpt-oss-20b', 'qwen/qwen3.8-27b']),
    );
    const deadGroqCases = <String, String>{
      'llama-3.3-70b-versatile': 'openai/gpt-oss-120b',
      'llama-3.1-8b-instant': 'openai/gpt-oss-20b',
      'meta-llama/llama-4-scout-17b-16e-instruct': 'openai/gpt-oss-120b',
      'qwen/qwen3-32b': 'openai/gpt-oss-120b',
      'qwen/qwen3.6-27b': 'qwen/qwen3.8-27b',
    };
    deadGroqCases.forEach((deadModel, replacement) {
      final mig = AiProviderConfig.fromJsonWithMigration({
        'providerId': 'groq',
        'baseUrl': 'https://api.groq.com/openai/v1',
        'model': deadModel,
        'apiKey': 'gsk_manual_key',
        'autoSelectModel': false,
      });
      expect(mig.migrated, isTrue);
      expect(mig.config.model, equals(replacement));
      expect(mig.config.autoSelectModel, isFalse);
      expect(mig.config.apiKey, equals('gsk_manual_key'));
      expect(mig.notice, contains(deadModel));
      expect(mig.notice, contains(replacement));
    });
    // Non-Groq custom endpoint with a matching model name is untouched
    final untouchedCustom = AiProviderConfig.fromJsonWithMigration({
      'providerId': 'custom',
      'baseUrl': 'https://selfhost.example.com/v1',
      'model': 'llama-3.3-70b-versatile',
      'apiKey': 'sk_custom',
      'autoSelectModel': false,
    });
    expect(untouchedCustom.migrated, isFalse);
    expect(untouchedCustom.config.model, equals('llama-3.3-70b-versatile'));

    // DspController._loadAiVault persists migrated manual Groq config and sets user notice
    const channel = MethodChannel('com.soundforge.eq/dsp');
    String? persistedVaultJson;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        if (call.method == 'loadAiConfigJson') {
          return jsonEncode({
            'providerId': 'groq',
            'baseUrl': 'https://api.groq.com/openai/v1',
            'model': 'llama-3.1-8b-instant',
            'apiKey': 'gsk_persist_test',
            'autoSelectModel': false,
          });
        }
        if (call.method == 'saveAiConfigJson') {
          persistedVaultJson = (call.arguments as Map)['json'] as String?;
          return null;
        }
        return null;
      },
    );
    final migratedDsp = DspController();
    await migratedDsp.init();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    expect(migratedDsp.aiConfig.model, equals('openai/gpt-oss-20b'));
    expect(migratedDsp.aiConfig.autoSelectModel, isFalse);
    expect(migratedDsp.aiConfig.apiKey, equals('gsk_persist_test'));
    expect(migratedDsp.aiMigrationNotice, contains('llama-3.1-8b-instant'));
    expect(migratedDsp.aiMigrationNotice, contains('openai/gpt-oss-20b'));
    expect(persistedVaultJson, isNotNull);
    final savedVault = jsonDecode(persistedVaultJson!) as Map<String, dynamic>;
    expect(savedVault['model'], equals('openai/gpt-oss-20b'));
    expect(savedVault['apiKey'], equals('gsk_persist_test'));
    migratedDsp.dismissAiMigrationNotice();
    expect(migratedDsp.aiMigrationNotice, isNull);

    final res = await dsp.tuneWithAiPrompt('Heavy deep bass chahiye par vocals clear rahe');
    expect(lastPayload?.containsKey('response_format'), isFalse);
    expect(lastUri?.toString(), equals('https://openrouter.ai/api/v1/chat/completions'));
    expect(lastHeaders?['Authorization'], equals('Bearer sk-secret-test-key'));
    expect(triedModels, contains('openrouter/free'));
    expect(res.usedModel, equals('google/gemini-2.0-flash-exp:free'));
    expect(dsp.aiLastUsedModel, equals('google/gemini-2.0-flash-exp:free'));
    expect(res.presetName, equals('Hinglish Bass Studio'));

    // Safety clamps & headroom shield must override unsafe LLM gains/limiter off
    expect(dsp.bassGainDb, lessThanOrEqualTo(18.0));
    expect(dsp.volumeBoostDb, lessThanOrEqualTo(15.0));
    expect(dsp.parametricBands.first.gain, lessThanOrEqualTo(18.0));
    expect(dsp.preampDb, lessThan(-5.0));
    expect(dsp.limiterEnabled, isTrue);
    expect(dsp.mbcBands[0].cutoffHz, lessThanOrEqualTo(dsp.mbcBands[1].cutoffHz - 150.0));
    expect(dsp.virtualizerEnabled, isTrue);
    expect(dsp.virtualizerStrengthPct, equals(45.0));

    // Secret key MUST NEVER leak into backups or active config exports
    final backupJson = dsp.exportFullStudioBackupJson();
    expect(backupJson, isNot(contains('sk-secret-test-key')));

    // 1-tap Undo reverts AI changes completely
    expect(dsp.canUndo, isTrue);
    await dsp.undo();
    expect(dsp.bassGainDb, equals(0.0));

    // HTTP error surfaces cleanly
    fakeStatus = 401;
    await expectLater(dsp.tuneWithAiPrompt('aur bass do'), throwsA(isA<AiTuningException>()));
    expect(dsp.aiError, contains('401'));
  });

  test('AI Chatbot full-app settings control, Q&A non-destructive turn & multi-thread long memory', () async {
    List<Map<String, dynamic>>? lastMessages;
    int turn = 0;

    final dsp = DspController(
      aiHttpExchange: ({required method, required uri, required headers, body}) async {
        final req = jsonDecode(body!) as Map<String, dynamic>;
        lastMessages = (req['messages'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        turn++;

        if (turn == 1) {
          // Turn 1: Full app settings update (12-band console, Moondrop PostEQ, AMOLED theme, saved preset)
          return AiHttpResponse(
            statusCode: 200,
            body: jsonEncode({
              'choices': [
                {
                  'message': {
                    'content': jsonEncode({
                      'reply': 'Maine console ko 12-band par set kiya, Moondrop Chu II PostEQ lagaya, AMOLED theme aur preset save kiya.',
                      'applySettings': true,
                      'presetName': 'Chu Gaming 12b',
                      'actions': {
                        'autoEqQuery': 'Moondrop Chu II',
                        'savePresetTitle': 'Chu Gaming Mix',
                        'themeMode': 'amoledDark',
                      },
                      'settings': {
                        'consoleMode': 'band12',
                        'bassEnabled': true,
                        'bassGainDb': 6.0,
                        'bassCutoffHz': 85,
                        'bands': [
                          {'freq': 25, 'gain': 4.0, 'Q': 1.4},
                          {'freq': 2800, 'gain': 3.5, 'Q': 1.4},
                        ],
                      },
                    }),
                  },
                },
              ],
            }),
          );
        }

        // Turn 2+: Pure Q&A turn without modifying EQ
        return AiHttpResponse(
          statusCode: 200,
          body: jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'reply': 'Abhi aapke app me 12-Band EQ aur Moondrop Chu II PostEQ stack active hai.',
                    'applySettings': false,
                  }),
                },
              },
            ],
          }),
        );
      },
    );
    await dsp.init();
    await dsp.saveAiConfig(
      const AiProviderConfig(
        providerId: 'groq',
        baseUrl: 'https://api.groq.com/openai/v1',
        apiKey: 'gsk_chat_test',
      ),
    );

    final r1 = await dsp.sendAiChatMessage('Moondrop Chu II ke sath 12 band + AMOLED + Chu Gaming Mix save karo');
    expect(r1.applySettings, isTrue);
    expect(dsp.consoleMode, equals(EqConsoleMode.band12));
    expect(dsp.parametricBands.length, equals(12));
    expect(dsp.postEqEnabled, isTrue);
    expect(dsp.postEqName, equals('Moondrop Chu II'));
    expect(dsp.themeMode, equals(StudioThemeMode.amoledDark));
    expect(dsp.savedPresets.map((p) => p.name), contains('Chu Gaming Mix'));

    // Conversational Q&A turn must NOT overwrite preset/bass
    final r2 = await dsp.sendAiChatMessage('Abhi konsa PostEQ aur console chal raha hai?');
    expect(r2.applySettings, isFalse);
    expect(dsp.bassGainDb, equals(6.0));
    expect(lastMessages!.any((m) => m['role'] == 'assistant' && m['content'].toString().contains('12-band')), isTrue);

    // Long chat memory (>16 messages triggers digest system message) & separate threads
    for (int i = 0; i < 8; i++) {
      await dsp.sendAiChatMessage('Follow up question #$i');
    }
    expect(dsp.aiMessages.length, equals(20));
    expect(lastMessages!.any((m) => m['role'] == 'system' && m['content'].toString().contains('Earlier chat memory digest')), isTrue);

    final firstChatId = dsp.activeAiChatId;
    dsp.createNewAiChat();
    expect(dsp.aiMessages, isEmpty);
    expect(dsp.aiSessions.length, equals(2));

    dsp.selectAiChatSession(firstChatId);
    expect(dsp.aiMessages.length, equals(20));
    dsp.deleteAiChatSession(firstChatId);
    expect(dsp.aiSessions.length, equals(1));
  });

  testWidgets('Dedicated AI Chatbot screen supports BYOK setup, multi-turn chat, history drawer & undo', (WidgetTester tester) async {
    int calls = 0;
    List<String> userTurnsSeen = [];

    final mockDsp = DspController(
      aiHttpExchange: ({required method, required uri, required headers, body}) async {
        calls++;
        final req = jsonDecode(body!) as Map<String, dynamic>;
        final msgs = (req['messages'] as List).whereType<Map>().toList();
        userTurnsSeen = msgs.where((m) => m['role'] == 'user').map((m) => m['content'].toString()).toList();
        return AiHttpResponse(
          statusCode: 200,
          body: jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'reply': calls == 1
                        ? '**Bass:** Punchy bass +8dB aur crystal vocals set kar diye.'
                        : 'Context yaad rakhte hue thoda aur warmth + treble soften kar diya.',
                    'applySettings': true,
                    'presetName': calls == 1 ? 'Hinglish Vibe' : 'Refined Warm Vibe',
                    'settings': {
                      'bassEnabled': true,
                      'bassGainDb': calls == 1 ? 8.0 : 9.5,
                      'bassCutoffHz': 80,
                      'preampDb': -5.0,
                      'limiterEnabled': true,
                      'limiterThresholdDb': -1.5,
                      'bands': [
                        {'freq': 32, 'gain': 4.0, 'Q': 1.4},
                        {'freq': 2000, 'gain': 3.5, 'Q': 1.4},
                      ],
                    },
                  }),
                },
              },
            ],
          }),
        );
      },
    );

    await tester.pumpWidget(SoundForgeApp(dsp: mockDsp, showStartupSupportDialog: false));
    await tester.pump();

    expect(find.text('AI Chat'), findsOneWidget);
    await tester.tap(find.text('AI Chat'));
    await tester.pumpAndSettle();

    expect(find.text('AI Engineer'), findsOneWidget);
    expect(find.text('Groq'), findsOneWidget);

    await tester.tap(find.text('Groq'));
    await tester.pumpAndSettle();
    expect(find.text('Auto-Model ON — working model khud adjust hoga'), findsOneWidget);

    final keyFinder = find.widgetWithText(TextField, 'Your API Key (Encrypted on Phone)');
    await tester.ensureVisible(keyFinder);
    await tester.enterText(keyFinder, 'gsk_test_12345');
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save Key'));
    await tester.tap(find.text('Save Key'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Heavy Bass + Clear Vocals'));
    await tester.tap(find.text('Heavy Bass + Clear Vocals'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();

    expect(mockDsp.bassGainDb, equals(8.0));
    expect(find.text('Applied: Hinglish Vibe'), findsOneWidget);
    expect(find.textContaining('**Bass:**'), findsNothing);

    // Multi-turn follow-up remembers first turn
    final composerFinder = find.byType(TextField).last;
    await tester.enterText(composerFinder, 'Thoda aur bass badhao');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();

    expect(calls, equals(2));
    expect(userTurnsSeen.length, equals(2));
    expect(mockDsp.bassGainDb, equals(9.5));
    expect(find.text('Applied: Refined Warm Vibe'), findsOneWidget);

    // Open Chat History Drawer & test New Chat
    await tester.tap(find.byIcon(Icons.history_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Chat History (1)'), findsOneWidget);
    expect(find.text('Clear All Chat History'), findsOneWidget);
    await tester.tap(find.text('New Chat'));
    await tester.pumpAndSettle();
    expect(mockDsp.aiMessages, isEmpty);

    // Undo from AppBar reverts to previous step
    await tester.tap(find.byIcon(Icons.undo_rounded));
    await tester.pumpAndSettle();
    expect(mockDsp.bassGainDb, equals(8.0));

    mockDsp.dispose();
  });

  test('AI filter-type normalization preserves all 7 native filter IDs, aliases & rejects invalid/unsupported types', () async {
    // 1. Direct canonical + case/separator/alias normalization
    expect(normalizeAiFilterType('peaking'), equals('peaking'));
    expect(normalizeAiFilterType('BELL'), equals('peaking'));
    expect(normalizeAiFilterType('lowShelf'), equals('lowshelf'));
    expect(normalizeAiFilterType('low_shelf'), equals('lowshelf'));
    expect(normalizeAiFilterType('LOW-SHELF'), equals('lowshelf'));
    expect(normalizeAiFilterType('lsc'), equals('lowshelf'));
    expect(normalizeAiFilterType('highShelf'), equals('highshelf'));
    expect(normalizeAiFilterType('high_shelf'), equals('highshelf'));
    expect(normalizeAiFilterType('HSC'), equals('highshelf'));
    expect(normalizeAiFilterType('highpass'), equals('highpass'));
    expect(normalizeAiFilterType('HPF'), equals('highpass'));
    expect(normalizeAiFilterType('low_cut'), equals('highpass'));
    expect(normalizeAiFilterType('lowPass'), equals('lowpass'));
    expect(normalizeAiFilterType('LPF'), equals('lowpass'));
    expect(normalizeAiFilterType('high-cut'), equals('lowpass'));
    expect(normalizeAiFilterType('bandPass'), equals('bandpass'));
    expect(normalizeAiFilterType('BPF'), equals('bandpass'));
    expect(normalizeAiFilterType('notch'), equals('notch'));
    expect(normalizeAiFilterType('bandstop'), equals('notch'));

    // Unsupported Web-only/invalid identifiers fall back safely to peaking on Android
    expect(normalizeAiFilterType('allpass'), equals('peaking'));
    expect(normalizeAiFilterType('magic_filter'), equals('peaking'));
    expect(normalizeAiFilterType(true), equals('peaking'));
    expect(normalizeAiFilterType(null), equals('peaking'));
    expect(normalizeAiFilterType(42), equals('peaking'));

    final dsp = DspController();
    await dsp.init();

    // 2. Custom console preserves all 7 canonical types & zeros gainless filter gains
    final customCtx = <String, dynamic>{'consoleMode': 'band10', 'preampDb': 0.0, 'limiterEnabled': true};
    final customRes = sanitizeAiTuningResponse({
      'presetName': 'Full Filter Palette',
      'settings': {
        'consoleMode': 'custom',
        'bands': [
          {'freq': 30, 'gain': 8.0, 'Q': 0.71, 'type': 'HPF'},
          {'freq': 85, 'gain': 5.5, 'Q': 0.71, 'type': 'lowShelf'},
          {'freq': 500, 'gain': -2.0, 'Q': 1.2, 'type': 'bell'},
          {'freq': 1500, 'gain': 4.0, 'Q': 2.0, 'type': 'band_pass'},
          {'freq': 3500, 'gain': 6.0, 'Q': 6.0, 'type': 'Notch'},
          {'freq': 9000, 'gain': 3.5, 'Q': 0.8, 'type': 'high_shelf'},
          {'freq': 17000, 'gain': 4.0, 'Q': 0.7, 'type': 'LPF'},
          {'freq': 19000, 'gain': 1.0, 'Q': 1.0, 'type': 'allpass'}, // unsupported on Android -> peaking
        ],
      },
    }, customCtx);

    final customBands = (customRes.sanitizedConfigPatch['bands'] as List).cast<Map<String, dynamic>>();
    expect(
      customBands.map((b) => b['type']).toList(),
      equals(['highpass', 'lowshelf', 'peaking', 'bandpass', 'notch', 'highshelf', 'lowpass', 'peaking']),
    );
    expect(customBands[0]['gain'], equals(0.0)); // highpass gain zeroed
    expect(customBands[1]['gain'], equals(5.5)); // lowshelf gain kept
    expect(customBands[3]['gain'], equals(0.0)); // bandpass gain zeroed
    expect(customBands[4]['gain'], equals(0.0)); // notch gain zeroed
    expect(customBands[5]['gain'], equals(3.5)); // highshelf gain kept
    expect(customBands[6]['gain'], equals(0.0)); // lowpass gain zeroed

    await dsp.applyConfigMap(customRes.sanitizedConfigPatch, preserveRoutingPrefs: true);
    expect(dsp.parametricBands.map((b) => b.type).toList(), equals(['highpass', 'lowshelf', 'peaking', 'bandpass', 'notch', 'highshelf', 'lowpass', 'peaking']));
    final synthesized = dsp.computePreEqGains();
    expect(synthesized.length, equals(DspController.preEqBandCount));
    // Verify highpass attenuates lowest 24-band DynamicsProcessing bin cleanly
    expect(synthesized.first, lessThan(-2.0));

    // 3. Fixed-band console preserves normalized filter types cleanly
    final fixedRes = sanitizeAiTuningResponse({
      'settings': {
        'consoleMode': 'band10',
        'bands': [
          {'freq': 32, 'gain': 5.0, 'Q': 0.75, 'type': 'low_shelf'},
          {'freq': 16000, 'gain': 3.0, 'Q': 0.8, 'type': 'highShelf'},
        ],
      },
    }, {'consoleMode': 'band10', 'preampDb': 0.0, 'limiterEnabled': true});
    final fixedBands = (fixedRes.sanitizedConfigPatch['bands'] as List).cast<Map<String, dynamic>>();
    expect(fixedBands[0]['type'], equals('lowshelf'));
    expect(fixedBands[0]['gain'], equals(5.0));
    expect(fixedBands[9]['type'], equals('highshelf'));
    expect(fixedBands[9]['gain'], equals(3.0));
    // Adjacent 64Hz & 8kHz must stay 0.0 (no multi-band smearing)
    expect(fixedBands[1]['gain'], equals(0.0));
    expect(fixedBands[8]['gain'], equals(0.0));
  });

  test('AI parameter validation, partial refinement preservation, headroom shield & atomic Undo/Redo', () async {
    final dsp = DspController();
    await dsp.init();

    // Seed an existing 10-band setting with bass & boost
    dsp.updateBand(dsp.parametricBands[1].id, gain: 6.0); // 64 Hz = +6.0 dB
    dsp.setBassTuner(enabled: true, gainDb: 4.0, cutoffHz: 85.0);

    // 1. All-invalid frequencies / malformed objects in bands must NOT wipe existing EQ
    final allBad = sanitizeAiTuningResponse({
      'settings': {
        'bands': [
          null,
          'corrupt',
          {'freq': -50, 'gain': 5},
          {'freq': 0, 'gain': 5},
          {'freq': double.nan, 'gain': 5},
          {'freq': double.infinity, 'gain': 5},
          {'freq': true, 'gain': 5},
          {'freq': 999999, 'gain': 5},
        ],
      },
    }, {
      'consoleMode': 'band10',
      'currentFreqs': dsp.parametricBands.map((b) => b.freq).toList(),
      'currentBands': dsp.parametricBands.map((b) => b.toJson()).toList(),
      'preEqEnabled': true,
      'preampDb': 0.0,
      'bassEnabled': true,
      'bassGainDb': 4.0,
      'limiterEnabled': true,
    });
    expect(allBad.sanitizedConfigPatch.containsKey('bands'), isFalse);

    // 2. Partial refinement (only updating 4000 Hz) preserves untouched 64 Hz (+6.0 dB), bass, and avoids smearing
    final partial = sanitizeAiTuningResponse({
      'settings': {
        'bands': [
          {'freq': 4000, 'gain': -3.5, 'Q': 2.0, 'type': 'peaking', 'enabled': true},
        ],
      },
    }, {
      'consoleMode': 'band10',
      'currentFreqs': dsp.parametricBands.map((b) => b.freq).toList(),
      'currentBands': dsp.parametricBands.map((b) => b.toJson()).toList(),
      'preEqEnabled': true,
      'preampDb': 0.0,
      'bassEnabled': true,
      'bassGainDb': 4.0,
      'limiterEnabled': true,
    });
    final partialBands = (partial.sanitizedConfigPatch['bands'] as List).cast<Map<String, dynamic>>();
    expect(partialBands[1]['gain'], equals(6.0)); // 64 Hz preserved
    expect(partialBands[7]['gain'], equals(-3.5)); // 4000 Hz updated
    expect(partialBands[6]['gain'], equals(0.0)); // 2000 Hz untouched
    expect(partialBands[8]['gain'], equals(0.0)); // 8000 Hz untouched
    expect(partial.sanitizedConfigPatch.containsKey('bassGainDb'), isFalse); // Bass not wiped

    // 3. NaN/Inf/bool values safely clamped or fallback without crashing
    final badScalars = sanitizeAiTuningResponse({
      'settings': {
        'consoleMode': 'custom',
        'bassGainDb': true,
        'bassCutoffHz': double.nan,
        'preampDb': double.infinity,
        'volumeBoostDb': 50.0,
        'bands': [
          {'freq': 120, 'gain': double.nan, 'Q': 0.01, 'type': 'lowShelf'},
          {'freq': 3000, 'gain': 35.0, 'Q': 99.0, 'type': 'peaking'},
        ],
      },
    }, {'consoleMode': 'band10', 'preampDb': -2.0, 'limiterEnabled': false});
    final sanitizedBands = (badScalars.sanitizedConfigPatch['bands'] as List).cast<Map<String, dynamic>>();
    expect(sanitizedBands[0]['gain'], equals(0.0));
    expect(sanitizedBands[0]['Q'], equals(0.35));
    expect(sanitizedBands[0]['type'], equals('lowshelf'));
    expect(sanitizedBands[1]['gain'], equals(18.0));
    expect(sanitizedBands[1]['Q'], equals(12.0));
    expect(badScalars.sanitizedConfigPatch['volumeBoostDb'], equals(15.0));
    expect(badScalars.sanitizedConfigPatch['limiterEnabled'], isTrue);
    expect((badScalars.sanitizedConfigPatch['preamp'] as double), lessThan(-10.0));

    // 4. Atomic multi-module AI chat turn -> single-step Undo reverts ENTIRE AI state -> Redo restores ENTIRE AI state
    final atomicDsp = DspController(
      aiHttpExchange: ({required method, required uri, required headers, body}) async => AiHttpResponse(
        statusCode: 200,
        body: jsonEncode({
          'choices': [
            {
              'message': {
                'content': jsonEncode({
                  'reply': 'Applied 12-band + Moondrop PostEQ + Bass + Limiter cleanly.',
                  'applySettings': true,
                  'presetName': 'Atomic Studio Rig',
                  'actions': {'autoEqQuery': 'Moondrop Chu II'},
                  'settings': {
                    'consoleMode': 'band12',
                    'bassEnabled': true,
                    'bassGainDb': 7.5,
                    'bassCutoffHz': 85,
                    'bands': [
                      {'freq': 25, 'gain': 4.5, 'Q': 0.75, 'type': 'lowShelf'},
                      {'freq': 10000, 'gain': 2.5, 'Q': 0.8, 'type': 'high_shelf'},
                    ],
                  },
                }),
              },
            },
          ],
        }),
      ),
    );
    await atomicDsp.init();
    await atomicDsp.saveAiConfig(
      const AiProviderConfig(providerId: 'groq', baseUrl: 'https://api.groq.com/openai/v1', apiKey: 'gsk_atomic'),
    );
    final beforeAiJson = jsonEncode(atomicDsp.exportCoreDspSnapshot());

    await atomicDsp.sendAiChatMessage('Give me 12-band + Moondrop Chu II + punchy bass');
    expect(atomicDsp.consoleMode, equals(EqConsoleMode.band12));
    expect(atomicDsp.postEqEnabled, isTrue);
    expect(atomicDsp.bassGainDb, equals(7.5));
    expect(atomicDsp.parametricBands.first.type, equals('lowshelf'));
    final afterAiJson = jsonEncode(atomicDsp.exportCoreDspSnapshot());

    // Single Undo reverts ALL changes (consoleMode, PostEQ, bass, preamp) in one step
    await atomicDsp.undo();
    expect(jsonEncode(atomicDsp.exportCoreDspSnapshot()), equals(beforeAiJson));
    expect(atomicDsp.canUndo, isFalse);

    // Single Redo restores ALL AI-generated changes cleanly
    await atomicDsp.redo();
    expect(jsonEncode(atomicDsp.exportCoreDspSnapshot()), equals(afterAiJson));
    atomicDsp.dispose();
  });

  testWidgets('Native engine failure never reports active DSP status in header bar', (WidgetTester tester) async {
    final dsp = DspController();
    await tester.pumpWidget(SoundForgeApp(dsp: dsp, showStartupSupportDialog: false));
    await tester.pump();

    dsp.serviceRunning = true;
    dsp.hasDynamicsProcessing = false;
    dsp.hasEqualizer = false;
    dsp.lastError = 'No native DynamicsProcessing or Equalizer DSP effect available on this device.';
    dsp.activeSessions = [];
    dsp.setPreamp(-1.0);
    await tester.pump(const Duration(seconds: 1));

    expect(dsp.hasAnyNativeEffect, isFalse);
    expect(dsp.engineInitFailed, isTrue);
    expect(find.textContaining('ENGINE ERROR'), findsOneWidget);
    expect(find.text('ERR'), findsOneWidget);
    expect(find.text('ON'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    dsp.dispose();
  });

  testWidgets('31-Band EQ pill navigation shows only Bass, Mids, or Highs bands exclusively', (WidgetTester tester) async {
    final dsp = DspController();
    await tester.pumpWidget(SoundForgeApp(dsp: dsp, showStartupSupportDialog: false));
    await tester.pump();

    // Switch to 31-Band console
    await tester.tap(find.text('31-Band'));
    await tester.pumpAndSettle();

    // Three primary frequency pills render with their frequency ranges
    expect(find.text('Bass • 20–200 Hz (11 bands)'), findsOneWidget);
    expect(find.text('Mids'), findsOneWidget);
    expect(find.text('Highs'), findsOneWidget);

    // Bass bands are visible (including ISO 31.5 Hz); Mids & Highs bands stay hidden
    expect(find.bySemanticsLabel('20 Hz EQ Band'), findsOneWidget);
    expect(find.bySemanticsLabel('31.5 Hz EQ Band'), findsOneWidget);
    expect(find.bySemanticsLabel('200 Hz EQ Band'), findsOneWidget);
    expect(find.bySemanticsLabel('250 Hz EQ Band'), findsNothing);
    expect(find.bySemanticsLabel('1k Hz EQ Band'), findsNothing);
    expect(find.bySemanticsLabel('20k Hz EQ Band'), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'Hz EQ Band')), findsNWidgets(11));

    // Switch to Mids pill -> only 10 mid bands visible
    await tester.tap(find.text('Mids'));
    await tester.pumpAndSettle();
    expect(find.text('Mids • 250–2k Hz (10 bands)'), findsOneWidget);
    expect(find.bySemanticsLabel('250 Hz EQ Band'), findsOneWidget);
    expect(find.bySemanticsLabel('1.25k Hz EQ Band'), findsOneWidget);
    expect(find.bySemanticsLabel('2k Hz EQ Band'), findsOneWidget);
    expect(find.bySemanticsLabel('31.5 Hz EQ Band'), findsNothing);
    expect(find.bySemanticsLabel('2.5k Hz EQ Band'), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'Hz EQ Band')), findsNWidgets(10));

    // Switch to Highs pill -> only 10 high bands visible
    await tester.tap(find.text('Highs'));
    await tester.pumpAndSettle();
    expect(find.text('Highs • 2.5–20k Hz (10 bands)'), findsOneWidget);
    expect(find.bySemanticsLabel('2.5k Hz EQ Band'), findsOneWidget);
    expect(find.bySemanticsLabel('3.15k Hz EQ Band'), findsOneWidget);
    expect(find.bySemanticsLabel('12.5k Hz EQ Band'), findsOneWidget);
    expect(find.bySemanticsLabel('20k Hz EQ Band'), findsOneWidget);
    expect(find.bySemanticsLabel('250 Hz EQ Band'), findsNothing);
    expect(find.bySemanticsLabel('200 Hz EQ Band'), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'Hz EQ Band')), findsNWidgets(10));

    // Verify ISO frequency grouping covers all 31 bands with zero overlap/gaps
    final bassCount = DspController.freqs31.where(EqBandGroup.bass.containsFreq).length;
    final midsCount = DspController.freqs31.where(EqBandGroup.mids.containsFreq).length;
    final highsCount = DspController.freqs31.where(EqBandGroup.highs.containsFreq).length;
    expect(bassCount, equals(11));
    expect(midsCount, equals(10));
    expect(highsCount, equals(10));
    expect(bassCount + midsCount + highsCount, equals(31));

    // Narrow mobile screen (320px wide) layout check across all 5 tabs & Quick Settings sheet
    await tester.binding.setSurfaceSize(const Size(320, 640));
    await tester.pumpAndSettle();
    expect(find.text('Highs • 2.5–20k Hz (10 bands)'), findsOneWidget);

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bass'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dynamics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Routes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Presets'));
    await tester.pumpAndSettle();

    // Quick settings bottom sheet opens cleanly from header menu button
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Studio Quick Settings'), findsOneWidget);
    expect(find.text('System Audio / Dolby EQ'), findsOneWidget);
    expect(find.text('About & License'), findsOneWidget);

    await tester.binding.setSurfaceSize(null);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    dsp.dispose();
  });
}
