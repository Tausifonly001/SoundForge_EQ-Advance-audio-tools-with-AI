// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'ai_sound_tuner.dart';
import 'autoeq_catalog.dart';
import 'gaming_mode.dart';
import 'studio_theme.dart';

const List<String> kFilterTypes = [
  'peaking',
  'lowshelf',
  'highshelf',
  'highpass',
  'lowpass',
  'bandpass',
  'notch',
];

const Set<String> kGainBearingFilterTypes = {'peaking', 'lowshelf', 'highshelf'};

/// Normalizes any AI/preset/import filter identifier variant into the canonical
/// Android DSP filter ID, defaulting safely to 'peaking' for unknown/unsupported types.
String normalizeFilterType(dynamic raw) {
  if (raw == null) return 'peaking';
  final compact = raw.toString().trim().toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  return switch (compact) {
    'peaking' || 'peak' || 'pk' || 'bell' || 'parametric' || 'eq' => 'peaking',
    'lowshelf' || 'lshelf' || 'ls' || 'lsc' || 'bassshelf' => 'lowshelf',
    'highshelf' || 'hshelf' || 'hs' || 'hsc' || 'trebleshelf' => 'highshelf',
    'highpass' || 'hp' || 'hpf' || 'lowcut' => 'highpass',
    'lowpass' || 'lp' || 'lpf' || 'highcut' => 'lowpass',
    'bandpass' || 'bp' || 'bpf' => 'bandpass',
    'notch' || 'bandstop' || 'bs' || 'bsf' || 'br' => 'notch',
    _ => 'peaking',
  };
}

const Map<String, String> kRouteCategoryLabels = {
  'speaker': 'Phone Speaker',
  'wired': 'Wired Headset',
  'bluetooth': 'Bluetooth Audio',
  'usb': 'USB Audio / DAC',
  'other': 'Other Output',
};

double safeFiniteDouble(dynamic raw, double min, double max, double fallback) {
  if (raw is! num) return fallback;
  final d = raw.toDouble();
  if (!d.isFinite) return fallback;
  return d.clamp(min, max);
}

enum EqConsoleMode {
  band7,
  band10,
  band12,
  band31,
  custom,
}

extension EqConsoleModeMeta on EqConsoleMode {
  String get key => switch (this) {
        EqConsoleMode.band7 => 'band7',
        EqConsoleMode.band10 => 'band10',
        EqConsoleMode.band12 => 'band12',
        EqConsoleMode.band31 => 'band31',
        EqConsoleMode.custom => 'custom',
      };

  String get label => switch (this) {
        EqConsoleMode.band7 => '7-Band',
        EqConsoleMode.band10 => '10-Band',
        EqConsoleMode.band12 => '12-Band',
        EqConsoleMode.band31 => '31-Band',
        EqConsoleMode.custom => 'Custom',
      };

  static EqConsoleMode fromKey(String? raw) => switch (raw) {
        'band7' => EqConsoleMode.band7,
        'band10' => EqConsoleMode.band10,
        'band12' => EqConsoleMode.band12,
        'band31' => EqConsoleMode.band31,
        'custom' => EqConsoleMode.custom,
        _ => EqConsoleMode.band10,
      };
}

class ParametricFilter {
  String id;
  double freq;
  double gain;
  double q;
  String type;
  bool enabled;

  ParametricFilter({
    required this.id,
    required double freq,
    required double gain,
    required double q,
    required this.type,
    this.enabled = true,
  })  : freq = freq.isFinite ? freq.clamp(20.0, 20000.0) : 1000.0,
        gain = gain.isFinite ? gain.clamp(-24.0, 24.0) : 0.0,
        q = q.isFinite ? q.clamp(0.1, 18.0) : 1.0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'freq': double.parse(freq.toStringAsFixed(2)),
        'gain': double.parse(gain.toStringAsFixed(2)),
        'Q': double.parse(q.toStringAsFixed(3)),
        'type': type,
        'enabled': enabled,
      };

  factory ParametricFilter.fromJson(Map<String, dynamic> json, int index) {
    final type = normalizeFilterType(json['type']);
    final rawGain = safeFiniteDouble(json['gain'], -24.0, 24.0, 0.0);
    return ParametricFilter(
      id: json['id']?.toString() ?? 'b-$index',
      freq: safeFiniteDouble(json['freq'], 20.0, 20000.0, 1000.0),
      gain: kGainBearingFilterTypes.contains(type) ? rawGain : 0.0,
      q: safeFiniteDouble(json['Q'] ?? json['q'], 0.1, 18.0, 1.0),
      type: type,
      enabled: json['enabled'] != false,
    );
  }

  ParametricFilter copy() => ParametricFilter(
        id: id,
        freq: freq,
        gain: gain,
        q: q,
        type: type,
        enabled: enabled,
      );
}

class DspPreset {
  final String name;
  final Map<String, dynamic> config;

  DspPreset({required this.name, required this.config});

  Map<String, dynamic> toJson() => {'name': name, 'config': config};

  factory DspPreset.fromJson(Map<String, dynamic> json) => DspPreset(
        name: json['name']?.toString() ?? 'Untitled',
        config: Map<String, dynamic>.from(json['config'] as Map? ?? {}),
      );
}

class SessionTelemetry {
  final int sessionId;
  final String packageName;
  final String engineType;
  final bool hasControl;
  final bool effectEnabled;
  final bool controlLost;

  SessionTelemetry({
    required this.sessionId,
    required this.packageName,
    required this.engineType,
    this.hasControl = true,
    this.effectEnabled = true,
    this.controlLost = false,
  });
}

class MbcBandSetting {
  bool enabled;
  double cutoffHz;
  double thresholdDb;
  double ratio;
  double kneeDb;
  double attackMs;
  double releaseMs;
  double noiseGateDb;
  double expanderRatio;
  double preGainDb;
  double postGainDb;

  MbcBandSetting({
    this.enabled = true,
    required double cutoffHz,
    double thresholdDb = -18.0,
    double ratio = 3.0,
    double kneeDb = 8.0,
    double attackMs = 12.0,
    double releaseMs = 200.0,
    double noiseGateDb = -90.0,
    double expanderRatio = 1.0,
    double preGainDb = 0.0,
    double postGainDb = 0.0,
  })  : cutoffHz = cutoffHz.isFinite ? cutoffHz.clamp(40.0, 20000.0) : 1000.0,
        thresholdDb = thresholdDb.isFinite ? thresholdDb.clamp(-60.0, 0.0) : -18.0,
        ratio = ratio.isFinite ? ratio.clamp(1.0, 20.0) : 3.0,
        kneeDb = kneeDb.isFinite ? kneeDb.clamp(0.0, 40.0) : 8.0,
        attackMs = attackMs.isFinite ? attackMs.clamp(1.0, 500.0) : 12.0,
        releaseMs = releaseMs.isFinite ? releaseMs.clamp(20.0, 1000.0) : 200.0,
        noiseGateDb = noiseGateDb.isFinite ? noiseGateDb.clamp(-90.0, -10.0) : -90.0,
        expanderRatio = expanderRatio.isFinite ? expanderRatio.clamp(1.0, 4.0) : 1.0,
        preGainDb = preGainDb.isFinite ? preGainDb.clamp(-24.0, 24.0) : 0.0,
        postGainDb = postGainDb.isFinite ? postGainDb.clamp(-24.0, 24.0) : 0.0;

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'cutoffHz': cutoffHz.roundToDouble(),
        'thresholdDb': thresholdDb,
        'ratio': ratio,
        'kneeDb': kneeDb,
        'attackMs': attackMs,
        'releaseMs': releaseMs,
        'noiseGateDb': noiseGateDb,
        'expanderRatio': expanderRatio,
        'preGainDb': preGainDb,
        'postGainDb': postGainDb,
      };

  factory MbcBandSetting.fromJson(Map<String, dynamic> json, double defCutoff) => MbcBandSetting(
        enabled: json['enabled'] != false,
        cutoffHz: safeFiniteDouble(json['cutoffHz'], 40.0, 20000.0, defCutoff),
        thresholdDb: safeFiniteDouble(json['thresholdDb'], -60.0, 0.0, -18.0),
        ratio: safeFiniteDouble(json['ratio'], 1.0, 20.0, 3.0),
        kneeDb: safeFiniteDouble(json['kneeDb'], 0.0, 40.0, 8.0),
        attackMs: safeFiniteDouble(json['attackMs'], 1.0, 500.0, 12.0),
        releaseMs: safeFiniteDouble(json['releaseMs'], 20.0, 1000.0, 200.0),
        noiseGateDb: safeFiniteDouble(json['noiseGateDb'], -90.0, -10.0, -90.0),
        expanderRatio: safeFiniteDouble(json['expanderRatio'], 1.0, 4.0, 1.0),
        preGainDb: safeFiniteDouble(json['preGainDb'], -24.0, 24.0, 0.0),
        postGainDb: safeFiniteDouble(json['postGainDb'], -24.0, 24.0, 0.0),
      );

  MbcBandSetting copy() => MbcBandSetting(
        enabled: enabled,
        cutoffHz: cutoffHz,
        thresholdDb: thresholdDb,
        ratio: ratio,
        kneeDb: kneeDb,
        attackMs: attackMs,
        releaseMs: releaseMs,
        noiseGateDb: noiseGateDb,
        expanderRatio: expanderRatio,
        preGainDb: preGainDb,
        postGainDb: postGainDb,
      );
}

class DspController extends ChangeNotifier {
  static const MethodChannel _channel = MethodChannel('com.soundforge.eq/dsp');
  final AiSoundTunerClient _aiClient;

  DspController({AiHttpExchange? aiHttpExchange})
      : _aiClient = AiSoundTunerClient(httpExchange: aiHttpExchange);

  AiProviderConfig aiConfig = const AiProviderConfig();
  bool aiBusy = false;
  bool aiFetchingModels = false;
  String? aiError;
  String? aiMigrationNotice;
  String aiLastUsedModel = '';
  List<String> aiAvailableModels = const [];
  final List<AiChatEntry> aiHistory = [];
  List<AiChatSession> aiSessions = [];
  String activeAiChatId = '';
  static const EventChannel _telemetryChannel = EventChannel('com.soundforge.eq/telemetry');
  static const EventChannel _fftChannel = EventChannel('com.soundforge.eq/fft');

  static const int preEqBandCount = 24;
  static const List<double> freqs7 = [63, 160, 400, 1000, 2500, 6300, 16000];
  static const List<double> freqs10 = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
  static const List<double> freqs12 = [25, 45, 80, 140, 250, 450, 800, 1400, 2800, 5600, 10000, 16000];
  static const List<double> freqs31 = [
    20, 25, 31.5, 40, 50, 63, 80, 100, 125, 160,
    200, 250, 315, 400, 500, 630, 800, 1000, 1250, 1600,
    2000, 2500, 3150, 4000, 5000, 6300, 8000, 10000, 12500, 16000, 20000,
  ];
  static const List<double> calibrationFreqsHz = [250, 500, 1000, 2000, 4000, 8000, 12500];

  // Native service telemetry & capability flags
  bool serviceRunning = false;
  bool bypassed = false;
  bool globalMixMode = false; // P0: default false; session 0 is explicit legacy opt-in
  int activePlaybackCount = 0;
  int apiLevel = 0;
  bool dynamicsSupported = true;
  bool hasDynamicsProcessing = true;
  bool hasEqualizer = true;
  bool hasLoudnessEnhancer = true;
  bool hasVirtualizer = false;
  List<String> competingEffects = [];
  int legacyBandCount = 0;
  double legacyMinDb = -15.0;
  double legacyMaxDb = 15.0;
  List<int> legacyCenterFreqsHz = [];
  bool anyControlLost = false;
  String? lastError;
  String? persistenceWarning;
  List<SessionTelemetry> activeSessions = [];

  bool get hasAnyNativeEffect => hasDynamicsProcessing || hasEqualizer;
  bool get engineInitFailed =>
      !hasAnyNativeEffect || (lastError != null && activeSessions.isEmpty);

  // Output route, Volume telemetry, App & device-aware profiles
  String routeCategory = 'speaker';
  String routeLabel = 'Phone Speaker';
  String routeProductKey = '';
  double musicVolumeRatio = 1.0;
  String activeAppPackage = '';
  bool autoSwitchByRoute = false;
  bool autoSwitchByApp = true;
  bool manualOverrideActive = false;
  String fallbackProfileName = 'Reference Flat';
  Map<String, String> routeBindings = {};
  Map<String, String> deviceBindings = {};
  Map<String, String> appBindings = {};
  List<String> knownProductNames = [];
  List<String> knownAppPackages = [];
  String activeProfileSource = 'Manual';
  String activePresetName = 'Manual';
  StudioThemeMode themeMode = StudioThemeMode.cyanSlate;

  // Opt-in Visualizer FFT telemetry
  bool fftEnabled = false;
  bool fftPermissionGranted = false;
  final ValueNotifier<List<double>> fftNotifier = ValueNotifier<List<double>>(const []);

  // Volume-Reactive Equal-Loudness Contour
  bool equalLoudnessEnabled = false;
  double equalLoudnessStrength = 0.7;
  double equalLoudnessRefRatio = 0.75;

  // Hardware Virtualizer Soundstage
  bool virtualizerEnabled = false;
  double virtualizerStrengthPct = 0.0;

  // Diagnostics test signal telemetry
  bool testSignalActive = false;
  String testSignalMode = 'off';
  double testSignalFreqHz = 1000.0;
  int testSignalSessionId = 0;

  // Advanced Gaming Mode (Ultra-Low Latency Optimization)
  GamingModeConfig gamingConfig = const GamingModeConfig();
  BluetoothCapabilityReport gamingReport = const BluetoothCapabilityReport();
  LatencyMeasurement? pipelineBaseline;
  LatencyMeasurement? pipelineOptimized;
  LatencyMeasurement? acousticBaseline;
  LatencyMeasurement? acousticOptimized;
  bool pipelineBenchBusy = false;
  bool acousticBenchBusy = false;
  String? lastBenchError;
  Map<String, dynamic>? _preGamingDartBackup;

  // Master, Volume Booster & Balance
  double preampDb = 0.0;
  double volumeBoostDb = 0.0; // 0.0 .. +20.0 dB
  double balance = 0.0;

  // Multi-Console EQ Banks (Layer 1 PreEQ) + Layer 2 PostEQ Correction Stack
  EqConsoleMode consoleMode = EqConsoleMode.band10;
  bool preEqEnabled = true;
  bool postEqEnabled = false;
  String postEqName = 'None';
  List<ParametricFilter> postEqBands = [];
  bool channelSplitMode = false;
  String editingChannel = 'L';
  String? soloBandId;
  bool showGhostCurve = true;
  final Map<EqConsoleMode, List<ParametricFilter>> _consoleBanks = {
    EqConsoleMode.band7: _buildBank(freqs7, 1.25, 'c7'),
    EqConsoleMode.band10: _buildBank(freqs10, 1.41, 'c10'),
    EqConsoleMode.band12: _buildBank(freqs12, 1.55, 'c12'),
    EqConsoleMode.band31: _buildBank(freqs31, 4.3, 'c31'),
    EqConsoleMode.custom: _buildBank(freqs10, 1.2, 'cust'),
  };
  final Map<EqConsoleMode, List<ParametricFilter>> _consoleBanksRight = {
    EqConsoleMode.band7: _buildBank(freqs7, 1.25, 'c7r'),
    EqConsoleMode.band10: _buildBank(freqs10, 1.41, 'c10r'),
    EqConsoleMode.band12: _buildBank(freqs12, 1.55, 'c12r'),
    EqConsoleMode.band31: _buildBank(freqs31, 4.3, 'c31r'),
    EqConsoleMode.custom: _buildBank(freqs10, 1.2, 'custr'),
  };
  String? selectedBandId;

  // Dedicated Bass Tuner
  bool bassEnabled = true;
  double bassGainDb = 0.0;
  double bassCutoffHz = 90.0;
  String bassShape = 'shelf'; // 'shelf' | 'punch'
  double bassQ = 0.85;
  bool subRumbleGuard = false;
  double subRumbleHz = 28.0;

  // Per-Band Multiband Compressor (3 bands: 0=Bass, 1=Mids, 2=Highs)
  bool mbcEnabled = false;
  double mbcThresholdDb = -18.0;
  double mbcRatio = 3.0;
  double mbcKneeDb = 8.0;
  double mbcAttackMs = 12.0;
  double mbcReleaseMs = 200.0;
  double mbcPreGainDb = 0.0;
  double mbcPostGainDb = 0.0;
  List<MbcBandSetting> mbcBands = [
    MbcBandSetting(cutoffHz: 220.0),
    MbcBandSetting(cutoffHz: 3200.0),
    MbcBandSetting(cutoffHz: 20000.0),
  ];

