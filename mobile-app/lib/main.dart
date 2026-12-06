// SoundForge EQ — Mobile Studio UI
// Copyright © 2026 Tausifonly001 — All Rights Reserved.

import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'ai_chat_screen.dart';
import 'autoeq_catalog.dart';
import 'dsp_engine.dart';
import 'eq_curve_widget.dart';
import 'precision_sliders.dart';
import 'studio_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SoundForgeApp());
}

class SoundForgeApp extends StatefulWidget {
  final DspController? dsp;

  const SoundForgeApp({super.key, this.dsp});

  @override
  State<SoundForgeApp> createState() => _SoundForgeAppState();
}

class _SoundForgeAppState extends State<SoundForgeApp> {
  late final DspController _dsp;
  late final bool _ownsDsp;

  @override
  void initState() {
    super.initState();
    _ownsDsp = widget.dsp == null;
    _dsp = widget.dsp ?? DspController();
    _dsp.addListener(_onChanged);
    _dsp.init();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _dsp.removeListener(_onChanged);
    if (_ownsDsp) {
      _dsp.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudioPalette.forMode(_dsp.themeMode);
    return MaterialApp(
      title: 'SoundForge EQ',
      debugShowCheckedModeBanner: false,
      theme: palette.toThemeData(),
      home: SoundForgeHomePage(dsp: _dsp),
    );
  }
}

class SoundForgeHomePage extends StatefulWidget {
  final DspController dsp;

  const SoundForgeHomePage({super.key, required this.dsp});

  @override
  State<SoundForgeHomePage> createState() => _SoundForgeHomePageState();
}

class _SoundForgeHomePageState extends State<SoundForgeHomePage> with SingleTickerProviderStateMixin {
  int _tabIndex = 0;
  int _selectedMbcBand = 0;
  final TextEditingController _presetTitleCtrl = TextEditingController();
  late final AnimationController _pulseCtrl;

  DspController get _dsp => widget.dsp;
  StudioPalette get _p => StudioPalette.forMode(_dsp.themeMode);

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _dsp.addListener(_onDspChanged);
    _syncPulseState();
  }

  void _onDspChanged() {
    _syncPulseState();
    if (mounted) setState(() {});
  }

  void _syncPulseState() {
    final shouldPulse = _dsp.serviceRunning && !_dsp.bypassed && (_dsp.activePlaybackCount > 0 || _dsp.testSignalActive);
    if (shouldPulse && !_pulseCtrl.isAnimating) {
      _pulseCtrl.repeat(reverse: true);
    } else if (!shouldPulse && _pulseCtrl.isAnimating) {
      _pulseCtrl.stop();
      _pulseCtrl.value = 0.0;
    }
  }

  @override
  void dispose() {
    _dsp.removeListener(_onDspChanged);
    _pulseCtrl.dispose();
    _presetTitleCtrl.dispose();
    super.dispose();
  }

  String _formatFreq(double hz) {
    final rounded = hz.round();
    if (rounded >= 1000) {
      return '${(rounded / 1000).toStringAsFixed(rounded % 1000 == 0 ? 0 : 1)}k';
    }
    return '$rounded';
  }

