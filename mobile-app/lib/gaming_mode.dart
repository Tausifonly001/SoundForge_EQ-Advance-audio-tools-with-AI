// SoundForge EQ — Gaming Mode Models & Latency Analysis
// Copyright © 2026 Tausifonly001 — All Rights Reserved.

enum GamingModeProfile {
  lowLatencyDsp,
  directPassthrough,
}

extension GamingModeProfileMeta on GamingModeProfile {
  String get key => switch (this) {
        GamingModeProfile.lowLatencyDsp => 'low_latency_dsp',
        GamingModeProfile.directPassthrough => 'direct_passthrough',
      };

  String get label => switch (this) {
        GamingModeProfile.lowLatencyDsp => 'Low-Latency DSP',
        GamingModeProfile.directPassthrough => 'Direct Zero-DSP',
      };

  String get description => switch (this) {
        GamingModeProfile.lowLatencyDsp =>
          'Switches DynamicsProcessing to Time-Resolution with smaller frame blocks and skips heavy MBC/PostEQ/Virtualizer/FFT stages.',
        GamingModeProfile.directPassthrough =>
          'Detaches all SoundForge effects from audio sessions so this app adds 0 ms of DSP processing or effect buffering.',
      };

  static GamingModeProfile fromKey(String? raw) =>
      raw == 'direct_passthrough' ? GamingModeProfile.directPassthrough : GamingModeProfile.lowLatencyDsp;
}

class GamingModeConfig {
  final bool active;
  final GamingModeProfile profile;
  final double preferredFrameMs; // 5.0, 10.0, or 20.0
  final bool keepEqEnabled;
  final bool keepLimiterEnabled;
  final bool bypassPostEq;
  final bool bypassMbc;
  final bool bypassVirtualizer;
  final bool pauseVisualizer;

  const GamingModeConfig({
    this.active = false,
    this.profile = GamingModeProfile.lowLatencyDsp,
    this.preferredFrameMs = 10.0,
    this.keepEqEnabled = true,
    this.keepLimiterEnabled = true,
    this.bypassPostEq = true,
    this.bypassMbc = true,
    this.bypassVirtualizer = true,
    this.pauseVisualizer = true,
  });

  GamingModeConfig copyWith({
    bool? active,
    GamingModeProfile? profile,
    double? preferredFrameMs,
    bool? keepEqEnabled,
    bool? keepLimiterEnabled,
    bool? bypassPostEq,
    bool? bypassMbc,
    bool? bypassVirtualizer,
    bool? pauseVisualizer,
  }) =>
      GamingModeConfig(
        active: active ?? this.active,
        profile: profile ?? this.profile,
        preferredFrameMs: (preferredFrameMs ?? this.preferredFrameMs).clamp(5.0, 20.0),
        keepEqEnabled: keepEqEnabled ?? this.keepEqEnabled,
        keepLimiterEnabled: keepLimiterEnabled ?? this.keepLimiterEnabled,
        bypassPostEq: bypassPostEq ?? this.bypassPostEq,
        bypassMbc: bypassMbc ?? this.bypassMbc,
        bypassVirtualizer: bypassVirtualizer ?? this.bypassVirtualizer,
        pauseVisualizer: pauseVisualizer ?? this.pauseVisualizer,
      );

  Map<String, dynamic> toMap() => {
        'gamingModeActive': active,
        'gamingModeProfile': profile.key,
        'gamingPreferredFrameMs': preferredFrameMs.clamp(5.0, 20.0),
        'gamingKeepEqEnabled': keepEqEnabled,
        'gamingKeepLimiterEnabled': keepLimiterEnabled,
        'gamingBypassPostEq': bypassPostEq,
        'gamingBypassMbc': bypassMbc,
        'gamingBypassVirtualizer': bypassVirtualizer,
        'gamingPauseVisualizer': pauseVisualizer,
      };

  factory GamingModeConfig.fromMap(Map<dynamic, dynamic> map) {
    final rawFrame = map['gamingPreferredFrameMs'];
    final frame = (rawFrame is num && rawFrame.isFinite) ? rawFrame.toDouble().clamp(5.0, 20.0) : 10.0;
    return GamingModeConfig(
      active: map['gamingModeActive'] == true,
      profile: GamingModeProfileMeta.fromKey(map['gamingModeProfile']?.toString()),
      preferredFrameMs: frame,
      keepEqEnabled: map['gamingKeepEqEnabled'] != false,
      keepLimiterEnabled: map['gamingKeepLimiterEnabled'] != false,
      bypassPostEq: map['gamingBypassPostEq'] != false,
      bypassMbc: map['gamingBypassMbc'] != false,
      bypassVirtualizer: map['gamingBypassVirtualizer'] != false,
      pauseVisualizer: map['gamingPauseVisualizer'] != false,
    );
  }
}

