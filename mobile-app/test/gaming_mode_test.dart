// SoundForge EQ — Gaming Mode Unit & Widget Tests
// Copyright © 2026 Tausifonly001 — All Rights Reserved.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soundforge_mobile/dsp_engine.dart';
import 'package:soundforge_mobile/gaming_mode.dart';
import 'package:soundforge_mobile/gaming_mode_screen.dart';
import 'package:soundforge_mobile/main.dart';
import 'package:soundforge_mobile/studio_theme.dart';

void main() {
  test('GamingModeConfig clamps frame duration and round-trips serialization', () {
    final cfg = GamingModeConfig(
      active: true,
      profile: GamingModeProfile.lowLatencyDsp,
      preferredFrameMs: 1.5, // clamped to 5.0
      keepEqEnabled: true,
      keepLimiterEnabled: true,
      bypassPostEq: true,
      bypassMbc: true,
      bypassVirtualizer: true,
      pauseVisualizer: false,
    );
    final map = cfg.toMap();
    expect(map['gamingPreferredFrameMs'], equals(5.0));

    final restored = GamingModeConfig.fromMap({
      ...map,
      'gamingPreferredFrameMs': 99.0, // clamped to 20.0
    });
    expect(restored.active, isTrue);
    expect(restored.profile, equals(GamingModeProfile.lowLatencyDsp));
    expect(restored.preferredFrameMs, equals(20.0));
    expect(restored.pauseVisualizer, isFalse);

    final direct = GamingModeConfig.fromMap({'gamingModeProfile': 'direct_passthrough'});
    expect(direct.profile, equals(GamingModeProfile.directPassthrough));
  });

  test('BluetoothCapabilityReport parses A2DP, LE Audio GMAP, SCO and bottlenecks honestly', () {
    final btA2dp = BluetoothCapabilityReport.fromMap({
      'apiLevel': 35,
      'manufacturer': 'Xiaomi',
      'model': '2412DPC0AI',
      'deviceRouteLabel': 'Bluetooth Audio (Budget Buds)',
      'transportType': 'bt_a2dp',
      'deviceTypeLabel': 'Bluetooth A2DP (Classic)',
      'isBluetoothRoute': true,
      'isLeAudioRoute': false,
      'hasLowLatencyFeature': true,
      'nativeSampleRateHz': 48000,
      'nativeFramesPerBuffer': 192,
      'nativeBurstMs': 4.0,
      'phoneLeAudioSupport': 'supported',
      'hasA2dpUuid': true,
      'hasTmapUuid': false,
      'hasGmapUuid': false,
      'lowLatencyCapabilityTier': 'bt_a2dp_standard',
      'advertisedProfiles': ['A2DP (0x110B)', 'HFP/HSP Voice'],
      'bottlenecks': [
        {
          'id': 'bt_a2dp_transport',
          'severity': 'high',
          'title': 'Classic Bluetooth A2DP transport delay',
          'detail': 'Wireless packet delay.',
          'action': 'open_bt_settings',
        },
      ],
    });
    expect(btA2dp.isBluetoothRoute, isTrue);
    expect(btA2dp.isLeAudioRoute, isFalse);
    expect(btA2dp.capabilityTierLabel, equals('Classic Bluetooth A2DP'));
    expect(btA2dp.bottlenecks.length, equals(1));
    expect(btA2dp.bottlenecks.first.action, equals('open_bt_settings'));

    final leaGmap = BluetoothCapabilityReport.fromMap({
      'transportType': 'bt_le_audio',
      'isBluetoothRoute': true,
      'isLeAudioRoute': true,
      'hasGmapUuid': true,
      'lowLatencyCapabilityTier': 'bt_le_gmap_capable',
    });
    expect(leaGmap.capabilityTierLabel, equals('LE Audio + GMAP Gaming'));
  });

  test('LatencyDeltaSummary enforces noise margin, route match & rejects invalid results', () {
    const basePipe = LatencyMeasurement(
      valid: true,
      method: 'pipeline_timestamp',
      medianMs: 32.0,
      dspFrameDurationMs: 20.0,
      routeLabel: 'Bluetooth Audio (Buds)',
    );
    const optPipe = LatencyMeasurement(
      valid: true,
      method: 'pipeline_timestamp',
      medianMs: 16.0,
      dspFrameDurationMs: 10.0,
      routeLabel: 'Bluetooth Audio (Buds)',
    );
    final diff = LatencyDeltaSummary.compare(basePipe, optPipe);
    expect(diff, isNotNull);
    expect(diff!.improved, isTrue);
    expect(diff.deltaMs, closeTo(-26.0, 0.01));

    // Noise margin guard on acoustic loopback (±8 ms)
    const baseAc = LatencyMeasurement(
      valid: true,
      method: 'acoustic_loopback',
      medianMs: 195.0,
      routeLabel: 'Bluetooth Audio (Buds)',
    );
    const noisyAc = LatencyMeasurement(
      valid: true,
      method: 'acoustic_loopback',
      medianMs: 190.0,
      routeLabel: 'Bluetooth Audio (Buds)',
    );
    final noisyDiff = LatencyDeltaSummary.compare(baseAc, noisyAc);
    expect(noisyDiff!.withinNoiseMargin, isTrue);
    expect(noisyDiff.improved, isFalse);

    // Mismatched routes must not claim improvement
    const wiredAc = LatencyMeasurement(
      valid: true,
      method: 'acoustic_loopback',
      medianMs: 42.0,
      routeLabel: 'Wired Headset',
    );
    final mismatchDiff = LatencyDeltaSummary.compare(baseAc, wiredAc);
    expect(mismatchDiff!.routeMismatch, isTrue);

    // Mismatched methods or invalid readings return null
    expect(LatencyDeltaSummary.compare(basePipe, baseAc), isNull);
    expect(
      LatencyDeltaSummary.compare(
        const LatencyMeasurement(valid: false, method: 'pipeline_timestamp'),
        optPipe,
      ),
      isNull,
    );
  });

  test('buildOptimizationChecklist reflects live mode & hardware support truthfully', () {
    const report = BluetoothCapabilityReport(
      hasLowLatencyFeature: true,
      nativeSampleRateHz: 48000,
      nativeFramesPerBuffer: 192,
      nativeBurstMs: 4.0,
      activeDpVariant: 'time_resolution',
      activeDpFrameDurationMs: 10.0,
      activeDpStagesSummary: 'PreEQ+Lim',
      phoneLeAudioSupport: 'supported',
      isBluetoothRoute: true,
      isLeAudioRoute: false,
      hasLeAudioProfile: false,
    );

    final lowLatItems = buildOptimizationChecklist(
      config: const GamingModeConfig(
        active: true,
        profile: GamingModeProfile.lowLatencyDsp,
        preferredFrameMs: 10.0,
      ),
      report: report,
      serviceRunning: true,
      hasDynamicsProcessing: true,
    );
    expect(lowLatItems.firstWhere((i) => i.title.contains('Time-Resolution')).status, equals('active'));
    expect(lowLatItems.firstWhere((i) => i.title.contains('Frame Block')).status, equals('active'));
    expect(lowLatItems.firstWhere((i) => i.title.contains('Codec Override')).status, equals('unavailable'));

    final directItems = buildOptimizationChecklist(
      config: const GamingModeConfig(
        active: true,
        profile: GamingModeProfile.directPassthrough,
      ),
      report: report,
      serviceRunning: true,
      hasDynamicsProcessing: true,
    );
    expect(directItems.firstWhere((i) => i.title.contains('Zero-DSP')).status, equals('active'));

    final legacyItems = buildOptimizationChecklist(
      config: const GamingModeConfig(active: true),
      report: report,
      serviceRunning: true,
      hasDynamicsProcessing: false,
    );
    expect(legacyItems.firstWhere((i) => i.title.contains('Time-Resolution')).status, equals('unavailable'));
  });

  test('DspController Gaming Mode pauses heavy stages and restores studio settings on disable', () async {
    const channel = MethodChannel('com.soundforge.eq/dsp');
    final recordedCalls = <String>[];
    bool mockGamingActive = false;
    String mockGamingProfile = 'low_latency_dsp';
    double mockPreferredFrameMs = 10.0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        recordedCalls.add(call.method);
        if (call.method == 'setGamingMode') {
          final args = Map<String, dynamic>.from(call.arguments as Map);
          mockGamingActive = args['gamingModeActive'] == true;
          mockGamingProfile = args['gamingModeProfile']?.toString() ?? 'low_latency_dsp';
          mockPreferredFrameMs = (args['gamingPreferredFrameMs'] as num?)?.toDouble() ?? 10.0;
          return {
            ...args,
            'serviceRunning': true,
            'activeDpVariant': mockGamingActive
                ? (mockGamingProfile == 'direct_passthrough' ? 'detached' : 'time_resolution')
                : 'freq_resolution',
            'activeDpFrameDurationMs': mockGamingActive
                ? (mockGamingProfile == 'direct_passthrough' ? 0.0 : mockPreferredFrameMs)
                : 20.0,
            'dspDetachedForGaming': mockGamingActive && mockGamingProfile == 'direct_passthrough',
          };
        }
        if (call.method == 'getGamingDiagnostics') {
          return {
            'transportType': 'bt_a2dp',
            'isBluetoothRoute': true,
            'deviceTypeLabel': 'Bluetooth A2DP (Classic)',
            'deviceRouteLabel': 'Bluetooth Audio (Test Buds)',
            'hasLowLatencyFeature': true,
            'nativeSampleRateHz': 48000,
            'nativeFramesPerBuffer': 192,
            'nativeBurstMs': 4.0,
            'gamingModeActive': mockGamingActive,
            'gamingModeProfile': mockGamingProfile,
            'gamingPreferredFrameMs': mockPreferredFrameMs,
          };
        }
        if (call.method == 'runPipelineLatencyTest') {
          return {
            'valid': true,
            'method': 'pipeline_timestamp',
            'medianMs': 14.5,
            'dspFrameDurationMs': 10.0,
            'sampleCount': 22,
            'confidence': 'high',
            'performanceMode': 'LOW_LATENCY',
            'routeLabel': 'Bluetooth Audio (Test Buds)',
            'includesBluetoothRadio': false,
          };
        }
        return null;
      },
    );

    final dsp = DspController();
    dsp.mbcEnabled = true;
    dsp.postEqEnabled = true;
    dsp.virtualizerEnabled = true;
    dsp.fftEnabled = true;
    dsp.limiterEnabled = true;
    dsp.preEqEnabled = true;

    await dsp.setGamingMode(active: true, profile: GamingModeProfile.lowLatencyDsp, preferredFrameMs: 10.0);
    expect(dsp.gamingConfig.active, isTrue);
    expect(dsp.mbcEnabled, isFalse);
    expect(dsp.postEqEnabled, isFalse);
    expect(dsp.virtualizerEnabled, isFalse);
    expect(dsp.fftEnabled, isFalse);
    expect(dsp.preEqEnabled, isTrue);
    expect(dsp.limiterEnabled, isTrue);
    expect(dsp.gamingReport.activeDpVariant, equals('time_resolution'));

    final pipe = await dsp.runPipelineLatencyTest(saveAsBaseline: false);
    expect(pipe?.valid, isTrue);
    expect(dsp.pipelineOptimized?.effectiveTotalPipelineMs, closeTo(24.5, 0.01));

    // Persist & restore round-trip
    final exported = dsp.exportConfigMap();
    final restored = DspController();
    await restored.applyConfigMap(exported, preserveRoutingPrefs: false);
    expect(restored.gamingConfig.active, isTrue);
    expect(restored.pipelineOptimized?.medianMs, closeTo(14.5, 0.01));

    // Disable restores exact prior studio stage flags
    await dsp.setGamingMode(active: false);
    expect(dsp.gamingConfig.active, isFalse);
    expect(dsp.mbcEnabled, isTrue);
    expect(dsp.postEqEnabled, isTrue);
    expect(dsp.virtualizerEnabled, isTrue);
    expect(dsp.fftEnabled, isTrue);
    expect(recordedCalls, contains('setGamingMode'));

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    dsp.dispose();
    restored.dispose();
  });

  testWidgets('Header Game button opens GamingModeScreen cleanly at 320px, landscape & themes', (WidgetTester tester) async {
    const channel = MethodChannel('com.soundforge.eq/dsp');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        if (call.method == 'getGamingDiagnostics') {
          return {
            'transportType': 'bt_a2dp',
            'isBluetoothRoute': true,
            'deviceTypeLabel': 'Bluetooth A2DP (Classic)',
            'deviceRouteLabel': 'Bluetooth Audio (Budget Earbuds)',
            'hasLowLatencyFeature': true,
            'nativeSampleRateHz': 48000,
            'nativeFramesPerBuffer': 192,
            'nativeBurstMs': 4.0,
            'phoneLeAudioSupport': 'supported',
            'gamingModeActive': false,
            'gamingModeProfile': 'low_latency_dsp',
            'gamingPreferredFrameMs': 10.0,
            'bottlenecks': [
              {
                'id': 'bt_a2dp_transport',
                'severity': 'high',
                'title': 'Classic Bluetooth A2DP transport delay',
                'detail': 'Wireless codec/buffer delay.',
                'action': 'open_bt_settings',
              },
            ],
          };
        }
        return null;
      },
    );

    final dsp = DspController();
    await tester.binding.setSurfaceSize(const Size(320, 640));
    await tester.pumpWidget(SoundForgeApp(dsp: dsp, showStartupSupportDialog: false));
    await tester.pumpAndSettle();

    expect(find.text('Game'), findsOneWidget);
    await tester.tap(find.text('Game'));
    await tester.pumpAndSettle();

    expect(find.byType(GamingModeScreen), findsOneWidget);
    expect(find.text('GAMING MODE OFF'), findsOneWidget);
    expect(find.text('Direct Zero-DSP'), findsOneWidget);
    expect(find.text('Low-Latency DSP'), findsOneWidget);

    await tester.dragUntilVisible(
      find.text('Measured Latency Lab'),
      find.byType(ListView).last,
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    expect(find.text('Measured Latency Lab'), findsOneWidget);

    await tester.ensureVisible(find.text('Acoustic Loopback'));
    await tester.tap(find.text('Acoustic Loopback'));
    await tester.pumpAndSettle();
    expect(find.textContaining('End-to-end physical test'), findsOneWidget);

    // Check Daylight theme & landscape layout
    dsp.setThemeMode(StudioThemeMode.daylightStudio);
    await tester.binding.setSurfaceSize(const Size(840, 480));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Measured Latency Lab'),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Measured Latency Lab'), findsOneWidget);

    await tester.binding.setSurfaceSize(null);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    dsp.dispose();
  });
}