  double _freqToLog(double hz) => (math.log(hz.clamp(20.0, 20000.0) / 20.0) / math.log(1000.0)).clamp(0.0, 1.0);
  double _logToFreq(double t) => (20.0 * math.pow(1000.0, t.clamp(0.0, 1.0))).roundToDouble();
  double _sineFreqToLog(double hz) => (math.log(hz.clamp(20.0, 16000.0) / 20.0) / math.log(800.0)).clamp(0.0, 1.0);
  double _logToSineFreq(double t) => (20.0 * math.pow(800.0, t.clamp(0.0, 1.0))).roundToDouble();
  double _qToLog(double q) => (math.log(q.clamp(0.1, 18.0) / 0.1) / math.log(180.0)).clamp(0.0, 1.0);
  double _logToQ(double t) => (0.1 * math.pow(180.0, t.clamp(0.0, 1.0)) * 100).round() / 100.0;

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _p.cardBgHi,
        content: Text(msg, style: TextStyle(color: _p.textPrimary)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildHeaderEngineBar(),
            Expanded(
              child: IndexedStack(
                index: _tabIndex,
                children: [
                  _buildEqConsolesTab(),
                  _buildBassAndBoostTab(),
                  _buildDynamicsTab(),
                  _buildRoutesAndLabTab(),
                  _buildPresetsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: p.navBg,
        indicatorColor: p.cyanAccent.withValues(alpha: 0.18),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.equalizer_rounded), label: 'EQ'),
          NavigationDestination(icon: Icon(Icons.volume_up_rounded), label: 'Bass'),
          NavigationDestination(icon: Icon(Icons.tune_rounded), label: 'Dynamics'),
          NavigationDestination(icon: Icon(Icons.sensors_rounded), label: 'Routes'),
          NavigationDestination(icon: Icon(Icons.bookmarks_rounded), label: 'Presets'),
        ],
      ),
    );
  }

  Future<bool> _confirmAction({
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    bool destructive = false,
  }) async {
    final p = _p;
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.cardBg,
        title: Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textPrimary)),
        content: Text(message, style: TextStyle(fontSize: 12.5, color: p.textMuted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: destructive ? p.coralPeak : p.cyanAccent,
              foregroundColor: p.isDark ? p.bgCanvas : Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    return res == true;
  }

  Widget _buildHeaderEngineBar() {
    final p = _p;
    final active = _dsp.serviceRunning;
    final bypassed = _dsp.bypassed;
    final lost = active && _dsp.anyControlLost;
    final initFailed = active && _dsp.engineInitFailed;

    final String statusLine = !active
        ? (_dsp.lastError != null
            ? 'Engine Init Failed • Check diagnostics'
            : 'Standby • Tap START to attach DSP')
        : initFailed
            ? 'ENGINE ERROR • ${_dsp.lastError ?? "No native DSP effect available"}'
            : lost
                ? 'CONTROL LOST • System/OEM effect took priority'
                : (bypassed
                    ? 'BYPASSED • Dry audio pass-through'
                    : '${_dsp.routeLabel} • ${_dsp.consoleMode.label} • +${_dsp.volumeBoostDb.toStringAsFixed(0)}dB');

    final Color statusColor = !active
        ? (_dsp.lastError != null ? p.coralPeak : p.textMuted)
        : (initFailed || lost)
            ? p.coralPeak
            : (bypassed ? p.amberWarn : p.emeraldOk);

    final IconData routeIcon = switch (_dsp.routeCategory) {
      'bluetooth' => Icons.bluetooth_audio_rounded,
      'wired' => Icons.headphones_rounded,
      'usb' => Icons.usb_rounded,
      _ => Icons.speaker_rounded,
    };

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.cardBgHi, p.cardBg],
        ),
        border: Border.all(
          color: (active && initFailed) || (!active && _dsp.lastError != null)
              ? p.coralPeak.withValues(alpha: 0.7)
              : active
                  ? (lost
                      ? p.coralPeak.withValues(alpha: 0.65)
                      : (bypassed ? p.amberWarn.withValues(alpha: 0.5) : p.cyanAccent.withValues(alpha: 0.45)))
                  : p.borderLine,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Semantics(
                label: 'SoundForge EQ emblem',
                child: AnimatedBuilder(
                  animation: _pulseCtrl,
                  builder: (context, _) {
                    final glow = (active && !bypassed && (_dsp.activePlaybackCount > 0 || _dsp.testSignalActive))
                        ? (0.28 + _pulseCtrl.value * 0.45)
                        : 0.0;
                    return Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [p.cardBgHi, p.bgCanvas],
                        ),
                        border: Border.all(
                          color: glow > 0 ? p.cyanAccent.withValues(alpha: glow + 0.25) : p.cyanAccent.withValues(alpha: 0.4),
                          width: glow > 0 ? 1.5 : 1.0,
                        ),
                        boxShadow: glow > 0
                            ? [BoxShadow(color: p.cyanAccent.withValues(alpha: glow * 0.35), blurRadius: 10)]
                            : null,
                      ),
                      child: CustomPaint(
                        painter: _BrandLogoPainter(
                          palette: p,
                          pulsePhase: _pulseCtrl.value,
                          isLive: glow > 0,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SoundForge EQ',
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.textPrimary, letterSpacing: -0.2),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      statusLine,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (active)
                TextButton(
                  onPressed: _dsp.toggleBypass,
                  style: TextButton.styleFrom(
                    foregroundColor: bypassed ? p.amberWarn : p.textMuted,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text(
                    bypassed ? 'RESUME' : 'BYPASS',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              FilledButton.icon(
                onPressed: _dsp.toggleService,
                style: FilledButton.styleFrom(
                  backgroundColor: active ? (initFailed ? p.coralPeak : p.emeraldOk) : p.cyanAccent,
                  foregroundColor: p.isDark ? p.bgCanvas : Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                icon: Icon(
                  active ? (initFailed ? Icons.error_outline_rounded : Icons.power_settings_new_rounded) : Icons.play_arrow_rounded,
                  size: 17,
                ),
                label: Text(active ? (initFailed ? 'ERR' : 'ON') : 'START', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => _tabIndex = 3),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: p.bgCanvas,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _dsp.globalMixMode ? p.amberWarn.withValues(alpha: 0.45) : p.borderLine),
                    ),
                    child: Row(
                      children: [
                        Icon(routeIcon, size: 14, color: p.skyAccent),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _dsp.globalMixMode
                                ? '${_dsp.routeLabel} • Legacy Sess 0 (Exp)'
                                : '${_dsp.routeLabel} • Per-App • ${_dsp.activeProfileSource}',
                            style: TextStyle(fontSize: 11, color: p.textPrimary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (_dsp.activePlaybackCount > 0)
                          Text(
                            '${_dsp.activePlaybackCount} act',
                            style: TextStyle(fontSize: 10, color: p.emeraldOk, fontWeight: FontWeight.w700),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              FilledButton.tonalIcon(
                onPressed: _openAiSoundTunerSheet,
                style: FilledButton.styleFrom(
                  backgroundColor: _dsp.aiConfig.hasApiKey
                      ? p.cyanAccent.withValues(alpha: 0.18)
                      : p.amberWarn.withValues(alpha: 0.16),
                  foregroundColor: _dsp.aiConfig.hasApiKey ? p.cyanAccent : p.amberWarn,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                label: const Text('AI Chat', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 2),
              IconButton(
                onPressed: () {
                  final nextIdx = (_dsp.themeMode.index + 1) % StudioThemeMode.values.length;
                  final next = StudioThemeMode.values[nextIdx];
                  _dsp.setThemeMode(next);
                  _showSnack('Theme: ${next.label}');
                },
                tooltip: 'Switch Studio Theme (${_dsp.themeMode.label})',
                icon: Icon(
                  _dsp.themeMode == StudioThemeMode.daylightStudio ? Icons.light_mode_rounded : Icons.palette_outlined,
                  size: 18,
                  color: p.skyAccent,
                ),
              ),
              IconButton(
                onPressed: _dsp.openSystemEqSettings,
                tooltip: 'System Audio / Dolby / OEM EQ Settings',
                icon: Icon(Icons.settings_input_component_rounded, size: 18, color: p.textMuted),
              ),
              IconButton(
                onPressed: _openAboutCopyrightDialog,
                tooltip: 'About & Copyright (© 2026 Tausifonly001)',
                icon: Icon(Icons.info_outline_rounded, size: 18, color: p.textMuted),
              ),
            ],
          ),
          if (_dsp.persistenceWarning != null) ...[
            const SizedBox(height: 4),
            Text(_dsp.persistenceWarning!, style: TextStyle(fontSize: 10, color: p.amberWarn)),
          ],
          if (_dsp.lastError != null) ...[
            const SizedBox(height: 4),
            Text(_dsp.lastError!, style: TextStyle(fontSize: 10, color: p.coralPeak)),
          ],
        ],
      ),
    );
  }

  // ─── TAB 1: MULTI-CONSOLE EQ (7 / 10 / 12 / CUSTOM) + LANDSCAPE LAYOUT ─────

  Widget _buildEqConsolesTab() {
    final p = _p;
    final mode = _dsp.consoleMode;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 680;
        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 4, 6, 20),
                  children: [
                    _buildConsoleSwitcherStrip(p, mode),
                    const SizedBox(height: 8),
                    _buildAbAndSplitRow(p),
                    _buildHeadroomBanner(p),
                    const SizedBox(height: 8),
                    EqCurveWidget(controller: _dsp, height: 220),
                    const SizedBox(height: 6),
                    _buildCurveToolbar(p, mode),
                  ],
                ),
              ),
              Expanded(
                flex: 6,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(6, 4, 12, 20),
                  children: [
                    _buildFaderOrParametricConsole(p, mode),
                  ],
                ),
              ),
            ],
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
          children: [
            _buildConsoleSwitcherStrip(p, mode),
            const SizedBox(height: 8),
            _buildAbAndSplitRow(p),
            _buildHeadroomBanner(p),
            const SizedBox(height: 8),
            EqCurveWidget(controller: _dsp, height: 185),
            const SizedBox(height: 6),
            _buildCurveToolbar(p, mode),
            _buildFaderOrParametricConsole(p, mode),
          ],
        );
      },
    );
  }

  Widget _buildConsoleSwitcherStrip(StudioPalette p, EqConsoleMode mode) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.borderLine),
      ),
      child: Row(
        children: EqConsoleMode.values.map((m) {
          final active = mode == m;
          return Expanded(
            child: GestureDetector(
              onTap: () => _dsp.setConsoleMode(m),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: active ? p.cyanAccent : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      m.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: active ? (p.isDark ? p.bgCanvas : Colors.white) : p.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildAbAndSplitRow(StudioPalette p) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: p.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.borderLine),
      ),
      child: Column(
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              Text('A/B', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.textMuted)),
              for (final slot in ['A', 'B'])
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    slot,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: _dsp.activeSlot == slot ? (p.isDark ? p.bgCanvas : Colors.white) : p.textPrimary,
                    ),
                  ),
                  selected: _dsp.activeSlot == slot,
                  selectedColor: p.cyanAccent,
                  backgroundColor: p.bgCanvas,
                  side: BorderSide(color: p.borderLine),
                  onSelected: (_) => _dsp.switchToSlot(slot),
                ),
              TextButton(
                onPressed: () {
                  final target = _dsp.activeSlot == 'A' ? 'B' : 'A';
                  _dsp.storeSlot(target);
                  _showSnack('Copied current tuning to Slot $target');
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text('Copy->${_dsp.activeSlot == 'A' ? 'B' : 'A'}', style: TextStyle(fontSize: 11, color: p.skyAccent)),
              ),
              FilterChip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  'L/R',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: _dsp.channelSplitMode ? (p.isDark ? p.bgCanvas : Colors.white) : p.textMuted,
                  ),
                ),
                selected: _dsp.channelSplitMode,
                selectedColor: p.indigoAccent,
                backgroundColor: p.bgCanvas,
                side: BorderSide(color: p.borderLine),
                onSelected: (v) => _dsp.setChannelSplitMode(v),
              ),
              Text(
                'Peak ${_dsp.computeEstimatedPeakDb() >= 0 ? '+' : ''}${_dsp.computeEstimatedPeakDb().toStringAsFixed(1)} dB',
                style: studioMonoStyle(
                  fontSize: 10.5,
                  color: _dsp.hasClippingRisk ? p.coralPeak : (_dsp.hasHeavyLimitingRisk ? p.amberWarn : p.textMuted),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                tooltip: 'Undo (up to 25 steps)',
                icon: Icon(Icons.undo_rounded, size: 17, color: _dsp.canUndo ? p.cyanAccent : p.textMuted.withValues(alpha: 0.45)),
                onPressed: _dsp.canUndo ? () => _dsp.undo() : null,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                tooltip: 'Redo',
                icon: Icon(Icons.redo_rounded, size: 17, color: _dsp.canRedo ? p.cyanAccent : p.textMuted.withValues(alpha: 0.45)),
                onPressed: _dsp.canRedo ? () => _dsp.redo() : null,
              ),
              if (_dsp.postEqEnabled || _dsp.postEqBands.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _dsp.postEqEnabled ? p.emeraldOk.withValues(alpha: 0.14) : p.bgCanvas,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _dsp.postEqEnabled ? p.emeraldOk : p.borderLine),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () => _dsp.setPostEqEnabled(!_dsp.postEqEnabled),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.layers_rounded, size: 13, color: _dsp.postEqEnabled ? p.emeraldOk : p.textMuted),
                            const SizedBox(width: 4),
                            Text(
                              'PostEQ: ${_dsp.postEqName.isNotEmpty ? _dsp.postEqName : "Active"}${_dsp.postEqEnabled ? "" : " (Off)"}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: _dsp.postEqEnabled ? p.emeraldOk : p.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: _dsp.clearPostEqLayer,
                        child: Icon(Icons.close_rounded, size: 13, color: p.textMuted),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (_dsp.channelSplitMode) ...[
            const SizedBox(height: 6),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                Text('Channel:', style: TextStyle(fontSize: 11, color: p.textMuted)),
                for (final ch in ['L', 'R'])
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      ch == 'L' ? 'Left (L)' : 'Right (R)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _dsp.editingChannel == ch ? (p.isDark ? p.bgCanvas : Colors.white) : p.textPrimary,
                      ),
                    ),
                    selected: _dsp.editingChannel == ch,
                    selectedColor: ch == 'L' ? p.cyanAccent : p.indigoAccent,
                    backgroundColor: p.bgCanvas,
                    side: BorderSide(color: p.borderLine),
                    onSelected: (_) => _dsp.setEditingChannel(ch),
                  ),
                Text(
                  _dsp.hasDynamicsProcessing ? 'Independent L/R DSP' : 'Legacy EQ linked',
                  style: TextStyle(fontSize: 10, color: _dsp.hasDynamicsProcessing ? p.emeraldOk : p.amberWarn),
                ),
              ],
            ),
          ],
          if (_dsp.soloBandId != null) ...[
            const SizedBox(height: 6),
            InkWell(
              onTap: () => _dsp.toggleSoloBand(_dsp.soloBandId!),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: p.amberWarn.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.amberWarn.withValues(alpha: 0.5)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.hearing_rounded, size: 14, color: p.amberWarn),
                    const SizedBox(width: 6),
                    Text(
                      'SOLO AUDITION ACTIVE • Tap here to restore full mix',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.textPrimary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeadroomBanner(StudioPalette p) {
    if (!_dsp.hasClippingRisk && !_dsp.hasHeavyLimitingRisk) return const SizedBox.shrink();
    final isClip = _dsp.hasClippingRisk;
    final badgeColor = isClip ? p.coralPeak : p.amberWarn;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: badgeColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, size: 16, color: badgeColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isClip
                    ? 'Clipping risk (+${_dsp.computeEstimatedPeakDb().toStringAsFixed(1)} dB peak, Limiter OFF)'
                    : 'Heavy limiting risk (+${_dsp.computeEstimatedPeakDb().toStringAsFixed(1)} dB peak)',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: p.textPrimary),
              ),
            ),
            TextButton(
              onPressed: () {
                _dsp.autoCompensatePreamp();
                _showSnack('Preamp compensated for headroom');
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text('Auto Preamp', style: TextStyle(fontSize: 11, color: p.cyanAccent, fontWeight: FontWeight.w800)),
            ),
            if (isClip)
              TextButton(
                onPressed: () {
                  _dsp.setLimiterEnabled(true);
                  _showSnack('Safety Limiter enabled');
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text('Limiter', style: TextStyle(fontSize: 11, color: p.emeraldOk, fontWeight: FontWeight.w800)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurveToolbar(StudioPalette p, EqConsoleMode mode) {
    final bands = _dsp.parametricBands;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            mode == EqConsoleMode.custom
                ? 'Custom (${bands.length}/20) • Double-tap add • Hold node to solo'
                : '${mode.label}${_dsp.channelSplitMode ? " (${_dsp.editingChannel})" : ""} • Slide smooth • Hold node to solo',
            style: TextStyle(fontSize: 11, color: p.textMuted),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (mode == EqConsoleMode.custom)
              TextButton.icon(
                onPressed: () => _dsp.addBand(),
                icon: Icon(Icons.add, size: 16, color: p.cyanAccent),
                label: Text('Add Band', style: TextStyle(fontSize: 12, color: p.cyanAccent)),
              ),
            TextButton(
              onPressed: () async {
                if (!_dsp.hasActiveConsoleEdits) {
                  _dsp.resetActiveConsoleFlat();
                  return;
                }
                final ok = await _confirmAction(
                  title: 'Flatten ${mode.label}?',
                  message: 'Reset all gains in ${mode.label} to 0.0 dB?',
                  confirmLabel: 'Flatten',
                );
                if (ok) _dsp.resetActiveConsoleFlat();
              },
              child: Text('Flat', style: TextStyle(fontSize: 12, color: p.skyAccent)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFaderOrParametricConsole(StudioPalette p, EqConsoleMode mode) {
    final bands = _dsp.parametricBands;
    final selected = _dsp.selectedBand;
    final gainEditable = selected != null &&
        (selected.type == 'peaking' || selected.type == 'lowshelf' || selected.type == 'highshelf');

    if (mode != EqConsoleMode.custom) {
      return _studioCard(
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final faderWidth = math.max(40.0, constraints.maxWidth / bands.length);
                return SizedBox(
                  height: 240,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: bands.map((b) {
                        final isSel = selected?.id == b.id;
                        return Container(
                          width: faderWidth,
                          decoration: BoxDecoration(
                            color: isSel ? p.cyanAccent.withValues(alpha: 0.08) : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            children: [
                              GestureDetector(
                                onTap: () => _openExactBandGainDialog(b),
                                child: Text(
                                  '${b.gain > 0 ? '+' : ''}${b.gain.toStringAsFixed(1)}',
                                  style: studioMonoStyle(
                                    fontSize: 10,
                                    color: b.gain.abs() > 0.05 ? p.cyanAccent : p.textMuted,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Expanded(
                                child: PrecisionVerticalFader(
                                  value: b.gain,
                                  min: -24.0,
                                  max: 24.0,
                                  step: 0.1,
                                  defaultValue: 0.0,
                                  selected: isSel,
                                  activeColor: p.cyanAccent,
                                  semanticsLabel: '${_formatFreq(b.freq)} Hz EQ Band',
                                  onSelect: () => _dsp.selectBand(b.id),
                                  onChanged: (val) => _dsp.updateBand(b.id, gain: val),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatFreq(b.freq),
                                style: studioMonoStyle(
                                  fontSize: 10,
                                  fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                                  color: isSel ? p.textPrimary : p.textMuted,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                );
              },
            ),
            if (selected != null) ...[
              Divider(height: 18, color: p.borderLine),
              Row(
                children: [
                  Expanded(
                    child: PrecisionHorizontalControl(
                      label: 'Fine Tune • ${_formatFreq(selected.freq)}Hz',
                      valueText: '${selected.gain > 0 ? '+' : ''}${selected.gain.toStringAsFixed(1)} dB',
                      value: selected.gain,
                      min: -24.0,
                      max: 24.0,
                      step: 0.1,
                      defaultValue: 0.0,
                      activeColor: p.cyanAccent,
                      onChanged: (val) => _dsp.updateBand(selected.id, gain: val),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Solo ${_formatFreq(selected.freq)}Hz band',
                    icon: Icon(
                      Icons.hearing_rounded,
                      color: _dsp.soloBandId == selected.id ? p.amberWarn : p.textMuted,
                    ),
                    onPressed: () => _dsp.toggleSoloBand(selected.id),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: bands.asMap().entries.map((entry) {
              final i = entry.key;
              final b = entry.value;
              final isSel = selected?.id == b.id;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  selected: isSel,
                  selectedColor: p.cyanAccent,
                  backgroundColor: p.cardBg,
                  side: BorderSide(color: _dsp.soloBandId == b.id ? p.amberWarn : (isSel ? p.cyanAccent : p.borderLine)),
                  label: Text(
                    '#${i + 1} ${_formatFreq(b.freq)} (${b.gain > 0 ? '+' : ''}${b.gain.toStringAsFixed(1)})',
                    style: studioMonoStyle(
                      fontSize: 11,
                      color: isSel ? (p.isDark ? p.bgCanvas : Colors.white) : p.textPrimary,
                      decoration: b.enabled ? null : TextDecoration.lineThrough,
                    ),
                  ),
                  onSelected: (_) => _dsp.selectBand(b.id),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        if (selected != null)
          _studioCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    DropdownButton<String>(
                      value: selected.type,
                      dropdownColor: p.cardBgHi,
                      underline: const SizedBox.shrink(),
                      items: kFilterTypes
                          .map((t) => DropdownMenuItem(
                                value: t,
                                child: Text(t.toUpperCase(), style: TextStyle(fontSize: 12, color: p.textPrimary, fontWeight: FontWeight.w700)),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) _dsp.updateBand(selected.id, type: v);
                      },
                    ),
                    const Spacer(),
                    FilterChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        'Solo',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _dsp.soloBandId == selected.id ? (p.isDark ? p.bgCanvas : Colors.white) : p.textMuted,
                        ),
                      ),
                      selected: _dsp.soloBandId == selected.id,
                      selectedColor: p.amberWarn,
                      onSelected: (_) => _dsp.toggleSoloBand(selected.id),
                    ),
                    const SizedBox(width: 6),
                    FilterChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        selected.enabled ? 'On' : 'Off',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: selected.enabled ? (p.isDark ? p.bgCanvas : Colors.white) : p.textPrimary,
                        ),
                      ),
                      selected: selected.enabled,
                      selectedColor: p.cyanAccent,
                      onSelected: (v) => _dsp.updateBand(selected.id, enabled: v),
                    ),
                    IconButton(
                      onPressed: () => _dsp.removeBand(selected.id),
                      icon: Icon(Icons.delete_outline, color: p.coralPeak, size: 20),
                      tooltip: 'Delete Band',
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                PrecisionHorizontalControl(
                  label: 'Frequency',
                  valueText: '${selected.freq.round()} Hz',
                  value: _freqToLog(selected.freq),
                  min: 0.0,
                  max: 1.0,
                  step: 10.0,
                  defaultValue: _freqToLog(1000.0),
                  activeColor: p.skyAccent,
                  normalizedToDisplay: _logToFreq,
                  displayToNormalized: _freqToLog,
                  onChanged: (t) => _dsp.updateBand(selected.id, freq: _logToFreq(t)),
                ),
                const SizedBox(height: 8),
                PrecisionHorizontalControl(
                  label: 'Gain',
                  valueText: gainEditable ? '${selected.gain > 0 ? '+' : ''}${selected.gain.toStringAsFixed(1)} dB' : 'N/A',
                  value: selected.gain,
                  min: -24.0,
                  max: 24.0,
                  step: 0.1,
                  defaultValue: 0.0,
                  enabled: gainEditable,
                  activeColor: p.cyanAccent,
                  onChanged: gainEditable ? (g) => _dsp.updateBand(selected.id, gain: g) : null,
                ),
                const SizedBox(height: 8),
                PrecisionHorizontalControl(
                  label: 'Q / Bandwidth',
                  valueText: selected.q.toStringAsFixed(2),
                  value: _qToLog(selected.q),
                  min: 0.0,
                  max: 1.0,
                  step: 0.05,
                  defaultValue: _qToLog(1.4),
                  activeColor: p.indigoAccent,
                  normalizedToDisplay: _logToQ,
                  displayToNormalized: _qToLog,
                  onChanged: (t) => _dsp.updateBand(selected.id, q: _logToQ(t)),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _openExactBandGainDialog(ParametricFilter band) async {
    final p = _p;
    final ctrl = TextEditingController(text: band.gain.toStringAsFixed(1));
    final entered = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.cardBgHi,
        title: Text('Set ${_formatFreq(band.freq)} Hz Gain (dB)', style: TextStyle(fontSize: 15, color: p.textPrimary)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          style: studioMonoStyle(fontSize: 14, color: p.textPrimary, fontWeight: FontWeight.w500),
          decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, double.tryParse(ctrl.text.trim())),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (entered != null) {
      _dsp.updateBand(band.id, gain: entered.clamp(-24.0, 24.0));
    }
  }

  // ─── TAB 2: VOLUME BOOSTER & DEDICATED BASS TUNER ──────────────────────────

  Widget _buildBassAndBoostTab() {
    final p = _p;
    final boostPct = (100 + (_dsp.volumeBoostDb / 20.0) * 200).round();
    final boostColor = _dsp.volumeBoostDb > 12.0 ? p.amberWarn : p.cyanAccent;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p.cardBgHi, p.cardBg],
            ),
            border: Border.all(color: boostColor.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Output Volume Booster', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text('Push speakers, earbuds & headphones beyond 100%', style: TextStyle(fontSize: 11, color: p.textMuted)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: boostColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: boostColor.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      '$boostPct% (+${_dsp.volumeBoostDb.toStringAsFixed(1)} dB)',
                      style: studioMonoStyle(fontSize: 12, fontWeight: FontWeight.w800, color: boostColor),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PrecisionHorizontalControl(
                label: 'Boost Gain (0.0 to +20.0 dB)',
                valueText: '+${_dsp.volumeBoostDb.toStringAsFixed(1)} dB',
                value: _dsp.volumeBoostDb,
                min: 0.0,
                max: 20.0,
                step: 0.5,
                defaultValue: 0.0,
                activeColor: boostColor,
                onChanged: _dsp.setVolumeBoost,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final preset in [(0.0, '100%'), (4.0, '140%'), (8.0, '180%'), (12.0, '220%'), (16.0, '260%'), (20.0, '300%')])
                    ChoiceChip(
                      label: Text(
                        preset.$2,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: (_dsp.volumeBoostDb - preset.$1).abs() < 0.3
                              ? (p.isDark ? p.bgCanvas : Colors.white)
                              : p.textPrimary,
                        ),
                      ),
                      selected: (_dsp.volumeBoostDb - preset.$1).abs() < 0.3,
                      selectedColor: boostColor,
                      backgroundColor: p.bgCanvas,
                      side: BorderSide(color: p.borderLine),
                      onSelected: (_) => _dsp.setVolumeBoost(preset.$1),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Bass Tuner Pro', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text('Independent -24 dB to +24 dB low-end tuner', style: TextStyle(fontSize: 11, color: p.textMuted)),
                      ],
                    ),
                  ),
                  Switch(
                    value: _dsp.bassEnabled,
                    onChanged: (v) => _dsp.setBassTuner(enabled: v),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              PrecisionHorizontalControl(
                label: 'Bass Gain',
                valueText: '${_dsp.bassGainDb > 0 ? '+' : ''}${_dsp.bassGainDb.toStringAsFixed(1)} dB',
                value: _dsp.bassGainDb,
                min: -24.0,
                max: 24.0,
                step: 0.1,
                defaultValue: 0.0,
                enabled: _dsp.bassEnabled,
                activeColor: p.skyAccent,
                onChanged: (v) => _dsp.setBassTuner(gainDb: v),
              ),
              const SizedBox(height: 8),
              PrecisionHorizontalControl(
                label: 'Cutoff Frequency',
                valueText: '${_dsp.bassCutoffHz.round()} Hz',
                value: _dsp.bassCutoffHz,
                min: 25.0,
                max: 250.0,
                step: 1.0,
                defaultValue: 90.0,
                enabled: _dsp.bassEnabled,
                activeColor: p.cyanAccent,
                onChanged: (v) => _dsp.setBassTuner(cutoffHz: v.roundToDouble()),
              ),
              const SizedBox(height: 8),
              PrecisionHorizontalControl(
                label: 'Slope / Resonance (Q)',
                valueText: _dsp.bassQ.toStringAsFixed(2),
                value: _dsp.bassQ,
                min: 0.4,
                max: 2.5,
                step: 0.05,
                defaultValue: 0.85,
                enabled: _dsp.bassEnabled,
                activeColor: p.indigoAccent,
                onChanged: (v) => _dsp.setBassTuner(q: v),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text('Bass Shape:', style: TextStyle(fontSize: 12, color: p.textMuted)),
                  const SizedBox(width: 10),
                  ChoiceChip(
                    label: Text(
                      'Sub Shelf',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _dsp.bassShape == 'shelf' ? (p.isDark ? p.bgCanvas : Colors.white) : p.textPrimary,
                      ),
                    ),
                    selected: _dsp.bassShape == 'shelf',
                    selectedColor: p.cyanAccent,
                    backgroundColor: p.bgCanvas,
                    side: BorderSide(color: p.borderLine),
                    onSelected: _dsp.bassEnabled ? (_) => _dsp.setBassTuner(shape: 'shelf') : null,
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text(
                      'Punch Peak',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _dsp.bassShape == 'punch' ? (p.isDark ? p.bgCanvas : Colors.white) : p.textPrimary,
                      ),
                    ),
                    selected: _dsp.bassShape == 'punch',
                    selectedColor: p.cyanAccent,
                    backgroundColor: p.bgCanvas,
                    side: BorderSide(color: p.borderLine),
                    onSelected: _dsp.bassEnabled ? (_) => _dsp.setBassTuner(shape: 'punch') : null,
                  ),
                ],
              ),
              Divider(height: 22, color: p.borderLine),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Sub-Rumble Guard (High-Pass)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textPrimary)),
                        Text('Cuts subsonic mud so heavy bass stays clean and tight', style: TextStyle(fontSize: 10.5, color: p.textMuted)),
                      ],
                    ),
                  ),
                  Switch(
                    value: _dsp.subRumbleGuard,
                    onChanged: _dsp.bassEnabled ? (v) => _dsp.setBassTuner(rumbleGuard: v) : null,
                  ),
                ],
              ),
              if (_dsp.subRumbleGuard) ...[
                const SizedBox(height: 8),
                PrecisionHorizontalControl(
                  label: 'Sub-Cut Cutoff',
                  valueText: '${_dsp.subRumbleHz.round()} Hz',
                  value: _dsp.subRumbleHz,
                  min: 18.0,
                  max: 65.0,
                  step: 1.0,
                  defaultValue: 28.0,
                  enabled: _dsp.bassEnabled,
                  activeColor: p.cyanAccent,
                  onChanged: (v) => _dsp.setBassTuner(rumbleHz: v.roundToDouble()),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _studioCard(
          child: Column(
            children: [
              PrecisionHorizontalControl(
                label: 'Preamp Headroom',
                valueText: '${_dsp.preampDb > 0 ? '+' : ''}${_dsp.preampDb.toStringAsFixed(1)} dB',
                value: _dsp.preampDb,
                min: -24.0,
                max: 24.0,
                step: 0.1,
                defaultValue: 0.0,
                activeColor: p.skyAccent,
                onChanged: _dsp.setPreamp,
              ),
              const SizedBox(height: 10),
              PrecisionHorizontalControl(
                label: 'L / R Channel Balance',
                valueText: _dsp.balance.abs() < 0.02
                    ? 'Center'
                    : (_dsp.balance < 0 ? '${(_dsp.balance.abs() * 100).round()}% Left' : '${(_dsp.balance * 100).round()}% Right'),
                value: _dsp.balance,
                min: -1.0,
                max: 1.0,
                step: 0.05,
                defaultValue: 0.0,
                activeColor: p.indigoAccent,
                onChanged: _dsp.setBalance,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ISO 226 Equal-Loudness Contour', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text('Volume-reactive sub-bass & upper treble compensation', style: TextStyle(fontSize: 11, color: p.textMuted)),
                      ],
                    ),
                  ),
                  Switch(
                    value: _dsp.equalLoudnessEnabled,
                    onChanged: (v) => _dsp.setEqualLoudness(enabled: v),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: p.bgCanvas,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.borderLine),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Phone Media Volume: ${(_dsp.musicVolumeRatio * 100).round()}%',
                      style: studioMonoStyle(fontSize: 11, color: p.textPrimary, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      _dsp.equalLoudnessEnabled && _dsp.musicVolumeRatio < _dsp.equalLoudnessRefRatio
                          ? 'Comp Active'
                          : 'Unity (0.0 dB)',
                      style: studioMonoStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: (_dsp.equalLoudnessEnabled && _dsp.musicVolumeRatio < _dsp.equalLoudnessRefRatio)
                            ? p.emeraldOk
                            : p.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              PrecisionHorizontalControl(
                label: 'Contour Strength',
                valueText: '${(_dsp.equalLoudnessStrength * 100).round()}%',
                value: _dsp.equalLoudnessStrength,
                min: 0.0,
                max: 1.5,
                step: 0.05,
                defaultValue: 0.8,
                activeColor: p.cyanAccent,
                onChanged: (v) => _dsp.setEqualLoudness(strength: v),
              ),
              const SizedBox(height: 6),
              PrecisionHorizontalControl(
                label: 'Reference Listening Volume',
                valueText: '${(_dsp.equalLoudnessRefRatio * 100).round()}%',
                value: _dsp.equalLoudnessRefRatio,
                min: 0.4,
                max: 1.0,
                step: 0.05,
                defaultValue: 0.75,
                activeColor: p.skyAccent,
                onChanged: (v) => _dsp.setEqualLoudness(refRatio: v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Hardware Virtualizer', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text(
                          _dsp.hasVirtualizer
                              ? 'Hardware stereo width stage available'
                              : 'Waiting for active session or unsupported by device DSP',
                          style: TextStyle(fontSize: 11, color: p.textMuted),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _dsp.virtualizerEnabled,
                    onChanged: (v) => _dsp.setVirtualizer(enabled: v),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              PrecisionHorizontalControl(
                label: 'Virtualizer Stage Width',
                valueText: '${_dsp.virtualizerStrengthPct.round()}%',
                value: _dsp.virtualizerStrengthPct,
                min: 0.0,
                max: 100.0,
                step: 5.0,
                defaultValue: 35.0,
                activeColor: p.indigoAccent,
                onChanged: (v) => _dsp.setVirtualizer(strengthPct: v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── TAB 3: DYNAMICS & LIMITER ─────────────────────────────────────────────

  Widget _buildDynamicsTab() {
    final p = _p;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
      children: [
        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Safety Brickwall Limiter', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text('Prevents clipping distortion; toggle OFF for raw un-limited gain', style: TextStyle(fontSize: 11, color: p.textMuted)),
                      ],
                    ),
                  ),
                  Switch(value: _dsp.limiterEnabled, onChanged: _dsp.setLimiterEnabled),
                ],
              ),
              const SizedBox(height: 8),
              PrecisionHorizontalControl(
                label: 'Limiter Ceiling',
                valueText: '${_dsp.limiterThresholdDb.toStringAsFixed(1)} dBFS',
                value: _dsp.limiterThresholdDb,
                min: -24.0,
                max: 0.0,
                step: 0.5,
                defaultValue: -1.0,
                enabled: _dsp.limiterEnabled,
                activeColor: p.cyanAccent,
                onChanged: _dsp.setLimiterThreshold,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _studioCard(
          child: Builder(
            builder: (context) {
              const bandLabels = ['Sub / Bass', 'Mids', 'Highs'];
              final idx = _selectedMbcBand.clamp(0, _dsp.mbcBands.length - 1);
              final band = _dsp.mbcBands[idx];
              final lowMidMax = (_dsp.mbcBands[1].cutoffHz - 150.0).clamp(120.0, 2000.0);
              final midHighMin = (_dsp.mbcBands[0].cutoffHz + 150.0).clamp(300.0, 10000.0);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('3-Band Multiband Compressor', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textPrimary)),
                            Text(
                              'X-Over: ${_dsp.mbcBands[0].cutoffHz.round()} Hz  |  ${_dsp.mbcBands[1].cutoffHz.round()} Hz',
                              style: studioMonoStyle(fontSize: 11, color: p.textMuted),
                            ),
                          ],
                        ),
                      ),
                      Switch(value: _dsp.mbcEnabled, onChanged: (v) => _dsp.setMbc(enabled: v)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: List.generate(3, (i) {
                      final selected = idx == i;
                      return ChoiceChip(
                        label: Text(
                          bandLabels[i],
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: selected ? (p.isDark ? p.bgCanvas : Colors.white) : p.textPrimary,
                          ),
                        ),
                        selected: selected,
                        selectedColor: p.cyanAccent,
                        backgroundColor: p.bgCanvas,
                        side: BorderSide(color: p.borderLine),
                        onSelected: (_) => setState(() => _selectedMbcBand = i),
                      );
                    }),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${bandLabels[idx]} Band Active', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.textPrimary)),
                      Switch(
                        value: band.enabled,
                        onChanged: (v) => _dsp.setMbcBand(idx, enabled: v),
                      ),
                    ],
                  ),
                  if (idx == 0) ...[
                    const SizedBox(height: 4),
                    PrecisionHorizontalControl(
                      label: 'Low-Mid Crossover',
                      valueText: '${band.cutoffHz.round()} Hz',
                      value: band.cutoffHz.clamp(60.0, lowMidMax),
                      min: 60.0,
                      max: lowMidMax,
                      step: 10.0,
                      defaultValue: 220.0,
                      activeColor: p.indigoAccent,
                      onChanged: (v) => _dsp.setMbcBand(0, cutoffHz: v),
                    ),
                  ] else if (idx == 1) ...[
                    const SizedBox(height: 4),
                    PrecisionHorizontalControl(
                      label: 'Mid-High Crossover',
                      valueText: '${band.cutoffHz.round()} Hz',
                      value: band.cutoffHz.clamp(midHighMin, 12000.0),
                      min: midHighMin,
                      max: 12000.0,
                      step: 50.0,
                      defaultValue: 3200.0,
                      activeColor: p.indigoAccent,
                      onChanged: (v) => _dsp.setMbcBand(1, cutoffHz: v),
                    ),
                  ] else ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        'Highs range: ${_dsp.mbcBands[1].cutoffHz.round()} Hz – 20 kHz',
                        style: studioMonoStyle(fontSize: 11, color: p.textMuted),
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  PrecisionHorizontalControl(
                    label: 'Threshold',
                    valueText: '${band.thresholdDb.toStringAsFixed(1)} dB',
                    value: band.thresholdDb,
                    min: -60.0,
                    max: 0.0,
                    step: 0.5,
                    defaultValue: -18.0,
                    activeColor: p.skyAccent,
                    onChanged: (v) => _dsp.setMbcBand(idx, thresholdDb: v),
                  ),
                  const SizedBox(height: 6),
                  PrecisionHorizontalControl(
                    label: 'Ratio',
                    valueText: '${band.ratio.toStringAsFixed(1)}:1',
                    value: band.ratio,
                    min: 1.0,
                    max: 20.0,
                    step: 0.5,
                    defaultValue: 3.0,
                    activeColor: p.cyanAccent,
                    onChanged: (v) => _dsp.setMbcBand(idx, ratio: v),
                  ),
                  const SizedBox(height: 6),
                  PrecisionHorizontalControl(
                    label: 'Knee Width',
                    valueText: '${band.kneeDb.toStringAsFixed(1)} dB',
                    value: band.kneeDb,
                    min: 0.0,
                    max: 40.0,
                    step: 1.0,
                    defaultValue: 8.0,
                    activeColor: p.indigoAccent,
                    onChanged: (v) => _dsp.setMbcBand(idx, kneeDb: v),
                  ),
                  const SizedBox(height: 6),
                  PrecisionHorizontalControl(
                    label: 'Attack',
                    valueText: '${band.attackMs.round()} ms',
                    value: band.attackMs,
                    min: 1.0,
                    max: 500.0,
                    step: 1.0,
                    defaultValue: 12.0,
                    activeColor: p.cyanAccent,
                    onChanged: (v) => _dsp.setMbcBand(idx, attackMs: v),
                  ),
                  const SizedBox(height: 6),
                  PrecisionHorizontalControl(
                    label: 'Release',
                    valueText: '${band.releaseMs.round()} ms',
                    value: band.releaseMs,
                    min: 20.0,
                    max: 1000.0,
                    step: 10.0,
                    defaultValue: 200.0,
                    activeColor: p.cyanAccent,
                    onChanged: (v) => _dsp.setMbcBand(idx, releaseMs: v),
                  ),
                  const SizedBox(height: 6),
                  PrecisionHorizontalControl(
                    label: 'Noise Gate',
                    valueText: '${band.noiseGateDb.toStringAsFixed(0)} dB',
                    value: band.noiseGateDb,
                    min: -90.0,
                    max: -10.0,
                    step: 1.0,
                    defaultValue: -75.0,
                    activeColor: p.amberWarn,
                    onChanged: (v) => _dsp.setMbcBand(idx, noiseGateDb: v),
                  ),
                  const SizedBox(height: 6),
                  PrecisionHorizontalControl(
                    label: 'Expander Ratio',
                    valueText: '${band.expanderRatio.toStringAsFixed(1)}:1',
                    value: band.expanderRatio,
                    min: 1.0,
                    max: 4.0,
                    step: 0.1,
                    defaultValue: 1.2,
                    activeColor: p.amberWarn,
                    onChanged: (v) => _dsp.setMbcBand(idx, expanderRatio: v),
                  ),
                  const SizedBox(height: 6),
                  PrecisionHorizontalControl(
                    label: 'Pre-Gain',
                    valueText: '${band.preGainDb > 0 ? '+' : ''}${band.preGainDb.toStringAsFixed(1)} dB',
                    value: band.preGainDb,
                    min: -24.0,
                    max: 24.0,
                    step: 0.5,
                    defaultValue: 0.0,
                    activeColor: p.skyAccent,
                    onChanged: (v) => _dsp.setMbcBand(idx, preGainDb: v),
                  ),
                  const SizedBox(height: 6),
                  PrecisionHorizontalControl(
                    label: 'Makeup Post-Gain',
                    valueText: '${band.postGainDb > 0 ? '+' : ''}${band.postGainDb.toStringAsFixed(1)} dB',
                    value: band.postGainDb,
                    min: -24.0,
                    max: 24.0,
                    step: 0.5,
                    defaultValue: 0.0,
                    activeColor: p.skyAccent,
                    onChanged: (v) => _dsp.setMbcBand(idx, postGainDb: v),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Experimental Session 0 Output Mix', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text('Deprecated Android global mix fallback (OEM-dependent; Per-App sessions recommended)', style: TextStyle(fontSize: 11, color: p.textMuted)),
                      ],
                    ),
                  ),
                  Switch(
                    value: _dsp.globalMixMode,
                    onChanged: (v) async {
                      if (v) {
                        final ok = await _confirmAction(
                          title: 'Enable Experimental Session 0?',
                          message:
                              'Android deprecated global output-mix session 0. Many phones (Dolby/MiSound/Spatial) conflict or drop control on session 0. Per-App session attachment is safer.',
                          confirmLabel: 'Enable Opt-In',
                        );
                        if (!ok) return;
                      }
                      await _dsp.setGlobalMixMode(v);
                    },
                  ),
                ],
              ),
              Divider(height: 18, color: p.borderLine),
              Text('Active Android Audio Sessions', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textPrimary)),
              const SizedBox(height: 6),
              if (_dsp.activeSessions.isEmpty)
                Text('Service not running or waiting for an active audio session...', style: TextStyle(fontSize: 12, color: p.textMuted))
              else
                ..._dsp.activeSessions.map((s) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        '#${s.sessionId} • ${s.packageName} • ${s.engineType} • ${s.controlLost ? "CONTROL LOST" : (s.hasControl ? "Owned" : "Inactive")}',
                        style: studioMonoStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: s.controlLost ? p.coralPeak : (s.effectEnabled ? p.emeraldOk : p.amberWarn),
                        ),
                      ),
                    )),
              const SizedBox(height: 8),
              Text(
                'Tip: If Dolby Atmos, Mi Sound, or system spatial audio competes for priority, open System Audio Settings via the top-right gear button to disable double processing.',
                style: TextStyle(fontSize: 10.5, color: p.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── TAB 4: DEVICE-AWARE ROUTE PROFILES & AUDIO DIAGNOSTICS LAB ───────────

  Widget _buildRoutesAndLabTab() {
    final p = _p;
    final availableNames = _dsp.allAvailablePresets.map((pr) => pr.name).toList();
    final safeFallback = availableNames.contains(_dsp.fallbackProfileName)
        ? _dsp.fallbackProfileName
        : (availableNames.isNotEmpty ? availableNames.first : 'Reference Flat');

    const routes = ['speaker', 'wired', 'bluetooth', 'usb'];
    final allProductKeys = <String>{
      if (_dsp.routeProductKey.isNotEmpty) _dsp.routeProductKey,
      ..._dsp.knownProductNames,
      ..._dsp.deviceBindings.keys,
    }.toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
      children: [
        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Studio Theme Appearance', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: StudioThemeMode.values.map((m) {
                  final sel = _dsp.themeMode == m;
                  return ChoiceChip(
                    label: Text(
                      m.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: sel ? (p.isDark ? p.bgCanvas : Colors.white) : p.textPrimary,
                      ),
                    ),
                    selected: sel,
                    selectedColor: p.cyanAccent,
                    backgroundColor: p.bgCanvas,
                    side: BorderSide(color: p.borderLine),
                    onSelected: (_) => _dsp.setThemeMode(m),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.route_rounded, size: 18, color: p.cyanAccent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Device-Aware Route Profiles', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textPrimary)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: p.bgCanvas,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: p.cyanAccent.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      _dsp.routeLabel,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.cyanAccent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Active source: ${_dsp.activeProfileSource} • Precedence: Manual Override > Device Name > Route > Fallback',
                style: TextStyle(fontSize: 11, color: p.textMuted),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('Auto-Switch Profile by Output Route', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.textPrimary)),
                subtitle: Text('Uses public Android AudioDeviceInfo & product names (zero MAC addresses)', style: TextStyle(fontSize: 11, color: p.textMuted)),
                value: _dsp.autoSwitchByRoute,
                onChanged: _dsp.setAutoSwitchByRoute,
              ),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('Manual Override Lock', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.textPrimary)),
                subtitle: Text('Pause route-triggered preset swaps while tweaking manually', style: TextStyle(fontSize: 11, color: p.textMuted)),
                value: _dsp.manualOverrideActive,
                onChanged: _dsp.setManualOverride,
              ),
              Divider(height: 16, color: p.borderLine),
              Row(
                children: [
                  Expanded(
                    child: Text('Fallback Profile', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.textPrimary)),
                  ),
                  DropdownButton<String>(
                    value: safeFallback,
                    dropdownColor: p.cardBgHi,
                    underline: const SizedBox.shrink(),
                    items: availableNames
                        .map((name) => DropdownMenuItem(
                              value: name,
                              child: Text(name, style: TextStyle(fontSize: 12, color: p.cyanAccent)),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) _dsp.setFallbackProfile(v);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              for (final cat in routes)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Text(
                              kRouteCategoryLabels[cat] ?? cat,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: _dsp.routeCategory == cat ? FontWeight.w800 : FontWeight.w500,
                                color: _dsp.routeCategory == cat ? p.cyanAccent : p.textPrimary,
                              ),
                            ),
                            if (_dsp.routeCategory == cat) ...[
                              const SizedBox(width: 6),
                              Text('LIVE', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: p.emeraldOk)),
                            ],
                          ],
                        ),
                      ),
                      Builder(
                        builder: (context) {
                          final rawBound = _dsp.routeBindings[cat];
                          final safeBound = (rawBound != null && availableNames.contains(rawBound)) ? rawBound : '';
                          return DropdownButton<String>(
                            value: safeBound,
                            dropdownColor: p.cardBgHi,
                            underline: const SizedBox.shrink(),
                            items: [
                              DropdownMenuItem(
                                value: '',
                                child: Text('Use Fallback', style: TextStyle(fontSize: 12, color: p.textMuted)),
                              ),
                              ...availableNames.map((name) => DropdownMenuItem(
                                    value: name,
                                    child: Text(name, style: TextStyle(fontSize: 12, color: p.textPrimary)),
                                  )),
                            ],
                            onChanged: (v) => _dsp.setRouteBinding(cat, (v == null || v.isEmpty) ? null : v),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              Divider(height: 18, color: p.borderLine),
              Text('Specific Bluetooth / USB Device Profiles', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.textPrimary)),
              const SizedBox(height: 4),
              if (allProductKeys.isEmpty)
                Text('Connect a Bluetooth headset or USB DAC to bind its exact model name.', style: TextStyle(fontSize: 11, color: p.textMuted))
              else
                ...allProductKeys.map((devName) {
                  final rawBound = _dsp.deviceBindings[devName];
                  final safeBound = (rawBound != null && availableNames.contains(rawBound)) ? rawBound : '';
                  final isCurrent = devName == _dsp.routeProductKey;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  devName,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w500,
                                    color: isCurrent ? p.emeraldOk : p.textPrimary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isCurrent) ...[
                                const SizedBox(width: 6),
                                Text('ACTIVE', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: p.emeraldOk)),
                              ],
                            ],
                          ),
                        ),
                        DropdownButton<String>(
                          value: safeBound,
                          dropdownColor: p.cardBgHi,
                          underline: const SizedBox.shrink(),
                          items: [
                            DropdownMenuItem(
                              value: '',
                              child: Text('Use Route Binding', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                            ),
                            ...availableNames.map((name) => DropdownMenuItem(
                                  value: name,
                                  child: Text(name, style: TextStyle(fontSize: 11.5, color: p.textPrimary)),
                                )),
                          ],
                          onChanged: (v) => _dsp.setDeviceBinding(devName, (v == null || v.isEmpty) ? null : v),
                        ),
                        if (!isCurrent)
                          IconButton(
                            icon: Icon(Icons.close, size: 16, color: p.textMuted),
                            tooltip: 'Remove device entry',
                            onPressed: () => _dsp.removeKnownProductName(devName),
                          ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 12),

        _studioCard(
          child: Builder(
            builder: (context) {
              const commonPlayers = [
                ('com.spotify.music', 'Spotify'),
                ('com.google.android.apps.youtube.music', 'YouTube Music'),
                ('com.apple.android.music', 'Apple Music'),
                ('com.amazon.mp3', 'Amazon Music'),
                ('com.soundcloud.android', 'SoundCloud'),
              ];
              final allApps = <String>{
                if (_dsp.activeAppPackage.isNotEmpty) _dsp.activeAppPackage,
                ..._dsp.knownAppPackages,
                ..._dsp.appBindings.keys,
              }.toList();
              final presetNames = <String>{
                for (final pr in _dsp.allAvailablePresets) pr.name,
              }.toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('App-Aware Auto Profiles', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textPrimary)),
                            Text('Priority: Connected Device > Active App > Route > Fallback', style: TextStyle(fontSize: 11, color: p.textMuted)),
                          ],
                        ),
                      ),
                      Switch(value: _dsp.autoSwitchByApp, onChanged: _dsp.setAutoSwitchByApp),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Active App: ${_dsp.activeAppPackage.isEmpty ? "Waiting for playback..." : _dsp.activeAppPackage}',
                          style: studioMonoStyle(
                            fontSize: 11,
                            color: _dsp.activeAppPackage.isEmpty ? p.textMuted : p.emeraldOk,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _openAddAppPackageDialog,
                        icon: Icon(Icons.add_rounded, size: 16, color: p.cyanAccent),
                        label: Text('Add App', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.cyanAccent)),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: commonPlayers.map((item) {
                      final pkg = item.$1;
                      final alreadyListed = allApps.contains(pkg);
                      return ActionChip(
                        backgroundColor: p.bgCanvas,
                        side: BorderSide(color: alreadyListed ? p.cyanAccent : p.borderLine),
                        label: Text(
                          alreadyListed ? '${item.$2} ✓' : '+ ${item.$2}',
                          style: TextStyle(fontSize: 11, color: alreadyListed ? p.cyanAccent : p.textPrimary),
                        ),
                        onPressed: () {
                          final fallbackPreset = presetNames.isNotEmpty ? presetNames.first : null;
                          if (!alreadyListed && fallbackPreset != null) {
                            _dsp.setAppBinding(pkg, _dsp.activePresetName.isNotEmpty ? _dsp.activePresetName : fallbackPreset);
                          }
                        },
                      );
                    }).toList(),
                  ),
                  if (allApps.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...allApps.map((pkg) {
                      final bound = _dsp.appBindings[pkg];
                      final dropdownVal = (bound != null && presetNames.contains(bound)) ? bound : null;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: p.bgCanvas,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: pkg == _dsp.activeAppPackage ? p.emeraldOk : p.borderLine),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  pkg,
                                  style: studioMonoStyle(fontSize: 11, color: p.textPrimary, fontWeight: FontWeight.w600),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              DropdownButton<String?>(
                                value: dropdownVal,
                                dropdownColor: p.cardBg,
                                isDense: true,
                                underline: const SizedBox.shrink(),
                                style: TextStyle(fontSize: 11.5, color: p.textPrimary),
                                items: [
                                  DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text('Follow Route', style: TextStyle(color: p.textMuted, fontSize: 11.5)),
                                  ),
                                  ...presetNames.map((n) => DropdownMenuItem<String?>(value: n, child: Text(n))),
                                ],
                                onChanged: (val) => _dsp.setAppBinding(pkg, val),
                              ),
                              IconButton(
                                icon: Icon(Icons.close_rounded, size: 16, color: p.textMuted),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                                onPressed: () => _dsp.removeKnownAppPackage(pkg),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Truthful Audio Diagnostics Lab', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text('Safe -18 dBFS self-playback attached to SoundForge session only', style: TextStyle(fontSize: 11, color: p.textMuted)),
                      ],
                    ),
                  ),
                  if (_dsp.testSignalActive)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: p.coralPeak, foregroundColor: p.isDark ? p.bgCanvas : Colors.white),
                      onPressed: _dsp.stopTestSignal,
                      icon: const Icon(Icons.stop_rounded, size: 16),
                      label: const Text('Stop', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: p.bgCanvas,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _dsp.fftEnabled ? p.cyanAccent : p.borderLine),
                ),
                child: Row(
                  children: [
                    Icon(Icons.equalizer_rounded, size: 17, color: _dsp.fftEnabled ? p.cyanAccent : p.textMuted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Opt-In Live FFT Spectrum Overlay', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textPrimary)),
                          Text(
                            _dsp.fftEnabled
                                ? 'Active — drawing live 24-bin playback FFT behind EQ curve'
                                : 'Off — uses Android Visualizer (playback FFT only, no mic)',
                            style: TextStyle(fontSize: 10.5, color: p.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _dsp.fftEnabled,
                      onChanged: (v) async {
                        if (v && !_dsp.fftPermissionGranted) {
                          final ok = await _confirmAction(
                            title: 'Enable Opt-In Live FFT Spectrum?',
                            message:
                                'Android requires runtime RECORD_AUDIO permission to attach Visualizer FFT bins to your playback session. SoundForge NEVER records or transmits microphone audio. Allow permission now?',
                            confirmLabel: 'Enable FFT',
                          );
                          if (!ok) return;
                        }
                        await _dsp.setFftEnabled(v);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: p.indigoAccent.withValues(alpha: 0.16),
                      foregroundColor: p.indigoAccent,
                    ),
                    onPressed: _openAudiogramWizard,
                    icon: const Icon(Icons.hearing_rounded, size: 17),
                    label: const Text('Ear Calibration Wizard (L/R)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: p.bgCanvas,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.borderLine),
                ),
                child: Text(
                  _buildDiagStatusText(),
                  style: _dsp.testSignalActive
                      ? studioMonoStyle(fontSize: 11, color: p.emeraldOk, fontWeight: FontWeight.w600)
                      : TextStyle(fontSize: 11, color: p.textMuted),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in const [
                    ('pink', 'Pink Noise'),
                    ('sine', 'Sine Tone'),
                    ('sweep', '20Hz-20kHz Sweep'),
                    ('substep', 'Sub-Bass Rattle'),
                    ('polarity', 'Polarity Check'),
                    ('left', 'Left Only'),
                    ('right', 'Right Only'),
                    ('stereo', 'Stereo Check'),
                  ])
                    ChoiceChip(
                      label: Text(
                        item.$2,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _dsp.testSignalActive && _dsp.testSignalMode == item.$1
                              ? (p.isDark ? p.bgCanvas : Colors.white)
                              : p.textPrimary,
                        ),
                      ),
                      selected: _dsp.testSignalActive && _dsp.testSignalMode == item.$1,
                      selectedColor: p.cyanAccent,
                      backgroundColor: p.bgCanvas,
                      side: BorderSide(color: p.borderLine),
                      onSelected: (_) => _dsp.startTestSignal(item.$1),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              PrecisionHorizontalControl(
                label: 'Sine Tone Frequency',
                valueText: '${_dsp.testSignalFreqHz.abs().round().clamp(20, 20000)} Hz',
                value: _sineFreqToLog(_dsp.testSignalFreqHz.abs()),
                min: 0.0,
                max: 1.0,
                step: 10.0,
                defaultValue: _sineFreqToLog(1000.0),
                activeColor: p.skyAccent,
                normalizedToDisplay: _logToSineFreq,
                displayToNormalized: _sineFreqToLog,
                onChanged: (t) => _dsp.setTestSignalFreq(_logToSineFreq(t)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Hardware & Capability Inspector', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary)),
                  IconButton(
                    icon: Icon(Icons.refresh_rounded, size: 18, color: p.cyanAccent),
                    tooltip: 'Refresh device DSP capabilities',
                    onPressed: _dsp.refreshStatus,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Android API: ${_dsp.apiLevel > 0 ? _dsp.apiLevel : "Host/Test"} • DynamicsProcessing: ${_dsp.hasDynamicsProcessing ? "Yes" : "No"} • Legacy EQ: ${_dsp.hasEqualizer ? "${_dsp.legacyBandCount}b (${_dsp.legacyMinDb.toStringAsFixed(0)}..+${_dsp.legacyMaxDb.toStringAsFixed(0)} dB)" : "No"} • LoudnessEnhancer: ${_dsp.hasLoudnessEnhancer ? "Yes" : "No"} • Virtualizer: ${_dsp.hasVirtualizer ? "Yes" : "No"} • Media Vol: ${(_dsp.musicVolumeRatio * 100).round()}%',
                style: studioMonoStyle(fontSize: 11, color: p.textMuted, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Text(
                _dsp.competingEffects.isEmpty
                    ? 'Other System Effects Detected: None'
                    : 'Other System Effects Queried (${_dsp.competingEffects.length}): ${_dsp.competingEffects.take(4).join(", ")}${_dsp.competingEffects.length > 4 ? "…" : ""}',
                style: TextStyle(
                  fontSize: 11,
                  color: _dsp.competingEffects.isEmpty ? p.emeraldOk : p.amberWarn,
                ),
              ),
              const SizedBox(height: 8),
              if (_dsp.activeSessions.isEmpty)
                Text('No active attached audio sessions yet.', style: TextStyle(fontSize: 11.5, color: p.textMuted))
              else
                ..._dsp.activeSessions.map((s) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        '#${s.sessionId} • ${s.packageName} • ${s.engineType} • ${s.controlLost ? "CONTROL LOST" : (s.hasControl ? "hasControl" : "idle")}',
                        style: studioMonoStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: s.controlLost ? p.coralPeak : (s.effectEnabled ? p.emeraldOk : p.amberWarn),
                        ),
                      ),
                    )),
            ],
          ),
        ),
      ],
    );
  }

  String _buildDiagStatusText() {
    if (!_dsp.testSignalActive) {
      return 'Stopped • Generates self-contained test signals on SoundForge\'s own AudioTrack (Android blocks cross-app spectrum capture).';
    }
    final sess = 'Session #${_dsp.testSignalSessionId}';
    return switch (_dsp.testSignalMode) {
      'sweep' => 'SWEEPING ${_dsp.testSignalFreqHz.round()} Hz • 20Hz-20kHz Log Sweep • $sess • -18 dBFS',
      'substep' => 'SUB-BASS STEP ${_dsp.testSignalFreqHz.round()} Hz • Rattle Test • $sess • -18 dBFS',
      'polarity' => _dsp.testSignalFreqHz < 0
          ? 'POLARITY: INVERTED (-R) 250 Hz • Diffuse/Hollow check • $sess'
          : 'POLARITY: IN-PHASE (+R) 250 Hz • Centered image check • $sess',
      _ => 'PLAYING ${_dsp.testSignalMode.toUpperCase()} • $sess • 48 kHz -18 dBFS reference',
    };
  }

  // ─── TAB 5: PRESETS, OFFLINE AUTOEQ FINDER & SHARE (ZERO AI) ───────────────

  Widget _buildPresetsTab() {
    final p = _p;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
      children: [
        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Studio Profiles & AutoEQ', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary)),
                  FilledButton.tonalIcon(
                    onPressed: _openAutoEqFinderSheet,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.cyanAccent.withValues(alpha: 0.16),
                      foregroundColor: p.cyanAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.headphones_rounded, size: 16),
                    label: const Text('Headphone DB', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 2,
                runSpacing: 2,
                children: [
                  TextButton(onPressed: _openImportSheet, child: Text('Import', style: TextStyle(color: p.cyanAccent))),
                  TextButton(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: _dsp.exportEqualizerAPO()));
                      _showSnack('Copied EqualizerAPO .txt to clipboard');
                    },
                    child: Text('Copy APO', style: TextStyle(color: p.skyAccent)),
                  ),
                  TextButton(
                    onPressed: () async {
                      final saved = await _dsp.exportTextFileToDevice(
                        'soundforge_autoeq.txt',
                        _dsp.exportEqualizerAPO(),
                      );
                      if (saved) _showSnack('Exported AutoEQ .txt file');
                    },
                    child: Text('Export .txt', style: TextStyle(color: p.cyanAccent)),
                  ),
                  TextButton(
                    onPressed: () async {
                      final saved = await _dsp.exportTextFileToDevice(
                        'soundforge_profile.json',
                        const JsonEncoder.withIndent('  ').convert(_dsp.exportConfigMap()),
                      );
                      if (saved) _showSnack('Exported SoundForge JSON profile');
                    },
                    child: Text('Export .json', style: TextStyle(color: p.indigoAccent)),
                  ),
                  TextButton(
                    onPressed: () async {
                      await _dsp.shareText(
                        'SoundForge EQ — ${_dsp.activePresetName}',
                        _dsp.exportEqualizerAPO(),
                      );
                    },
                    child: Text('Share APO', style: TextStyle(color: p.emeraldOk)),
                  ),
                  TextButton.icon(
                    onPressed: _exportFullStudioBackup,
                    icon: Icon(Icons.backup_rounded, size: 15, color: p.cyanAccent),
                    label: Text('Backup Studio', style: TextStyle(color: p.cyanAccent)),
                  ),
                  TextButton.icon(
                    onPressed: _openFullBackupRestoreDialog,
                    icon: Icon(Icons.restore_rounded, size: 15, color: p.amberWarn),
                    label: Text('Restore', style: TextStyle(color: p.amberWarn)),
                  ),
                ],
              ),
              if (_dsp.postEqBands.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: p.bgCanvas,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _dsp.postEqEnabled ? p.emeraldOk : p.borderLine),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.layers_rounded, size: 16, color: _dsp.postEqEnabled ? p.emeraldOk : p.textMuted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'PostEQ Layer: ${_dsp.postEqName.isNotEmpty ? _dsp.postEqName : "Headphone Correction"} (${_dsp.postEqBands.length} bands)',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Switch(value: _dsp.postEqEnabled, onChanged: _dsp.setPostEqEnabled),
                      IconButton(
                        tooltip: 'Clear PostEQ Layer',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.delete_outline_rounded, size: 17, color: p.coralPeak),
                        onPressed: _dsp.clearPostEqLayer,
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: DspController.builtInPresets.map((pr) {
                  return ActionChip(
                    backgroundColor: p.bgCanvas,
                    side: BorderSide(color: p.borderLine),
                    label: Text(pr.name, style: TextStyle(fontSize: 12, color: p.textPrimary)),
                    onPressed: () {
                      _dsp.applyPreset(pr);
                      _showSnack('Applied "${pr.name}"');
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Saved Phone Presets', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _presetTitleCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Preset name...',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: p.cyanAccent, foregroundColor: p.isDark ? p.bgCanvas : Colors.white),
                    onPressed: () async {
                      final name = _presetTitleCtrl.text.trim();
                      if (name.isEmpty) return;
                      await _dsp.saveCurrentAsPreset(name);
                      _presetTitleCtrl.clear();
                      _showSnack('Saved "$name" on phone');
                    },
                    child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_dsp.savedPresets.isEmpty)
                Text('No custom presets saved yet.', style: TextStyle(fontSize: 12, color: p.textMuted))
              else
                ..._dsp.savedPresets.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final preset = entry.value;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(preset.name, style: TextStyle(fontSize: 13, color: p.textPrimary)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Apply preset',
                          icon: Icon(Icons.download_rounded, color: p.cyanAccent, size: 20),
                          onPressed: () {
                            _dsp.applyPreset(preset);
                            _showSnack('Loaded "${preset.name}"');
                          },
                        ),
                        IconButton(
                          tooltip: 'Rename preset',
                          icon: Icon(Icons.edit_outlined, color: p.skyAccent, size: 19),
                          onPressed: () => _openRenamePresetDialog(idx, preset.name),
                        ),
                        IconButton(
                          tooltip: 'Duplicate preset',
                          icon: Icon(Icons.copy_rounded, color: p.textMuted, size: 18),
                          onPressed: () async {
                            await _dsp.duplicatePreset(idx);
                            _showSnack('Duplicated "${preset.name}"');
                          },
                        ),
                        IconButton(
                          tooltip: 'Delete preset',
                          icon: Icon(Icons.delete_outline, color: p.coralPeak, size: 20),
                          onPressed: () async {
                            final ok = await _confirmAction(
                              title: 'Delete "${preset.name}"?',
                              message: 'This removes the saved preset from device storage.',
                              confirmLabel: 'Delete',
                              destructive: true,
                            );
                            if (ok) await _dsp.deletePreset(idx);
                          },
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 12),

        _studioCard(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Reset Full Studio', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.textPrimary)),
                    Text('Reset all consoles, Bass Tuner, and Volume Boost to neutral', style: TextStyle(fontSize: 11, color: p.textMuted)),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () async {
                  if (_dsp.hasNonNeutralSettings) {
                    final ok = await _confirmAction(
                      title: 'Reset All Settings?',
                      message: 'All EQ consoles, Bass Tuner, Preamp, Volume Boost, Compressor, and Limiter tweaks will return to neutral.',
                      confirmLabel: 'Reset All',
                      destructive: true,
                    );
                    if (!ok) return;
                  }
                  _dsp.resetAll();
                  _showSnack('All EQ, Bass Tuner & Boost settings reset');
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.coralPeak,
                  side: BorderSide(color: p.coralPeak.withValues(alpha: 0.4)),
                ),
                child: const Text('Reset All'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        _studioCard(
          child: Row(
            children: [
              Icon(Icons.verified_user_outlined, size: 20, color: p.cyanAccent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SoundForge EQ • Copyright © 2026 Tausifonly001',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'All Rights Reserved. Proprietary Source-Visible Studio Software.',
                      style: TextStyle(fontSize: 11, color: p.textMuted),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: _openAboutCopyrightDialog,
                child: Text('License', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.cyanAccent)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _openAboutCopyrightDialog() {
    final p = _p;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.cardBg,
        title: Row(
          children: [
            Icon(Icons.copyright_rounded, color: p.cyanAccent, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'SoundForge EQ — Ownership',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.textPrimary),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: p.cyanAccent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.cyanAccent.withValues(alpha: 0.35)),
              ),
              child: Text(
                'Copyright © 2026 Tausifonly001\nAll Rights Reserved.',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.cyanAccent),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Both the Android Studio App and Web DSP Studio are proprietary works created by Tausifonly001.',
              style: TextStyle(fontSize: 12, color: p.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              'Source code may be viewed publicly on GitHub for review and portfolio demonstration only. Copying, rebranding, redistributing, or republishing without written permission is prohibited.',
              style: TextStyle(fontSize: 11.5, color: p.textMuted),
            ),
          ],
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p.cyanAccent, foregroundColor: p.isDark ? p.bgCanvas : Colors.white),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  void _openAutoEqFinderSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _p.cardBg,
      builder: (ctx) => _AutoEqFinderSheet(
        palette: _p,
        dsp: _dsp,
        onApplied: (name) => _showSnack('Applied AutoEQ for $name'),
      ),
    );
  }

  Future<void> _openRenamePresetDialog(int index, String currentName) async {
    final p = _p;
    final ctrl = TextEditingController(text: currentName);
    final renamed = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.cardBg,
        title: Text('Rename Preset', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textPrimary)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p.cyanAccent, foregroundColor: p.isDark ? p.bgCanvas : Colors.white),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (renamed != null && renamed.isNotEmpty) {
      await _dsp.renamePreset(index, renamed);
      _showSnack('Renamed preset to "$renamed"');
    }
  }

  void _openImportSheet() {
    final p = _p;
    final ctrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.cardBg,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Import AutoEQ / JSON', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textPrimary)),
                TextButton.icon(
                  onPressed: () async {
                    final fileText = await _dsp.pickTextFileFromDevice();
                    if (fileText != null) ctrl.text = fileText;
                  },
                  icon: Icon(Icons.folder_open, size: 18, color: p.cyanAccent),
                  label: Text('Pick File', style: TextStyle(color: p.cyanAccent)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: ctrl,
              maxLines: 7,
              style: studioMonoStyle(fontSize: 12, color: p.textPrimary, fontWeight: FontWeight.w400),
              decoration: const InputDecoration(
                hintText: 'Preamp: -5.2 dB\nFilter 1: ON LSC Fc 105 Hz Gain 5.0 dB Q 0.70',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: p.cyanAccent, foregroundColor: p.isDark ? p.bgCanvas : Colors.white),
              onPressed: () async {
                try {
                  await _dsp.importTextProfile(ctrl.text);
                  if (ctx.mounted) Navigator.pop(ctx);
                  _showSnack('Imported ${_dsp.parametricBands.length} parametric filters!');
                } catch (e) {
                  _showSnack('$e');
                }
              },
              child: const Text('Apply Profile', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }

  void _openAiSoundTunerSheet() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AiChatScreen(dsp: _dsp),
      ),
    );
  }

  void _openAudiogramWizard() {
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AudiogramWizardDialog(palette: _p, dsp: _dsp),
    ).then((applied) {
      if (applied == true) {
        _showSnack('Applied personalized L/R Ear Calibration curve!');
      }
    });
  }

  Future<void> _openAddAppPackageDialog() async {
    final p = _p;
    final ctrl = TextEditingController();
    final pkg = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.cardBg,
        title: Text('Add Media App Package', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textPrimary)),
        content: TextField(
          controller: ctrl,
          style: studioMonoStyle(fontSize: 12.5, color: p.textPrimary),
          decoration: const InputDecoration(
            hintText: 'e.g. com.spotify.music',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p.cyanAccent, foregroundColor: p.isDark ? p.bgCanvas : Colors.white),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (pkg != null && pkg.contains('.')) {
      final presetNames = _dsp.allAvailablePresets.map((e) => e.name).toList();
      final initialPreset = presetNames.isNotEmpty ? presetNames.first : null;
      _dsp.setAppBinding(pkg, initialPreset);
      _showSnack('Added app rule for $pkg');
    } else if (pkg != null && pkg.isNotEmpty) {
      _showSnack('Enter a valid Android package id (e.g. com.spotify.music)');
    }
  }

  Future<void> _exportFullStudioBackup() async {
    final json = _dsp.exportFullStudioBackupJson();
    final saved = await _dsp.exportTextFileToDevice('soundforge_studio.soundforge.json', json);
    if (saved) {
      _showSnack('Saved full studio backup (.soundforge.json)');
    } else {
      await Clipboard.setData(ClipboardData(text: json));
      _showSnack('Copied full studio backup JSON to clipboard');
    }
  }

  void _openFullBackupRestoreDialog() {
    final p = _p;
    final ctrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.cardBg,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text('Restore Full Studio Backup', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textPrimary)),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final fileText = await _dsp.pickTextFileFromDevice();
                    if (fileText != null) ctrl.text = fileText;
                  },
                  icon: Icon(Icons.folder_open, size: 18, color: p.cyanAccent),
                  label: Text('Pick File', style: TextStyle(color: p.cyanAccent)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: ctrl,
              maxLines: 6,
              style: studioMonoStyle(fontSize: 11.5, color: p.textPrimary, fontWeight: FontWeight.w400),
              decoration: const InputDecoration(
                hintText: 'Paste .soundforge.json backup contents...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: p.cyanAccent, foregroundColor: p.isDark ? p.bgCanvas : Colors.white),
              onPressed: () async {
                try {
                  await _dsp.importFullStudioBackup(ctrl.text);
                  if (ctx.mounted) Navigator.pop(ctx);
                  _showSnack('Restored studio backup (${_dsp.savedPresets.length} presets)!');
                } catch (e) {
                  _showSnack('$e');
                }
              },
              child: const Text('Restore Studio Backup', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _studioCard({required Widget child}) {
    final p = _p;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.cardBgHi, p.cardBg],
        ),
        border: Border.all(color: p.borderLine),
      ),
      child: child,
    );
  }
}