class LatencyBottleneck {
  final String id;
  final String severity; // 'high' | 'medium' | 'info'
  final String title;
  final String detail;
  final String action; // 'enable_gaming_mode' | 'open_bt_settings' | 'open_sound_settings' | 'request_bt_permission' | 'none'

  const LatencyBottleneck({
    required this.id,
    required this.severity,
    required this.title,
    required this.detail,
    required this.action,
  });

  factory LatencyBottleneck.fromMap(Map<dynamic, dynamic> map) => LatencyBottleneck(
        id: map['id']?.toString() ?? '',
        severity: map['severity']?.toString() ?? 'info',
        title: map['title']?.toString() ?? 'Latency note',
        detail: map['detail']?.toString() ?? '',
        action: map['action']?.toString() ?? 'none',
      );
}

class BluetoothCapabilityReport {
  final int apiLevel;
  final String manufacturer;
  final String model;
  final String deviceRouteLabel;
  final String deviceProductName;
  final String transportType;
  final String deviceTypeLabel;
  final String gameRoutedDeviceLabel;
  final bool isBluetoothRoute;
  final bool isLeAudioRoute;
  final bool isScoRoute;
  final List<int> sampleRates;
  final List<int> channelCounts;
  final List<String> encodings;
  final bool hasLowLatencyFeature;
  final bool hasProAudioFeature;
  final bool hasBleFeature;
  final int nativeSampleRateHz;
  final int nativeFramesPerBuffer;
  final double nativeBurstMs;
  final bool supportsUnprocessedMic;
  final bool bluetoothEnabled;
  final bool bluetoothConnectPermissionGranted;
  final String phoneLeAudioSupport;
  final String phoneLeBroadcastSupport;
  final bool hasA2dpUuid;
  final bool hasHfpUuid;
  final bool hasTmapUuid;
  final bool hasGmapUuid;
  final bool hasLeAudioProfile;
  final List<String> advertisedProfiles;
  final String btProfileNote;
  final String codecVisibilityNote;
  final String audioMode;
  final bool scoActive;
  final bool spatializerSupported;
  final bool spatializerAvailable;
  final bool spatializerEnabled;
  final bool headTrackerAvailable;
  final String lowLatencyCapabilityTier;
  final List<String> competingEffects;
  final String oemGuidance;
  final List<LatencyBottleneck> bottlenecks;
  final String activeDpVariant;
  final double activeDpFrameDurationMs;
  final String activeDpStagesSummary;
  final bool dspDetachedForGaming;

  const BluetoothCapabilityReport({
    this.apiLevel = 0,
    this.manufacturer = '',
    this.model = '',
    this.deviceRouteLabel = 'Phone Speaker',
    this.deviceProductName = '',
    this.transportType = 'speaker',
    this.deviceTypeLabel = 'Phone Speaker',
    this.gameRoutedDeviceLabel = 'Phone Speaker',
    this.isBluetoothRoute = false,
    this.isLeAudioRoute = false,
    this.isScoRoute = false,
    this.sampleRates = const [],
    this.channelCounts = const [],
    this.encodings = const [],
    this.hasLowLatencyFeature = false,
    this.hasProAudioFeature = false,
    this.hasBleFeature = false,
    this.nativeSampleRateHz = 48000,
    this.nativeFramesPerBuffer = 0,
    this.nativeBurstMs = 0.0,
    this.supportsUnprocessedMic = false,
    this.bluetoothEnabled = false,
    this.bluetoothConnectPermissionGranted = false,
    this.phoneLeAudioSupport = 'unknown',
    this.phoneLeBroadcastSupport = 'unknown',
    this.hasA2dpUuid = false,
    this.hasHfpUuid = false,
    this.hasTmapUuid = false,
    this.hasGmapUuid = false,
    this.hasLeAudioProfile = false,
    this.advertisedProfiles = const [],
    this.btProfileNote = '',
    this.codecVisibilityNote = '',
    this.audioMode = 'normal',
    this.scoActive = false,
    this.spatializerSupported = false,
    this.spatializerAvailable = false,
    this.spatializerEnabled = false,
    this.headTrackerAvailable = false,
    this.lowLatencyCapabilityTier = 'unknown',
    this.competingEffects = const [],
    this.oemGuidance = '',
    this.bottlenecks = const [],
    this.activeDpVariant = 'freq_resolution',
    this.activeDpFrameDurationMs = 20.0,
    this.activeDpStagesSummary = 'PreEQ+MBC+PostEQ+Lim',
    this.dspDetachedForGaming = false,
  });