  // Safety Limiter (toggleable)
  bool limiterEnabled = true;
  double limiterThresholdDb = -1.0;
  double limiterRatio = 8.0;
  double limiterAttackMs = 4.0;
  double limiterReleaseMs = 180.0;
  double limiterPostGainDb = 0.0;

  // A/B Comparison & 25-Step Undo/Redo History
  String activeSlot = 'A';
  final Map<String, Map<String, dynamic>> _abSlots = {};
  final List<Map<String, dynamic>> _undoStack = [];
  final List<Map<String, dynamic>> _redoStack = [];
  Map<String, dynamic>? _lastUndoCheckpoint;
  DateTime _lastUndoAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _undoRestoring = false;

  List<DspPreset> savedPresets = [];

  int _bandCounter = 100;
  int _lastNativeCycleSeq = 0;
  StreamSubscription<dynamic>? _telemetrySub;
  StreamSubscription<dynamic>? _fftSub;
  Timer? _saveDebounce;
  Timer? _pushThrottle;
  bool _pendingPush = false;
  DateTime _lastPushTime = DateTime.fromMillisecondsSinceEpoch(0);
  String? _lastAutoAppliedTarget;
  String? _lastAutoAppliedApp;
  String? _cachedGhostSig;
  double _ghostPreamp = 0.0;
  List<ParametricFilter> _ghostBands = const [];

  static final List<double> _preEqCenters = List<double>.generate(preEqBandCount, (i) {
    final fLow = 20.0 * math.pow(1000.0, i / preEqBandCount);
    final fHigh = 20.0 * math.pow(1000.0, (i + 1) / preEqBandCount);
    return math.sqrt(fLow * fHigh);
  });

  static List<ParametricFilter> _buildBank(List<double> freqs, double q, String prefix) {
    return List<ParametricFilter>.generate(
      freqs.length,
      (i) => ParametricFilter(
        id: '$prefix-${i + 1}',
        freq: freqs[i],
        gain: 0.0,
        q: q,
        type: 'peaking',
      ),
    );
  }

  List<ParametricFilter> get parametricBands =>
      (channelSplitMode && editingChannel == 'R') ? _consoleBanksRight[consoleMode]! : _consoleBanks[consoleMode]!;

  set parametricBands(List<ParametricFilter> next) {
    if (channelSplitMode && editingChannel == 'R') {
      _consoleBanksRight[consoleMode] = next;
    } else {
      _consoleBanks[consoleMode] = next;
    }
  }

  static final List<DspPreset> builtInPresets = [
    DspPreset(
      name: 'Reference Flat',
      config: {
        'consoleMode': 'band10',
        'preamp': 0.0,
        'volumeBoostDb': 0.0,
        'bassEnabled': true,
        'bassGainDb': 0.0,
        'bassCutoffHz': 90.0,
        'limiterEnabled': true,
        'bands': _buildBank(freqs10, 1.41, 'flat').map((b) => b.toJson()).toList(),
      },
    ),
    DspPreset(
      name: 'Loud & Clear Boost',
      config: {
        'consoleMode': 'band10',
        'preamp': -2.5,
        'volumeBoostDb': 8.0,
        'bassEnabled': true,
        'bassGainDb': 4.0,
        'bassCutoffHz': 85.0,
        'bassShape': 'shelf',
        'limiterEnabled': true,
        'bands': [
          {'id': 'lc1', 'freq': 32, 'gain': 1.5, 'Q': 1.4, 'type': 'peaking'},
          {'id': 'lc2', 'freq': 64, 'gain': 2.0, 'Q': 1.4, 'type': 'peaking'},
          {'id': 'lc3', 'freq': 125, 'gain': 0.0, 'Q': 1.4, 'type': 'peaking'},
          {'id': 'lc4', 'freq': 250, 'gain': -1.5, 'Q': 1.4, 'type': 'peaking'},
          {'id': 'lc5', 'freq': 500, 'gain': 0.0, 'Q': 1.4, 'type': 'peaking'},
          {'id': 'lc6', 'freq': 1000, 'gain': 1.5, 'Q': 1.4, 'type': 'peaking'},
          {'id': 'lc7', 'freq': 2000, 'gain': 3.0, 'Q': 1.4, 'type': 'peaking'},
          {'id': 'lc8', 'freq': 4000, 'gain': 3.5, 'Q': 1.4, 'type': 'peaking'},
          {'id': 'lc9', 'freq': 8000, 'gain': 2.5, 'Q': 1.4, 'type': 'peaking'},
          {'id': 'lc10', 'freq': 16000, 'gain': 3.0, 'Q': 1.4, 'type': 'peaking'},
        ],
      },
    ),
    DspPreset(
      name: 'Harman Target',
      config: {
        'consoleMode': 'custom',
        'preamp': -5.5,
        'volumeBoostDb': 0.0,
        'bassEnabled': true,
        'bassGainDb': 0.0,
        'limiterEnabled': true,
        'bands': [
          {'id': 'h1', 'freq': 35, 'gain': 5.5, 'Q': 0.7, 'type': 'lowshelf'},
          {'id': 'h2', 'freq': 105, 'gain': 4.0, 'Q': 0.71, 'type': 'lowshelf'},
          {'id': 'h3', 'freq': 210, 'gain': -2.0, 'Q': 0.9, 'type': 'peaking'},
          {'id': 'h4', 'freq': 1000, 'gain': 0.5, 'Q': 0.8, 'type': 'peaking'},
          {'id': 'h5', 'freq': 3100, 'gain': 3.5, 'Q': 1.1, 'type': 'peaking'},
          {'id': 'h6', 'freq': 6200, 'gain': -1.5, 'Q': 2.2, 'type': 'peaking'},
          {'id': 'h7', 'freq': 11500, 'gain': 2.5, 'Q': 0.8, 'type': 'highshelf'},
        ],
      },
    ),
    DspPreset(
      name: 'Deep Bass Club',
      config: {
        'consoleMode': 'band12',
        'preamp': -6.0,
        'volumeBoostDb': 4.0,
        'bassEnabled': true,
        'bassGainDb': 9.5,
        'bassCutoffHz': 85.0,
        'bassShape': 'shelf',
        'subRumbleGuard': true,
        'subRumbleHz': 25.0,
        'limiterEnabled': true,
        'bands': [
          {'id': 'db1', 'freq': 25, 'gain': 2.0, 'Q': 1.55, 'type': 'peaking'},
          {'id': 'db2', 'freq': 45, 'gain': 3.0, 'Q': 1.55, 'type': 'peaking'},
          {'id': 'db3', 'freq': 80, 'gain': 2.0, 'Q': 1.55, 'type': 'peaking'},
          {'id': 'db4', 'freq': 140, 'gain': 0.0, 'Q': 1.55, 'type': 'peaking'},
          {'id': 'db5', 'freq': 250, 'gain': -2.5, 'Q': 1.55, 'type': 'peaking'},
          {'id': 'db6', 'freq': 450, 'gain': -1.5, 'Q': 1.55, 'type': 'peaking'},
          {'id': 'db7', 'freq': 800, 'gain': 0.0, 'Q': 1.55, 'type': 'peaking'},
          {'id': 'db8', 'freq': 1400, 'gain': 1.5, 'Q': 1.55, 'type': 'peaking'},
          {'id': 'db9', 'freq': 2800, 'gain': 3.0, 'Q': 1.55, 'type': 'peaking'},
          {'id': 'db10', 'freq': 5600, 'gain': 2.5, 'Q': 1.55, 'type': 'peaking'},
          {'id': 'db11', 'freq': 10000, 'gain': 3.5, 'Q': 1.55, 'type': 'peaking'},
          {'id': 'db12', 'freq': 16000, 'gain': 4.0, 'Q': 1.55, 'type': 'peaking'},
        ],
      },
    ),
    DspPreset(
      name: 'Vocal & Acoustic',
      config: {
        'consoleMode': 'band7',
        'preamp': -3.0,
        'volumeBoostDb': 2.0,
        'bassEnabled': true,
        'bassGainDb': -2.0,
        'bassCutoffHz': 100.0,
        'limiterEnabled': true,
        'bands': [
          {'id': 'va1', 'freq': 63, 'gain': -1.5, 'Q': 1.25, 'type': 'peaking'},
          {'id': 'va2', 'freq': 160, 'gain': -2.0, 'Q': 1.25, 'type': 'peaking'},
          {'id': 'va3', 'freq': 400, 'gain': 0.5, 'Q': 1.25, 'type': 'peaking'},
          {'id': 'va4', 'freq': 1000, 'gain': 2.5, 'Q': 1.25, 'type': 'peaking'},
          {'id': 'va5', 'freq': 2500, 'gain': 4.5, 'Q': 1.25, 'type': 'peaking'},
          {'id': 'va6', 'freq': 6300, 'gain': -1.0, 'Q': 1.25, 'type': 'peaking'},
          {'id': 'va7', 'freq': 16000, 'gain': 3.5, 'Q': 1.25, 'type': 'peaking'},
        ],
      },
    ),
  ];

  Future<void> init() async {
    selectedBandId = parametricBands.firstOrNull?.id;
    _abSlots['A'] = exportCoreDspSnapshot();
    _abSlots['B'] = exportCoreDspSnapshot();
    _lastUndoCheckpoint = exportCoreDspSnapshot();
    _listenTelemetry();
    _listenFftStream();
    await _loadSavedState();
    _lastUndoCheckpoint = exportCoreDspSnapshot();
    _undoStack.clear();
    _redoStack.clear();
    await _loadAiVault();
    await _loadAiChats();
    await _loadSavedPresets();
    await _syncQuickProfilesToNative();
    await refreshStatus();
  }

  void _listenTelemetry() {
    _telemetrySub = _telemetryChannel.receiveBroadcastStream().listen((event) {
      if (event is Map) {
        _applyTelemetry(event);
      }
    }, onError: (_) {});
  }

  void _listenFftStream() {
    _fftSub = _fftChannel.receiveBroadcastStream().listen((event) {
      if (event is List) {
        fftNotifier.value = event.whereType<num>().map((e) => e.toDouble().clamp(0.0, 1.0)).toList();
      }
    }, onError: (_) {});
  }

  void _applyTelemetry(Map<dynamic, dynamic> map) {
    serviceRunning = map['serviceRunning'] == true;
    bypassed = map['bypassed'] == true;
    globalMixMode = map['globalMixMode'] == true;
    activePlaybackCount = (map['activePlaybackCount'] as num?)?.toInt() ?? 0;
    apiLevel = (map['apiLevel'] as num?)?.toInt() ?? 0;
    dynamicsSupported = map['dynamicsProcessingSupported'] != false;
    hasDynamicsProcessing = map['hasDynamicsProcessing'] != false;
    hasEqualizer = map['hasEqualizer'] != false;
    hasLoudnessEnhancer = map['hasLoudnessEnhancer'] != false;
    hasVirtualizer = map['hasVirtualizer'] == true;
    fftPermissionGranted = map['fftPermissionGranted'] == true;
    legacyBandCount = (map['legacyBandCount'] as num?)?.toInt() ?? 0;
    legacyMinDb = safeFiniteDouble(map['legacyMinDb'], -30.0, 0.0, -15.0);
    legacyMaxDb = safeFiniteDouble(map['legacyMaxDb'], 0.0, 30.0, 15.0);
    anyControlLost = map['anyControlLost'] == true;
    lastError = map['lastError']?.toString();

    final prevVol = musicVolumeRatio;
    musicVolumeRatio = safeFiniteDouble(map['musicVolumeRatio'], 0.0, 1.0, musicVolumeRatio);
    if (equalLoudnessEnabled && (prevVol - musicVolumeRatio).abs() > 0.015) {
      unawaited(_pushConfigNow());
    }

    final nextAppPkg = map['activeAppPackage']?.toString() ?? '';
    final appChanged = nextAppPkg.isNotEmpty && nextAppPkg != activeAppPackage;
    if (nextAppPkg.isNotEmpty) {
      activeAppPackage = nextAppPkg;
    }
    if (map['knownAppPackages'] is List) {
      for (final item in map['knownAppPackages'] as List) {
        final s = item.toString();
        if (s.isNotEmpty && !knownAppPackages.contains(s)) {
          knownAppPackages = [...knownAppPackages, s];
        }
      }
    }

    if (map['competingEffects'] is List) {
      competingEffects = (map['competingEffects'] as List).map((e) => e.toString()).toList();
    }
    if (map['legacyCenterFreqsHz'] is List) {
      legacyCenterFreqsHz = (map['legacyCenterFreqsHz'] as List)
          .whereType<num>()
          .map((e) => e.toInt())
          .toList();
    }

    final nextRouteCat = map['routeCategory']?.toString() ?? routeCategory;
    routeLabel = map['routeLabel']?.toString() ?? routeLabel;
    final nextProductKey = map['routeProductKey']?.toString() ?? '';
    final routeChanged = nextRouteCat != routeCategory || nextProductKey != routeProductKey;
    routeCategory = nextRouteCat;
    routeProductKey = nextProductKey;
    if (routeProductKey.isNotEmpty && !knownProductNames.contains(routeProductKey)) {
      knownProductNames = [...knownProductNames, routeProductKey];
    }

    testSignalActive = map['testSignalActive'] == true;
    testSignalMode = map['testSignalMode']?.toString() ?? 'off';
    if (testSignalMode == 'polarity') {
      final rawFreq = map['testSignalFreqHz'];
      testSignalFreqHz = (rawFreq is num && rawFreq.isFinite) ? rawFreq.toDouble() : 250.0;
    } else {
      testSignalFreqHz = safeFiniteDouble(map['testSignalFreqHz'], 20.0, 20000.0, 1000.0);
    }
    testSignalSessionId = (map['testSignalSessionId'] as num?)?.toInt() ?? 0;

    final nativeSeq = (map['nativeCycleSeq'] as num?)?.toInt() ?? 0;
    final nativePreset = map['activePresetName']?.toString();
    if (nativeSeq > _lastNativeCycleSeq) {
      _lastNativeCycleSeq = nativeSeq;
      if (nativePreset != null && nativePreset.isNotEmpty) {
        final matched = findPresetByName(nativePreset);
        if (matched != null) {
          activePresetName = matched.name;
          unawaited(applyConfigMap(
            matched.config,
            preserveRoutingPrefs: true,
            keepActiveSourceLabel: false,
            presetName: matched.name,
            skipNativePush: true,
          ));
        }
      }
    }

    final rawSessions = map['activeSessions'];
    if (rawSessions is List) {
      activeSessions = rawSessions.whereType<Map>().map((s) {
        return SessionTelemetry(
          sessionId: (s['sessionId'] as num?)?.toInt() ?? 0,
          packageName: s['packageName']?.toString() ?? 'Unknown',
          engineType: s['engineType']?.toString() ?? 'DSP',
          hasControl: s['hasControl'] != false,
          effectEnabled: s['effectEnabled'] != false,
          controlLost: s['controlLost'] == true,
        );
      }).toList();
    }

    if (map.containsKey('gamingModeActive') || map.containsKey('gamingModeProfile')) {
      gamingConfig = GamingModeConfig.fromMap(map);
      if (map['preEqEnabled'] is bool) preEqEnabled = map['preEqEnabled'] as bool;
      if (map['mbcEnabled'] is bool) mbcEnabled = map['mbcEnabled'] as bool;
      if (map['limiterEnabled'] is bool) limiterEnabled = map['limiterEnabled'] as bool;
      if (map['virtualizerEnabled'] is bool) virtualizerEnabled = map['virtualizerEnabled'] as bool;
      if (map['postEqEnabled'] is bool) postEqEnabled = map['postEqEnabled'] as bool;
      if (map['fftEnabled'] is bool) fftEnabled = map['fftEnabled'] as bool;
      gamingReport = BluetoothCapabilityReport(
        apiLevel: apiLevel > 0 ? apiLevel : gamingReport.apiLevel,
        manufacturer: gamingReport.manufacturer,
        model: gamingReport.model,
        deviceRouteLabel: routeLabel,
        deviceProductName: routeProductKey,
        transportType: gamingReport.transportType,
        deviceTypeLabel: gamingReport.deviceTypeLabel,
        gameRoutedDeviceLabel: gamingReport.gameRoutedDeviceLabel,
        isBluetoothRoute: routeCategory == 'bluetooth' || gamingReport.isBluetoothRoute,
        isLeAudioRoute: gamingReport.isLeAudioRoute,
        isScoRoute: gamingReport.isScoRoute,
        sampleRates: gamingReport.sampleRates,
        channelCounts: gamingReport.channelCounts,
        encodings: gamingReport.encodings,
        hasLowLatencyFeature: gamingReport.hasLowLatencyFeature,
        hasProAudioFeature: gamingReport.hasProAudioFeature,
        hasBleFeature: gamingReport.hasBleFeature,
        nativeSampleRateHz: gamingReport.nativeSampleRateHz,
        nativeFramesPerBuffer: gamingReport.nativeFramesPerBuffer,
        nativeBurstMs: gamingReport.nativeBurstMs,
        supportsUnprocessedMic: gamingReport.supportsUnprocessedMic,
        bluetoothEnabled: gamingReport.bluetoothEnabled,
        bluetoothConnectPermissionGranted:
            map['bluetoothConnectPermissionGranted'] == true || gamingReport.bluetoothConnectPermissionGranted,
        phoneLeAudioSupport: gamingReport.phoneLeAudioSupport,
        phoneLeBroadcastSupport: gamingReport.phoneLeBroadcastSupport,
        hasA2dpUuid: gamingReport.hasA2dpUuid,
        hasHfpUuid: gamingReport.hasHfpUuid,
        hasTmapUuid: gamingReport.hasTmapUuid,
        hasGmapUuid: gamingReport.hasGmapUuid,
        hasLeAudioProfile: gamingReport.hasLeAudioProfile,
        advertisedProfiles: gamingReport.advertisedProfiles,
        btProfileNote: gamingReport.btProfileNote,
        codecVisibilityNote: gamingReport.codecVisibilityNote,
        audioMode: gamingReport.audioMode,
        scoActive: gamingReport.scoActive,
        spatializerSupported: gamingReport.spatializerSupported,
        spatializerAvailable: gamingReport.spatializerAvailable,
        spatializerEnabled: gamingReport.spatializerEnabled,
        headTrackerAvailable: gamingReport.headTrackerAvailable,
        lowLatencyCapabilityTier: gamingReport.lowLatencyCapabilityTier,
        competingEffects: competingEffects,
        oemGuidance: gamingReport.oemGuidance,
        bottlenecks: gamingReport.bottlenecks,
        activeDpVariant: map['activeDpVariant']?.toString() ?? gamingReport.activeDpVariant,
        activeDpFrameDurationMs: safeFiniteDouble(
          map['activeDpFrameDurationMs'],
          0.0,
          100.0,
          gamingReport.activeDpFrameDurationMs,
        ),
        activeDpStagesSummary: map['activeDpStagesSummary']?.toString() ?? gamingReport.activeDpStagesSummary,
        dspDetachedForGaming: map['dspDetachedForGaming'] == true,
      );
    }

    if (routeChanged && autoSwitchByRoute && !manualOverrideActive) {
      unawaited(applyRouteProfileIfEnabled());
    } else if (appChanged && autoSwitchByApp && !manualOverrideActive) {
      unawaited(_applyAppProfileIfBound());
    }

    notifyListeners();
  }