class _AudiogramWizardDialog extends StatefulWidget {
  final StudioPalette palette;
  final DspController dsp;

  const _AudiogramWizardDialog({required this.palette, required this.dsp});

  @override
  State<_AudiogramWizardDialog> createState() => _AudiogramWizardDialogState();
}

class _AudiogramWizardDialogState extends State<_AudiogramWizardDialog> {
  int _stepIndex = 0;
  bool _tonePlaying = false;
  late final List<double> _leftThresholdsDb = List<double>.filled(DspController.calibrationFreqsHz.length, -28.0);
  late final List<double> _rightThresholdsDb = List<double>.filled(DspController.calibrationFreqsHz.length, -28.0);

  int get _freqCount => DspController.calibrationFreqsHz.length;
  int get _totalSteps => _freqCount * 2;
  int get _freqIdx => _stepIndex % _freqCount;
  bool get _isLeft => _stepIndex < _freqCount;
  String get _earCode => _isLeft ? 'L' : 'R';
  double get _currentFreq => DspController.calibrationFreqsHz[_freqIdx];
  double get _currentLevelDb => _isLeft ? _leftThresholdsDb[_freqIdx] : _rightThresholdsDb[_freqIdx];

  @override
  void dispose() {
    if (_tonePlaying) {
      widget.dsp.stopTestSignal();
    }
    super.dispose();
  }