  String get capabilityTierLabel => switch (lowLatencyCapabilityTier) {
        'hardware_low_latency' => 'Wired / USB Low-Latency',
        'device_speaker_fast' => 'Device Fast Path',
        'device_speaker' => 'Built-in Speaker',
        'bt_le_gmap_capable' => 'LE Audio + GMAP Gaming',
        'bt_le_audio_active' => 'LE Audio (LC3 Path)',
        'bt_le_audio_available' => 'A2DP Active (LE Audio Ready)',
        'bt_sco_voice_degraded' => 'SCO Voice Mode (High Delay)',
        'bt_a2dp_standard' => 'Classic Bluetooth A2DP',
        _ => 'Standard Output',
      };

  factory BluetoothCapabilityReport.fromMap(Map<dynamic, dynamic> map) {
    List<int> parseInts(dynamic raw) =>
        raw is List ? raw.whereType<num>().map((e) => e.toInt()).toList() : const [];
    List<String> parseStrings(dynamic raw) =>
        raw is List ? raw.map((e) => e.toString()).where((s) => s.isNotEmpty).toList() : const [];
    double parseDouble(dynamic raw, double fallback) =>
        (raw is num && raw.isFinite) ? raw.toDouble() : fallback;

    return BluetoothCapabilityReport(
      apiLevel: (map['apiLevel'] as num?)?.toInt() ?? 0,
      manufacturer: map['manufacturer']?.toString() ?? '',
      model: map['model']?.toString() ?? '',
      deviceRouteLabel: map['deviceRouteLabel']?.toString() ?? 'Phone Speaker',
      deviceProductName: map['deviceProductName']?.toString() ?? '',
      transportType: map['transportType']?.toString() ?? 'speaker',
      deviceTypeLabel: map['deviceTypeLabel']?.toString() ?? 'Phone Speaker',
      gameRoutedDeviceLabel: map['gameRoutedDeviceLabel']?.toString() ?? 'Phone Speaker',
      isBluetoothRoute: map['isBluetoothRoute'] == true,
      isLeAudioRoute: map['isLeAudioRoute'] == true,
      isScoRoute: map['isScoRoute'] == true,
      sampleRates: parseInts(map['sampleRates']),
      channelCounts: parseInts(map['channelCounts']),
      encodings: parseStrings(map['encodings']),
      hasLowLatencyFeature: map['hasLowLatencyFeature'] == true,
      hasProAudioFeature: map['hasProAudioFeature'] == true,
      hasBleFeature: map['hasBleFeature'] == true,
      nativeSampleRateHz: (map['nativeSampleRateHz'] as num?)?.toInt() ?? 48000,
      nativeFramesPerBuffer: (map['nativeFramesPerBuffer'] as num?)?.toInt() ?? 0,
      nativeBurstMs: parseDouble(map['nativeBurstMs'], 0.0),
      supportsUnprocessedMic: map['supportsUnprocessedMic'] == true,
      bluetoothEnabled: map['bluetoothEnabled'] == true,
      bluetoothConnectPermissionGranted: map['bluetoothConnectPermissionGranted'] == true,
      phoneLeAudioSupport: map['phoneLeAudioSupport']?.toString() ?? 'unknown',
      phoneLeBroadcastSupport: map['phoneLeBroadcastSupport']?.toString() ?? 'unknown',
      hasA2dpUuid: map['hasA2dpUuid'] == true,
      hasHfpUuid: map['hasHfpUuid'] == true,
      hasTmapUuid: map['hasTmapUuid'] == true,
      hasGmapUuid: map['hasGmapUuid'] == true,
      hasLeAudioProfile: map['hasLeAudioProfile'] == true,
      advertisedProfiles: parseStrings(map['advertisedProfiles']),
      btProfileNote: map['btProfileNote']?.toString() ?? '',
      codecVisibilityNote: map['codecVisibilityNote']?.toString() ?? '',
      audioMode: map['audioMode']?.toString() ?? 'normal',
      scoActive: map['scoActive'] == true,
      spatializerSupported: map['spatializerSupported'] == true,
      spatializerAvailable: map['spatializerAvailable'] == true,
      spatializerEnabled: map['spatializerEnabled'] == true,
      headTrackerAvailable: map['headTrackerAvailable'] == true,
      lowLatencyCapabilityTier: map['lowLatencyCapabilityTier']?.toString() ?? 'unknown',
      competingEffects: parseStrings(map['competingEffects']),
      oemGuidance: map['oemGuidance']?.toString() ?? '',
      bottlenecks: map['bottlenecks'] is List
          ? (map['bottlenecks'] as List)
              .whereType<Map>()
              .map(LatencyBottleneck.fromMap)
              .toList()
          : const [],
      activeDpVariant: map['activeDpVariant']?.toString() ?? 'freq_resolution',
      activeDpFrameDurationMs: parseDouble(map['activeDpFrameDurationMs'], 20.0),
      activeDpStagesSummary: map['activeDpStagesSummary']?.toString() ?? 'PreEQ+MBC+PostEQ+Lim',
      dspDetachedForGaming: map['dspDetachedForGaming'] == true,
    );
  }
}