  Future<void> refreshStatus() async {
    try {
      final res = await _channel.invokeMethod('getStatus');
      if (res is Map) _applyTelemetry(res);
    } catch (_) {}
  }

  Future<void> toggleService() async {
    try {
      if (serviceRunning) {
        await _channel.invokeMethod('stopService');
      } else {
        await _pushConfigNow();
        await _channel.invokeMethod('startService');
      }
      await refreshStatus();
    } catch (e) {
      serviceRunning = false;
      lastError = 'Native service start/stop failed: $e';
      notifyListeners();
    }
  }

  Future<void> toggleBypass() async {
    bypassed = !bypassed;
    await _syncAndPersist(immediatePush: true);
  }

  Future<void> setGlobalMixMode(bool enabled) async {
    globalMixMode = enabled;
    await _syncAndPersist(immediatePush: true);
  }

  Future<void> openSystemEqSettings() async {
    try {
      await _channel.invokeMethod('openSystemEqSettings');
    } catch (_) {}
  }

  // ─── Advanced Gaming Mode & Latency Lab ────────────────────────────────────

  Future<void> refreshGamingDiagnostics() async {
    try {
      final res = await _channel.invokeMethod('getGamingDiagnostics');
      if (res is Map) {
        gamingReport = BluetoothCapabilityReport.fromMap(res);
        gamingConfig = gamingConfig.copyWith(
          active: res['gamingModeActive'] == true,
          profile: GamingModeProfileMeta.fromKey(res['gamingModeProfile']?.toString()),
          preferredFrameMs: safeFiniteDouble(res['gamingPreferredFrameMs'], 5.0, 20.0, gamingConfig.preferredFrameMs),
        );
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<bool> requestBluetoothConnectPermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>('requestBluetoothConnectPermission');
      await refreshGamingDiagnostics();
      return granted == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> setGamingMode({
    bool? active,
    GamingModeProfile? profile,
    double? preferredFrameMs,
    bool? keepEqEnabled,
    bool? keepLimiterEnabled,
    bool? bypassPostEq,
    bool? bypassMbc,
    bool? bypassVirtualizer,
    bool? pauseVisualizer,
  }) async {
    final prevActive = gamingConfig.active;
    final nextCfg = gamingConfig.copyWith(
      active: active,
      profile: profile,
      preferredFrameMs: preferredFrameMs,
      keepEqEnabled: keepEqEnabled,
      keepLimiterEnabled: keepLimiterEnabled,
      bypassPostEq: bypassPostEq,
      bypassMbc: bypassMbc,
      bypassVirtualizer: bypassVirtualizer,
      pauseVisualizer: pauseVisualizer,
    );

    if (nextCfg.active && !prevActive) {
      _preGamingDartBackup = {
        'preEqEnabled': preEqEnabled,
        'mbcEnabled': mbcEnabled,
        'postEqEnabled': postEqEnabled,
        'virtualizerEnabled': virtualizerEnabled,
        'fftEnabled': fftEnabled,
        'limiterEnabled': limiterEnabled,
        'bypassed': bypassed,
      };
    }

    gamingConfig = nextCfg;

    if (nextCfg.active && nextCfg.profile == GamingModeProfile.lowLatencyDsp) {
      final base = _preGamingDartBackup;
      bypassed = false;
      preEqEnabled = nextCfg.keepEqEnabled && ((base?['preEqEnabled'] as bool?) ?? preEqEnabled);
      limiterEnabled = nextCfg.keepLimiterEnabled && ((base?['limiterEnabled'] as bool?) ?? limiterEnabled);
      if (nextCfg.bypassMbc) mbcEnabled = false;
      if (nextCfg.bypassPostEq) postEqEnabled = false;
      if (nextCfg.bypassVirtualizer) virtualizerEnabled = false;
      if (nextCfg.pauseVisualizer) {
        fftEnabled = false;
        fftNotifier.value = const [];
      }
    } else if (!nextCfg.active && prevActive && _preGamingDartBackup != null) {
      final base = _preGamingDartBackup!;
      preEqEnabled = (base['preEqEnabled'] as bool?) ?? preEqEnabled;
      mbcEnabled = (base['mbcEnabled'] as bool?) ?? mbcEnabled;
      postEqEnabled = (base['postEqEnabled'] as bool?) ?? postEqEnabled;
      virtualizerEnabled = (base['virtualizerEnabled'] as bool?) ?? virtualizerEnabled;
      fftEnabled = (base['fftEnabled'] as bool?) ?? fftEnabled;
      limiterEnabled = (base['limiterEnabled'] as bool?) ?? limiterEnabled;
      bypassed = (base['bypassed'] as bool?) ?? bypassed;
      _preGamingDartBackup = null;
    }

    notifyListeners();
    try {
      final res = await _channel.invokeMethod('setGamingMode', nextCfg.toMap());
      if (res is Map) _applyTelemetry(res);
    } catch (_) {}
    unawaited(_saveActiveState());
    unawaited(refreshGamingDiagnostics());
  }

  Future<LatencyMeasurement?> runPipelineLatencyTest({required bool saveAsBaseline}) async {
    if (pipelineBenchBusy) return null;
    pipelineBenchBusy = true;
    lastBenchError = null;
    notifyListeners();
    try {
      final res = await _channel.invokeMethod('runPipelineLatencyTest');
      if (res is Map) {
        final m = LatencyMeasurement.fromMap(res);
        if (m.valid) {
          if (saveAsBaseline) {
            pipelineBaseline = m;
          } else {
            pipelineOptimized = m;
          }
          unawaited(_saveActiveState());
        } else {
          lastBenchError = m.error ?? 'Pipeline timestamp probe failed.';
        }
        return m;
      }
      return null;
    } catch (e) {
      lastBenchError = e.toString();
      return null;
    } finally {
      pipelineBenchBusy = false;
      notifyListeners();
    }
  }

  Future<LatencyMeasurement?> runAcousticLatencyTest({required bool saveAsBaseline}) async {
    if (acousticBenchBusy) return null;
    acousticBenchBusy = true;
    lastBenchError = null;
    notifyListeners();
    try {
      final res = await _channel.invokeMethod('startAcousticLatencyTest');
      if (res is Map) {
        final m = LatencyMeasurement.fromMap(res);
        if (m.valid) {
          if (saveAsBaseline) {
            acousticBaseline = m;
          } else {
            acousticOptimized = m;
          }
          unawaited(_saveActiveState());
        } else if (!m.cancelled) {
          lastBenchError = m.error ?? 'Acoustic echo detection failed.';
        }
        return m;
      }
      return null;
    } catch (e) {
      lastBenchError = e.toString();
      return null;
    } finally {
      acousticBenchBusy = false;
      notifyListeners();
    }
  }

  Future<void> cancelAcousticLatencyTest() async {
    try {
      await _channel.invokeMethod('cancelAcousticLatencyTest');
    } catch (_) {}
  }

  void clearLatencyBenchmarks({required bool acoustic}) {
    if (acoustic) {
      acousticBaseline = null;
      acousticOptimized = null;
    } else {
      pipelineBaseline = null;
      pipelineOptimized = null;
    }
    lastBenchError = null;
    notifyListeners();
    unawaited(_saveActiveState());
  }

  Future<void> openBluetoothSettings() async {
    try {
      await _channel.invokeMethod('openBluetoothSettings');
    } catch (_) {}
  }

  Future<void> openSoundSettings() async {
    try {
      await _channel.invokeMethod('openSoundSettings');
    } catch (_) {}
  }

  Future<void> openDeveloperOptions() async {
    try {
      await _channel.invokeMethod('openDeveloperOptions');
    } catch (_) {}
  }

  // ─── Diagnostics Test Signal Controls ──────────────────────────────────────

  void setTestSignalFreq(double hz) {
    testSignalFreqHz = safeFiniteDouble(hz, 20.0, 20000.0, testSignalFreqHz);
    if (testSignalActive && (testSignalMode == 'sine' || testSignalMode == 'calib')) {
      unawaited(startTestSignal(testSignalMode, freqHz: testSignalFreqHz));
    } else {
      notifyListeners();
    }
  }

  Future<void> startTestSignal(
    String mode, {
    double? freqHz,
    String calibChannel = 'L',
    double calibLevelDb = -18.0,
  }) async {
    final targetFreq = safeFiniteDouble(freqHz ?? testSignalFreqHz, 20.0, 20000.0, 1000.0);
    testSignalFreqHz = targetFreq;
    if (!serviceRunning) {
      await _pushConfigNow();
      await _channel.invokeMethod('startService');
      await Future.delayed(const Duration(milliseconds: 180));
    }
    final res = await _channel.invokeMethod('startTestSignal', {
      'mode': mode,
      'freqHz': targetFreq,
      'calibChannel': calibChannel,
      'calibLevelDb': calibLevelDb.clamp(-42.0, -12.0),
    });
    if (res is Map) _applyTelemetry(res);
  }

  Future<bool> requestRecordAudioPermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>('requestRecordAudioPermission');
      fftPermissionGranted = granted == true;
      if (!fftPermissionGranted) fftEnabled = false;
      notifyListeners();
      return fftPermissionGranted;
    } catch (_) {
      return false;
    }
  }

  Future<void> setFftEnabled(bool enabled) async {
    if (enabled && !fftPermissionGranted) {
      final ok = await requestRecordAudioPermission();
      if (!ok) {
        fftEnabled = false;
        fftNotifier.value = const [];
        notifyListeners();
        return;
      }
    }
    fftEnabled = enabled;
    if (!enabled) {
      fftNotifier.value = const [];
    }
    await _syncAndPersist(immediatePush: true, recordUndo: false);
  }

  Future<void> stopTestSignal() async {
    try {
      final res = await _channel.invokeMethod('stopTestSignal');
      if (res is Map) _applyTelemetry(res);
    } catch (_) {}
  }

  // ─── Device-Aware Profiles & Deterministic Precedence ──────────────────────

  List<DspPreset> get allAvailablePresets => [...builtInPresets, ...savedPresets];

  DspPreset? findPresetByName(String name) {
    for (final p in savedPresets) {
      if (p.name.toLowerCase() == name.toLowerCase()) return p;
    }
    for (final p in builtInPresets) {
      if (p.name.toLowerCase() == name.toLowerCase()) return p;
    }
    return null;
  }

  void setAutoSwitchByRoute(bool enabled) {
    autoSwitchByRoute = enabled;
    if (!enabled) {
      activeProfileSource = manualOverrideActive ? 'Manual Override' : 'Manual';
      _syncAndPersist(immediatePush: true);
    } else {
      _lastAutoAppliedTarget = null;
      unawaited(applyRouteProfileIfEnabled(force: true));
    }
  }

  void setManualOverride(bool overrideOn) {
    manualOverrideActive = overrideOn;
    if (overrideOn) {
      activeProfileSource = 'Manual Override';
      _syncAndPersist(immediatePush: true);
    } else {
      _lastAutoAppliedTarget = null;
      unawaited(applyRouteProfileIfEnabled(force: true));
    }
  }

  void setRouteBinding(String category, String? presetName) {
    if (presetName == null || presetName.isEmpty) {
      routeBindings.remove(category);
    } else {
      routeBindings[category] = presetName;
    }
    if (autoSwitchByRoute && !manualOverrideActive && category == routeCategory) {
      _lastAutoAppliedTarget = null;
      unawaited(applyRouteProfileIfEnabled(force: true));
    } else {
      _syncAndPersist();
    }
  }

  void setDeviceBinding(String productKey, String? presetName) {
    final trimmed = productKey.trim();
    if (trimmed.isEmpty) return;
    if (presetName == null || presetName.isEmpty) {
      deviceBindings.remove(trimmed);
    } else {
      deviceBindings[trimmed] = presetName;
      if (!knownProductNames.contains(trimmed)) {
        knownProductNames = [...knownProductNames, trimmed];
      }
    }
    if (autoSwitchByRoute && !manualOverrideActive && trimmed == routeProductKey) {
      _lastAutoAppliedTarget = null;
      unawaited(applyRouteProfileIfEnabled(force: true));
    } else {
      _syncAndPersist();
    }
  }

  void removeKnownProductName(String productKey) {
    deviceBindings.remove(productKey);
    knownProductNames = knownProductNames.where((k) => k != productKey).toList();
    if (autoSwitchByRoute && !manualOverrideActive && productKey == routeProductKey) {
      _lastAutoAppliedTarget = null;
      unawaited(applyRouteProfileIfEnabled(force: true));
    } else {
      _syncAndPersist();
    }
  }

  void setFallbackProfile(String presetName) {
    fallbackProfileName = presetName;
    if (autoSwitchByRoute && !manualOverrideActive && !routeBindings.containsKey(routeCategory)) {
      _lastAutoAppliedTarget = null;
      unawaited(applyRouteProfileIfEnabled(force: true));
    } else {
      _syncAndPersist();
    }
  }

  void setAutoSwitchByApp(bool enabled) {
    autoSwitchByApp = enabled;
    if (enabled && !manualOverrideActive) {
      _lastAutoAppliedApp = null;
      unawaited(_applyAppProfileIfBound(force: true));
    } else {
      _syncAndPersist(recordUndo: false);
    }
  }

  void setAppBinding(String packageName, String? presetName) {
    final pkg = packageName.trim();
    if (pkg.isEmpty) return;
    if (presetName == null || presetName.isEmpty) {
      appBindings.remove(pkg);
    } else {
      appBindings[pkg] = presetName;
      if (!knownAppPackages.contains(pkg)) {
        knownAppPackages = [...knownAppPackages, pkg];
      }
    }
    if (autoSwitchByApp && !manualOverrideActive && pkg == activeAppPackage) {
      _lastAutoAppliedApp = null;
      unawaited(_applyAppProfileIfBound(force: true));
    } else {
      _syncAndPersist(recordUndo: false);
    }
  }

  void removeKnownAppPackage(String pkg) {
    appBindings.remove(pkg);
    knownAppPackages = knownAppPackages.where((k) => k != pkg).toList();
    _syncAndPersist(recordUndo: false);
  }

  Future<void> _applyAppProfileIfBound({bool force = false}) async {
    if (!autoSwitchByApp || manualOverrideActive || activeAppPackage.isEmpty) return;
    if (!force && _lastAutoAppliedApp == activeAppPackage) return;
    final bound = appBindings[activeAppPackage];
    if (bound == null) return;
    final preset = findPresetByName(bound);
    if (preset == null) return;
    _lastAutoAppliedApp = activeAppPackage;
    final shortPkg = activeAppPackage.split('.').last;
    activeProfileSource = 'App ($shortPkg): ${preset.name}';
    await applyConfigMap(
      preset.config,
      preserveRoutingPrefs: true,
      keepActiveSourceLabel: true,
      presetName: preset.name,
    );
  }

  Future<void> applyRouteProfileIfEnabled({bool force = false}) async {
    if (!autoSwitchByRoute || manualOverrideActive) {
      activeProfileSource = manualOverrideActive ? 'Manual Override' : 'Manual';
      notifyListeners();
      return;
    }
    final targetKey = '$routeCategory|$routeProductKey|$activeAppPackage';
    if (!force && _lastAutoAppliedTarget == targetKey) return;

    // Precedence: Device Product Match > Active App Binding > Route Category Binding > Fallback Profile
    if (routeProductKey.isNotEmpty) {
      final devBound = deviceBindings[routeProductKey];
      final devPreset = devBound != null ? findPresetByName(devBound) : null;
      if (devPreset != null) {
        _lastAutoAppliedTarget = targetKey;
        activeProfileSource = 'Device ($routeProductKey): ${devPreset.name}';
        await applyConfigMap(
          devPreset.config,
          preserveRoutingPrefs: true,
          keepActiveSourceLabel: true,
          presetName: devPreset.name,
        );
        return;
      }
    }

    if (autoSwitchByApp && activeAppPackage.isNotEmpty) {
      final appBound = appBindings[activeAppPackage];
      final appPreset = appBound != null ? findPresetByName(appBound) : null;
      if (appPreset != null) {
        _lastAutoAppliedTarget = targetKey;
        final shortPkg = activeAppPackage.split('.').last;
        activeProfileSource = 'App ($shortPkg): ${appPreset.name}';
        await applyConfigMap(
          appPreset.config,
          preserveRoutingPrefs: true,
          keepActiveSourceLabel: true,
          presetName: appPreset.name,
        );
        return;
      }
    }

    final boundName = routeBindings[routeCategory];
    final DspPreset? targetPreset = boundName != null ? findPresetByName(boundName) : null;

    if (targetPreset != null) {
      _lastAutoAppliedTarget = targetKey;
      activeProfileSource = 'Auto (${kRouteCategoryLabels[routeCategory] ?? routeCategory}): ${targetPreset.name}';
      await applyConfigMap(
        targetPreset.config,
        preserveRoutingPrefs: true,
        keepActiveSourceLabel: true,
        presetName: targetPreset.name,
      );
      return;
    }

    final fallback = findPresetByName(fallbackProfileName);
    if (fallback != null) {
      _lastAutoAppliedTarget = targetKey;
      activeProfileSource = 'Auto Fallback: ${fallback.name}';
      await applyConfigMap(
        fallback.config,
        preserveRoutingPrefs: true,
        keepActiveSourceLabel: true,
        presetName: fallback.name,
      );
      return;
    }

    activeProfileSource = 'Manual';
    notifyListeners();
  }

  // ─── Dual-Stage PostEQ Correction Layer ────────────────────────────────────

  Future<void> applyToCorrectionLayer(
    String name,
    Map<String, dynamic> config, {
    bool recordUndo = true,
    bool pushNow = true,
  }) async {
    if (recordUndo) _recordUndoImmediate();
    final List<ParametricFilter> parsed = [];
    if (config['bands'] is List) {
      final raw = config['bands'] as List;
      for (int i = 0; i < raw.length && i < 35; i++) {
        final item = raw[i];
        if (item is Map) {
          parsed.add(ParametricFilter.fromJson(Map<String, dynamic>.from(item), i));
        }
      }
    }
    if (parsed.isEmpty) return;
    postEqBands = parsed;
    postEqName = name;
    postEqEnabled = true;
    if (pushNow) {
      await _syncAndPersist(immediatePush: true, recordUndo: false);
    }
  }

  void setPostEqEnabled(bool enabled, {bool recordUndo = true, bool pushNow = true}) {
    if (recordUndo) _recordUndoImmediate();
    postEqEnabled = enabled;
    if (pushNow) {
      _syncAndPersist(immediatePush: true, recordUndo: false);
    }
  }

  void clearPostEqLayer({bool recordUndo = true, bool pushNow = true}) {
    if (recordUndo) _recordUndoImmediate();
    postEqEnabled = false;
    postEqName = 'None';
    postEqBands = [];
    if (pushNow) {
      _syncAndPersist(immediatePush: true, recordUndo: false);
    }
  }

  double evaluatePostEqDb(double freqHz) {
    if (!postEqEnabled || postEqBands.isEmpty) return 0.0;
    double sum = 0.0;
    for (final b in postEqBands) {
      sum += evaluateFilterDb(b, freqHz);
    }
    return sum.isFinite ? sum.clamp(-24.0, 24.0) : 0.0;
  }

  List<double> computePostEqGains() {
    if (!postEqEnabled || postEqBands.isEmpty) {
      return List<double>.filled(preEqBandCount, 0.0);
    }
    return List<double>.generate(preEqBandCount, (i) {
      return evaluatePostEqDb(_preEqCenters[i]).clamp(-24.0, 24.0);
    });
  }

  // ─── Volume-Reactive ISO Equal-Loudness Contour ────────────────────────────

  void setEqualLoudness({bool? enabled, double? strength, double? refRatio}) {
    if (enabled != null) equalLoudnessEnabled = enabled;
    if (strength != null) equalLoudnessStrength = safeFiniteDouble(strength, 0.0, 1.0, equalLoudnessStrength);
    if (refRatio != null) equalLoudnessRefRatio = safeFiniteDouble(refRatio, 0.3, 1.0, equalLoudnessRefRatio);
    _syncAndPersist(immediatePush: true);
  }

  double evaluateEqualLoudnessDb(double freqHz) {
    if (!equalLoudnessEnabled || equalLoudnessStrength <= 0.01) return 0.0;
    if (musicVolumeRatio >= equalLoudnessRefRatio) return 0.0;
    final quietFactor = ((equalLoudnessRefRatio - musicVolumeRatio) / equalLoudnessRefRatio).clamp(0.0, 1.0);
    final f = freqHz.clamp(20.0, 20000.0);
    double boost = 0.0;
    if (f < 220.0) {
      final t = (math.log(220.0 / f) / math.log(220.0 / 28.0)).clamp(0.0, 1.0);
      boost += 9.0 * equalLoudnessStrength * quietFactor * math.pow(t, 1.15);
    }
    if (f > 3500.0) {
      final t = (math.log(f / 3500.0) / math.log(16000.0 / 3500.0)).clamp(0.0, 1.0);
      boost += 4.2 * equalLoudnessStrength * quietFactor * math.pow(t, 1.25);
    }
    return boost.isFinite ? boost.clamp(0.0, 12.0) : 0.0;
  }

  // ─── Hardware Virtualizer & Audiogram Ear Calibration ──────────────────────

  void setVirtualizer({bool? enabled, double? strengthPct}) {
    if (enabled != null) virtualizerEnabled = enabled;
    if (strengthPct != null) virtualizerStrengthPct = safeFiniteDouble(strengthPct, 0.0, 100.0, virtualizerStrengthPct);
    _syncAndPersist(immediatePush: true);
  }

  Future<void> applyAudiogramCalibration(List<double> leftOffsetsDb, List<double> rightOffsetsDb) async {
    _recordUndoImmediate();
    final n = calibrationFreqsHz.length;
    final leftFilters = <ParametricFilter>[];
    final rightFilters = <ParametricFilter>[];
    double maxGain = 0.0;

    for (int i = 0; i < n; i++) {
      final gL = safeFiniteDouble(i < leftOffsetsDb.length ? leftOffsetsDb[i] : 0.0, -12.0, 12.0, 0.0);
      final gR = safeFiniteDouble(i < rightOffsetsDb.length ? rightOffsetsDb[i] : 0.0, -12.0, 12.0, 0.0);
      if (gL > maxGain) maxGain = gL;
      if (gR > maxGain) maxGain = gR;
      leftFilters.add(ParametricFilter(id: 'cal-l-$i', freq: calibrationFreqsHz[i], gain: gL, q: 1.35, type: 'peaking'));
      rightFilters.add(ParametricFilter(id: 'cal-r-$i', freq: calibrationFreqsHz[i], gain: gR, q: 1.35, type: 'peaking'));
    }

    consoleMode = EqConsoleMode.custom;
    channelSplitMode = true;
    editingChannel = 'L';
    _consoleBanks[EqConsoleMode.custom] = leftFilters;
    _consoleBanksRight[EqConsoleMode.custom] = rightFilters;
    if (maxGain > 0.5) {
      preampDb = (-maxGain).clamp(-24.0, 0.0);
    }
    activePresetName = 'Audiogram L/R';
    selectedBandId = leftFilters.firstOrNull?.id;
    await _syncAndPersist(immediatePush: true);
  }

  // ─── Undo / Redo History (25 Steps) ───────────────────────────────────────

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  void _recordUndoImmediate() {
    if (_undoRestoring) return;
    final snap = exportCoreDspSnapshot();
    _undoStack.add(snap);
    if (_undoStack.length > 25) _undoStack.removeAt(0);
    _redoStack.clear();
    _lastUndoCheckpoint = snap;
    _lastUndoAt = DateTime.now();
  }

  void _maybePushUndoCheckpoint() {
    if (_undoRestoring) return;
    final current = exportCoreDspSnapshot();
    if (_lastUndoCheckpoint == null) {
      _lastUndoCheckpoint = current;
      return;
    }
    final elapsedMs = DateTime.now().difference(_lastUndoAt).inMilliseconds;
    if (elapsedMs >= 650) {
      _undoStack.add(_lastUndoCheckpoint!);
      if (_undoStack.length > 25) _undoStack.removeAt(0);
      _redoStack.clear();
      _lastUndoAt = DateTime.now();
    }
    _lastUndoCheckpoint = current;
  }

  Future<void> undo() async {
    if (_undoStack.isEmpty) return;
    _undoRestoring = true;
    try {
      _redoStack.add(exportCoreDspSnapshot());
      if (_redoStack.length > 25) _redoStack.removeAt(0);
      final prev = _undoStack.removeLast();
      await applyConfigMap(prev, preserveRoutingPrefs: true, keepActiveSourceLabel: true);
      _lastUndoCheckpoint = exportCoreDspSnapshot();
    } finally {
      _undoRestoring = false;
    }
  }

  Future<void> redo() async {
    if (_redoStack.isEmpty) return;
    _undoRestoring = true;
    try {
      _undoStack.add(exportCoreDspSnapshot());
      if (_undoStack.length > 25) _undoStack.removeAt(0);
      final next = _redoStack.removeLast();
      await applyConfigMap(next, preserveRoutingPrefs: true, keepActiveSourceLabel: true);
      _lastUndoCheckpoint = exportCoreDspSnapshot();
    } finally {
      _undoRestoring = false;
    }
  }

  // ─── Theme, L/R Channel Split, Band Solo & Ghost Curve ────────────────────

  void setThemeMode(StudioThemeMode mode) {
    if (themeMode == mode) return;
    themeMode = mode;
    _syncAndPersist();
  }

  void setChannelSplitMode(bool enabled) {
    if (channelSplitMode == enabled) return;
    _recordUndoImmediate();
    if (enabled) {
      // Seed Right banks cleanly from current Left banks when enabling dual-channel EQ
      for (final mode in EqConsoleMode.values) {
        _consoleBanksRight[mode] = _consoleBanks[mode]!.map((b) => b.copy()).toList();
      }
    } else {
      editingChannel = 'L';
    }
    channelSplitMode = enabled;
    soloBandId = null;
    selectedBandId = parametricBands.firstOrNull?.id;
    _syncAndPersist(immediatePush: true);
  }

  void setEditingChannel(String channel) {
    if (channel != 'L' && channel != 'R') return;
    if (editingChannel == channel) return;
    editingChannel = channel;
    soloBandId = null;
    selectedBandId = parametricBands.firstOrNull?.id;
    notifyListeners();
  }

  void toggleSoloBand(String bandId) {
    soloBandId = (soloBandId == bandId) ? null : bandId;
    _syncAndPersist(immediatePush: true);
  }

  void setShowGhostCurve(bool show) {
    if (showGhostCurve == show) return;
    showGhostCurve = show;
    notifyListeners();
  }

  // ─── Multi-Console Management ──────────────────────────────────────────────

  void setConsoleMode(EqConsoleMode mode) {
    if (consoleMode == mode) return;
    _recordUndoImmediate();
    consoleMode = mode;
    soloBandId = null;
    selectedBandId = parametricBands.firstOrNull?.id;
    _syncAndPersist(immediatePush: true);
  }

  ParametricFilter? get selectedBand {
    if (parametricBands.isEmpty) return null;
    return parametricBands.firstWhere(
      (b) => b.id == selectedBandId,
      orElse: () => parametricBands.first,
    );
  }

  void selectBand(String id) {
    if (selectedBandId == id) return;
    selectedBandId = id;
    notifyListeners();
  }

  void addBand({double freq = 1000, double gain = 0}) {
    _recordUndoImmediate();
    if (consoleMode != EqConsoleMode.custom) {
      _consoleBanks[EqConsoleMode.custom] = _consoleBanks[consoleMode]!.map((b) => b.copy()).toList();
      _consoleBanksRight[EqConsoleMode.custom] = _consoleBanksRight[consoleMode]!.map((b) => b.copy()).toList();
      consoleMode = EqConsoleMode.custom;
    }
    if (parametricBands.length >= 20) return;
    final band = ParametricFilter(
      id: 'b-${++_bandCounter}',
      freq: safeFiniteDouble(freq, 20.0, 20000.0, 1000.0),
      gain: safeFiniteDouble(gain, -24.0, 24.0, 0.0),
      q: 1.4,
      type: 'peaking',
    );
    parametricBands.add(band);
    parametricBands.sort((a, b) => a.freq.compareTo(b.freq));
    selectedBandId = band.id;
    _syncAndPersist(immediatePush: true);
  }

  void removeBand(String id) {
    _recordUndoImmediate();
    if (consoleMode != EqConsoleMode.custom) {
      _consoleBanks[EqConsoleMode.custom] = _consoleBanks[consoleMode]!.map((b) => b.copy()).toList();
      _consoleBanksRight[EqConsoleMode.custom] = _consoleBanksRight[consoleMode]!.map((b) => b.copy()).toList();
      consoleMode = EqConsoleMode.custom;
    }
    parametricBands.removeWhere((b) => b.id == id);
    if (soloBandId == id) soloBandId = null;
    if (selectedBandId == id) {
      selectedBandId = parametricBands.firstOrNull?.id;
    }
    _syncAndPersist(immediatePush: true);
  }

  void updateBand(
    String id, {
    double? freq,
    double? gain,
    double? q,
    String? type,
    bool? enabled,
  }) {
    final idx = parametricBands.indexWhere((b) => b.id == id);
    if (idx == -1) return;
    final b = parametricBands[idx];
    if (freq != null) b.freq = safeFiniteDouble(freq, 20.0, 20000.0, b.freq);
    if (gain != null) b.gain = safeFiniteDouble(gain, -24.0, 24.0, b.gain);
    if (q != null) b.q = safeFiniteDouble(q, 0.1, 18.0, b.q);
    if (type != null) {
      b.type = normalizeFilterType(type);
      if (!kGainBearingFilterTypes.contains(b.type)) {
        b.gain = 0.0;
      }
    }
    if (enabled != null) b.enabled = enabled;
    _syncAndPersist();
  }

  void resetActiveConsoleFlat({bool recordUndo = true, bool pushNow = true}) {
    if (recordUndo) _recordUndoImmediate();
    switch (consoleMode) {
      case EqConsoleMode.band7:
        parametricBands = _buildBank(freqs7, 1.25, editingChannel == 'R' ? 'c7r' : 'c7');
        break;
      case EqConsoleMode.band10:
        parametricBands = _buildBank(freqs10, 1.41, editingChannel == 'R' ? 'c10r' : 'c10');
        break;
      case EqConsoleMode.band12:
        parametricBands = _buildBank(freqs12, 1.55, editingChannel == 'R' ? 'c12r' : 'c12');
        break;
      case EqConsoleMode.band31:
        parametricBands = _buildBank(freqs31, 4.3, editingChannel == 'R' ? 'c31r' : 'c31');
        break;
      case EqConsoleMode.custom:
        parametricBands = _buildBank(freqs10, 1.2, editingChannel == 'R' ? 'custr' : 'cust');
        break;
    }
    soloBandId = null;
    selectedBandId = parametricBands.firstOrNull?.id;
    if (pushNow) {
      _syncAndPersist(immediatePush: true, recordUndo: false);
    }
  }

  bool get hasNonNeutralSettings {
    if (preampDb.abs() > 0.05 || volumeBoostDb > 0.05 || balance.abs() > 0.02) return true;
    if (bassEnabled && (bassGainDb.abs() > 0.05 || subRumbleGuard)) return true;
    if (mbcEnabled) return true;
    return parametricBands.any((b) => b.gain.abs() > 0.05 || !b.enabled || (b.type != 'peaking'));
  }

  bool get hasActiveConsoleEdits =>
      parametricBands.any((b) => b.gain.abs() > 0.05 || !b.enabled || b.type != 'peaking');

  // ─── Headroom, Clipping Warning & Auto-Compensation ────────────────────────

  double computeMaxCurveBoostDb() {
    double peak = 0.0;
    for (int i = 0; i < 48; i++) {
      final f = 20.0 * math.pow(1000.0, i / 47.0);
      final g = evaluateCompositeDb(f, includePreamp: false);
      if (g > peak) peak = g;
    }
    return peak;
  }

  double computeEstimatedPeakDb() {
    return preampDb + volumeBoostDb + computeMaxCurveBoostDb();
  }

  bool get hasClippingRisk => computeEstimatedPeakDb() > 0.5 && !limiterEnabled;
  bool get hasHeavyLimitingRisk => computeEstimatedPeakDb() > 10.0 && limiterEnabled;

  void autoCompensatePreamp() {
    _recordUndoImmediate();
    final peakAboveZero = computeMaxCurveBoostDb() + volumeBoostDb;
    setPreamp((-peakAboveZero).clamp(-24.0, 0.0));
  }

  // ─── A/B Comparison (Parameter Swap without Recreating Effect) ────────────

  Map<String, dynamic> exportCoreDspSnapshot() => {
        'consoleMode': consoleMode.key,
        'preamp': double.parse(preampDb.toStringAsFixed(2)),
        'volumeBoostDb': double.parse(volumeBoostDb.toStringAsFixed(2)),
        'balance': double.parse(balance.toStringAsFixed(2)),
        'preEqEnabled': preEqEnabled,
        'channelSplitMode': channelSplitMode,
        'editingChannel': editingChannel,
        'postEqEnabled': postEqEnabled,
        'postEqName': postEqName,
        'postEqBands': postEqBands.map((b) => b.toJson()).toList(),
        'equalLoudnessEnabled': equalLoudnessEnabled,
        'equalLoudnessStrength': equalLoudnessStrength,
        'equalLoudnessRefRatio': equalLoudnessRefRatio,
        'virtualizerEnabled': virtualizerEnabled,
        'virtualizerStrengthPct': virtualizerStrengthPct,
        'bands': parametricBands.map((b) => b.toJson()).toList(),
        'banks': _consoleBanks.map((k, v) => MapEntry(k.key, v.map((b) => b.toJson()).toList())),
        'rightBanks': _consoleBanksRight.map((k, v) => MapEntry(k.key, v.map((b) => b.toJson()).toList())),
        'bassEnabled': bassEnabled,
        'bassGainDb': double.parse(bassGainDb.toStringAsFixed(2)),
        'bassCutoffHz': bassCutoffHz.roundToDouble(),
        'bassShape': bassShape,
        'bassQ': double.parse(bassQ.toStringAsFixed(2)),
        'subRumbleGuard': subRumbleGuard,
        'subRumbleHz': subRumbleHz.roundToDouble(),
        'mbcEnabled': mbcEnabled,
        'mbcBands': mbcBands.map((b) => b.toJson()).toList(),
        'mbcThresholdDb': mbcThresholdDb,
        'mbcRatio': mbcRatio,
        'mbcKneeDb': mbcKneeDb,
        'mbcAttackMs': mbcAttackMs,
        'mbcReleaseMs': mbcReleaseMs,
        'mbcPreGainDb': mbcPreGainDb,
        'mbcPostGainDb': mbcPostGainDb,
        'limiterEnabled': limiterEnabled,
        'limiterThresholdDb': limiterThresholdDb,
      };

  void storeSlot(String slot) {
    if (slot != 'A' && slot != 'B') return;
    _abSlots[slot] = exportCoreDspSnapshot();
    _cachedGhostSig = null;
    notifyListeners();
  }

  Future<void> switchToSlot(String slot) async {
    if (slot != 'A' && slot != 'B') return;
    if (activeSlot == slot) return;
    _abSlots[activeSlot] = exportCoreDspSnapshot();
    activeSlot = slot;
    _cachedGhostSig = null;
    final target = _abSlots[slot];
    if (target != null) {
      await applyConfigMap(target, preserveRoutingPrefs: true);
    }
  }

  bool get hasGhostSlotCurve {
    if (!showGhostCurve) return false;
    final otherKey = activeSlot == 'A' ? 'B' : 'A';
    final other = _abSlots[otherKey];
    if (other == null) return false;
    _refreshGhostCache(otherKey, other);
    if (_ghostPreamp != preampDb) return true;
    if (_ghostBands.length != parametricBands.length) return true;
    for (int i = 0; i < _ghostBands.length; i++) {
      if ((_ghostBands[i].gain - parametricBands[i].gain).abs() > 0.05 ||
          (_ghostBands[i].freq - parametricBands[i].freq).abs() > 1.0) {
        return true;
      }
    }
    return false;
  }

  void _refreshGhostCache(String otherKey, Map<String, dynamic> other) {
    final sig = '$otherKey|${other.hashCode}';
    if (_cachedGhostSig == sig) return;
    _cachedGhostSig = sig;
    _ghostPreamp = safeFiniteDouble(other['preamp'], -24.0, 24.0, 0.0);
    final raw = other['bands'];
    if (raw is List) {
      _ghostBands = raw
          .take(20)
          .whereType<Map>()
          .toList()
          .asMap()
          .entries
          .map((e) => ParametricFilter.fromJson(Map<String, dynamic>.from(e.value), e.key))
          .toList();
    } else {
      _ghostBands = const [];
    }
  }

  double evaluateOtherSlotDb(double freqHz) {
    final otherKey = activeSlot == 'A' ? 'B' : 'A';
    final other = _abSlots[otherKey];
    if (other == null) return 0.0;
    _refreshGhostCache(otherKey, other);
    double sum = _ghostPreamp;
    for (final b in _ghostBands) {
      sum += evaluateFilterDb(b, freqHz);
    }
    return sum.isFinite ? sum.clamp(-30.0, 30.0) : 0.0;
  }

  // ─── Bass Tuner & Volume Booster Setters ───────────────────────────────────

  void setVolumeBoost(double db) {
    volumeBoostDb = safeFiniteDouble(db, 0.0, 20.0, volumeBoostDb);
    _syncAndPersist();
  }

  void setBassTuner({
    bool? enabled,
    double? gainDb,
    double? cutoffHz,
    String? shape,
    double? q,
    bool? rumbleGuard,
    double? rumbleHz,
  }) {
    if (enabled != null) bassEnabled = enabled;
    if (gainDb != null) bassGainDb = safeFiniteDouble(gainDb, -24.0, 24.0, bassGainDb);
    if (cutoffHz != null) bassCutoffHz = safeFiniteDouble(cutoffHz, 25.0, 250.0, bassCutoffHz);
    if (shape != null && (shape == 'shelf' || shape == 'punch')) bassShape = shape;
    if (q != null) bassQ = safeFiniteDouble(q, 0.4, 2.5, bassQ);
    if (rumbleGuard != null) subRumbleGuard = rumbleGuard;
    if (rumbleHz != null) subRumbleHz = safeFiniteDouble(rumbleHz, 18.0, 65.0, subRumbleHz);
    _syncAndPersist();
  }

  void resetAll() {
    preampDb = 0.0;
    volumeBoostDb = 0.0;
    balance = 0.0;
    preEqEnabled = true;
    postEqEnabled = false;
    postEqName = 'None';
    postEqBands = [];
    equalLoudnessEnabled = false;
    virtualizerEnabled = false;
    virtualizerStrengthPct = 0.0;
    channelSplitMode = false;
    editingChannel = 'L';
    soloBandId = null;
    activePresetName = 'Reference Flat';
    _consoleBanks[EqConsoleMode.band7] = _buildBank(freqs7, 1.25, 'c7');
    _consoleBanks[EqConsoleMode.band10] = _buildBank(freqs10, 1.41, 'c10');
    _consoleBanks[EqConsoleMode.band12] = _buildBank(freqs12, 1.55, 'c12');
    _consoleBanks[EqConsoleMode.band31] = _buildBank(freqs31, 4.3, 'c31');
    _consoleBanks[EqConsoleMode.custom] = _buildBank(freqs10, 1.2, 'cust');
    _consoleBanksRight[EqConsoleMode.band7] = _buildBank(freqs7, 1.25, 'c7r');
    _consoleBanksRight[EqConsoleMode.band10] = _buildBank(freqs10, 1.41, 'c10r');
    _consoleBanksRight[EqConsoleMode.band12] = _buildBank(freqs12, 1.55, 'c12r');
    _consoleBanksRight[EqConsoleMode.band31] = _buildBank(freqs31, 4.3, 'c31r');
    _consoleBanksRight[EqConsoleMode.custom] = _buildBank(freqs10, 1.2, 'custr');
    selectedBandId = parametricBands.firstOrNull?.id;
    bassEnabled = true;
    bassGainDb = 0.0;
    bassCutoffHz = 90.0;
    bassShape = 'shelf';
    bassQ = 0.85;
    subRumbleGuard = false;
    subRumbleHz = 28.0;
    mbcEnabled = false;
    mbcBands = [
      MbcBandSetting(cutoffHz: 220.0),
      MbcBandSetting(cutoffHz: 3200.0),
      MbcBandSetting(cutoffHz: 20000.0),
    ];
    mbcThresholdDb = -18.0;
    mbcRatio = 3.0;
    mbcKneeDb = 8.0;
    mbcAttackMs = 12.0;
    mbcReleaseMs = 200.0;
    mbcPreGainDb = 0.0;
    mbcPostGainDb = 0.0;
    limiterEnabled = true;
    limiterThresholdDb = -1.0;
    activeProfileSource = manualOverrideActive ? 'Manual Override' : 'Manual';
    _syncAndPersist(immediatePush: true);
  }

  // ─── Exact Biquad Frequency Response Math (48 kHz Reference) ───────────────

  static double evaluateFilterDb(ParametricFilter filter, double freqHz) {
    if (!filter.enabled) return 0.0;
    if (!freqHz.isFinite || !filter.freq.isFinite || !filter.gain.isFinite || !filter.q.isFinite) {
      return 0.0;
    }
    const double fs = 48000.0;
    final double f0 = filter.freq.clamp(18.0, 20000.0);
    final double q = filter.q.clamp(0.1, 18.0);
    final double w0 = 2.0 * math.pi * f0 / fs;
    final double cosW0 = math.cos(w0);
    final double sinW0 = math.sin(w0);
    final double alpha = sinW0 / (2.0 * q);
    final double aLin = math.pow(10.0, filter.gain / 40.0).toDouble();

    double b0 = 1, b1 = 0, b2 = 0, a0 = 1, a1 = 0, a2 = 0;

    switch (filter.type) {
      case 'peaking':
        b0 = 1.0 + alpha * aLin;
        b1 = -2.0 * cosW0;
        b2 = 1.0 - alpha * aLin;
        a0 = 1.0 + alpha / aLin;
        a1 = -2.0 * cosW0;
        a2 = 1.0 - alpha / aLin;
        break;
      case 'lowshelf':
        final alphaShelf = sinW0 / (2.0 * q.clamp(0.4, 2.0));
        final twoSqrtA = 2.0 * math.sqrt(aLin) * alphaShelf;
        b0 = aLin * ((aLin + 1.0) - (aLin - 1.0) * cosW0 + twoSqrtA);
        b1 = 2.0 * aLin * ((aLin - 1.0) - (aLin + 1.0) * cosW0);
        b2 = aLin * ((aLin + 1.0) - (aLin - 1.0) * cosW0 - twoSqrtA);
        a0 = (aLin + 1.0) + (aLin - 1.0) * cosW0 + twoSqrtA;
        a1 = -2.0 * ((aLin - 1.0) + (aLin + 1.0) * cosW0);
        a2 = (aLin + 1.0) + (aLin - 1.0) * cosW0 - twoSqrtA;
        break;
      case 'highshelf':
        final alphaShelf = sinW0 / (2.0 * q.clamp(0.4, 2.0));
        final twoSqrtA = 2.0 * math.sqrt(aLin) * alphaShelf;
        b0 = aLin * ((aLin + 1.0) + (aLin - 1.0) * cosW0 + twoSqrtA);
        b1 = -2.0 * aLin * ((aLin - 1.0) + (aLin + 1.0) * cosW0);
        b2 = aLin * ((aLin + 1.0) + (aLin - 1.0) * cosW0 - twoSqrtA);
        a0 = (aLin + 1.0) - (aLin - 1.0) * cosW0 + twoSqrtA;
        a1 = 2.0 * ((aLin - 1.0) - (aLin + 1.0) * cosW0);
        a2 = (aLin + 1.0) - (aLin - 1.0) * cosW0 - twoSqrtA;
        break;
      case 'highpass':
        b0 = (1.0 + cosW0) / 2.0;
        b1 = -(1.0 + cosW0);
        b2 = (1.0 + cosW0) / 2.0;
        a0 = 1.0 + alpha;
        a1 = -2.0 * cosW0;
        a2 = 1.0 - alpha;
        break;
      case 'lowpass':
        b0 = (1.0 - cosW0) / 2.0;
        b1 = 1.0 - cosW0;
        b2 = (1.0 - cosW0) / 2.0;
        a0 = 1.0 + alpha;
        a1 = -2.0 * cosW0;
        a2 = 1.0 - alpha;
        break;
      case 'bandpass':
        b0 = alpha;
        b1 = 0.0;
        b2 = -alpha;
        a0 = 1.0 + alpha;
        a1 = -2.0 * cosW0;
        a2 = 1.0 - alpha;
        break;
      case 'notch':
        b0 = 1.0;
        b1 = -2.0 * cosW0;
        b2 = 1.0;
        a0 = 1.0 + alpha;
        a1 = -2.0 * cosW0;
        a2 = 1.0 - alpha;
        break;
      default:
        return 0.0;
    }

    final b0n = b0 / a0;
    final b1n = b1 / a0;
    final b2n = b2 / a0;
    final a1n = a1 / a0;
    final a2n = a2 / a0;

    final omega = 2.0 * math.pi * freqHz.clamp(10.0, 23900.0) / fs;
    final sinHalf = math.sin(omega / 2.0);
    final phi = sinHalf * sinHalf;

    final num = math.pow(b0n + b1n + b2n, 2) -
        4.0 * (b0n * b1n + 4.0 * b0n * b2n + b1n * b2n) * phi +
        16.0 * b0n * b2n * phi * phi;
    final den = math.pow(1.0 + a1n + a2n, 2) -
        4.0 * (a1n + 4.0 * a2n + a1n * a2n) * phi +
        16.0 * a2n * phi * phi;

    if (den <= 1e-12 || num <= 1e-12) return -48.0;
    final magDb = 10.0 * (math.log(num / den) / math.ln10);
    return magDb.isFinite ? magDb.clamp(-36.0, 36.0) : 0.0;
  }

  List<ParametricFilter> get _bassTunerFilters {
    if (!bassEnabled) return const [];
    final filters = <ParametricFilter>[];
    if (bassGainDb.abs() > 0.05) {
      filters.add(ParametricFilter(
        id: 'bass-tuner',
        freq: bassCutoffHz,
        gain: bassGainDb,
        q: bassQ,
        type: bassShape == 'punch' ? 'peaking' : 'lowshelf',
      ));
    }
    if (subRumbleGuard) {
      filters.add(ParametricFilter(
        id: 'bass-hpf',
        freq: subRumbleHz,
        gain: 0,
        q: 0.707,
        type: 'highpass',
      ));
    }
    return filters;
  }

  double evaluateCompositeDb(
    double freqHz, {
    bool includePreamp = true,
    bool includePostEq = true,
    bool? useRightChannel,
  }) {
    double sum = includePreamp ? preampDb : 0.0;
    final List<ParametricFilter> bands = useRightChannel == null
        ? parametricBands
        : (useRightChannel ? _consoleBanksRight[consoleMode]! : _consoleBanks[consoleMode]!);
    if (preEqEnabled) {
      for (final b in bands) {
        sum += evaluateFilterDb(b, freqHz);
      }
      for (final bf in _bassTunerFilters) {
        sum += evaluateFilterDb(bf, freqHz);
      }
      sum += evaluateEqualLoudnessDb(freqHz);
    }
    if (includePostEq && postEqEnabled) {
      sum += evaluatePostEqDb(freqHz);
    }
    return sum.isFinite ? sum.clamp(-30.0, 30.0) : 0.0;
  }

  List<double> _computePreEqGainsForBank(List<ParametricFilter> bank) {
    final solo = soloBandId != null ? bank.where((b) => b.id == soloBandId).firstOrNull : null;
    if (solo != null) {
      final halfBw = (0.7 / solo.q.clamp(0.25, 8.0)).clamp(0.22, 2.2);
      return List<double>.generate(preEqBandCount, (i) {
        final f = _preEqCenters[i];
        final oct = (math.log(f / solo.freq) / math.ln2).abs();
        if (oct <= halfBw) {
          return evaluateFilterDb(solo, f).clamp(-24.0, 24.0);
        }
        final ratio = ((oct - halfBw) / halfBw).clamp(0.0, 1.0);
        return (-24.0 * ratio).clamp(-24.0, 24.0);
      });
    }
    return List<double>.generate(preEqBandCount, (i) {
      double sum = 0.0;
      final f = _preEqCenters[i];
      for (final b in bank) {
        sum += evaluateFilterDb(b, f);
      }
      for (final bf in _bassTunerFilters) {
        sum += evaluateFilterDb(bf, f);
      }
      sum += evaluateEqualLoudnessDb(f);
      return sum.isFinite ? sum.clamp(-24.0, 24.0) : 0.0;
    });
  }

  List<double> computePreEqGains() => _computePreEqGainsForBank(_consoleBanks[consoleMode]!);

  List<double> computePreEqGainsRight() => _computePreEqGainsForBank(_consoleBanksRight[consoleMode]!);

  // ─── Throttled Native Sync & Persistence ───────────────────────────────────

  Future<void> _syncAndPersist({bool immediatePush = false, bool recordUndo = true}) async {
    if (recordUndo) _maybePushUndoCheckpoint();
    notifyListeners();
    if (immediatePush) {
      _pushThrottle?.cancel();
      _pendingPush = false;
      await _pushConfigNow();
    } else {
      _scheduleThrottledPush();
    }
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 350), _saveActiveState);
  }

  void _scheduleThrottledPush() {
    final elapsed = DateTime.now().difference(_lastPushTime).inMilliseconds;
    if (elapsed >= 28 && !(_pushThrottle?.isActive ?? false)) {
      _pushConfigNow();
      return;
    }
    _pendingPush = true;
    _pushThrottle ??= Timer(const Duration(milliseconds: 28), () {
      _pushThrottle = null;
      if (_pendingPush) {
        _pendingPush = false;
        _pushConfigNow();
      }
    });
  }

  Future<void> _pushConfigNow() async {
    _lastPushTime = DateTime.now();
    final payload = {
      'bypassed': bypassed,
      'globalMixMode': globalMixMode,
      'preampDb': preampDb,
      'volumeBoostDb': volumeBoostDb,
      'balance': balance,
      'preEqEnabled': preEqEnabled,
      'channelSplitMode': channelSplitMode,
      'postEqEnabled': postEqEnabled,
      'fftEnabled': fftEnabled,
      'activePresetName': activePresetName,
      'preEqGains': computePreEqGains(),
      'preEqGainsRight': computePreEqGainsRight(),
      'postEqGains': computePostEqGains(),
      'mbcEnabled': mbcEnabled,
      'mbcBands': mbcBands.map((b) => b.toJson()).toList(),
      'mbcThresholdDb': mbcThresholdDb,
      'mbcRatio': mbcRatio,
      'mbcKneeDb': mbcKneeDb,
      'mbcAttackMs': mbcAttackMs,
      'mbcReleaseMs': mbcReleaseMs,
      'mbcPreGainDb': mbcPreGainDb,
      'mbcPostGainDb': mbcPostGainDb,
      'limiterEnabled': limiterEnabled,
      'limiterThresholdDb': limiterThresholdDb,
      'limiterRatio': limiterRatio,
      'limiterAttackMs': limiterAttackMs,
      'limiterReleaseMs': limiterReleaseMs,
      'limiterPostGainDb': limiterPostGainDb,
      'virtualizerEnabled': virtualizerEnabled,
      'virtualizerStrength': (virtualizerStrengthPct * 10.0).round().clamp(0, 1000),
    };
    try {
      await _channel.invokeMethod('updateDspConfig', payload);
    } catch (_) {}
  }

  Map<String, dynamic> exportConfigMap() => {
        'version': 6,
        'themeMode': themeMode.key,
        'activePresetName': activePresetName,
        'globalMixMode': globalMixMode,
        'autoSwitchByRoute': autoSwitchByRoute,
        'autoSwitchByApp': autoSwitchByApp,
        'manualOverrideActive': manualOverrideActive,
        'fallbackProfileName': fallbackProfileName,
        'routeBindings': routeBindings,
        'deviceBindings': deviceBindings,
        'appBindings': appBindings,
        'knownProductNames': knownProductNames,
        'knownAppPackages': knownAppPackages,
        'gamingMode': gamingConfig.toMap(),
        if (_preGamingDartBackup != null) 'preGamingDartBackup': _preGamingDartBackup,
        if (pipelineBaseline != null) 'pipelineBaseline': pipelineBaseline!.toJson(),
        if (pipelineOptimized != null) 'pipelineOptimized': pipelineOptimized!.toJson(),
        if (acousticBaseline != null) 'acousticBaseline': acousticBaseline!.toJson(),
        if (acousticOptimized != null) 'acousticOptimized': acousticOptimized!.toJson(),
        ...exportCoreDspSnapshot(),
      };

  String exportFullStudioBackupJson() {
    final bundle = {
      'type': 'soundforge_full_backup',
      'version': 6,
      'activeConfig': exportConfigMap(),
      'savedPresets': savedPresets.map((p) => p.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(bundle);
  }

  Future<void> importFullStudioBackup(String rawText) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) throw Exception('Select or paste a valid .soundforge.json backup.');
    if (trimmed.length > 512 * 1024) throw Exception('Backup file exceeds 512 KB limit.');
    final decoded = jsonDecode(trimmed);
    if (decoded is! Map<String, dynamic>) throw Exception('Invalid JSON backup structure.');

    if (decoded['savedPresets'] is List) {
      savedPresets = (decoded['savedPresets'] as List)
          .whereType<Map>()
          .take(64)
          .map((e) => DspPreset.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      await _persistPresets();
    }

    final cfg = decoded['activeConfig'] is Map
        ? Map<String, dynamic>.from(decoded['activeConfig'] as Map)
        : decoded;
    await applyConfigMap(cfg, preserveRoutingPrefs: false);
  }

  Future<void> applyPreset(DspPreset preset) async {
    await applyConfigMap(
      preset.config,
      preserveRoutingPrefs: true,
      presetName: preset.name,
    );
  }

  Future<void> applyConfigMap(
    Map<String, dynamic> cfg, {
    bool preserveRoutingPrefs = false,
    bool keepActiveSourceLabel = false,
    String? presetName,
    bool skipNativePush = false,
  }) async {
    soloBandId = null;
    if (cfg['consoleMode'] is String) {
      consoleMode = EqConsoleModeMeta.fromKey(cfg['consoleMode'] as String);
    }
    if (cfg.containsKey('preamp')) preampDb = safeFiniteDouble(cfg['preamp'], -24.0, 24.0, preampDb);
    if (cfg.containsKey('volumeBoostDb')) volumeBoostDb = safeFiniteDouble(cfg['volumeBoostDb'], 0.0, 20.0, volumeBoostDb);
    if (cfg.containsKey('balance')) balance = safeFiniteDouble(cfg['balance'], -1.0, 1.0, balance);
    if (!preserveRoutingPrefs) {
      final schemaVersion = (cfg['version'] as num?)?.toInt() ?? 0;
      if (schemaVersion >= 5 && cfg['globalMixMode'] is bool) {
        globalMixMode = cfg['globalMixMode'] as bool;
      }
      if (cfg['themeMode'] is String) {
        themeMode = StudioThemeModeMeta.fromKey(cfg['themeMode'] as String);
      }
      if (cfg['autoSwitchByRoute'] is bool) autoSwitchByRoute = cfg['autoSwitchByRoute'] as bool;
      if (cfg['autoSwitchByApp'] is bool) autoSwitchByApp = cfg['autoSwitchByApp'] as bool;
      if (cfg['manualOverrideActive'] is bool) manualOverrideActive = cfg['manualOverrideActive'] as bool;
      if (cfg['fallbackProfileName'] is String && (cfg['fallbackProfileName'] as String).isNotEmpty) {
        fallbackProfileName = cfg['fallbackProfileName'] as String;
      }
      if (cfg['routeBindings'] is Map) {
        final rawBindings = cfg['routeBindings'] as Map;
        routeBindings = {
          for (final e in rawBindings.entries)
            if (e.key is String && e.value is String) e.key as String: e.value as String
        };
      }
      if (cfg['deviceBindings'] is Map) {
        final rawDev = cfg['deviceBindings'] as Map;
        deviceBindings = {
          for (final e in rawDev.entries)
            if (e.key is String && e.value is String) e.key as String: e.value as String
        };
      }
      if (cfg['appBindings'] is Map) {
        final rawApps = cfg['appBindings'] as Map;
        appBindings = {
          for (final e in rawApps.entries)
            if (e.key is String && e.value is String) e.key as String: e.value as String
        };
      }
      if (cfg['knownProductNames'] is List) {
        knownProductNames = (cfg['knownProductNames'] as List).whereType<String>().toList();
      }
      if (cfg['knownAppPackages'] is List) {
        knownAppPackages = (cfg['knownAppPackages'] as List).whereType<String>().toList();
      }
      if (cfg['gamingMode'] is Map) {
        gamingConfig = GamingModeConfig.fromMap(cfg['gamingMode'] as Map);
      }
      if (cfg['preGamingDartBackup'] is Map) {
        _preGamingDartBackup = Map<String, dynamic>.from(cfg['preGamingDartBackup'] as Map);
      }
      if (cfg['pipelineBaseline'] is Map) {
        pipelineBaseline = LatencyMeasurement.fromMap(cfg['pipelineBaseline'] as Map);
      }
      if (cfg['pipelineOptimized'] is Map) {
        pipelineOptimized = LatencyMeasurement.fromMap(cfg['pipelineOptimized'] as Map);
      }
      if (cfg['acousticBaseline'] is Map) {
        acousticBaseline = LatencyMeasurement.fromMap(cfg['acousticBaseline'] as Map);
      }
      if (cfg['acousticOptimized'] is Map) {
        acousticOptimized = LatencyMeasurement.fromMap(cfg['acousticOptimized'] as Map);
      }
    }
    if (cfg['channelSplitMode'] is bool) channelSplitMode = cfg['channelSplitMode'] as bool;
    if (cfg['editingChannel'] is String && (cfg['editingChannel'] == 'L' || cfg['editingChannel'] == 'R')) {
      editingChannel = cfg['editingChannel'] as String;
    }
    if (cfg['postEqEnabled'] is bool) postEqEnabled = cfg['postEqEnabled'] as bool;
    if (cfg['postEqName'] is String && (cfg['postEqName'] as String).isNotEmpty) {
      postEqName = cfg['postEqName'] as String;
    }
    if (cfg['postEqBands'] is List) {
      postEqBands = (cfg['postEqBands'] as List)
          .take(35)
          .whereType<Map>()
          .toList()
          .asMap()
          .entries
          .map((e) => ParametricFilter.fromJson(Map<String, dynamic>.from(e.value), e.key))
          .toList();
    }
    if (cfg['equalLoudnessEnabled'] is bool) equalLoudnessEnabled = cfg['equalLoudnessEnabled'] as bool;
    if (cfg.containsKey('equalLoudnessStrength')) {
      equalLoudnessStrength = safeFiniteDouble(cfg['equalLoudnessStrength'], 0.0, 1.5, equalLoudnessStrength);
    }
    if (cfg.containsKey('equalLoudnessRefRatio')) {
      equalLoudnessRefRatio = safeFiniteDouble(cfg['equalLoudnessRefRatio'], 0.3, 1.0, equalLoudnessRefRatio);
    }
    if (cfg['virtualizerEnabled'] is bool) virtualizerEnabled = cfg['virtualizerEnabled'] as bool;
    if (cfg.containsKey('virtualizerStrengthPct')) {
      virtualizerStrengthPct = safeFiniteDouble(cfg['virtualizerStrengthPct'], 0.0, 100.0, virtualizerStrengthPct);
    }
    if (presetName != null && presetName.isNotEmpty) {
      activePresetName = presetName;
    } else if (cfg['activePresetName'] is String && (cfg['activePresetName'] as String).isNotEmpty) {
      activePresetName = cfg['activePresetName'] as String;
    }
    if (cfg['preEqEnabled'] is bool) preEqEnabled = cfg['preEqEnabled'] as bool;

    if (cfg['rightBanks'] is Map) {
      final rawRight = cfg['rightBanks'] as Map;
      for (final mode in EqConsoleMode.values) {
        final rawList = rawRight[mode.key];
        if (rawList is List && rawList.isNotEmpty) {
          _consoleBanksRight[mode] = rawList
              .take(35)
              .whereType<Map>()
              .toList()
              .asMap()
              .entries
              .map((e) => ParametricFilter.fromJson(Map<String, dynamic>.from(e.value), e.key))
              .toList();
        }
      }
    }

    if (cfg['banks'] is Map) {
      final rawBanks = cfg['banks'] as Map;
      for (final mode in EqConsoleMode.values) {
        final rawList = rawBanks[mode.key];
        if (rawList is List && rawList.isNotEmpty) {
          _consoleBanks[mode] = rawList
              .take(35)
              .whereType<Map>()
              .toList()
              .asMap()
              .entries
              .map((e) => ParametricFilter.fromJson(Map<String, dynamic>.from(e.value), e.key))
              .toList();
        }
      }
    }

    if (cfg['bands'] is List) {
      final raw = cfg['bands'] as List;
      final parsed = raw
          .take(35)
          .whereType<Map>()
          .toList()
          .asMap()
          .entries
          .map((e) => ParametricFilter.fromJson(Map<String, dynamic>.from(e.value), e.key))
          .toList()
        ..sort((a, b) => a.freq.compareTo(b.freq));

      if (cfg['consoleMode'] == null) {
        if (parsed.length == 7) {
          consoleMode = EqConsoleMode.band7;
        } else if (parsed.length == 12) {
          consoleMode = EqConsoleMode.band12;
        } else if (parsed.length == 31) {
          consoleMode = EqConsoleMode.band31;
        } else {
          consoleMode = EqConsoleMode.custom;
        }
      }
      _consoleBanks[consoleMode] = parsed;
      if (!cfg.containsKey('rightBanks')) {
        _consoleBanksRight[consoleMode] = parsed.map((b) => b.copy()).toList();
      }
      selectedBandId = parametricBands.firstOrNull?.id;
    }

    if (cfg['bassEnabled'] is bool) bassEnabled = cfg['bassEnabled'] as bool;
    if (cfg.containsKey('bassGainDb')) bassGainDb = safeFiniteDouble(cfg['bassGainDb'], -24.0, 24.0, bassGainDb);
    if (cfg.containsKey('bassCutoffHz')) bassCutoffHz = safeFiniteDouble(cfg['bassCutoffHz'], 25.0, 250.0, bassCutoffHz);
    if (cfg['bassShape'] is String && (cfg['bassShape'] == 'shelf' || cfg['bassShape'] == 'punch')) {
      bassShape = cfg['bassShape'] as String;
    }
    if (cfg.containsKey('bassQ')) bassQ = safeFiniteDouble(cfg['bassQ'], 0.4, 2.5, bassQ);
    if (cfg['subRumbleGuard'] is bool) subRumbleGuard = cfg['subRumbleGuard'] as bool;
    if (cfg.containsKey('subRumbleHz')) subRumbleHz = safeFiniteDouble(cfg['subRumbleHz'], 18.0, 65.0, subRumbleHz);

    if (cfg['mbcEnabled'] is bool) mbcEnabled = cfg['mbcEnabled'] as bool;
    if (cfg.containsKey('mbcThresholdDb')) mbcThresholdDb = safeFiniteDouble(cfg['mbcThresholdDb'], -60.0, 0.0, mbcThresholdDb);
    if (cfg.containsKey('mbcRatio')) mbcRatio = safeFiniteDouble(cfg['mbcRatio'], 1.0, 20.0, mbcRatio);
    if (cfg.containsKey('mbcKneeDb')) mbcKneeDb = safeFiniteDouble(cfg['mbcKneeDb'], 0.0, 40.0, mbcKneeDb);
    if (cfg.containsKey('mbcAttackMs')) mbcAttackMs = safeFiniteDouble(cfg['mbcAttackMs'], 1.0, 500.0, mbcAttackMs);
    if (cfg.containsKey('mbcReleaseMs')) mbcReleaseMs = safeFiniteDouble(cfg['mbcReleaseMs'], 20.0, 1000.0, mbcReleaseMs);
    if (cfg.containsKey('mbcPreGainDb')) mbcPreGainDb = safeFiniteDouble(cfg['mbcPreGainDb'], -24.0, 24.0, mbcPreGainDb);
    if (cfg.containsKey('mbcPostGainDb')) mbcPostGainDb = safeFiniteDouble(cfg['mbcPostGainDb'], -24.0, 24.0, mbcPostGainDb);
    if (cfg['mbcBands'] is List && (cfg['mbcBands'] as List).length >= 3) {
      final rawB = cfg['mbcBands'] as List;
      final defs = [220.0, 3200.0, 20000.0];
      mbcBands = List<MbcBandSetting>.generate(3, (i) {
        final item = rawB[i];
        return item is Map
            ? MbcBandSetting.fromJson(Map<String, dynamic>.from(item), defs[i])
            : MbcBandSetting(cutoffHz: defs[i]);
      });
    } else if (cfg.containsKey('mbcThresholdDb') || cfg.containsKey('mbcRatio') || cfg.containsKey('mbcKneeDb')) {
      mbcBands = [
        MbcBandSetting(cutoffHz: 220.0, thresholdDb: mbcThresholdDb, ratio: mbcRatio, kneeDb: mbcKneeDb, attackMs: mbcAttackMs, releaseMs: mbcReleaseMs, preGainDb: mbcPreGainDb, postGainDb: mbcPostGainDb),
        MbcBandSetting(cutoffHz: 3200.0, thresholdDb: mbcThresholdDb, ratio: mbcRatio, kneeDb: mbcKneeDb, attackMs: mbcAttackMs, releaseMs: mbcReleaseMs, preGainDb: mbcPreGainDb, postGainDb: mbcPostGainDb),
        MbcBandSetting(cutoffHz: 20000.0, thresholdDb: mbcThresholdDb, ratio: mbcRatio, kneeDb: mbcKneeDb, attackMs: mbcAttackMs, releaseMs: mbcReleaseMs, preGainDb: mbcPreGainDb, postGainDb: mbcPostGainDb),
      ];
    }
    if (cfg['limiterEnabled'] is bool) limiterEnabled = cfg['limiterEnabled'] as bool;
    if (cfg.containsKey('limiterThresholdDb')) limiterThresholdDb = safeFiniteDouble(cfg['limiterThresholdDb'], -24.0, 0.0, limiterThresholdDb);

    if (!keepActiveSourceLabel) {
      activeProfileSource = manualOverrideActive ? 'Manual Override' : 'Manual';
    }

    selectedBandId = parametricBands.firstOrNull?.id;
    if (skipNativePush) {
      notifyListeners();
      unawaited(_saveActiveState());
    } else {
      await _syncAndPersist(immediatePush: true);
    }
  }

  Future<void> _saveActiveState() async {
    try {
      await _channel.invokeMethod('saveActiveStateJson', {'json': jsonEncode(exportConfigMap())});
    } catch (_) {}
  }

  Future<void> _loadSavedState() async {
    try {
      final raw = await _channel.invokeMethod<String>('loadActiveStateJson');
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          await applyConfigMap(decoded);
        } else {
          persistenceWarning = 'Saved DSP state had an unexpected format; recovered safely.';
        }
      }
    } catch (_) {
      persistenceWarning = 'Corrupt saved DSP state detected; recovered with safe defaults.';
    }
  }

  Future<void> _loadAiVault() async {
    try {
      final raw = await _channel.invokeMethod<String>('loadAiConfigJson');
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final migration = AiProviderConfig.fromJsonWithMigration(Map<String, dynamic>.from(decoded));
          aiConfig = migration.config;
          if (migration.migrated) {
            aiMigrationNotice = migration.notice;
            await _persistAiVault(aiConfig);
          }
        }
      }
    } catch (_) {}
  }

  void dismissAiMigrationNotice() {
    if (aiMigrationNotice == null) return;
    aiMigrationNotice = null;
    notifyListeners();
  }

  Future<void> saveAiConfig(AiProviderConfig next) async {
    if (next.providerId != aiConfig.providerId || next.baseUrl.trim() != aiConfig.baseUrl.trim()) {
      aiLastUsedModel = '';
      aiAvailableModels = const [];
    }
    aiConfig = next;
    aiError = null;
    notifyListeners();
    unawaited(_persistAiVault(next));
  }

  Future<void> _persistAiVault(AiProviderConfig next) async {
    try {
      await _channel.invokeMethod('saveAiConfigJson', {'json': jsonEncode(next.toJson())});
    } catch (_) {}
  }

  Future<void> clearAiApiKey() async {
    await saveAiConfig(aiConfig.copyWith(apiKey: ''));
  }

  void clearAiHistory() {
    aiHistory.clear();
    final idx = _activeSessionIndex();
    if (idx >= 0) {
      aiSessions[idx] = aiSessions[idx].copyWith(
        messages: <AiChatMessage>[],
        updatedAt: DateTime.now(),
        title: 'New Chat',
      );
      unawaited(_persistAiChats());
    }
    aiError = null;
    notifyListeners();
  }

  AiChatSession _ensureActiveAiSession() {
    if (aiSessions.isEmpty) {
      final now = DateTime.now();
      final created = AiChatSession(
        id: 'chat_${now.microsecondsSinceEpoch}',
        title: 'New Chat',
        createdAt: now,
        updatedAt: now,
        messages: <AiChatMessage>[],
      );
      aiSessions = [created];
      activeAiChatId = created.id;
      return created;
    }
    final idx = aiSessions.indexWhere((s) => s.id == activeAiChatId);
    if (idx >= 0) return aiSessions[idx];
    activeAiChatId = aiSessions.first.id;
    return aiSessions.first;
  }

  int _activeSessionIndex() {
    _ensureActiveAiSession();
    return aiSessions.indexWhere((s) => s.id == activeAiChatId);
  }

  AiChatSession get activeAiSession => _ensureActiveAiSession();

  List<AiChatMessage> get aiMessages => activeAiSession.messages;

  void createNewAiChat({bool notify = true}) {
    final current = _ensureActiveAiSession();
    // Avoid creating stacked blank chats when current chat already has no messages
    if (current.messages.isEmpty) {
      aiError = null;
      if (notify) notifyListeners();
      return;
    }
    final now = DateTime.now();
    final created = AiChatSession(
      id: 'chat_${now.microsecondsSinceEpoch}',
      title: 'New Chat',
      createdAt: now,
      updatedAt: now,
      messages: <AiChatMessage>[],
    );
    aiSessions = [created, ...aiSessions].take(25).toList();
    activeAiChatId = created.id;
    aiError = null;
    unawaited(_persistAiChats());
    if (notify) notifyListeners();
  }

  void selectAiChatSession(String sessionId) {
    if (!aiSessions.any((s) => s.id == sessionId)) return;
    activeAiChatId = sessionId;
    aiError = null;
    unawaited(_persistAiChats());
    notifyListeners();
  }

  void deleteAiChatSession(String sessionId) {
    aiSessions = aiSessions.where((s) => s.id != sessionId).toList();
    if (aiSessions.isEmpty) {
      _ensureActiveAiSession();
    } else if (!aiSessions.any((s) => s.id == activeAiChatId)) {
      activeAiChatId = aiSessions.first.id;
    }
    aiError = null;
    unawaited(_persistAiChats());
    notifyListeners();
  }

  void clearAllAiChats() {
    aiSessions = [];
    aiHistory.clear();
    _ensureActiveAiSession();
    aiError = null;
    unawaited(_persistAiChats());
    notifyListeners();
  }

  Future<void> _loadAiChats() async {
    try {
      final raw = await _channel.invokeMethod<String>('loadAiChatsJson');
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          if (decoded['sessions'] is List) {
            aiSessions = (decoded['sessions'] as List)
                .whereType<Map>()
                .take(25)
                .map((e) => AiChatSession.fromJson(Map<String, dynamic>.from(e)))
                .toList();
          }
          final savedActive = decoded['activeChatId']?.toString() ?? '';
          if (savedActive.isNotEmpty) {
            activeAiChatId = savedActive;
          }
        }
      }
    } catch (_) {}
    _ensureActiveAiSession();
  }

  Future<void> _persistAiChats() async {
    try {
      final payload = jsonEncode({
        'activeChatId': activeAiChatId,
        'sessions': aiSessions.take(25).map((s) {
          final msgs = s.messages.length > 60 ? s.messages.sublist(s.messages.length - 60) : s.messages;
          return s.copyWith(messages: msgs).toJson();
        }).toList(),
      });
      await _channel.invokeMethod('saveAiChatsJson', {'json': payload});
    } catch (_) {}
  }

  Future<List<String>> fetchAiModels([AiProviderConfig? overrideConfig]) async {
    final targetCfg = overrideConfig ?? aiConfig;
    aiFetchingModels = true;
    aiError = null;
    notifyListeners();
    try {
      final models = await _aiClient.fetchAvailableModels(targetCfg);
      aiAvailableModels = models;
      return models;
    } catch (e) {
      aiError = e.toString();
      rethrow;
    } finally {
      aiFetchingModels = false;
      notifyListeners();
    }
  }

  Map<String, dynamic> _buildFullStudioAiContext() => {
        'serviceRunning': serviceRunning,
        'bypassed': bypassed,
        'themeMode': themeMode.key,
        'activePresetName': activePresetName,
        'consoleMode': consoleMode.key,
        'currentFreqs': parametricBands.map((b) => b.freq).toList(),
        'currentBands': parametricBands.map((b) => b.toJson()).toList(),
        'preEqEnabled': preEqEnabled,
        'preampDb': preampDb,
        'volumeBoostDb': volumeBoostDb,
        'balance': balance,
        'channelSplitMode': channelSplitMode,
        'editingChannel': editingChannel,
        'bassEnabled': bassEnabled,
        'bassGainDb': bassGainDb,
        'bassCutoffHz': bassCutoffHz,
        'bassShape': bassShape,
        'bassQ': bassQ,
        'subRumbleGuard': subRumbleGuard,
        'subRumbleHz': subRumbleHz,
        'equalLoudnessEnabled': equalLoudnessEnabled,
        'equalLoudnessStrength': equalLoudnessStrength,
        'equalLoudnessRefRatio': equalLoudnessRefRatio,
        'virtualizerEnabled': virtualizerEnabled,
        'virtualizerStrengthPct': virtualizerStrengthPct,
        'hasVirtualizer': hasVirtualizer,
        'mbcEnabled': mbcEnabled,
        'mbcBands': mbcBands.map((b) => b.toJson()).toList(),
        'limiterEnabled': limiterEnabled,
        'limiterThresholdDb': limiterThresholdDb,
        'postEqEnabled': postEqEnabled,
        'postEqName': postEqName,
        'postEqBandCount': postEqBands.length,
        'routeCategory': routeCategory,
        'routeProductKey': routeProductKey,
        'activeAppPackage': activeAppPackage,
        'autoSwitchByRoute': autoSwitchByRoute,
        'autoSwitchByApp': autoSwitchByApp,
        'manualOverrideActive': manualOverrideActive,
        'fallbackProfileName': fallbackProfileName,
        'savedPresetNames': savedPresets.map((p) => p.name).toList(),
        'builtInPresetNames': builtInPresets.map((p) => p.name).toList(),
      };

  Future<AiTuneResult> sendAiChatMessage(
    String prompt, {
    AiProviderConfig? overrideConfig,
  }) async {
    final trimmed = prompt.trim();
    if (trimmed.isEmpty) {
      throw const AiTuningException('Write a message first.');
    }
    final targetCfg = overrideConfig ?? aiConfig;
    final idx = _activeSessionIndex();
    final priorMessages = List<AiChatMessage>.from(aiSessions[idx].messages);
    final now = DateTime.now();

    final userMsg = AiChatMessage(
      id: 'u_${now.microsecondsSinceEpoch}',
      role: 'user',
      text: trimmed,
      timestamp: now,
    );
    final nextTitle = (aiSessions[idx].title == 'New Chat' && priorMessages.isEmpty)
        ? (trimmed.length > 38 ? '${trimmed.substring(0, 38)}...' : trimmed)
        : aiSessions[idx].title;
    aiSessions[idx] = aiSessions[idx].copyWith(
      title: nextTitle,
      updatedAt: now,
      messages: [...priorMessages, userMsg],
    );
    unawaited(_persistAiChats());

    aiBusy = true;
    aiError = null;
    notifyListeners();
    try {
      final result = await _aiClient.requestChat(
        config: targetCfg,
        userPrompt: trimmed,
        studioContext: _buildFullStudioAiContext(),
        historyMessages: priorMessages,
      );
      if (result.usedModel.isNotEmpty) {
        aiLastUsedModel = result.usedModel;
        if (aiConfig.autoSelectModel && aiConfig.model != result.usedModel) {
          aiConfig = aiConfig.copyWith(model: result.usedModel);
          unawaited(_persistAiVault(aiConfig));
        }
      }

      final appliedBadges = <String>[...result.changeBadges];
      if (result.applySettings) {
        final rollbackSnap = exportCoreDspSnapshot();
        final rollbackTheme = themeMode;
        final rollbackRouteAuto = autoSwitchByRoute;
        final rollbackAppAuto = autoSwitchByApp;
        final rollbackManual = manualOverrideActive;
        final rollbackBypassed = bypassed;
        final rollbackPresetName = activePresetName;
        final rollbackProfileSource = activeProfileSource;

        try {
          if (result.resetFlat) {
            resetActiveConsoleFlat(recordUndo: false, pushNow: false);
          }
          if (result.sanitizedConfigPatch.isNotEmpty) {
            await applyConfigMap(
              result.sanitizedConfigPatch,
              preserveRoutingPrefs: true,
              presetName: result.presetName,
              skipNativePush: true,
            );
          }
          if (result.setThemeModeKey != null) {
            themeMode = StudioThemeModeMeta.fromKey(result.setThemeModeKey);
          }
          if (result.setAutoSwitchByRoute != null) {
            autoSwitchByRoute = result.setAutoSwitchByRoute!;
          }
          if (result.setAutoSwitchByApp != null) {
            autoSwitchByApp = result.setAutoSwitchByApp!;
          }
          if (result.setManualOverride != null) {
            manualOverrideActive = result.setManualOverride!;
          }
          if (result.setBypassed != null) {
            bypassed = result.setBypassed!;
          }
          if (result.autoEqQuery != null) {
            final q = result.autoEqQuery!.toLowerCase();
            if (q == 'clear' || q == 'off' || q == 'none') {
              clearPostEqLayer(recordUndo: false, pushNow: false);
              appliedBadges.add('PostEQ Stack: Cleared');
            } else {
              final matches = searchAutoEqCatalog(result.autoEqQuery!);
              if (matches.isNotEmpty) {
                await applyToCorrectionLayer(
                  matches.first.displayName,
                  matches.first.toDspConfig(),
                  recordUndo: false,
                  pushNow: false,
                );
                appliedBadges.add('AutoEQ: ${matches.first.displayName}');
              }
            }
          }
          if (result.savePresetTitle != null && result.savePresetTitle!.isNotEmpty) {
            await saveCurrentAsPreset(result.savePresetTitle!);
            appliedBadges.add('Saved Preset: ${result.savePresetTitle}');
          }

          // Record ONE clean Undo checkpoint only after the full AI turn validates & applies cleanly
          _undoRestoring = true;
          _undoStack.add(rollbackSnap);
          if (_undoStack.length > 25) _undoStack.removeAt(0);
          _redoStack.clear();
          _lastUndoAt = DateTime.now();
          _lastUndoCheckpoint = exportCoreDspSnapshot();
          _undoRestoring = false;

          unawaited(_pushConfigNow());
          unawaited(_saveActiveState());
        } catch (e) {
          _undoRestoring = false;
          themeMode = rollbackTheme;
          autoSwitchByRoute = rollbackRouteAuto;
          autoSwitchByApp = rollbackAppAuto;
          manualOverrideActive = rollbackManual;
          bypassed = rollbackBypassed;
          activePresetName = rollbackPresetName;
          activeProfileSource = rollbackProfileSource;
          await applyConfigMap(
            rollbackSnap,
            preserveRoutingPrefs: true,
            keepActiveSourceLabel: true,
            skipNativePush: true,
          );
          unawaited(_pushConfigNow());
          rethrow;
        }
      }

      final assistantTime = DateTime.now();
      final assistantMsg = AiChatMessage(
        id: 'a_${assistantTime.microsecondsSinceEpoch}',
        role: 'assistant',
        text: result.reply,
        usedModel: result.usedModel,
        timestamp: assistantTime,
        appliedPresetName: result.applySettings ? result.presetName : null,
        appliedChanges: appliedBadges.toSet().toList(),
      );

      final curIdx = aiSessions.indexWhere((s) => s.id == aiSessions[idx].id);
      if (curIdx >= 0) {
        final msgs = [...aiSessions[curIdx].messages, assistantMsg];
        aiSessions[curIdx] = aiSessions[curIdx].copyWith(
          updatedAt: assistantTime,
          messages: msgs.length > 60 ? msgs.sublist(msgs.length - 60) : msgs,
        );
      }

      aiHistory.add(
        AiChatEntry(
          prompt: trimmed,
          summary: result.reply,
          presetName: result.presetName,
          usedModel: result.usedModel,
          timestamp: assistantTime,
        ),
      );
      if (aiHistory.length > 12) aiHistory.removeAt(0);
      unawaited(_persistAiChats());
      return result;
    } catch (e) {
      aiError = e.toString();
      rethrow;
    } finally {
      aiBusy = false;
      notifyListeners();
    }
  }

  Future<AiTuneResult> tuneWithAiPrompt(
    String prompt, {
    AiProviderConfig? overrideConfig,
  }) =>
      sendAiChatMessage(prompt, overrideConfig: overrideConfig);

  Future<void> _loadSavedPresets() async {
    try {
      final raw = await _channel.invokeMethod<String>('loadPresetsJson');
      if (raw != null && raw.trim().isNotEmpty) {
        final list = jsonDecode(raw);
        if (list is List) {
          savedPresets = list
              .whereType<Map>()
              .map((e) => DspPreset.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          notifyListeners();
        } else {
          persistenceWarning = 'Saved preset list was unreadable; kept built-in profiles intact.';
        }
      }
    } catch (_) {
      persistenceWarning = 'Corrupt saved presets JSON detected; recovered safely.';
    }
  }

  Future<void> _persistPresets() async {
    try {
      await _channel.invokeMethod(
        'savePresetsJson',
        {'json': jsonEncode(savedPresets.map((p) => p.toJson()).toList())},
      );
      await _syncQuickProfilesToNative();
    } catch (_) {}
  }

  Future<void> _syncQuickProfilesToNative() async {
    try {
      final all = allAvailablePresets.take(24).map((p) {
        final cfg = p.config;
        final List<ParametricFilter> tempBands = [];
        if (cfg['bands'] is List) {
          final raw = cfg['bands'] as List;
          for (int i = 0; i < raw.length && i < 20; i++) {
            final item = raw[i];
            if (item is Map) {
              tempBands.add(ParametricFilter.fromJson(Map<String, dynamic>.from(item), i));
            }
          }
        }
        final bassEn = cfg['bassEnabled'] != false;
        final bassDb = safeFiniteDouble(cfg['bassGainDb'], -24.0, 24.0, 0.0);
        final bassCut = safeFiniteDouble(cfg['bassCutoffHz'], 25.0, 250.0, 90.0);
        final bassSh = (cfg['bassShape'] == 'punch') ? 'peaking' : 'lowshelf';
        final gains = List<double>.generate(preEqBandCount, (i) {
          final f = _preEqCenters[i];
          double s = 0.0;
          for (final b in tempBands) {
            s += evaluateFilterDb(b, f);
          }
          if (bassEn && bassDb.abs() > 0.05) {
            s += evaluateFilterDb(
              ParametricFilter(id: 'qt', freq: bassCut, gain: bassDb, q: 0.85, type: bassSh),
              f,
            );
          }
          return s.isFinite ? s.clamp(-24.0, 24.0) : 0.0;
        });
        return {
          'name': p.name,
          'preampDb': safeFiniteDouble(cfg['preamp'], -24.0, 24.0, 0.0),
          'volumeBoostDb': safeFiniteDouble(cfg['volumeBoostDb'], 0.0, 20.0, 0.0),
          'balance': safeFiniteDouble(cfg['balance'], -1.0, 1.0, 0.0),
          'preEqEnabled': cfg['preEqEnabled'] != false,
          'preEqGains': gains,
          'channelSplitMode': false,
          'preEqGainsRight': gains,
          'postEqEnabled': cfg['postEqEnabled'] == true,
          'postEqGains': computePostEqGains(),
          'mbcEnabled': cfg['mbcEnabled'] == true,
          'limiterEnabled': cfg['limiterEnabled'] != false,
        };
      }).toList();
      await _channel.invokeMethod('saveQuickProfilesJson', {'json': jsonEncode(all)});
    } catch (_) {}
  }

  Future<void> shareText(String subject, String text) async {
    try {
      await _channel.invokeMethod('shareText', {'subject': subject, 'text': text});
    } catch (_) {}
  }

  Future<void> saveCurrentAsPreset(String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    savedPresets.removeWhere((p) => p.name.toLowerCase() == trimmed.toLowerCase());
    savedPresets.insert(0, DspPreset(name: trimmed, config: exportCoreDspSnapshot()));
    notifyListeners();
    await _persistPresets();
  }

  Future<void> renamePreset(int index, String newTitle) async {
    final trimmed = newTitle.trim();
    if (index < 0 || index >= savedPresets.length || trimmed.isEmpty) return;
    final old = savedPresets[index];
    savedPresets[index] = DspPreset(name: trimmed, config: old.config);
    notifyListeners();
    await _persistPresets();
  }

  Future<void> duplicatePreset(int index) async {
    if (index < 0 || index >= savedPresets.length) return;
    final src = savedPresets[index];
    final copyName = '${src.name} (Copy)';
    final copyConfig = jsonDecode(jsonEncode(src.config)) as Map<String, dynamic>;
    savedPresets.insert(index + 1, DspPreset(name: copyName, config: copyConfig));
    notifyListeners();
    await _persistPresets();
  }

  Future<void> deletePreset(int index) async {
    if (index < 0 || index >= savedPresets.length) return;
    savedPresets.removeAt(index);
    notifyListeners();
    await _persistPresets();
  }

  // ─── AutoEQ / EqualizerAPO Import & Export ─────────────────────────────────

  Future<String?> pickTextFileFromDevice() async {
    return await _channel.invokeMethod<String>('pickTextFile');
  }

  Future<bool> exportTextFileToDevice(String fileName, String content) async {
    final res = await _channel.invokeMethod<bool>('exportTextFile', {
      'fileName': fileName,
      'content': content,
    });
    return res == true;
  }

  Future<void> importTextProfile(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw Exception('Paste or select a valid AutoEQ .txt or JSON file.');
    }
    if (trimmed.length > 512 * 1024) {
      throw Exception('Imported preset exceeds 512 KB limit.');
    }
    if (trimmed.startsWith('{')) {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) {
        throw Exception('Invalid JSON preset structure.');
      }
      if (!decoded.containsKey('bands') && !decoded.containsKey('banks') && !decoded.containsKey('preamp')) {
        throw Exception('JSON object is missing valid SoundForge EQ fields.');
      }
      await applyConfigMap(decoded, preserveRoutingPrefs: true);
      return;
    }

    final typeMap = {
      'PK': 'peaking',
      'PEQ': 'peaking',
      'PEAKING': 'peaking',
      'LS': 'lowshelf',
      'LSC': 'lowshelf',
      'LOW_SHELF': 'lowshelf',
      'HS': 'highshelf',
      'HSC': 'highshelf',
      'HIGH_SHELF': 'highshelf',
      'LP': 'lowpass',
      'LPQ': 'lowpass',
      'HP': 'highpass',
      'HPQ': 'highpass',
      'BP': 'bandpass',
      'NO': 'notch',
    };

    double nextPreamp = 0.0;
    final List<ParametricFilter> imported = [];
    final preampRe = RegExp(r'^Preamp:\s*([+-]?\d+(?:\.\d+)?)\s*dB', caseSensitive: false);
    final filterRe = RegExp(
      r'^Filter\s+\d+:\s*(ON|OFF)\s+([A-Z_]+)\s+Fc\s+(\d+(?:\.\d+)?)\s*Hz(?:\s+Gain\s+([+-]?\d+(?:\.\d+)?)\s*dB)?(?:\s+Q\s+(\d+(?:\.\d+)?))?',
      caseSensitive: false,
    );

    for (final rawLine in trimmed.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;

      final pm = preampRe.firstMatch(line);
      if (pm != null) {
        nextPreamp = safeFiniteDouble(double.tryParse(pm.group(1)!), -24.0, 24.0, 0.0);
        continue;
      }

      final fm = filterRe.firstMatch(line);
      if (fm != null) {
        final enabled = fm.group(1)!.toUpperCase() == 'ON';
        final rawType = fm.group(2)!.toUpperCase();
        final type = typeMap[rawType] ?? 'peaking';
        final freq = safeFiniteDouble(double.tryParse(fm.group(3)!), 20.0, 20000.0, 1000.0);
        final gain = fm.group(4) != null ? safeFiniteDouble(double.tryParse(fm.group(4)!), -24.0, 24.0, 0.0) : 0.0;
        final q = fm.group(5) != null ? safeFiniteDouble(double.tryParse(fm.group(5)!), 0.1, 18.0, 1.0) : 0.707;
        imported.add(ParametricFilter(
          id: 'apo-${imported.length + 1}',
          freq: freq,
          gain: gain,
          q: q,
          type: type,
          enabled: enabled,
        ));
      }
    }

    if (imported.isEmpty) {
      throw Exception('No valid EqualizerAPO / AutoEQ filter lines found.');
    }

    preampDb = nextPreamp;
    soloBandId = null;
    consoleMode = EqConsoleMode.custom;
    final sorted = imported.take(20).toList()..sort((a, b) => a.freq.compareTo(b.freq));
    _consoleBanks[EqConsoleMode.custom] = sorted;
    _consoleBanksRight[EqConsoleMode.custom] = sorted.map((b) => b.copy()).toList();
    selectedBandId = parametricBands.firstOrNull?.id;
    await _syncAndPersist(immediatePush: true);
  }

  String exportEqualizerAPO() {
    const revType = {
      'peaking': 'PK',
      'lowshelf': 'LSC',
      'highshelf': 'HSC',
      'lowpass': 'LPQ',
      'highpass': 'HPQ',
      'bandpass': 'BP',
      'notch': 'NO',
    };
    final lines = ['Preamp: ${preampDb.toStringAsFixed(1)} dB'];
    for (int i = 0; i < parametricBands.length; i++) {
      final b = parametricBands[i];
      lines.add(
        'Filter ${i + 1}: ${b.enabled ? 'ON' : 'OFF'} ${revType[b.type] ?? 'PK'} Fc ${b.freq.round()} Hz Gain ${b.gain.toStringAsFixed(1)} dB Q ${b.q.toStringAsFixed(2)}',
      );
    }
    return lines.join('\n');
  }

  void setPreamp(double db) {
    preampDb = safeFiniteDouble(db, -24.0, 24.0, preampDb);
    _syncAndPersist();
  }

  void setBalance(double bal) {
    balance = safeFiniteDouble(bal, -1.0, 1.0, balance);
    _syncAndPersist();
  }

  void setLimiterEnabled(bool on) {
    limiterEnabled = on;
    _syncAndPersist(immediatePush: true);
  }

  void setLimiterThreshold(double db) {
    limiterThresholdDb = safeFiniteDouble(db, -24.0, 0.0, limiterThresholdDb);
    _syncAndPersist();
  }

  void setMbc({
    bool? enabled,
    double? thresholdDb,
    double? ratio,
    double? kneeDb,
    double? attackMs,
    double? releaseMs,
    double? preGainDb,
    double? postGainDb,
  }) {
    if (enabled != null) mbcEnabled = enabled;
    if (thresholdDb != null) mbcThresholdDb = safeFiniteDouble(thresholdDb, -60.0, 0.0, mbcThresholdDb);
    if (ratio != null) mbcRatio = safeFiniteDouble(ratio, 1.0, 20.0, mbcRatio);
    if (kneeDb != null) mbcKneeDb = safeFiniteDouble(kneeDb, 0.0, 40.0, mbcKneeDb);
    if (attackMs != null) mbcAttackMs = safeFiniteDouble(attackMs, 1.0, 500.0, mbcAttackMs);
    if (releaseMs != null) mbcReleaseMs = safeFiniteDouble(releaseMs, 20.0, 1000.0, mbcReleaseMs);
    if (preGainDb != null) mbcPreGainDb = safeFiniteDouble(preGainDb, -24.0, 24.0, mbcPreGainDb);
    if (postGainDb != null) mbcPostGainDb = safeFiniteDouble(postGainDb, -24.0, 24.0, mbcPostGainDb);
    for (final b in mbcBands) {
      if (thresholdDb != null) b.thresholdDb = mbcThresholdDb;
      if (ratio != null) b.ratio = mbcRatio;
      if (kneeDb != null) b.kneeDb = mbcKneeDb;
      if (attackMs != null) b.attackMs = mbcAttackMs;
      if (releaseMs != null) b.releaseMs = mbcReleaseMs;
      if (preGainDb != null) b.preGainDb = mbcPreGainDb;
      if (postGainDb != null) b.postGainDb = mbcPostGainDb;
    }
    _syncAndPersist();
  }

  void setMbcBand(
    int index, {
    bool? enabled,
    double? cutoffHz,
    double? thresholdDb,
    double? ratio,
    double? kneeDb,
    double? attackMs,
    double? releaseMs,
    double? noiseGateDb,
    double? expanderRatio,
    double? preGainDb,
    double? postGainDb,
  }) {
    if (index < 0 || index >= mbcBands.length) return;
    final b = mbcBands[index];
    if (enabled != null) b.enabled = enabled;
    if (cutoffHz != null && index < 2) {
      if (index == 0) {
        b.cutoffHz = safeFiniteDouble(cutoffHz, 60.0, mbcBands[1].cutoffHz - 150.0, b.cutoffHz);
      } else {
        b.cutoffHz = safeFiniteDouble(cutoffHz, mbcBands[0].cutoffHz + 150.0, 12000.0, b.cutoffHz);
      }
    }
    if (thresholdDb != null) b.thresholdDb = safeFiniteDouble(thresholdDb, -60.0, 0.0, b.thresholdDb);
    if (ratio != null) b.ratio = safeFiniteDouble(ratio, 1.0, 20.0, b.ratio);
    if (kneeDb != null) b.kneeDb = safeFiniteDouble(kneeDb, 0.0, 40.0, b.kneeDb);
    if (attackMs != null) b.attackMs = safeFiniteDouble(attackMs, 1.0, 500.0, b.attackMs);
    if (releaseMs != null) b.releaseMs = safeFiniteDouble(releaseMs, 20.0, 1000.0, b.releaseMs);
    if (noiseGateDb != null) b.noiseGateDb = safeFiniteDouble(noiseGateDb, -90.0, -10.0, b.noiseGateDb);
    if (expanderRatio != null) b.expanderRatio = safeFiniteDouble(expanderRatio, 1.0, 4.0, b.expanderRatio);
    if (preGainDb != null) b.preGainDb = safeFiniteDouble(preGainDb, -24.0, 24.0, b.preGainDb);
    if (postGainDb != null) b.postGainDb = safeFiniteDouble(postGainDb, -24.0, 24.0, b.postGainDb);
    _syncAndPersist();
  }

  @override
  void dispose() {
    _telemetrySub?.cancel();
    _fftSub?.cancel();
    fftNotifier.dispose();
    _saveDebounce?.cancel();
    _pushThrottle?.cancel();
    super.dispose();
  }
}