  Future<void> _playCurrentTone() async {
    setState(() => _tonePlaying = true);
    await widget.dsp.startTestSignal(
      'calib',
      freqHz: _currentFreq,
      calibChannel: _earCode,
      calibLevelDb: _currentLevelDb,
    );
  }

  Future<void> _stopTone() async {
    setState(() => _tonePlaying = false);
    await widget.dsp.stopTestSignal();
  }

  void _setLevel(double nextDb) {
    final clamped = nextDb.clamp(-42.0, -12.0);
    setState(() {
      if (_isLeft) {
        _leftThresholdsDb[_freqIdx] = clamped;
      } else {
        _rightThresholdsDb[_freqIdx] = clamped;
      }
    });
    if (_tonePlaying) {
      widget.dsp.startTestSignal(
        'calib',
        freqHz: _currentFreq,
        calibChannel: _earCode,
        calibLevelDb: clamped,
      );
    }
  }

  Future<void> _finish() async {
    if (_tonePlaying) {
      await _stopTone();
    }
    final sum = _leftThresholdsDb.fold(0.0, (a, b) => a + b) + _rightThresholdsDb.fold(0.0, (a, b) => a + b);
    final baseline = sum / _totalSteps;
    final leftOffsets = _leftThresholdsDb.map((v) => v - baseline).toList();
    final rightOffsets = _rightThresholdsDb.map((v) => v - baseline).toList();
    await widget.dsp.applyAudiogramCalibration(leftOffsets, rightOffsets);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final earColor = _isLeft ? p.cyanAccent : p.indigoAccent;
    final freqLabel = _currentFreq >= 1000
        ? '${(_currentFreq / 1000).toStringAsFixed(_currentFreq % 1000 == 0 ? 0 : 1)} kHz'
        : '${_currentFreq.round()} Hz';

    return Dialog(
      backgroundColor: p.cardBg,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: p.borderLine),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 430,
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Ear Calibration Wizard',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textPrimary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: p.bgCanvas,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: p.borderLine),
                    ),
                    child: Text(
                      'Step ${_stepIndex + 1} / $_totalSteps',
                      style: studioMonoStyle(fontSize: 11, color: p.cyanAccent, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Wear headphones in a quiet room. Play each tone and set the lowest level you can clearly hear.',
                        style: TextStyle(fontSize: 11.5, color: p.textMuted),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.bgCanvas,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: earColor),
                        ),
                        child: Column(
                          children: [
                            Wrap(
                              spacing: 10,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: earColor.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    _isLeft ? 'LEFT EAR (L)' : 'RIGHT EAR (R)',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: earColor),
                                  ),
                                ),
                                Text(freqLabel, style: studioMonoStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.textPrimary)),
                                Text('${_currentLevelDb.toStringAsFixed(0)} dBFS', style: studioMonoStyle(fontSize: 14, color: p.emeraldOk, fontWeight: FontWeight.w700)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _tonePlaying ? p.coralPeak.withValues(alpha: 0.2) : p.cyanAccent.withValues(alpha: 0.18),
                                    foregroundColor: _tonePlaying ? p.coralPeak : p.cyanAccent,
                                  ),
                                  onPressed: _tonePlaying ? _stopTone : _playCurrentTone,
                                  icon: Icon(_tonePlaying ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 18),
                                  label: Text(_tonePlaying ? 'Stop Tone' : 'Play Pure Tone', style: const TextStyle(fontWeight: FontWeight.w800)),
                                ),
                                OutlinedButton(
                                  onPressed: () => _setLevel(_currentLevelDb - 3.0),
                                  child: const Text('-3 dB Softer'),
                                ),
                                OutlinedButton(
                                  onPressed: () => _setLevel(_currentLevelDb + 3.0),
                                  child: const Text('+3 dB Louder'),
                                ),
                              ],
                            ),
                            Slider(
                              value: _currentLevelDb,
                              min: -42.0,
                              max: -12.0,
                              divisions: 30,
                              activeColor: earColor,
                              onChanged: _setLevel,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: List.generate(_totalSteps, (idx) {
                          final f = DspController.calibrationFreqsHz[idx % _freqCount];
                          final label = '${idx < _freqCount ? "L" : "R"} ${f >= 1000 ? "${(f / 1000).toStringAsFixed(f % 1000 == 0 ? 0 : 1)}k" : "${f.round()}"}';
                          final selected = idx == _stepIndex;
                          return ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                            label: Text(label, style: studioMonoStyle(fontSize: 10.5, color: selected ? (p.isDark ? p.bgCanvas : Colors.white) : p.textPrimary)),
                            selected: selected,
                            selectedColor: idx < _freqCount ? p.cyanAccent : p.indigoAccent,
                            backgroundColor: p.bgCanvas,
                            side: BorderSide(color: p.borderLine),
                            onSelected: (_) {
                              setState(() => _stepIndex = idx);
                              if (_tonePlaying) _playCurrentTone();
                            },
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () async {
                      if (_tonePlaying) await _stopTone();
                      if (context.mounted) Navigator.of(context).pop(false);
                    },
                    child: const Text('Cancel'),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (_stepIndex > 0)
                        OutlinedButton(
                          onPressed: () {
                            setState(() => _stepIndex--);
                            if (_tonePlaying) _playCurrentTone();
                          },
                          child: const Text('Back'),
                        ),
                      if (_stepIndex < _totalSteps - 1)
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: p.cyanAccent, foregroundColor: p.isDark ? p.bgCanvas : Colors.white),
                          onPressed: () {
                            setState(() => _stepIndex++);
                            if (_tonePlaying) _playCurrentTone();
                          },
                          child: const Text('Next Tone'),
                        )
                      else
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: p.emeraldOk, foregroundColor: p.isDark ? p.bgCanvas : Colors.white),
                          onPressed: _finish,
                          icon: const Icon(Icons.check_rounded, size: 17),
                          label: const Text('Apply Calibration'),
                        ),
                    ],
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