class LatencyMeasurement {
  final bool valid;
  final String method; // 'pipeline_timestamp' | 'acoustic_loopback'
  final double medianMs;
  final double minMs;
  final double maxMs;
  final double jitterMs;
  final double snrDb;
  final int sampleCount;
  final int trialsAttempted;
  final String confidence; // 'high' | 'medium' | 'low' | 'none'
  final int sampleRateHz;
  final int bufferFrames;
  final double bufferDurationMs;
  final String performanceMode;
  final String recordingSource;
  final String dspStateLabel;
  final double dspFrameDurationMs;
  final bool gamingModeActive;
  final String gamingModeProfile;
  final String routeLabel;
  final String routeCategory;
  final bool includesBluetoothRadio;
  final int timestampMs;
  final String note;
  final String? error;
  final bool cancelled;

  const LatencyMeasurement({
    required this.valid,
    required this.method,
    this.medianMs = 0.0,
    this.minMs = 0.0,
    this.maxMs = 0.0,
    this.jitterMs = 0.0,
    this.snrDb = 0.0,
    this.sampleCount = 0,
    this.trialsAttempted = 0,
    this.confidence = 'none',
    this.sampleRateHz = 48000,
    this.bufferFrames = 0,
    this.bufferDurationMs = 0.0,
    this.performanceMode = 'STANDARD',
    this.recordingSource = '',
    this.dspStateLabel = '',
    this.dspFrameDurationMs = 0.0,
    this.gamingModeActive = false,
    this.gamingModeProfile = 'low_latency_dsp',
    this.routeLabel = '',
    this.routeCategory = '',
    this.includesBluetoothRadio = false,
    this.timestampMs = 0,
    this.note = '',
    this.error,
    this.cancelled = false,
  });

  double get effectiveTotalPipelineMs => medianMs + (includesBluetoothRadio ? 0.0 : dspFrameDurationMs);

  Map<String, dynamic> toJson() => {
        'valid': valid,
        'method': method,
        'medianMs': medianMs,
        'minMs': minMs,
        'maxMs': maxMs,
        'jitterMs': jitterMs,
        'snrDb': snrDb,
        'sampleCount': sampleCount,
        'trialsAttempted': trialsAttempted,
        'confidence': confidence,
        'sampleRateHz': sampleRateHz,
        'bufferFrames': bufferFrames,
        'bufferDurationMs': bufferDurationMs,
        'performanceMode': performanceMode,
        'recordingSource': recordingSource,
        'dspStateLabel': dspStateLabel,
        'dspFrameDurationMs': dspFrameDurationMs,
        'gamingModeActive': gamingModeActive,
        'gamingModeProfile': gamingModeProfile,
        'routeLabel': routeLabel,
        'routeCategory': routeCategory,
        'includesBluetoothRadio': includesBluetoothRadio,
        'timestampMs': timestampMs,
        'note': note,
        'error': error,
        'cancelled': cancelled,
      };

