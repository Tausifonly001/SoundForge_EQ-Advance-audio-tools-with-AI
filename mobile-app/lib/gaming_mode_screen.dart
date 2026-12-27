// SoundForge EQ — Advanced Gaming Mode & Latency Lab Screen
// Copyright © 2026 Tausifonly001 — All Rights Reserved.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dsp_engine.dart';
import 'gaming_mode.dart';
import 'studio_theme.dart';

class GamingModeScreen extends StatefulWidget {
  final DspController dsp;

  const GamingModeScreen({super.key, required this.dsp});

  @override
  State<GamingModeScreen> createState() => _GamingModeScreenState();
}

class _GamingModeScreenState extends State<GamingModeScreen> {
  int _benchTab = 0; // 0 = Pipeline Stack, 1 = Acoustic Loopback

  DspController get _dsp => widget.dsp;
  StudioPalette get _p => StudioPalette.forMode(_dsp.themeMode);

  @override
  void initState() {
    super.initState();
    _dsp.addListener(_onChanged);
    _dsp.refreshGamingDiagnostics();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _dsp.removeListener(_onChanged);
    super.dispose();
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  Future<void> _handleBottleneckAction(String action) async {
    switch (action) {
      case 'enable_gaming_mode':
        await _dsp.setGamingMode(active: true);
        _showSnack('Gaming Mode activated (${_dsp.gamingConfig.profile.label})');
        break;
      case 'open_bt_settings':
        await _dsp.openBluetoothSettings();
        break;
      case 'open_sound_settings':
        await _dsp.openSoundSettings();
        break;
      case 'request_bt_permission':
        final ok = await _dsp.requestBluetoothConnectPermission();
        _showSnack(ok ? 'Bluetooth profile inspection enabled' : 'Permission denied — using AudioDeviceInfo fallback');
        break;
    }
  }

  Future<void> _runPipelineTest({required bool saveAsBaseline}) async {
    final res = await _dsp.runPipelineLatencyTest(saveAsBaseline: saveAsBaseline);
    if (!mounted) return;
    if (res == null || !res.valid) {
      _showSnack(res?.error ?? 'Pipeline measurement unavailable on this route.');
    } else {
      _showSnack(
        saveAsBaseline
            ? 'Baseline saved: ${res.effectiveTotalPipelineMs.toStringAsFixed(1)} ms (stack + DSP)'
            : 'Optimized measured: ${res.effectiveTotalPipelineMs.toStringAsFixed(1)} ms (stack + DSP)',
      );
    }
  }

  Future<void> _runAcousticTest({required bool saveAsBaseline}) async {
    if (!_dsp.fftPermissionGranted) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _p.cardBg,
          title: Text('Microphone Needed for Acoustic Test', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: _p.textPrimary)),
          content: Text(
            'To measure true wireless earbud delay (including Bluetooth radio & DAC buffers), SoundForge plays a short safe -15 dBFS chirp and listens locally via your phone mic to detect the exact echo time. No audio is saved or uploaded.',
            style: TextStyle(fontSize: 12.5, height: 1.4, color: _p.textMuted),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _p.cyanAccent, foregroundColor: _p.onAccent),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Allow & Measure', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      );
      if (confirm != true) return;
      final ok = await _dsp.requestRecordAudioPermission();
      if (!ok) {
        _showSnack('Microphone permission denied.');
        return;
      }
    }
    final res = await _dsp.runAcousticLatencyTest(saveAsBaseline: saveAsBaseline);
    if (!mounted) return;
    if (res == null || res.cancelled) {
      _showSnack('Acoustic test cancelled.');
    } else if (!res.valid) {
      _showSnack(res.error ?? 'Could not detect acoustic chirp reliably.');
    } else {
      _showSnack(
        saveAsBaseline
            ? 'Baseline acoustic: ${res.medianMs.toStringAsFixed(1)} ms (${res.confidence} confidence)'
            : 'Optimized acoustic: ${res.medianMs.toStringAsFixed(1)} ms (${res.confidence} confidence)',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final cfg = _dsp.gamingConfig;
    final report = _dsp.gamingReport;
    final checklist = buildOptimizationChecklist(
      config: cfg,
      report: report,
      serviceRunning: _dsp.serviceRunning,
      hasDynamicsProcessing: _dsp.hasDynamicsProcessing,
    );

    return Scaffold(
      backgroundColor: p.bgCanvas,
      appBar: AppBar(
        backgroundColor: p.navBg,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 4,
        title: Row(
          children: [
            Icon(
              Icons.sports_esports_rounded,
              size: 20,
              color: cfg.active ? p.emeraldOk : p.cyanAccent,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Gaming Mode',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: p.textPrimary),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Bluetooth & Audio Diagnostics',
            icon: Icon(Icons.refresh_rounded, color: p.cyanAccent),
            onPressed: _dsp.refreshGamingDiagnostics,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 28),
          children: [
            _buildMasterHeroCard(p, cfg, report),
            const SizedBox(height: 12),
            _buildLatencyLabCard(p, cfg, report),
            const SizedBox(height: 12),
            _buildDeviceAndBluetoothCard(p, report),
            const SizedBox(height: 12),
            _buildOptimizationChecklistCard(p, cfg, checklist),
            const SizedBox(height: 12),
            _buildBottlenecksCard(p, report),
            const SizedBox(height: 12),
            _buildOemAndSettingsCard(p, report),
            const SizedBox(height: 12),
            _buildHonestLimitsCard(p),
          ],
        ),
      ),
    );
  }

  Widget _card({required Widget child, Color? borderColor, bool elevated = false}) {
    final p = _p;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: p.cardDecoration(borderColor: borderColor, elevated: elevated, radius: 18),
      child: child,
    );
  }

  Widget _badge(String text, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11.5, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              style: studioMonoStyle(fontSize: 9.8, color: color),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMasterHeroCard(
    StudioPalette p,
    GamingModeConfig cfg,
    BluetoothCapabilityReport report,
  ) {
    final active = cfg.active;
    final isDirect = cfg.profile == GamingModeProfile.directPassthrough;
    final accent = active ? (isDirect ? p.emeraldOk : p.cyanAccent) : p.textMuted;

    final statusSubtitle = !active
        ? 'Normal studio DSP pipeline active. Tap enable to minimize app-side latency.'
        : isDirect
            ? 'Zero-DSP pass-through active • SoundForge effects detached from audio sessions.'
            : 'Low-latency DSP active • ${_dsp.serviceRunning ? "${report.activeDpVariant == "time_resolution" ? "Time-Res" : report.activeDpVariant} @ ${report.activeDpFrameDurationMs.round()} ms" : "Target: Time-Res @ ${cfg.preferredFrameMs.round()} ms"}';

    return _card(
      elevated: true,
      borderColor: active ? accent.withValues(alpha: 0.55) : p.borderLine,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: p.isDark ? 0.16 : 0.12),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: accent.withValues(alpha: 0.45)),
                ),
                child: Icon(
                  active ? Icons.bolt_rounded : Icons.sports_esports_outlined,
                  size: 24,
                  color: accent,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      active ? 'GAMING MODE ACTIVE' : 'GAMING MODE OFF',
                      style: studioMonoStyle(fontSize: 11, color: accent),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      report.deviceRouteLabel,
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textPrimary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Switch(
                value: active,
                activeTrackColor: accent,
                onChanged: (v) async {
                  HapticFeedback.mediumImpact();
                  await _dsp.setGamingMode(active: v);
                  _showSnack(
                    v
                        ? 'Gaming Mode ON • ${cfg.profile.label}'
                        : 'Gaming Mode OFF • Studio DSP settings restored',
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            statusSubtitle,
            style: TextStyle(fontSize: 11.8, height: 1.38, color: p.textMuted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _badge(
                report.capabilityTierLabel,
                report.isBluetoothRoute && !report.isLeAudioRoute ? p.amberWarn : p.emeraldOk,
                icon: report.isBluetoothRoute ? Icons.bluetooth_audio_rounded : Icons.headphones_rounded,
              ),
              if (report.scoActive)
                _badge('SCO Voice Active', p.coralPeak, icon: Icons.mic_rounded),
              if (report.spatializerEnabled)
                _badge('Spatial Audio ON', p.amberWarn, icon: Icons.surround_sound_rounded),
            ],
          ),
          const SizedBox(height: 12),
          Text('OPTIMIZATION STRATEGY', style: p.sectionLabelStyle),
          const SizedBox(height: 6),
          Row(
            children: GamingModeProfile.values.map((prof) {
              final sel = cfg.profile == prof;
              final col = prof == GamingModeProfile.directPassthrough ? p.emeraldOk : p.cyanAccent;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: prof == GamingModeProfile.lowLatencyDsp ? 6 : 0),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _dsp.setGamingMode(profile: prof);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      decoration: BoxDecoration(
                        color: sel ? col.withValues(alpha: 0.14) : p.bgCanvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: sel ? col : p.borderLine, width: sel ? 1.4 : 1.0),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            prof.label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: sel ? col : p.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            prof == GamingModeProfile.directPassthrough
                                ? '0 ms app DSP'
                                : 'Time-Res EQ',
                            style: studioMonoStyle(fontSize: 9.8, color: p.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Text(
            cfg.profile.description,
            style: TextStyle(fontSize: 11, height: 1.35, color: p.textMuted),
          ),
          if (cfg.profile == GamingModeProfile.lowLatencyDsp) ...[
            const SizedBox(height: 12),
            Text('TARGET DSP FRAME BLOCK', style: p.sectionLabelStyle),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: const [5.0, 10.0, 20.0].map((ms) {
                return _frameChip(p, ms, cfg.preferredFrameMs);
              }).toList(),
            ),
            const SizedBox(height: 10),
            _compactSwitch(
              p,
              'Auto-Bypass 3-Band MBC',
              'Skips multiband compression overhead while gaming',
              cfg.bypassMbc,
              (v) => _dsp.setGamingMode(bypassMbc: v),
            ),
            _compactSwitch(
              p,
              'Auto-Bypass PostEQ Stack',
              'Skips secondary headphone correction layer',
              cfg.bypassPostEq,
              (v) => _dsp.setGamingMode(bypassPostEq: v),
            ),
            _compactSwitch(
              p,
              'Auto-Bypass Hardware Virtualizer',
              'Removes extra spatial effect buffering',
              cfg.bypassVirtualizer,
              (v) => _dsp.setGamingMode(bypassVirtualizer: v),
            ),
            _compactSwitch(
              p,
              'Pause FFT Visualizer Tap',
              'Reduces audio-server CPU contention during matches',
              cfg.pauseVisualizer,
              (v) => _dsp.setGamingMode(pauseVisualizer: v),
            ),
            _compactSwitch(
              p,
              'Keep Main PreEQ Active',
              'Keep footstep/gunshot EQ tuning enabled in Time-Res mode',
              cfg.keepEqEnabled,
              (v) => _dsp.setGamingMode(keepEqEnabled: v),
            ),
            _compactSwitch(
              p,
              'Keep Safety Limiter',
              'Prevents digital clipping spikes on loud gunshots',
              cfg.keepLimiterEnabled,
              (v) => _dsp.setGamingMode(keepLimiterEnabled: v),
            ),
          ],
        ],
      ),
    );
  }

  Widget _frameChip(StudioPalette p, double ms, double current) {
    final sel = (current - ms).abs() < 0.5;
    final tag = switch (ms.round()) {
      5 => '5 ms (Ultra)',
      10 => '10 ms (Balanced)',
      _ => '20 ms (Safe)',
    };
    return ChoiceChip(
      label: Text(
        tag,
        style: studioMonoStyle(
          fontSize: 10.5,
          color: sel ? p.onAccent : p.textPrimary,
        ),
      ),
      selected: sel,
      selectedColor: p.cyanAccent,
      backgroundColor: p.bgCanvas,
      side: BorderSide(color: sel ? p.cyanAccent : p.borderLine),
      onSelected: (_) {
        HapticFeedback.selectionClick();
        _dsp.setGamingMode(preferredFrameMs: ms);
      },
    );
  }

  Widget _compactSwitch(
    StudioPalette p,
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w700, color: p.textPrimary)),
                Text(subtitle, style: TextStyle(fontSize: 10.6, color: p.textMuted)),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _buildLatencyLabCard(
    StudioPalette p,
    GamingModeConfig cfg,
    BluetoothCapabilityReport report,
  ) {
    final isAcoustic = _benchTab == 1;
    final base = isAcoustic ? _dsp.acousticBaseline : _dsp.pipelineBaseline;
    final opt = isAcoustic ? _dsp.acousticOptimized : _dsp.pipelineOptimized;
    final delta = LatencyDeltaSummary.compare(base, opt);
    final busy = isAcoustic ? _dsp.acousticBenchBusy : _dsp.pipelineBenchBusy;

    return _card(
      borderColor: p.skyAccent.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.speed_rounded, size: 19, color: p.skyAccent),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Measured Latency Lab', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textPrimary)),
                    Text('Real hardware measurements — zero fake stats', style: TextStyle(fontSize: 11, color: p.textMuted)),
                  ],
                ),
              ),
              if (base != null || opt != null)
                TextButton(
                  onPressed: () => _dsp.clearLatencyBenchmarks(acoustic: isAcoustic),
                  child: const Text('Clear'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: p.bgCanvas,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.borderLine),
            ),
            child: Row(
              children: [
                _labTabPill(p, 0, 'Pipeline Stack'),
                _labTabPill(p, 1, 'Acoustic Loopback'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: (isAcoustic ? p.cyanAccent : p.amberWarn).withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: (isAcoustic ? p.cyanAccent : p.amberWarn).withValues(alpha: 0.35)),
            ),
            child: Text(
              isAcoustic
                  ? 'End-to-end physical test (opt-in mic): plays 5 short -15 dBFS chirps and measures round-trip echo delay including Bluetooth radio, earbud DAC, and phone mic. Hold earbud right next to the phone mic in a quiet room.'
                  : 'Fast app/pipeline test (no mic): measures AudioTrack.getTimestamp() + configured DynamicsProcessing block hint. NOTE: EXCLUDES Bluetooth wireless radio & earbud DAC delay — use Acoustic Loopback for total wireless lag.',
              style: TextStyle(fontSize: 11, height: 1.38, color: p.textPrimary),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _measurementSlot(p, 'BEFORE (BASELINE)', base, p.textMuted)),
              const SizedBox(width: 8),
              Expanded(child: _measurementSlot(p, 'AFTER (CURRENT)', opt, cfg.active ? p.emeraldOk : p.skyAccent)),
            ],
          ),
          if (delta != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: (delta.improved ? p.emeraldOk : p.amberWarn).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: (delta.improved ? p.emeraldOk : p.amberWarn).withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  Icon(
                    delta.improved ? Icons.trending_down_rounded : Icons.info_outline_rounded,
                    size: 16,
                    color: delta.improved ? p.emeraldOk : p.amberWarn,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      delta.label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: delta.improved ? p.emeraldOk : p.amberWarn,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (isAcoustic && busy)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: p.coralPeak, side: BorderSide(color: p.coralPeak)),
                onPressed: _dsp.cancelAcousticLatencyTest,
                icon: const Icon(Icons.stop_rounded, size: 17),
                label: const Text('Cancel Acoustic Test (listening…)', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => isAcoustic
                            ? _runAcousticTest(saveAsBaseline: true)
                            : _runPipelineTest(saveAsBaseline: true),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(busy ? 'Measuring…' : 'Measure Baseline', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: p.cyanAccent, foregroundColor: p.onAccent),
                    onPressed: busy
                        ? null
                        : () => isAcoustic
                            ? _runAcousticTest(saveAsBaseline: false)
                            : _runPipelineTest(saveAsBaseline: false),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(busy ? 'Measuring…' : 'Measure Optimized', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
              ],
            ),
          if (_dsp.lastBenchError != null) ...[
            const SizedBox(height: 8),
            Text(_dsp.lastBenchError!, style: TextStyle(fontSize: 11, color: p.coralPeak)),
          ],
        ],
      ),
    );
  }

  Widget _labTabPill(StudioPalette p, int index, String label) {
    final sel = _benchTab == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => setState(() => _benchTab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: sel ? p.cyanAccent.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: sel ? Border.all(color: p.cyanAccent.withValues(alpha: 0.45)) : null,
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                  color: sel ? p.cyanAccent : p.textMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _measurementSlot(
    StudioPalette p,
    String title,
    LatencyMeasurement? m,
    Color accent,
  ) {
    final valueText = (m == null || !m.valid)
        ? '—'
        : (m.method == 'pipeline_timestamp'
            ? '${m.effectiveTotalPipelineMs.toStringAsFixed(1)} ms'
            : '${m.medianMs.toStringAsFixed(1)} ms');

    final detailText = (m == null)
        ? 'Not measured'
        : !m.valid
            ? (m.error ?? 'Failed')
            : m.method == 'pipeline_timestamp'
                ? 'Track ${m.medianMs.toStringAsFixed(1)} + DSP ${m.dspFrameDurationMs.toStringAsFixed(0)} ms\n${m.performanceMode} • ${m.sampleCount} samples'
                : 'Min ${m.minMs.toStringAsFixed(0)} / Max ${m.maxMs.toStringAsFixed(0)} ms\nSNR ${m.snrDb.toStringAsFixed(0)} dB • ${m.confidence}';

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: p.bgCanvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: m?.valid == true ? accent.withValues(alpha: 0.45) : p.borderLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: studioMonoStyle(fontSize: 8.8, color: p.textMuted)),
          const SizedBox(height: 4),
          Text(valueText, style: studioMonoStyle(fontSize: 17, color: m?.valid == true ? accent : p.textMuted)),
          const SizedBox(height: 3),
          Text(
            detailText,
            style: TextStyle(fontSize: 9.8, height: 1.32, color: p.textMuted),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceAndBluetoothCard(StudioPalette p, BluetoothCapabilityReport report) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                report.isBluetoothRoute ? Icons.bluetooth_connected_rounded : Icons.settings_input_hdmi_rounded,
                size: 19,
                color: p.cyanAccent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Connected Audio & Bluetooth Capabilities',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final w = (constraints.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _kvTile(p, w, 'Output Type', report.deviceTypeLabel, p.cyanAccent),
                  _kvTile(p, w, 'Game Route (API 33+)', report.gameRoutedDeviceLabel, p.skyAccent),
                  _kvTile(p, w, 'Native Sample Rate', '${report.nativeSampleRateHz} Hz', p.emeraldOk),
                  _kvTile(
                    p,
                    w,
                    'Native Burst Buffer',
                    report.nativeFramesPerBuffer > 0
                        ? '${report.nativeFramesPerBuffer} fr (${report.nativeBurstMs.toStringAsFixed(1)} ms)'
                        : 'Unknown',
                    report.hasLowLatencyFeature ? p.emeraldOk : p.amberWarn,
                  ),
                  _kvTile(
                    p,
                    w,
                    'Phone LE Audio',
                    report.phoneLeAudioSupport.toUpperCase(),
                    report.phoneLeAudioSupport == 'supported' ? p.emeraldOk : p.textMuted,
                  ),
                  _kvTile(
                    p,
                    w,
                    'Spatializer / Head Track',
                    report.spatializerEnabled
                        ? (report.headTrackerAvailable ? 'ON (+Head Track)' : 'ON')
                        : (report.spatializerSupported ? 'OFF (Available)' : 'None'),
                    report.spatializerEnabled ? p.amberWarn : p.emeraldOk,
                  ),
                ],
              );
            },
          ),
          if (report.sampleRates.isNotEmpty || report.encodings.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Reported format: ${report.sampleRates.isEmpty ? "Default" : report.sampleRates.map((r) => "${(r / 1000).toStringAsFixed(r % 1000 == 0 ? 0 : 1)}k").join(", ")} Hz • ${report.encodings.isEmpty ? "Standard PCM" : report.encodings.join(", ")}',
              style: studioMonoStyle(fontSize: 9.8, color: p.textMuted, fontWeight: FontWeight.w500),
            ),
          ],
          if (report.advertisedProfiles.isNotEmpty) ...[
            const SizedBox(height: 9),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: report.advertisedProfiles
                  .map((prof) => _badge(prof, prof.contains('GMAP') || prof.contains('TMAP') ? p.emeraldOk : p.skyAccent))
                  .toList(),
            ),
          ],
          if (report.btProfileNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(report.btProfileNote, style: TextStyle(fontSize: 11, height: 1.35, color: p.textMuted)),
          ],
          if (!report.bluetoothConnectPermissionGranted && report.isBluetoothRoute) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _handleBottleneckAction('request_bt_permission'),
                icon: Icon(Icons.bluetooth_searching_rounded, size: 16, color: p.skyAccent),
                label: const Text('Inspect Earbud LE Audio / GMAP UUIDs', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: p.bgCanvas,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.borderLine),
            ),
            child: Text(
              report.codecVisibilityNote,
              style: TextStyle(fontSize: 10.6, height: 1.35, color: p.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kvTile(StudioPalette p, double width, String label, String value, Color accent) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: p.bgCanvas,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: p.borderLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 9.8, fontWeight: FontWeight.w600, color: p.textMuted)),
          const SizedBox(height: 2),
          Text(
            value,
            style: studioMonoStyle(fontSize: 10.8, color: accent),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildOptimizationChecklistCard(
    StudioPalette p,
    GamingModeConfig cfg,
    List<OptimizationCheckItem> items,
  ) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.checklist_rounded, size: 19, color: p.emeraldOk),
              const SizedBox(width: 8),
              Text('Optimization Status', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary)),
            ],
          ),
          const SizedBox(height: 8),
          ...items.map((item) {
            final (col, tag) = switch (item.status) {
              'active' => (p.emeraldOk, 'ACTIVE'),
              'supported' => (p.skyAccent, 'READY'),
              'advisory' => (p.amberWarn, 'CHECK'),
              _ => (p.textMuted, 'N/A'),
            };
            return Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: p.bgCanvas,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: item.status == 'active' ? col.withValues(alpha: 0.42) : p.borderLine),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      item.status == 'active'
                          ? Icons.check_circle_rounded
                          : item.status == 'advisory'
                              ? Icons.warning_amber_rounded
                              : item.status == 'supported'
                                  ? Icons.radio_button_unchecked_rounded
                                  : Icons.block_rounded,
                      size: 16,
                      color: col,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w700, color: p.textPrimary),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(tag, style: studioMonoStyle(fontSize: 8.8, color: col)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(item.detail, style: TextStyle(fontSize: 10.7, height: 1.32, color: p.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildBottlenecksCard(StudioPalette p, BluetoothCapabilityReport report) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.radar_rounded, size: 19, color: p.amberWarn),
              const SizedBox(width: 8),
              Text(
                'Detected Bottlenecks (${report.bottlenecks.length})',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (report.bottlenecks.isEmpty)
            Text(
              'No major app-side or system bottlenecks detected on the current audio route.',
              style: TextStyle(fontSize: 11.5, color: p.emeraldOk),
            )
          else
            ...report.bottlenecks.map((b) {
              final col = b.severity == 'high'
                  ? p.coralPeak
                  : (b.severity == 'medium' ? p.amberWarn : p.skyAccent);
              final actionLabel = switch (b.action) {
                'enable_gaming_mode' => 'Optimize',
                'open_bt_settings' => 'BT Settings',
                'open_sound_settings' => 'Sound Settings',
                'request_bt_permission' => 'Grant',
                _ => null,
              };
              return Container(
                margin: const EdgeInsets.only(bottom: 7),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.bgCanvas,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: col.withValues(alpha: 0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(width: 7, height: 7, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(b.title, style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(b.detail, style: TextStyle(fontSize: 10.8, height: 1.35, color: p.textMuted)),
                    if (actionLabel != null) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: col,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                          onPressed: () => _handleBottleneckAction(b.action),
                          child: Text(actionLabel, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildOemAndSettingsCard(StudioPalette p, BluetoothCapabilityReport report) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('System & OEM Tuning Shortcuts', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary)),
          const SizedBox(height: 5),
          Text(
            report.oemGuidance.isNotEmpty
                ? report.oemGuidance
                : 'Use system Bluetooth and Sound settings to switch codecs, disable Dolby/Spatializer, or enable earbud Game Mode.',
            style: TextStyle(fontSize: 11.2, height: 1.38, color: p.textMuted),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _dsp.openBluetoothSettings,
                icon: Icon(Icons.bluetooth_rounded, size: 15, color: p.skyAccent),
                label: const Text('Bluetooth Settings', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
              OutlinedButton.icon(
                onPressed: _dsp.openDeveloperOptions,
                icon: Icon(Icons.developer_mode_rounded, size: 15, color: p.cyanAccent),
                label: const Text('Developer Options', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
              OutlinedButton.icon(
                onPressed: _dsp.openSoundSettings,
                icon: Icon(Icons.spatial_audio_off_rounded, size: 15, color: p.amberWarn),
                label: const Text('Sound / Spatial', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHonestLimitsCard(StudioPalette p) {
    return _card(
      borderColor: p.borderLine,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_outlined, size: 18, color: p.textMuted),
              const SizedBox(width: 7),
              Text('Technical Honesty & Hardware Limits', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textPrimary)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '• SoundForge legitimately minimizes app-side DSP latency via Time-Resolution mode, smaller frame blocks, stage bypassing, or zero-DSP detachment.\n'
            '• Unrooted Android prevents third-party apps from changing Bluetooth radio jitter buffers, forcing A2DP codecs, or modifying earbud DSP firmware.\n'
            '• Inexpensive Classic A2DP earbuds typically carry 120–300 ms of hardware/transport delay; software tuning cannot turn them into dedicated 2.4 GHz or LE Audio GMAP gaming earbuds.',
            style: TextStyle(fontSize: 10.9, height: 1.42, color: p.textMuted),
          ),
        ],
      ),
    );
  }
}