class _BrandLogoPainter extends CustomPainter {
  final StudioPalette palette;
  final double pulsePhase;
  final bool isLive;

  const _BrandLogoPainter({
    required this.palette,
    required this.pulsePhase,
    required this.isLive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final barPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.8;

    final baseHeights = [0.26, 0.52, 0.72, 0.44, 0.60];
    final startX = cx - 9.0;
    for (int i = 0; i < baseHeights.length; i++) {
      final mod = isLive ? (0.85 + 0.25 * math.sin(pulsePhase * math.pi + i * 0.9)) : 1.0;
      final x = startX + i * 4.5;
      final h = size.height * baseHeights[i] * 0.54 * mod;
      barPaint.color = i == 2 ? palette.cyanAccent : (i == 1 || i == 3 ? palette.skyAccent : palette.textPrimary);
      canvas.drawLine(Offset(x, cy - h), Offset(x, cy + h), barPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BrandLogoPainter old) =>
      old.palette != palette || old.pulsePhase != pulsePhase || old.isLive != isLive;
}

class _AutoEqFinderSheet extends StatefulWidget {
  final StudioPalette palette;
  final DspController dsp;
  final ValueChanged<String> onApplied;

  const _AutoEqFinderSheet({
    required this.palette,
    required this.dsp,
    required this.onApplied,
  });

  @override
  State<_AutoEqFinderSheet> createState() => _AutoEqFinderSheetState();
}

class _AutoEqFinderSheetState extends State<_AutoEqFinderSheet> {
  final TextEditingController _queryCtrl = TextEditingController();
  bool _applyToPostEq = true;

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final results = searchAutoEqCatalog(_queryCtrl.text);
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.72,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Offline AutoEQ Headphone Finder', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textPrimary)),
            const SizedBox(height: 4),
            Text(
              'Search ${kOfflineAutoEqCatalog.length} bundled Harman/neutral headphone & IEM profiles (100% offline)',
              style: TextStyle(fontSize: 11, color: p.textMuted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: Text(
                    'PostEQ Correction Stack',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _applyToPostEq ? (p.isDark ? p.bgCanvas : Colors.white) : p.textPrimary,
                    ),
                  ),
                  selected: _applyToPostEq,
                  selectedColor: p.emeraldOk,
                  backgroundColor: p.bgCanvas,
                  side: BorderSide(color: p.borderLine),
                  onSelected: (_) => setState(() => _applyToPostEq = true),
                ),
                ChoiceChip(
                  label: Text(
                    'Main EQ Console',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: !_applyToPostEq ? (p.isDark ? p.bgCanvas : Colors.white) : p.textPrimary,
                    ),
                  ),
                  selected: !_applyToPostEq,
                  selectedColor: p.cyanAccent,
                  backgroundColor: p.bgCanvas,
                  side: BorderSide(color: p.borderLine),
                  onSelected: (_) => setState(() => _applyToPostEq = false),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _queryCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search Sony, Galaxy Buds, Moondrop, HD 600...',
                prefixIcon: Icon(Icons.search_rounded),
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: results.isEmpty
                  ? Center(child: Text('No matching headphone found in offline catalog.', style: TextStyle(color: p.textMuted)))
                  : ListView.separated(
                      itemCount: results.length,
                      separatorBuilder: (_, __) => Divider(height: 1, color: p.borderLine),
                      itemBuilder: (ctx, i) {
                        final item = results[i];
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(item.displayName, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textPrimary)),
                          subtitle: Text(
                            '${item.category} • ${item.target} • Preamp ${item.preampDb.toStringAsFixed(1)} dB (${item.bands.length} bands)',
                            style: TextStyle(fontSize: 11, color: p.textMuted),
                          ),
                          trailing: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: _applyToPostEq ? p.emeraldOk : p.cyanAccent,
                              foregroundColor: p.isDark ? p.bgCanvas : Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            onPressed: () {
                              Navigator.of(context).pop();
                              if (_applyToPostEq) {
                                widget.dsp.applyToCorrectionLayer(item.displayName, item.toDspConfig());
                              } else {
                                widget.dsp.applyConfigMap(
                                  item.toDspConfig(),
                                  preserveRoutingPrefs: true,
                                  presetName: item.displayName,
                                );
                              }
                              widget.onApplied(
                                _applyToPostEq ? '${item.displayName} (PostEQ Stack)' : item.displayName,
                              );
                            },
                            child: Text(_applyToPostEq ? 'Stack' : 'Apply', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