  factory LatencyMeasurement.fromMap(Map<dynamic, dynamic> map) {
    double d(String k, [double fb = 0.0]) {
      final v = map[k];
      return (v is num && v.isFinite) ? v.toDouble() : fb;
    }

    int i(String k, [int fb = 0]) {
      final v = map[k];
      return (v is num && v.isFinite) ? v.toInt() : fb;
    }

    return LatencyMeasurement(
      valid: map['valid'] == true,
      method: map['method']?.toString() ?? 'pipeline_timestamp',
      medianMs: d('medianMs'),
      minMs: d('minMs'),
      maxMs: d('maxMs'),
      jitterMs: d('jitterMs'),
      snrDb: d('snrDb'),
      sampleCount: i('sampleCount'),
      trialsAttempted: i('trialsAttempted'),
      confidence: map['confidence']?.toString() ?? 'none',
      sampleRateHz: i('sampleRateHz', 48000),
      bufferFrames: i('bufferFrames'),
      bufferDurationMs: d('bufferDurationMs'),
      performanceMode: map['performanceMode']?.toString() ?? 'STANDARD',
      recordingSource: map['recordingSource']?.toString() ?? '',
      dspStateLabel: map['dspStateLabel']?.toString() ?? '',
      dspFrameDurationMs: d('dspFrameDurationMs'),
      gamingModeActive: map['gamingModeActive'] == true,
      gamingModeProfile: map['gamingModeProfile']?.toString() ?? 'low_latency_dsp',
      routeLabel: map['routeLabel']?.toString() ?? '',
      routeCategory: map['routeCategory']?.toString() ?? '',
      includesBluetoothRadio: map['includesBluetoothRadio'] == true,
      timestampMs: i('timestampMs'),
      note: map['note']?.toString() ?? '',
      error: map['error']?.toString(),
      cancelled: map['cancelled'] == true,
    );
  }
}

class LatencyDeltaSummary {
  final double baselineMs;
  final double optimizedMs;
  final double deltaMs; // negative = faster / lower latency
  final bool improved;
  final bool withinNoiseMargin;
  final bool routeMismatch;
  final String label;

  const LatencyDeltaSummary({
    required this.baselineMs,
    required this.optimizedMs,
    required this.deltaMs,
    required this.improved,
    required this.withinNoiseMargin,
    required this.routeMismatch,
    required this.label,
  });

  static LatencyDeltaSummary? compare(
    LatencyMeasurement? baseline,
    LatencyMeasurement? optimized,
  ) {
    if (baseline == null || optimized == null || !baseline.valid || !optimized.valid) {
      return null;
    }
    if (baseline.method != optimized.method) return null;

    final baseVal = baseline.method == 'pipeline_timestamp'
        ? baseline.effectiveTotalPipelineMs
        : baseline.medianMs;
    final optVal = optimized.method == 'pipeline_timestamp'
        ? optimized.effectiveTotalPipelineMs
        : optimized.medianMs;
    final delta = optVal - baseVal;
    final noiseMargin = baseline.method == 'acoustic_loopback' ? 8.0 : 2.0;
    final withinNoise = delta.abs() <= noiseMargin;
    final routeMismatch = baseline.routeLabel.isNotEmpty &&
        optimized.routeLabel.isNotEmpty &&
        baseline.routeLabel != optimized.routeLabel;

    final label = routeMismatch
        ? 'Different output routes (${baseline.routeLabel} vs ${optimized.routeLabel})'
        : withinNoise
            ? 'Within measurement margin (±${noiseMargin.toStringAsFixed(0)} ms)'
            : delta < 0
                ? '${delta.abs().toStringAsFixed(1)} ms lower measured latency'
                : '+${delta.toStringAsFixed(1)} ms higher measured latency';

    return LatencyDeltaSummary(
      baselineMs: baseVal,
      optimizedMs: optVal,
      deltaMs: delta,
      improved: !withinNoise && delta < 0,
      withinNoiseMargin: withinNoise,
      routeMismatch: routeMismatch,
      label: label,
    );
  }
}

class OptimizationCheckItem {
  final String title;
  final String detail;
  final String status; // 'active' | 'supported' | 'unavailable' | 'advisory'

  const OptimizationCheckItem({
    required this.title,
    required this.detail,
    required this.status,
  });
}

List<OptimizationCheckItem> buildOptimizationChecklist({
  required GamingModeConfig config,
  required BluetoothCapabilityReport report,
  required bool serviceRunning,
  required bool hasDynamicsProcessing,
}) {
  final isDirect = config.active && config.profile == GamingModeProfile.directPassthrough;
  final isLowLat = config.active && config.profile == GamingModeProfile.lowLatencyDsp;
  final frameLabel = report.activeDpFrameDurationMs > 0
      ? '${report.activeDpFrameDurationMs.round()} ms'
      : (isDirect ? '0 ms' : '—');

  return [
    OptimizationCheckItem(
      title: 'Zero-DSP Direct Pass-Through',
      detail: isDirect
          ? 'Effects detached from active sessions — 0 ms added by SoundForge.'
          : 'Optional mode detaching DynamicsProcessing/EQ completely while gaming.',
      status: isDirect ? 'active' : 'supported',
    ),
    OptimizationCheckItem(
      title: 'Time-Resolution DSP Variant',
      detail: !hasDynamicsProcessing
          ? 'Device uses legacy Platform Equalizer (no DynamicsProcessing variant control).'
          : isDirect
              ? 'Not needed while Direct Pass-Through is active.'
              : report.activeDpVariant == 'time_resolution'
                  ? 'Active on live engine (faster transient response than Frequency-Res).'
                  : (isLowLat && !serviceRunning
                      ? 'Ready — start DSP engine to apply VARIANT_FAVOR_TIME_RESOLUTION.'
                      : 'Currently using Frequency-Resolution mode (higher processing window).'),
      status: !hasDynamicsProcessing
          ? 'unavailable'
          : (report.activeDpVariant == 'time_resolution' || isDirect)
              ? 'active'
              : 'supported',
    ),
    OptimizationCheckItem(
      title: 'DSP Processing Frame Block',
      detail: isDirect
          ? 'Bypassed (0 ms app DSP block).'
          : !hasDynamicsProcessing
              ? 'Managed by legacy Equalizer HAL.'
              : 'Actual engine hint: $frameLabel (${report.activeDpStagesSummary}). Target: ${config.preferredFrameMs.round()} ms.',
      status: isDirect
          ? 'active'
          : !hasDynamicsProcessing
              ? 'unavailable'
              : (report.activeDpFrameDurationMs > 0 && report.activeDpFrameDurationMs <= 10.5)
                  ? 'active'
                  : 'supported',
    ),
    OptimizationCheckItem(
      title: 'Heavy Stage Bypass (MBC / PostEQ / Virtualizer / FFT)',
      detail: isDirect
          ? 'All optional stages fully detached.'
          : isLowLat
              ? [
                  if (config.bypassMbc) 'MBC off',
                  if (config.bypassPostEq) 'PostEQ off',
                  if (config.bypassVirtualizer) 'Virt off',
                  if (config.pauseVisualizer) 'FFT off',
                ].join(' • ').ifEmpty('All stages kept active')
              : 'Enable Gaming Mode to auto-bypass heavy stages (restores after match).',
      status: (isDirect ||
              (isLowLat &&
                  (config.bypassMbc ||
                      config.bypassPostEq ||
                      config.bypassVirtualizer ||
                      config.pauseVisualizer)))
          ? 'active'
          : 'supported',
    ),
    OptimizationCheckItem(
      title: 'Hardware Fast Audio Path',
      detail: report.hasLowLatencyFeature
          ? 'Supported (${report.nativeSampleRateHz} Hz • ${report.nativeFramesPerBuffer} frames / ${report.nativeBurstMs.toStringAsFixed(1)} ms burst).'
          : 'Device does not declare android.hardware.audio.low_latency.',
      status: report.hasLowLatencyFeature ? 'active' : 'unavailable',
    ),
    OptimizationCheckItem(
      title: 'Bluetooth LE Audio / GMAP Support',
      detail: report.isLeAudioRoute
          ? (report.hasGmapUuid
              ? 'Active LE Audio route with GMAP Gaming UUID (0x1858).'
              : 'Active LE Audio route (${report.deviceTypeLabel}).')
          : report.phoneLeAudioSupport == 'supported'
              ? (report.hasLeAudioProfile
                  ? 'Phone & earbuds advertise LE Audio, but Classic A2DP is active.'
                  : 'Phone supports LE Audio; connected earbuds do not advertise TMAP/GMAP.')
              : 'Unavailable on this phone/Android version (${report.phoneLeAudioSupport}).',
      status: report.isLeAudioRoute
          ? 'active'
          : (report.phoneLeAudioSupport == 'supported' && report.hasLeAudioProfile)
              ? 'advisory'
              : 'unavailable',
    ),
    OptimizationCheckItem(
      title: 'Bluetooth Codec Override (SBC/AAC/aptX/LDAC)',
      detail: 'Blocked by Android for non-system apps (no root). Use Bluetooth or Developer Options manually.',
      status: 'unavailable',
    ),
  ];
}

extension _StringFallback on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
