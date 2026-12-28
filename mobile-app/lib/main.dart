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
import 'gaming_mode.dart';
import 'gaming_mode_screen.dart';
import 'precision_sliders.dart';
import 'studio_theme.dart';
import 'support_developer_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SoundForgeApp());
}

class SoundForgeApp extends StatefulWidget {
  final DspController? dsp;
  final bool showStartupSupportDialog;

  const SoundForgeApp({
    super.key,
    this.dsp,
    this.showStartupSupportDialog = false,
  });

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
      home: SoundForgeHomePage(
        dsp: _dsp,
        showStartupSupportDialog: widget.showStartupSupportDialog,
      ),
    );
  }
}

class SoundForgeHomePage extends StatefulWidget {
  final DspController dsp;
  final bool showStartupSupportDialog;

  const SoundForgeHomePage({
    super.key,
    required this.dsp,
    this.showStartupSupportDialog = false,
  });

  @override
  State<SoundForgeHomePage> createState() => _SoundForgeHomePageState();
}

class _SoundForgeHomePageState extends State<SoundForgeHomePage> with SingleTickerProviderStateMixin {
  int _tabIndex = 0;
  int _selectedMbcBand = 0;
  EqBandGroup _activeEqGroup = EqBandGroup.bass;
  final Map<EqBandGroup, String> _lastSelectedByGroup = {};
  final TextEditingController _presetTitleCtrl = TextEditingController();
  late final AnimationController _pulseCtrl;
  bool _startupSupportShown = false;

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
    if (widget.showStartupSupportDialog) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _startupSupportShown) return;
        _startupSupportShown = true;
        showSupportDeveloperPopup(
          context,
          palette: _p,
          onOpenSupportScreen: _openSupportDeveloperScreen,
        );
      });
    }
  }

  void _onDspChanged() {
    _syncPulseState();
    if (mounted) setState(() {});
  }

  void _syncPulseState() {
    final shouldPulse =
        _dsp.serviceRunning && !_dsp.bypassed && (_dsp.activePlaybackCount > 0 || _dsp.testSignalActive);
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

  void _selectEqGroup(EqBandGroup group, {bool syncSelection = true}) {
    if (_activeEqGroup == group && !syncSelection) return;
    setState(() => _activeEqGroup = group);
    if (syncSelection && _dsp.consoleMode == EqConsoleMode.band31) {
      final inGroup = _dsp.parametricBands.where((b) => group.containsFreq(b.freq)).toList();
      if (inGroup.isEmpty) return;
      final cur = _dsp.selectedBand;
      if (cur != null && group.containsFreq(cur.freq)) {
        _lastSelectedByGroup[group] = cur.id;
        return;
      }
      final remembered = _lastSelectedByGroup[group];
      final target = inGroup.where((b) => b.id == remembered).firstOrNull ?? inGroup.first;
      _dsp.selectBand(target.id);
    }
  }

  void _resetBandGroupFlat(EqBandGroup group) {
    final inGroup = _dsp.parametricBands.where((b) => group.containsFreq(b.freq)).toList();
    for (final b in inGroup) {
      _dsp.updateBand(b.id, gain: 0.0, enabled: true);
    }
    _showSnack('${group.label} bands reset to 0.0 dB');
  }

  bool _groupHasEdits(EqBandGroup group) {
    return _dsp.parametricBands
        .where((b) => group.containsFreq(b.freq))
        .any((b) => b.gain.abs() > 0.05 || !b.enabled);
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
        content: Text(msg),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _shortFilterTag(String type) => switch (type) {
        'lowshelf' => 'LS',
        'highshelf' => 'HS',
        'highpass' => 'HP',
        'lowpass' => 'LP',
        'bandpass' => 'BP',
        'notch' => 'NT',
        _ => 'PK',
      };

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: p.isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: p.isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: p.navBg,
      systemNavigationBarIconBrightness: p.isDark ? Brightness.light : Brightness.dark,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
      body: SafeArea(
        bottom: false,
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
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: p.navBg,
          border: Border(top: BorderSide(color: p.borderLine, width: 1)),
        ),
        child: NavigationBar(
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          selectedIndex: _tabIndex,
          onDestinationSelected: (i) {
            HapticFeedback.selectionClick();
            setState(() => _tabIndex = i);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.equalizer_rounded),
              label: 'EQ',
            ),
            NavigationDestination(
              icon: Icon(Icons.volume_up_outlined),
              selectedIcon: Icon(Icons.volume_up_rounded),
              label: 'Bass',
            ),
            NavigationDestination(
              icon: Icon(Icons.tune_rounded),
              label: 'Dynamics',
            ),
            NavigationDestination(
              icon: Icon(Icons.sensors_rounded),
              label: 'Routes',
            ),
            NavigationDestination(
              icon: Icon(Icons.bookmarks_outlined),
              selectedIcon: Icon(Icons.bookmarks_rounded),
              label: 'Presets',
            ),
          ],
        ),
      ),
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
        title: Text(title, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.textPrimary)),
        content: Text(message, style: TextStyle(fontSize: 12.5, height: 1.4, color: p.textMuted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: destructive ? p.coralPeak : p.cyanAccent,
              foregroundColor: p.onAccent,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    return res == true;
  }

  // ─── SLIM, CALM STUDIO HEADER ──────────────────────────────────────────────

  Widget _buildHeaderEngineBar() {
    final p = _p;
    final active = _dsp.serviceRunning;
    final bypassed = _dsp.bypassed;
    final lost = active && _dsp.anyControlLost;
    final initFailed = active && _dsp.engineInitFailed;
    final hasError = (active && initFailed) || (!active && _dsp.lastError != null);

    final String statusLine = !active
        ? (_dsp.lastError != null ? 'Init failed • Tap menu' : (_dsp.gamingConfig.active ? 'Standby • Gaming Ready' : 'Standby'))
        : initFailed
            ? 'ENGINE ERROR • ${_dsp.lastError ?? "Unavailable"}'
            : lost
                ? 'Control lost • Check OEM EQ'
                : _dsp.gamingConfig.active
                    ? (_dsp.gamingConfig.profile == GamingModeProfile.directPassthrough
                        ? 'Gaming • Direct 0 ms DSP'
                        : 'Gaming • Time-Res ${_dsp.gamingReport.activeDpFrameDurationMs > 0 ? "${_dsp.gamingReport.activeDpFrameDurationMs.round()}ms" : ""}')
                    : (bypassed
                        ? 'Bypassed • Dry signal'
                        : '${_dsp.consoleMode.label}${_dsp.volumeBoostDb > 0.2 ? " • +${_dsp.volumeBoostDb.toStringAsFixed(0)}dB" : ""}');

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

    final Color borderColor = hasError
        ? p.coralPeak.withValues(alpha: 0.65)
        : active
            ? (lost
                ? p.coralPeak.withValues(alpha: 0.6)
                : (bypassed ? p.amberWarn.withValues(alpha: 0.48) : p.cyanAccent.withValues(alpha: 0.38)))
            : p.borderLine;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      padding: const EdgeInsets.fromLTRB(11, 8, 10, 8),
      decoration: p.cardDecoration(elevated: true, borderColor: borderColor, radius: 18),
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
                    final isLive =
                        active && !bypassed && (_dsp.activePlaybackCount > 0 || _dsp.testSignalActive);
                    final glow = isLive ? (0.28 + _pulseCtrl.value * 0.42) : 0.0;
                    return Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        color: p.bgCanvas,
                        border: Border.all(
                          color: glow > 0
                              ? p.cyanAccent.withValues(alpha: glow + 0.25)
                              : p.cyanAccent.withValues(alpha: 0.35),
                          width: glow > 0 ? 1.4 : 1.0,
                        ),
                        boxShadow: glow > 0
                            ? [BoxShadow(color: p.cyanAccent.withValues(alpha: glow * 0.3), blurRadius: 9)]
                            : null,
                      ),
                      child: CustomPaint(
                        painter: _BrandLogoPainter(
                          palette: p,
                          pulsePhase: _pulseCtrl.value,
                          isLive: isLive,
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
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                        letterSpacing: -0.25,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: statusColor,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            statusLine,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (active) ...[
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _dsp.toggleBypass,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                      decoration: BoxDecoration(
                        color: bypassed ? p.amberWarn.withValues(alpha: 0.16) : p.subtleSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: bypassed ? p.amberWarn.withValues(alpha: 0.5) : p.borderLine,
                        ),
                      ),
                      child: Text(
                        bypassed ? 'RESUME' : 'BYPASS',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: bypassed ? p.amberWarn : p.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              FilledButton.icon(
                onPressed: _dsp.toggleService,
                style: FilledButton.styleFrom(
                  backgroundColor: active ? (initFailed ? p.coralPeak : p.emeraldOk) : p.cyanAccent,
                  foregroundColor: p.onAccent,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  active
                      ? (initFailed ? Icons.error_outline_rounded : Icons.power_settings_new_rounded)
                      : Icons.play_arrow_rounded,
                  size: 16,
                ),
                label: Text(
                  active ? (initFailed ? 'ERR' : 'ON') : 'START',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => setState(() => _tabIndex = 3),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      decoration: BoxDecoration(
                        color: p.bgCanvas,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _dsp.globalMixMode ? p.amberWarn.withValues(alpha: 0.45) : p.borderLine,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(routeIcon, size: 14, color: p.skyAccent),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _dsp.globalMixMode
                                  ? '${_dsp.routeLabel} • S0 (Exp)'
                                  : '${_dsp.routeLabel} • ${_dsp.activeProfileSource}',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: p.textPrimary),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (_dsp.activePlaybackCount > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: p.emeraldOk.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${_dsp.activePlaybackCount} live',
                                style: TextStyle(fontSize: 9.5, color: p.emeraldOk, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: 'Studio Quick Settings',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _openStudioQuickMenu,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: p.bgCanvas,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: p.borderLine),
                      ),
                      child: Icon(Icons.more_horiz_rounded, size: 18, color: p.textMuted),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _openGamingModeScreen,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 30,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: _dsp.gamingConfig.active
                            ? p.emeraldOk.withValues(alpha: 0.16)
                            : p.subtleSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: (_dsp.gamingConfig.active ? p.emeraldOk : p.borderLine)
                              .withValues(alpha: _dsp.gamingConfig.active ? 0.55 : 1.0),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _dsp.gamingConfig.active ? Icons.bolt_rounded : Icons.sports_esports_rounded,
                            size: 13.5,
                            color: _dsp.gamingConfig.active ? p.emeraldOk : p.skyAccent,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Game',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: _dsp.gamingConfig.active ? p.emeraldOk : p.textPrimary,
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
              const SizedBox(width: 6),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _openAiSoundTunerSheet,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 30,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: _dsp.aiConfig.hasApiKey
                            ? p.cyanAccent.withValues(alpha: 0.16)
                            : p.amberWarn.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: (_dsp.aiConfig.hasApiKey ? p.cyanAccent : p.amberWarn).withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 13.5,
                            color: _dsp.aiConfig.hasApiKey ? p.cyanAccent : p.amberWarn,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'AI Chat',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: _dsp.aiConfig.hasApiKey ? p.cyanAccent : p.amberWarn,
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
              const SizedBox(width: 6),
              Expanded(
                child: Tooltip(
                  message: 'Support the Developer',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const Key('header-support-button'),
                      onTap: _openSupportDeveloperScreen,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: p.coralPeak.withValues(alpha: p.isDark ? 0.13 : 0.10),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: p.coralPeak.withValues(alpha: 0.42),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.favorite_rounded,
                              size: 13.5,
                              color: p.coralPeak,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Support',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: p.coralPeak,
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
            ],
          ),
          if (_dsp.persistenceWarning != null) ...[
            const SizedBox(height: 6),
            _inlineStatusBanner(
              icon: Icons.warning_amber_rounded,
              text: _dsp.persistenceWarning!,
              color: p.amberWarn,
            ),
          ],
          if (_dsp.lastError != null && !initFailed) ...[
            const SizedBox(height: 6),
            _inlineStatusBanner(
              icon: Icons.error_outline_rounded,
              text: _dsp.lastError!,
              color: p.coralPeak,
            ),
          ],
        ],
      ),
    );
  }

  Widget _inlineStatusBanner({
    required IconData icon,
    required String text,
    required Color color,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _p.textPrimary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 6), trailing],
        ],
      ),
    );
  }

  void _openStudioQuickMenu() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final p = _p;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Studio Quick Settings',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textPrimary),
                ),
                const SizedBox(height: 10),
                Text('APPEARANCE', style: p.sectionLabelStyle),
                const SizedBox(height: 8),
                _buildThemeSwatchRow(p, closeSheetOnTap: true, sheetContext: ctx),
                const SizedBox(height: 12),
                Divider(color: p.borderLine),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.settings_input_component_rounded, color: p.skyAccent),
                  title: Text('System Audio / Dolby EQ', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.textPrimary)),
                  subtitle: Text('Disable conflicting OEM enhancers', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                  trailing: Icon(Icons.open_in_new_rounded, size: 16, color: p.textMuted),
                  onTap: () {
                    Navigator.pop(ctx);
                    _dsp.openSystemEqSettings();
                  },
                ),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.favorite_outline_rounded, color: p.cyanAccent),
                  title: Text('Support the Developer', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.textPrimary)),
                  subtitle: Text('Optional voluntary tip (India UPI / Global)', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                  trailing: Icon(Icons.chevron_right_rounded, size: 18, color: p.textMuted),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openSupportDeveloperScreen();
                  },
                ),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.info_outline_rounded, color: p.cyanAccent),
                  title: Text('About & License', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.textPrimary)),
                  subtitle: Text('Copyright © 2026 Tausifonly001', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                  trailing: Icon(Icons.chevron_right_rounded, size: 18, color: p.textMuted),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openAboutCopyrightDialog();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─── TAB 1: EQ CONSOLE (WITH 31-BAND BASS / MIDS / HIGHS PILLS) ─────────────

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
                  padding: const EdgeInsets.fromLTRB(12, 2, 6, 20),
                  children: [
                    _buildConsoleSwitcherStrip(p, mode),
                    const SizedBox(height: 8),
                    _buildHeadroomBanner(p),
                    _buildUnifiedCurveCard(p, mode, curveHeight: 224),
                  ],
                ),
              ),
              Expanded(
                flex: 6,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(6, 2, 12, 20),
                  children: [
                    _buildFaderOrParametricConsole(p, mode),
                  ],
                ),
              ),
            ],
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
          children: [
            _buildConsoleSwitcherStrip(p, mode),
            const SizedBox(height: 6),
            _buildHeadroomBanner(p),
            _buildUnifiedCurveCard(p, mode, curveHeight: 150),
            const SizedBox(height: 6),
            _buildFaderOrParametricConsole(p, mode),
          ],
        );
      },
    );
  }

  Widget _buildConsoleSwitcherStrip(StudioPalette p, EqConsoleMode mode) {
    return _StudioPillBar<EqConsoleMode>(
      palette: p,
      value: mode,
      onChanged: (m) {
        HapticFeedback.selectionClick();
        _dsp.setConsoleMode(m);
        if (m == EqConsoleMode.band31) {
          final sel = _dsp.selectedBand;
          if (sel != null) {
            _activeEqGroup = EqBandGroupMeta.forFreq(sel.freq);
            _lastSelectedByGroup[_activeEqGroup] = sel.id;
          }
        }
      },
      items: EqConsoleMode.values
          .map(
            (m) => _PillItem(
              value: m,
              label: m.label,
              accent: p.cyanAccent,
            ),
          )
          .toList(),
    );
  }

  Widget _buildUnifiedCurveCard(StudioPalette p, EqConsoleMode mode, {required double curveHeight}) {
    final peak = _dsp.computeEstimatedPeakDb();
    final peakColor =
        _dsp.hasClippingRisk ? p.coralPeak : (_dsp.hasHeavyLimitingRisk ? p.amberWarn : p.textMuted);

    return Container(
      decoration: p.cardDecoration(elevated: true, radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top compact studio control strip
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 6, 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              spacing: 6,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Compact A/B segmented toggle
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: p.bgCanvas,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: p.borderLine),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final slot in const ['A', 'B'])
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                _dsp.switchToSlot(slot);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _dsp.activeSlot == slot ? p.cyanAccent : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  slot,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: _dsp.activeSlot == slot ? p.onAccent : p.textMuted,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Tooltip(
                      message: 'Copy current tuning to Slot ${_dsp.activeSlot == 'A' ? 'B' : 'A'}',
                      child: InkWell(
                        onTap: () {
                          final target = _dsp.activeSlot == 'A' ? 'B' : 'A';
                          _dsp.storeSlot(target);
                          _showSnack('Copied current tuning to Slot $target');
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.content_copy_rounded, size: 12, color: p.skyAccent),
                              const SizedBox(width: 3),
                              Text(
                                _dsp.activeSlot == 'A' ? '→B' : '→A',
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: p.skyAccent),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    // Compact L/R Split toggle pill
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _dsp.setChannelSplitMode(!_dsp.channelSplitMode);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          color: _dsp.channelSplitMode ? p.indigoAccent : p.bgCanvas,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: _dsp.channelSplitMode ? p.indigoAccent : p.borderLine,
                          ),
                        ),
                        child: Text(
                          'L/R',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: _dsp.channelSplitMode ? p.onAccent : p.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                      decoration: BoxDecoration(
                        color: (_dsp.hasClippingRisk || _dsp.hasHeavyLimitingRisk)
                            ? peakColor.withValues(alpha: 0.14)
                            : p.bgCanvas,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: (_dsp.hasClippingRisk || _dsp.hasHeavyLimitingRisk)
                              ? peakColor.withValues(alpha: 0.45)
                              : p.borderLine,
                        ),
                      ),
                      child: Text(
                        '${peak >= 0 ? '+' : ''}${peak.toStringAsFixed(1)} dB',
                        style: studioMonoStyle(fontSize: 10.5, color: peakColor),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      tooltip: 'Undo (up to 25 steps)',
                      icon: Icon(
                        Icons.undo_rounded,
                        size: 18,
                        color: _dsp.canUndo ? p.cyanAccent : p.textMuted.withValues(alpha: 0.35),
                      ),
                      onPressed: _dsp.canUndo ? () => _dsp.undo() : null,
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      tooltip: 'Redo',
                      icon: Icon(
                        Icons.redo_rounded,
                        size: 18,
                        color: _dsp.canRedo ? p.cyanAccent : p.textMuted.withValues(alpha: 0.35),
                      ),
                      onPressed: _dsp.canRedo ? () => _dsp.redo() : null,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Conditional L/R selector strip
          if (_dsp.channelSplitMode)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 4),
              child: Row(
                children: [
                  Expanded(
                    child: _StudioPillBar<String>(
                      palette: p,
                      compact: true,
                      value: _dsp.editingChannel,
                      onChanged: (ch) => _dsp.setEditingChannel(ch),
                      items: [
                        _PillItem(value: 'L', label: 'Left (L)', accent: p.cyanAccent),
                        _PillItem(value: 'R', label: 'Right (R)', accent: p.indigoAccent),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _dsp.hasDynamicsProcessing ? 'Independent' : 'Linked',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: _dsp.hasDynamicsProcessing ? p.emeraldOk : p.amberWarn,
                    ),
                  ),
                ],
              ),
            ),

          // Interactive EQ Curve
          EqCurveWidget(
            controller: _dsp,
            height: curveHeight,
            embedded: true,
            activeBandGroup: mode == EqConsoleMode.band31 ? _activeEqGroup : null,
            onBandGroupChanged: (g) => _selectEqGroup(g, syncSelection: false),
          ),

          // Bottom compact utility & legend row
          Container(
            padding: const EdgeInsets.fromLTRB(10, 5, 6, 6),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: p.borderLine.withValues(alpha: 0.65))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _legendDot(p.cyanAccent, mode == EqConsoleMode.custom ? 'Drag nodes • 2x tap add' : 'Drag curve • Hold to solo', p),
                        if (_dsp.postEqEnabled && _dsp.postEqBands.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          _legendDot(p.emeraldOk, 'PostEQ', p),
                        ],
                        if (_dsp.hasGhostSlotCurve) ...[
                          const SizedBox(width: 8),
                          _legendDot(p.textMuted, 'Slot ${_dsp.activeSlot == 'A' ? 'B' : 'A'}', p),
                        ],
                      ],
                    ),
                  ),
                ),
                if (mode == EqConsoleMode.custom)
                  TextButton.icon(
                    onPressed: () => _dsp.addBand(),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(Icons.add_rounded, size: 15, color: p.cyanAccent),
                    label: Text('Add', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: p.cyanAccent)),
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
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text('Flat', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: p.skyAccent)),
                ),
              ],
            ),
          ),

          // PostEQ Layer Pill (only when actual correction bands are loaded)
          if (_dsp.postEqBands.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _dsp.postEqEnabled ? p.emeraldOk.withValues(alpha: 0.12) : p.bgCanvas,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _dsp.postEqEnabled ? p.emeraldOk.withValues(alpha: 0.5) : p.borderLine),
                ),
                child: Row(
                  children: [
                    Icon(Icons.layers_rounded, size: 14, color: _dsp.postEqEnabled ? p.emeraldOk : p.textMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _dsp.setPostEqEnabled(!_dsp.postEqEnabled),
                        child: Text(
                          'PostEQ: ${(_dsp.postEqName.isNotEmpty && _dsp.postEqName != "None") ? _dsp.postEqName : "Headphone EQ"}${_dsp.postEqEnabled ? "" : " (Off)"}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _dsp.postEqEnabled ? p.emeraldOk : p.textMuted,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: _dsp.clearPostEqLayer,
                      child: Icon(Icons.close_rounded, size: 15, color: p.textMuted),
                    ),
                  ],
                ),
              ),
            ),

          // Solo active banner
          if (_dsp.soloBandId != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              child: InkWell(
                onTap: () => _dsp.toggleSoloBand(_dsp.soloBandId!),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: p.amberWarn.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.amberWarn.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.hearing_rounded, size: 14, color: p.amberWarn),
                      const SizedBox(width: 6),
                      Text(
                        'SOLO ACTIVE • Tap to restore full mix',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.textPrimary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label, StudioPalette p) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 10.2, fontWeight: FontWeight.w600, color: p.textMuted)),
      ],
    );
  }

  Widget _buildHeadroomBanner(StudioPalette p) {
    if (!_dsp.hasClippingRisk && !_dsp.hasHeavyLimitingRisk) return const SizedBox.shrink();
    final isClip = _dsp.hasClippingRisk;
    final badgeColor = isClip ? p.coralPeak : p.amberWarn;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _inlineStatusBanner(
        icon: Icons.warning_amber_rounded,
        color: badgeColor,
        text: isClip
            ? 'Clipping risk (+${_dsp.computeEstimatedPeakDb().toStringAsFixed(1)} dB, Limiter OFF)'
            : 'Heavy limiting (+${_dsp.computeEstimatedPeakDb().toStringAsFixed(1)} dB peak)',
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () {
                _dsp.autoCompensatePreamp();
                _showSnack('Preamp compensated for headroom');
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text('Fix', style: TextStyle(fontSize: 11, color: p.cyanAccent, fontWeight: FontWeight.w800)),
            ),
            if (isClip)
              TextButton(
                onPressed: () {
                  _dsp.setLimiterEnabled(true);
                  _showSnack('Safety Limiter enabled');
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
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

  Widget _buildFaderOrParametricConsole(StudioPalette p, EqConsoleMode mode) {
    final allBands = _dsp.parametricBands;
    final is31Band = mode == EqConsoleMode.band31;
    final visibleBands = is31Band
        ? allBands.where((b) => _activeEqGroup.containsFreq(b.freq)).toList()
        : allBands;
    final selected = _dsp.selectedBand;
    final activeAccent = is31Band ? _activeEqGroup.accentColor(p) : p.cyanAccent;

    final gainEditable = selected != null &&
        (selected.type == 'peaking' || selected.type == 'lowshelf' || selected.type == 'highshelf');

    if (mode != EqConsoleMode.custom) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── 31-BAND PRIMARY PILL NAVIGATION (BASS / MIDS / HIGHS) ──
          if (is31Band) ...[
            _StudioPillBar<EqBandGroup>(
              palette: p,
              value: _activeEqGroup,
              onChanged: (g) {
                HapticFeedback.selectionClick();
                _selectEqGroup(g);
              },
              items: EqBandGroup.values
                  .map(
                    (g) => _PillItem(
                      value: g,
                      label: g.label,
                      subtitle: g.shortRangeLabel,
                      accent: g.accentColor(p),
                      hasBadgeDot: _groupHasEdits(g),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 8),
          ],

          _studioCard(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (is31Band) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 2, 8),
                    child: Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(color: activeAccent, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            '${_activeEqGroup.label} • ${_activeEqGroup.rangeLabel} (${visibleBands.length} bands)',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.textPrimary),
                          ),
                        ),
                        if (_groupHasEdits(_activeEqGroup))
                          TextButton(
                            onPressed: () => _resetBandGroupFlat(_activeEqGroup),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'Reset ${_activeEqGroup.label}',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: activeAccent),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: child,
                  ),
                  child: KeyedSubtree(
                    key: ValueKey('${mode.key}_${is31Band ? _activeEqGroup.name : 'all'}'),
                    child: _buildFaderDeckWithDbScale(
                      p: p,
                      bands: visibleBands,
                      selected: selected,
                      activeAccent: activeAccent,
                      minFaderWidth: is31Band ? 42.0 : (visibleBands.length >= 12 ? 40.0 : 38.0),
                    ),
                  ),
                ),
                if (selected != null) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Divider(color: p.borderLine),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: PrecisionHorizontalControl(
                          label: 'Fine Tune • ${formatEqFreq(selected.freq)} Hz',
                          valueText: '${selected.gain > 0 ? '+' : ''}${selected.gain.toStringAsFixed(1)} dB',
                          value: selected.gain,
                          min: -24.0,
                          max: 24.0,
                          step: 0.1,
                          defaultValue: 0.0,
                          activeColor: activeAccent,
                          onChanged: (val) => _dsp.updateBand(selected.id, gain: val),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: 'Solo ${formatEqFreq(selected.freq)} Hz band',
                        child: InkWell(
                          onTap: () => _dsp.toggleSoloBand(selected.id),
                          borderRadius: BorderRadius.circular(12),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            decoration: BoxDecoration(
                              color: _dsp.soloBandId == selected.id
                                  ? p.amberWarn.withValues(alpha: 0.18)
                                  : p.bgCanvas,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _dsp.soloBandId == selected.id ? p.amberWarn : p.borderLine,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.hearing_rounded,
                                  size: 18,
                                  color: _dsp.soloBandId == selected.id ? p.amberWarn : p.textMuted,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Solo',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: _dsp.soloBandId == selected.id ? p.amberWarn : p.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    // ── CUSTOM PARAMETRIC CONSOLE ────────────────────────────────────────────
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...allBands.map((b) {
                final isSel = selected?.id == b.id;
                final tag = _shortFilterTag(b.type);
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _dsp.selectBand(b.id);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: isSel ? p.cyanAccent : p.cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _dsp.soloBandId == b.id
                              ? p.amberWarn
                              : (isSel ? p.cyanAccent : p.borderLine),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: isSel
                                  ? p.onAccent.withValues(alpha: 0.18)
                                  : p.bgCanvas,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              tag,
                              style: studioMonoStyle(
                                fontSize: 9,
                                color: isSel ? p.onAccent : p.skyAccent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${formatEqFreq(b.freq)} (${b.gain > 0 ? '+' : ''}${b.gain.toStringAsFixed(1)})',
                            style: studioMonoStyle(
                              fontSize: 10.8,
                              color: isSel ? p.onAccent : p.textPrimary,
                              decoration: b.enabled ? null : TextDecoration.lineThrough,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              if (allBands.length < 20)
                InkWell(
                  onTap: () => _dsp.addBand(),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: p.cyanAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.cyanAccent.withValues(alpha: 0.45)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, size: 15, color: p.cyanAccent),
                        const SizedBox(width: 3),
                        Text(
                          'Band',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: p.cyanAccent),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (selected != null)
          _studioCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Text(
                        'FILTER (${allBands.length}/20)',
                        style: p.sectionLabelStyle,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FilterChip(
                            showCheckmark: false,
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              'Solo',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: _dsp.soloBandId == selected.id ? p.onAccent : p.textMuted,
                              ),
                            ),
                            selected: _dsp.soloBandId == selected.id,
                            selectedColor: p.amberWarn,
                            backgroundColor: p.bgCanvas,
                            side: BorderSide(color: _dsp.soloBandId == selected.id ? p.amberWarn : p.borderLine),
                            onSelected: (_) => _dsp.toggleSoloBand(selected.id),
                          ),
                          const SizedBox(width: 6),
                          FilterChip(
                            showCheckmark: false,
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              selected.enabled ? 'On' : 'Off',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: selected.enabled ? p.onAccent : p.textPrimary,
                              ),
                            ),
                            selected: selected.enabled,
                            selectedColor: p.cyanAccent,
                            backgroundColor: p.bgCanvas,
                            side: BorderSide(color: selected.enabled ? p.cyanAccent : p.borderLine),
                            onSelected: (v) => _dsp.updateBand(selected.id, enabled: v),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _dsp.removeBand(selected.id),
                            icon: Icon(Icons.delete_outline_rounded, color: p.coralPeak, size: 20),
                            tooltip: 'Delete Band',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Stack(
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.only(right: 14),
                      child: Row(
                        children: kFilterTypes.map((t) {
                          final active = selected.type == t;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                _filterDisplayName(t),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: active ? p.onAccent : p.textPrimary,
                                ),
                              ),
                              selected: active,
                              selectedColor: p.skyAccent,
                              backgroundColor: p.bgCanvas,
                              side: BorderSide(color: active ? p.skyAccent : p.borderLine),
                              onSelected: (_) => _dsp.updateBand(selected.id, type: t),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    Positioned(
                      top: 0,
                      bottom: 0,
                      right: 0,
                      width: 16,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [p.cardBg.withValues(alpha: 0.0), p.cardBg],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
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
                const SizedBox(height: 10),
                PrecisionHorizontalControl(
                  label: 'Gain',
                  valueText: gainEditable
                      ? '${selected.gain > 0 ? '+' : ''}${selected.gain.toStringAsFixed(1)} dB'
                      : 'N/A',
                  value: selected.gain,
                  min: -24.0,
                  max: 24.0,
                  step: 0.1,
                  defaultValue: 0.0,
                  enabled: gainEditable,
                  activeColor: p.cyanAccent,
                  onChanged: gainEditable ? (g) => _dsp.updateBand(selected.id, gain: g) : null,
                ),
                const SizedBox(height: 10),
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

  String _filterDisplayName(String t) => switch (t) {
        'lowshelf' => 'Low Shelf',
        'highshelf' => 'High Shelf',
        'highpass' => 'High-Pass',
        'lowpass' => 'Low-Pass',
        'bandpass' => 'Bandpass',
        'notch' => 'Notch',
        _ => 'Peaking',
      };

  /// Renders a fader strip paired with a pinned left dB axis and right-edge scroll cue.
  Widget _buildFaderDeckWithDbScale({
    required StudioPalette p,
    required List<ParametricFilter> bands,
    required ParametricFilter? selected,
    required Color activeAccent,
    required double minFaderWidth,
  }) {
    const double scaleW = 28.0;
    const double deckHeight = 194.0;
    const double headerH = 22.0; // gain readout + gap
    const double footerH = 18.0; // freq label + gap

    return LayoutBuilder(
      builder: (context, constraints) {
        final availW = math.max(120.0, constraints.maxWidth - scaleW);
        final faderWidth = math.max(minFaderWidth, availW / math.max(1, bands.length));
        final contentW = faderWidth * bands.length;
        final overflows = contentW > availW + 2.0;

        return SizedBox(
          height: deckHeight,
          child: Row(
            children: [
              // Pinned dB axis rail
              SizedBox(
                width: scaleW,
                child: Column(
                  children: [
                    const SizedBox(height: headerH),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final label in const ['+24', '+12', '0', '-12', '-24'])
                              Text(
                                label,
                                style: studioMonoStyle(
                                  fontSize: 8.5,
                                  fontWeight: label == '0' ? FontWeight.w800 : FontWeight.w500,
                                  color: label == '0' ? p.textPrimary : p.textMuted.withValues(alpha: 0.72),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: footerH),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              // Scrollable fader strip with subtle edge cue when overflowing
              Expanded(
                child: Stack(
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: bands.map((b) {
                          final isSel = selected?.id == b.id;
                          final isEdited = b.gain.abs() > 0.05;
                          final freqLabel = formatEqFreq(b.freq);
                          return Container(
                            width: faderWidth,
                            decoration: BoxDecoration(
                              color: isSel ? activeAccent.withValues(alpha: 0.11) : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: isSel
                                  ? Border.all(color: activeAccent.withValues(alpha: 0.35), width: 1)
                                  : null,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Column(
                              children: [
                                GestureDetector(
                                  onTap: () => _openExactBandGainDialog(b),
                                  child: SizedBox(
                                    height: headerH - 4,
                                    child: Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          '${b.gain > 0 ? '+' : ''}${b.gain.toStringAsFixed(1)}',
                                          style: studioMonoStyle(
                                            fontSize: 9.8,
                                            fontWeight: isEdited ? FontWeight.w800 : FontWeight.w500,
                                            color: isEdited ? activeAccent : p.textMuted,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: PrecisionVerticalFader(
                                    value: b.gain,
                                    min: -24.0,
                                    max: 24.0,
                                    step: 0.1,
                                    defaultValue: 0.0,
                                    selected: isSel,
                                    activeColor: activeAccent,
                                    semanticsLabel: '$freqLabel Hz EQ Band',
                                    onSelect: () {
                                      _lastSelectedByGroup[EqBandGroupMeta.forFreq(b.freq)] = b.id;
                                      _dsp.selectBand(b.id);
                                    },
                                    onChanged: (val) => _dsp.updateBand(b.id, gain: val),
                                  ),
                                ),
                                SizedBox(
                                  height: footerH - 4,
                                  child: Center(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        freqLabel,
                                        style: studioMonoStyle(
                                          fontSize: 9.8,
                                          fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                                          color: isSel ? p.textPrimary : p.textMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    if (overflows)
                      Positioned(
                        top: 0,
                        bottom: 0,
                        right: 0,
                        width: 12,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [p.cardBg.withValues(alpha: 0.0), p.cardBg.withValues(alpha: 0.9)],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openExactBandGainDialog(ParametricFilter band) async {
    final entered = await showExactValueDialog(
      context,
      title: 'Set ${formatEqFreq(band.freq)} Hz Gain',
      initialText: band.gain.toStringAsFixed(1),
      suffix: 'dB',
    );
    if (entered != null) {
      _dsp.updateBand(band.id, gain: entered.clamp(-24.0, 24.0));
    }
  }

  // ─── TAB 2: VOLUME BOOSTER & DEDICATED BASS TUNER ──────────────────────────

  Widget _buildBassAndBoostTab() {
    final p = _p;
    final boostPct = (100 + (_dsp.volumeBoostDb / 20.0) * 200).round();
    final boostColor = _dsp.volumeBoostDb > 15.0
        ? p.coralPeak
        : (_dsp.volumeBoostDb > 10.0 ? p.amberWarn : p.cyanAccent);
    final boostFrac = (_dsp.volumeBoostDb / 20.0).clamp(0.0, 1.0);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
          child: Text('POWER & LOW END', style: p.sectionLabelStyle),
        ),
        _studioCard(
          elevated: true,
          borderColor: boostColor.withValues(alpha: _dsp.volumeBoostDb > 0.2 ? 0.45 : 1.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _iconBadge(Icons.volume_up_rounded, boostColor, p),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Output Volume Booster', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text('Push speakers & headphones up to 300%', style: TextStyle(fontSize: 11, color: p.textMuted)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: boostColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: boostColor.withValues(alpha: 0.45)),
                    ),
                    child: Column(
                      children: [
                        Text('$boostPct%', style: studioMonoStyle(fontSize: 13.5, color: boostColor)),
                        Text('+${_dsp.volumeBoostDb.toStringAsFixed(1)} dB', style: studioMonoStyle(fontSize: 9.5, color: p.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Visual segmented boost bar
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 6,
                  child: Stack(
                    children: [
                      Container(color: p.sliderTrackBg),
                      FractionallySizedBox(
                        widthFactor: boostFrac,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [p.cyanAccent, boostColor],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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
              Row(
                children: [
                  for (final preset in const [
                    (0.0, '100%'),
                    (4.0, '140%'),
                    (8.0, '180%'),
                    (12.0, '220%'),
                    (16.0, '260%'),
                    (20.0, '300%'),
                  ]) ...[
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _dsp.setVolumeBoost(preset.$1);
                          },
                          borderRadius: BorderRadius.circular(9),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            decoration: BoxDecoration(
                              color: (_dsp.volumeBoostDb - preset.$1).abs() < 0.3 ? boostColor : p.bgCanvas,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: (_dsp.volumeBoostDb - preset.$1).abs() < 0.3 ? boostColor : p.borderLine,
                              ),
                            ),
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  preset.$2,
                                  style: studioMonoStyle(
                                    fontSize: 10.2,
                                    color: (_dsp.volumeBoostDb - preset.$1).abs() < 0.3 ? p.onAccent : p.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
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
                children: [
                  _iconBadge(Icons.speaker_group_rounded, p.skyAccent, p),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Bass Tuner Pro', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text('Independent -24 dB to +24 dB low-end shaper', style: TextStyle(fontSize: 11, color: p.textMuted)),
                      ],
                    ),
                  ),
                  Switch(
                    value: _dsp.bassEnabled,
                    onChanged: (v) => _dsp.setBassTuner(enabled: v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _StudioPillBar<String>(
                palette: p,
                compact: true,
                value: _dsp.bassShape,
                onChanged: _dsp.bassEnabled ? (s) => _dsp.setBassTuner(shape: s) : null,
                items: [
                  _PillItem(value: 'shelf', label: 'Sub Shelf', accent: p.cyanAccent),
                  _PillItem(value: 'punch', label: 'Punch Peak', accent: p.skyAccent),
                ],
              ),
              const SizedBox(height: 12),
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
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Divider(color: p.borderLine),
              ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Sub-Rumble Guard (High-Pass)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textPrimary)),
                        Text('Cuts subsonic mud so heavy bass stays tight', style: TextStyle(fontSize: 11, color: p.textMuted)),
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
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text('HEADROOM & SPACE', style: p.sectionLabelStyle),
        ),
        _studioCard(
          child: Column(
            children: [
              if (_dsp.hasClippingRisk || _dsp.hasHeavyLimitingRisk) ...[
                _inlineStatusBanner(
                  icon: Icons.warning_amber_rounded,
                  color: _dsp.hasClippingRisk ? p.coralPeak : p.amberWarn,
                  text:
                      'Peak ${_dsp.computeEstimatedPeakDb() >= 0 ? "+" : ""}${_dsp.computeEstimatedPeakDb().toStringAsFixed(1)} dB • Lower preamp for headroom',
                  trailing: TextButton(
                    onPressed: () {
                      _dsp.autoCompensatePreamp();
                      _showSnack('Preamp compensated for headroom');
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text('Auto', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.cyanAccent)),
                  ),
                ),
                const SizedBox(height: 10),
              ],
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
                    : (_dsp.balance < 0
                        ? '${(_dsp.balance.abs() * 100).round()}% L'
                        : '${(_dsp.balance * 100).round()}% R'),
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
                children: [
                  _iconBadge(Icons.nights_stay_rounded, p.cyanAccent, p),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Equal-Loudness (ISO 226)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text('Volume-reactive sub-bass & treble compensation', style: TextStyle(fontSize: 11, color: p.textMuted)),
                      ],
                    ),
                  ),
                  Switch(
                    value: _dsp.equalLoudnessEnabled,
                    onChanged: (v) => _dsp.setEqualLoudness(enabled: v),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: p.bgCanvas,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.borderLine),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Media Volume: ${(_dsp.musicVolumeRatio * 100).round()}%',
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
              const SizedBox(height: 10),
              PrecisionHorizontalControl(
                label: 'Contour Strength',
                valueText: '${(_dsp.equalLoudnessStrength * 100).round()}%',
                value: _dsp.equalLoudnessStrength.clamp(0.0, 1.0),
                min: 0.0,
                max: 1.0,
                step: 0.05,
                defaultValue: 0.7,
                enabled: _dsp.equalLoudnessEnabled,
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
                enabled: _dsp.equalLoudnessEnabled,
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
                children: [
                  _iconBadge(Icons.surround_sound_rounded, p.indigoAccent, p),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Hardware Virtualizer', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text(
                          _dsp.hasVirtualizer
                              ? 'Hardware stereo stage ready'
                              : 'Awaiting active session or unsupported DSP',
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
              const SizedBox(height: 8),
              PrecisionHorizontalControl(
                label: 'Virtualizer Stage Width',
                valueText: '${_dsp.virtualizerStrengthPct.round()}%',
                value: _dsp.virtualizerStrengthPct,
                min: 0.0,
                max: 100.0,
                step: 5.0,
                defaultValue: 35.0,
                enabled: _dsp.virtualizerEnabled,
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
    final limiterColor = _dsp.limiterEnabled ? p.emeraldOk : p.amberWarn;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
          child: Text('PROTECTION & COMPRESSION', style: p.sectionLabelStyle),
        ),
        _studioCard(
          elevated: true,
          borderColor: limiterColor.withValues(alpha: 0.4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _iconBadge(Icons.shield_rounded, limiterColor, p),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Safety Brickwall Limiter', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text(
                          _dsp.limiterEnabled
                              ? 'Protecting against digital clipping'
                              : 'OFF — Raw un-limited output gain',
                          style: TextStyle(fontSize: 11, color: _dsp.limiterEnabled ? p.textMuted : p.amberWarn),
                        ),
                      ],
                    ),
                  ),
                  Switch(value: _dsp.limiterEnabled, onChanged: _dsp.setLimiterEnabled),
                ],
              ),
              const SizedBox(height: 10),
              PrecisionHorizontalControl(
                label: 'Limiter Ceiling',
                valueText: '${_dsp.limiterThresholdDb.toStringAsFixed(1)} dBFS',
                value: _dsp.limiterThresholdDb,
                min: -24.0,
                max: 0.0,
                step: 0.5,
                defaultValue: -1.0,
                enabled: _dsp.limiterEnabled,
                activeColor: p.emeraldOk,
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
              final bandColors = [p.cyanAccent, p.skyAccent, p.indigoAccent];
              final idx = _selectedMbcBand.clamp(0, _dsp.mbcBands.length - 1);
              final band = _dsp.mbcBands[idx];
              final activeColor = bandColors[idx];
              final lowMidMax = (_dsp.mbcBands[1].cutoffHz - 150.0).clamp(120.0, 2000.0);
              final midHighMin = (_dsp.mbcBands[0].cutoffHz + 150.0).clamp(300.0, 10000.0);

              final xLow = _freqToLog(_dsp.mbcBands[0].cutoffHz);
              final xHigh = _freqToLog(_dsp.mbcBands[1].cutoffHz);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _iconBadge(Icons.compress_rounded, p.skyAccent, p),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('3-Band Multiband Compressor', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textPrimary)),
                            Text(
                              'X-Over: ${_dsp.mbcBands[0].cutoffHz.round()} Hz  |  ${_dsp.mbcBands[1].cutoffHz.round()} Hz',
                              style: studioMonoStyle(fontSize: 10.5, color: p.textMuted),
                            ),
                          ],
                        ),
                      ),
                      Switch(value: _dsp.mbcEnabled, onChanged: (v) => _dsp.setMbc(enabled: v)),
                    ],
                  ),
                  if (!_dsp.mbcEnabled) ...[
                    const SizedBox(height: 8),
                    _inlineStatusBanner(
                      icon: Icons.info_outline_rounded,
                      color: p.textMuted,
                      text: 'MBC bypassed • Toggle ON above to hear compression',
                    ),
                  ],
                  const SizedBox(height: 10),
                  // Visual crossover bar across 20 Hz - 20 kHz
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: SizedBox(
                      height: 6,
                      child: Row(
                        children: [
                          Expanded(
                            flex: math.max(1, (xLow * 1000).round()),
                            child: Container(
                              color: p.cyanAccent.withValues(alpha: idx == 0 ? 1.0 : 0.28),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            flex: math.max(1, ((xHigh - xLow) * 1000).round()),
                            child: Container(
                              color: p.skyAccent.withValues(alpha: idx == 1 ? 1.0 : 0.28),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            flex: math.max(1, ((1.0 - xHigh) * 1000).round()),
                            child: Container(
                              color: p.indigoAccent.withValues(alpha: idx == 2 ? 1.0 : 0.28),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Unified Pill Selector matching 31-Band EQ
                  _StudioPillBar<int>(
                    palette: p,
                    value: idx,
                    onChanged: (i) {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedMbcBand = i);
                    },
                    items: List.generate(
                      3,
                      (i) => _PillItem(
                        value: i,
                        label: bandLabels[i],
                        accent: bandColors[i],
                        hasBadgeDot: _dsp.mbcEnabled && _dsp.mbcBands[i].enabled,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${bandLabels[idx]} Band Active',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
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
                      activeColor: activeColor,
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
                      activeColor: activeColor,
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
                    child: Text('COMPRESSION', style: p.sectionLabelStyle),
                  ),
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
                    activeColor: activeColor,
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
                    child: Text('ENVELOPE TIMING', style: p.sectionLabelStyle),
                  ),
                  PrecisionHorizontalControl(
                    label: 'Attack',
                    valueText: '${band.attackMs.round()} ms',
                    value: band.attackMs,
                    min: 1.0,
                    max: 500.0,
                    step: 1.0,
                    defaultValue: 12.0,
                    activeColor: activeColor,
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
                    activeColor: activeColor,
                    onChanged: (v) => _dsp.setMbcBand(idx, releaseMs: v),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
                    child: Text('NOISE GATE & EXPANDER', style: p.sectionLabelStyle),
                  ),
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
                    child: Text('BAND GAIN', style: p.sectionLabelStyle),
                  ),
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
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text('AUDIO SESSIONS & ROUTING', style: p.sectionLabelStyle),
        ),
        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Active Android Audio Sessions', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.textPrimary)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: p.bgCanvas,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: p.borderLine),
                    ),
                    child: Text(
                      '${_dsp.activeSessions.length}',
                      style: studioMonoStyle(fontSize: 10.5, color: _dsp.activeSessions.isNotEmpty ? p.emeraldOk : p.textMuted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_dsp.activeSessions.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.bgCanvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.borderLine),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.hourglass_empty_rounded, size: 16, color: p.textMuted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Start DSP and play music in any app to attach live audio sessions.',
                          style: TextStyle(fontSize: 11.5, color: p.textMuted),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ..._dsp.activeSessions.map((s) {
                  final sc = s.controlLost ? p.coralPeak : (s.effectEnabled ? p.emeraldOk : p.amberWarn);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: p.bgCanvas,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: sc.withValues(alpha: 0.38)),
                    ),
                    child: Row(
                      children: [
                        Container(width: 7, height: 7, decoration: BoxDecoration(color: sc, shape: BoxShape.circle)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.packageName,
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textPrimary),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Session #${s.sessionId} • ${s.engineType}',
                                style: studioMonoStyle(fontSize: 10, color: p.textMuted, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: sc.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            s.controlLost ? 'LOST' : (s.hasControl ? 'OWNED' : 'IDLE'),
                            style: studioMonoStyle(fontSize: 9.5, color: sc),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Divider(color: p.borderLine),
              ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Experimental Session 0 Output Mix', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text(
                          'Deprecated Android global mix fallback (Per-App recommended)',
                          style: TextStyle(fontSize: 11, color: p.textMuted),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _dsp.globalMixMode,
                    activeTrackColor: p.amberWarn,
                    thumbColor: WidgetStateProperty.resolveWith(
                      (s) => s.contains(WidgetState.selected) ? p.onAccent : p.textMuted,
                    ),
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
              const SizedBox(height: 6),
              Text(
                'Tip: If Dolby Atmos, Mi Sound, or system spatial audio competes for priority, open System Audio Settings from the header menu.',
                style: TextStyle(fontSize: 10.5, color: p.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── TAB 4: DEVICE-AWARE ROUTES & DIAGNOSTICS LAB ──────────────────────────

  Widget _buildThemeSwatchRow(
    StudioPalette p, {
    bool closeSheetOnTap = false,
    BuildContext? sheetContext,
  }) {
    return Row(
      children: StudioThemeMode.values.map((m) {
        final targetPalette = StudioPalette.forMode(m);
        final sel = _dsp.themeMode == m;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                _dsp.setThemeMode(m);
                if (closeSheetOnTap && sheetContext != null) {
                  Navigator.pop(sheetContext);
                }
              },
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                decoration: BoxDecoration(
                  color: targetPalette.bgCanvas,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: sel ? p.cyanAccent : p.borderLine,
                    width: sel ? 2.0 : 1.0,
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(width: 10, height: 10, decoration: BoxDecoration(color: targetPalette.cyanAccent, shape: BoxShape.circle)),
                        const SizedBox(width: 3),
                        Container(width: 10, height: 10, decoration: BoxDecoration(color: targetPalette.skyAccent, shape: BoxShape.circle)),
                        const SizedBox(width: 3),
                        Container(width: 10, height: 10, decoration: BoxDecoration(color: targetPalette.cardBgHi, shape: BoxShape.circle, border: Border.all(color: targetPalette.borderLine))),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      m.label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                        color: targetPalette.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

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
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
          child: Text('APPEARANCE & AUTOMATION', style: p.sectionLabelStyle),
        ),
        _studioCard(
          borderColor: _dsp.gamingConfig.active ? p.emeraldOk.withValues(alpha: 0.5) : p.skyAccent.withValues(alpha: 0.35),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _openGamingModeScreen,
            child: Row(
              children: [
                _iconBadge(
                  _dsp.gamingConfig.active ? Icons.bolt_rounded : Icons.sports_esports_rounded,
                  _dsp.gamingConfig.active ? p.emeraldOk : p.skyAccent,
                  p,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _dsp.gamingConfig.active ? 'Gaming Mode Active' : 'Advanced Gaming Mode',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary),
                      ),
                      Text(
                        _dsp.gamingConfig.active
                            ? '${_dsp.gamingConfig.profile.label} • Tap to view latency lab'
                            : 'Ultra-low latency DSP, Bluetooth scan & latency test',
                        style: TextStyle(fontSize: 11, color: p.textMuted),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: p.textMuted),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Studio Theme Appearance', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary)),
              const SizedBox(height: 10),
              _buildThemeSwatchRow(p),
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
                  _iconBadge(Icons.route_rounded, p.cyanAccent, p),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Device-Aware Route Profiles', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text('Source: ${_dsp.activeProfileSource}', style: TextStyle(fontSize: 11, color: p.textMuted), overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: p.cyanAccent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _dsp.routeLabel,
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: p.cyanAccent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Visual priority chain
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final step in const ['Manual', 'Device', 'App', 'Route', 'Fallback']) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: p.bgCanvas,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: p.borderLine),
                        ),
                        child: Text(step, style: studioMonoStyle(fontSize: 9.5, color: p.textMuted, fontWeight: FontWeight.w600)),
                      ),
                      if (step != 'Fallback')
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Icon(Icons.chevron_right_rounded, size: 13, color: p.textMuted.withValues(alpha: 0.6)),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('Auto-Switch Profile by Output Route', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textPrimary)),
                subtitle: Text('Uses Android AudioDeviceInfo (no MAC addresses)', style: TextStyle(fontSize: 11, color: p.textMuted)),
                value: _dsp.autoSwitchByRoute,
                onChanged: _dsp.setAutoSwitchByRoute,
              ),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('Manual Override Lock', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textPrimary)),
                subtitle: Text('Pause route swaps while tweaking manually', style: TextStyle(fontSize: 11, color: p.textMuted)),
                value: _dsp.manualOverrideActive,
                onChanged: _dsp.setManualOverride,
              ),
              Divider(height: 18, color: p.borderLine),
              _styledDropdownRow(
                p: p,
                leading: Icons.shield_outlined,
                label: 'Fallback Profile',
                value: safeFallback,
                accent: p.cyanAccent,
                items: availableNames
                    .map((name) => DropdownMenuItem(value: name, child: Text(name, overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) _dsp.setFallbackProfile(v);
                },
              ),
              const SizedBox(height: 6),
              for (final cat in routes)
                Builder(
                  builder: (context) {
                    final rawBound = _dsp.routeBindings[cat];
                    final safeBound = (rawBound != null && availableNames.contains(rawBound)) ? rawBound : '';
                    final isLive = _dsp.routeCategory == cat;
                    final catIcon = switch (cat) {
                      'bluetooth' => Icons.bluetooth_audio_rounded,
                      'wired' => Icons.headphones_rounded,
                      'usb' => Icons.usb_rounded,
                      _ => Icons.speaker_rounded,
                    };
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: _styledDropdownRow(
                        p: p,
                        leading: catIcon,
                        label: kRouteCategoryLabels[cat] ?? cat,
                        badge: isLive ? 'LIVE' : null,
                        value: safeBound,
                        accent: isLive ? p.emeraldOk : p.textPrimary,
                        items: [
                          DropdownMenuItem(value: '', child: Text('Fallback', style: TextStyle(color: p.textMuted))),
                          ...availableNames.map((name) => DropdownMenuItem(value: name, child: Text(name, overflow: TextOverflow.ellipsis))),
                        ],
                        onChanged: (v) => _dsp.setRouteBinding(cat, (v == null || v.isEmpty) ? null : v),
                      ),
                    );
                  },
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
                    padding: const EdgeInsets.symmetric(vertical: 4),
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
                                    fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                                    color: isCurrent ? p.emeraldOk : p.textPrimary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isCurrent) ...[
                                const SizedBox(width: 6),
                                Text('LIVE', style: studioMonoStyle(fontSize: 9, color: p.emeraldOk)),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 136,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: p.bgCanvas,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: p.borderLine),
                          ),
                          child: DropdownButton<String>(
                            value: safeBound,
                            isExpanded: true,
                            dropdownColor: p.cardBgHi,
                            isDense: true,
                            underline: const SizedBox.shrink(),
                            style: TextStyle(fontSize: 11.5, color: p.textPrimary),
                            items: [
                              DropdownMenuItem(value: '', child: Text('Route Default', style: TextStyle(fontSize: 11.5, color: p.textMuted), overflow: TextOverflow.ellipsis)),
                              ...availableNames.map((name) => DropdownMenuItem(value: name, child: Text(name, style: const TextStyle(fontSize: 11.5), overflow: TextOverflow.ellipsis))),
                            ],
                            onChanged: (v) => _dsp.setDeviceBinding(devName, (v == null || v.isEmpty) ? null : v),
                          ),
                        ),
                        if (!isCurrent)
                          IconButton(
                            icon: Icon(Icons.close_rounded, size: 16, color: p.textMuted),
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
                    children: [
                      _iconBadge(Icons.apps_rounded, p.skyAccent, p),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('App-Aware Auto Profiles', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textPrimary)),
                            Text(
                              _dsp.activeAppPackage.isEmpty
                                  ? 'Waiting for media playback…'
                                  : _dsp.activeAppPackage,
                              style: studioMonoStyle(
                                fontSize: 10.2,
                                color: _dsp.activeAppPackage.isEmpty ? p.textMuted : p.emeraldOk,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Switch(value: _dsp.autoSwitchByApp, onChanged: _dsp.setAutoSwitchByApp),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ...commonPlayers.map((item) {
                        final pkg = item.$1;
                        final alreadyListed = allApps.contains(pkg);
                        return ActionChip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: alreadyListed ? p.cyanAccent.withValues(alpha: 0.14) : p.bgCanvas,
                          side: BorderSide(color: alreadyListed ? p.cyanAccent.withValues(alpha: 0.6) : p.borderLine),
                          label: Text(
                            alreadyListed ? '${item.$2} ✓' : '+ ${item.$2}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: alreadyListed ? p.cyanAccent : p.textPrimary,
                            ),
                          ),
                          onPressed: () {
                            final fallbackPreset = presetNames.isNotEmpty ? presetNames.first : null;
                            if (!alreadyListed && fallbackPreset != null) {
                              _dsp.setAppBinding(pkg, _dsp.activePresetName.isNotEmpty ? _dsp.activePresetName : fallbackPreset);
                            }
                          },
                        );
                      }),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: p.bgCanvas,
                        side: BorderSide(color: p.skyAccent.withValues(alpha: 0.45)),
                        label: Text('+ Custom App', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.skyAccent)),
                        onPressed: _openAddAppPackageDialog,
                      ),
                    ],
                  ),
                  if (allApps.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...allApps.map((pkg) {
                      final bound = _dsp.appBindings[pkg];
                      final dropdownVal = (bound != null && presetNames.contains(bound)) ? bound : null;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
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
                                style: studioMonoStyle(fontSize: 10.8, color: p.textPrimary, fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            SizedBox(
                              width: 126,
                              child: DropdownButton<String?>(
                                value: dropdownVal,
                                isExpanded: true,
                                dropdownColor: p.cardBgHi,
                                isDense: true,
                                underline: const SizedBox.shrink(),
                                style: TextStyle(fontSize: 11.5, color: p.textPrimary),
                                items: [
                                  DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text('Follow Route', style: TextStyle(color: p.textMuted, fontSize: 11.5), overflow: TextOverflow.ellipsis),
                                  ),
                                  ...presetNames.map((n) => DropdownMenuItem<String?>(value: n, child: Text(n, overflow: TextOverflow.ellipsis))),
                                ],
                                onChanged: (val) => _dsp.setAppBinding(pkg, val),
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.close_rounded, size: 16, color: p.textMuted),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                              onPressed: () => _dsp.removeKnownAppPackage(pkg),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text('DIAGNOSTICS & CALIBRATION', style: p.sectionLabelStyle),
        ),

        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _iconBadge(Icons.science_rounded, p.indigoAccent, p),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Truthful Audio Diagnostics Lab', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text('Safe -18 dBFS reference playback signals', style: TextStyle(fontSize: 11, color: p.textMuted)),
                      ],
                    ),
                  ),
                  if (_dsp.testSignalActive)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: p.coralPeak,
                        foregroundColor: p.onAccent,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                      ),
                      onPressed: _dsp.stopTestSignal,
                      icon: const Icon(Icons.stop_rounded, size: 15),
                      label: const Text('Stop', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              // Live FFT opt-in tile
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: p.bgCanvas,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _dsp.fftEnabled ? p.cyanAccent : p.borderLine),
                ),
                child: Row(
                  children: [
                    Icon(Icons.equalizer_rounded, size: 18, color: _dsp.fftEnabled ? p.cyanAccent : p.textMuted),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Opt-In Live FFT Spectrum Overlay', style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w700, color: p.textPrimary)),
                          Text(
                            _dsp.fftEnabled
                                ? 'Drawing live 24-bin playback FFT behind EQ curve'
                                : 'Playback Visualizer only (never records mic)',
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
              // Prominent Ear Calibration Wizard CTA (explicit iconColor avoids M3 tonal washout)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: p.indigoAccent.withValues(alpha: p.isDark ? 0.16 : 0.10),
                    foregroundColor: p.indigoAccent,
                    iconColor: p.indigoAccent,
                    side: BorderSide(color: p.indigoAccent.withValues(alpha: 0.45)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onPressed: _openAudiogramWizard,
                  icon: Icon(Icons.hearing_rounded, size: 18, color: p.indigoAccent),
                  label: Text(
                    'Ear Calibration Wizard (L/R)',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.indigoAccent),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: p.bgCanvas,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _dsp.testSignalActive ? p.emeraldOk.withValues(alpha: 0.45) : p.borderLine,
                  ),
                ),
                child: Text(
                  _buildDiagStatusText(),
                  style: _dsp.testSignalActive
                      ? studioMonoStyle(fontSize: 10.8, color: p.emeraldOk, fontWeight: FontWeight.w600)
                      : TextStyle(fontSize: 11, color: p.textMuted),
                ),
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  const signals = [
                    ('pink', 'Pink Noise'),
                    ('sine', 'Sine Tone'),
                    ('sweep', '20Hz-20kHz Sweep'),
                    ('substep', 'Sub-Bass Rattle'),
                    ('polarity', 'Polarity Check'),
                    ('left', 'Left Only'),
                    ('right', 'Right Only'),
                    ('stereo', 'Stereo Check'),
                  ];
                  final pillW = (constraints.maxWidth - 8) / 2;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: signals.map((item) {
                      final active = _dsp.testSignalActive && _dsp.testSignalMode == item.$1;
                      return SizedBox(
                        width: pillW,
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(11),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              _dsp.startTestSignal(item.$1);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                              decoration: BoxDecoration(
                                color: active ? p.cyanAccent : p.bgCanvas,
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(color: active ? p.cyanAccent : p.borderLine),
                              ),
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    item.$2,
                                    style: TextStyle(
                                      fontSize: 11.4,
                                      fontWeight: FontWeight.w700,
                                      color: active ? p.onAccent : p.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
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

        // Clean 2-column Hardware Inspector grid
        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Hardware & Capability Inspector', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textPrimary)),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.refresh_rounded, size: 18, color: p.cyanAccent),
                    tooltip: 'Refresh device DSP capabilities',
                    onPressed: _dsp.refreshStatus,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LayoutBuilder(
                builder: (context, constraints) {
                  final tileW = (constraints.maxWidth - 8) / 2;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _capTile(p, tileW, 'Android API', _dsp.apiLevel > 0 ? 'API ${_dsp.apiLevel}' : 'Host/Test', p.skyAccent),
                      _capTile(p, tileW, 'DynamicsProc', _dsp.hasDynamicsProcessing ? 'Available' : 'Missing', _dsp.hasDynamicsProcessing ? p.emeraldOk : p.coralPeak),
                      _capTile(
                        p,
                        tileW,
                        'Legacy EQ',
                        _dsp.hasEqualizer
                            ? (_dsp.legacyBandCount > 0
                                ? '${_dsp.legacyBandCount}b (${_dsp.legacyMinDb.toStringAsFixed(0)}..+${_dsp.legacyMaxDb.toStringAsFixed(0)})'
                                : (_dsp.hasDynamicsProcessing ? 'Standby (DP)' : 'Standby'))
                            : 'None',
                        _dsp.hasEqualizer ? p.emeraldOk : p.textMuted,
                      ),
                      _capTile(p, tileW, 'LoudnessEnh', _dsp.hasLoudnessEnhancer ? 'Available' : 'Missing', _dsp.hasLoudnessEnhancer ? p.emeraldOk : p.textMuted),
                      _capTile(p, tileW, 'Virtualizer', _dsp.hasVirtualizer ? 'Available' : 'Unavailable', _dsp.hasVirtualizer ? p.emeraldOk : p.textMuted),
                      _capTile(p, tileW, 'Media Volume', '${(_dsp.musicVolumeRatio * 100).round()}%', p.cyanAccent),
                    ],
                  );
                },
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: _dsp.competingEffects.isEmpty ? null : _openCompetingEffectsDialog,
                borderRadius: BorderRadius.circular(10),
                child: _inlineStatusBanner(
                  icon: _dsp.competingEffects.isEmpty ? Icons.check_circle_outline_rounded : Icons.warning_amber_rounded,
                  color: _dsp.competingEffects.isEmpty ? p.emeraldOk : p.amberWarn,
                  text: _dsp.competingEffects.isEmpty
                      ? 'No competing system DSP effects detected'
                      : 'Other effects (${_dsp.competingEffects.length}): ${_dsp.competingEffects.take(2).join(", ")} • Tap to view all',
                  trailing: _dsp.competingEffects.isEmpty
                      ? null
                      : Icon(Icons.chevron_right_rounded, size: 16, color: p.amberWarn),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _styledDropdownRow({
    required StudioPalette p,
    required IconData leading,
    required String label,
    String? badge,
    required String value,
    required Color accent,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Row(
      children: [
        Icon(leading, size: 16, color: accent),
        const SizedBox(width: 8),
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.textPrimary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: p.emeraldOk.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(badge, style: studioMonoStyle(fontSize: 8.5, color: p.emeraldOk)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 6),
        Container(
          width: 148,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
          decoration: BoxDecoration(
            color: p.bgCanvas,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.borderLine),
          ),
          child: DropdownButton<String>(
            value: value,
            isExpanded: true,
            isDense: true,
            dropdownColor: p.cardBgHi,
            underline: const SizedBox.shrink(),
            style: TextStyle(fontSize: 12, color: accent, fontWeight: FontWeight.w600),
            items: items,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _capTile(StudioPalette p, double width, String label, String value, Color accent) {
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
          Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: p.textMuted)),
          const SizedBox(height: 2),
          Row(
            children: [
              Container(width: 6, height: 6, decoration: BoxDecoration(color: accent, shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  value,
                  style: studioMonoStyle(fontSize: 11, color: p.textPrimary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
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

  // ─── TAB 5: PRESETS, OFFLINE AUTOEQ FINDER & BACKUP ────────────────────────

  Widget _buildPresetsTab() {
    final p = _p;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        // Hero AutoEQ & Profile Tools Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: p.cardDecoration(elevated: true, borderColor: p.cyanAccent.withValues(alpha: 0.35)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _iconBadge(Icons.headphones_rounded, p.cyanAccent, p),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('AutoEQ Headphone Profiles', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textPrimary)),
                        Text('${kOfflineAutoEqCatalog.length} offline Harman headphone & IEM targets', style: TextStyle(fontSize: 11, color: p.textMuted)),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _openAutoEqFinderSheet,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.cyanAccent,
                      foregroundColor: p.onAccent,
                      iconColor: p.onAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      minimumSize: Size.zero,
                    ),
                    icon: Icon(Icons.search_rounded, size: 15, color: p.onAccent),
                    label: Text(
                      'Headphone DB',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: p.onAccent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _actionPillButton(p, Icons.file_download_outlined, 'Import', p.cyanAccent, _openImportSheet),
                  _actionPillButton(p, Icons.content_copy_rounded, 'Copy APO', p.skyAccent, () async {
                    await Clipboard.setData(ClipboardData(text: _dsp.exportEqualizerAPO()));
                    _showSnack('Copied EqualizerAPO .txt to clipboard');
                  }),
                  _actionPillButton(p, Icons.description_outlined, 'Export .txt', p.cyanAccent, () async {
                    final saved = await _dsp.exportTextFileToDevice(
                      'soundforge_autoeq.txt',
                      _dsp.exportEqualizerAPO(),
                    );
                    if (saved) _showSnack('Exported AutoEQ .txt file');
                  }),
                  _actionPillButton(p, Icons.data_object_rounded, 'Export .json', p.indigoAccent, () async {
                    final saved = await _dsp.exportTextFileToDevice(
                      'soundforge_profile.json',
                      const JsonEncoder.withIndent('  ').convert(_dsp.exportConfigMap()),
                    );
                    if (saved) _showSnack('Exported SoundForge JSON profile');
                  }),
                  _actionPillButton(p, Icons.share_outlined, 'Share APO', p.emeraldOk, () async {
                    await _dsp.shareText(
                      'SoundForge EQ — ${_dsp.activePresetName}',
                      _dsp.exportEqualizerAPO(),
                    );
                  }),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _exportFullStudioBackup,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        minimumSize: Size.zero,
                      ),
                      icon: Icon(Icons.backup_rounded, size: 15, color: p.cyanAccent),
                      label: const Text('Backup Studio', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _openFullBackupRestoreDialog,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        minimumSize: Size.zero,
                      ),
                      icon: Icon(Icons.restore_rounded, size: 15, color: p.amberWarn),
                      label: const Text('Restore', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
              if (_dsp.postEqBands.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: p.bgCanvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _dsp.postEqEnabled ? p.emeraldOk.withValues(alpha: 0.55) : p.borderLine),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.layers_rounded, size: 16, color: _dsp.postEqEnabled ? p.emeraldOk : p.textMuted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'PostEQ: ${_dsp.postEqName.isNotEmpty ? _dsp.postEqName : "Headphone Correction"} (${_dsp.postEqBands.length}b)',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Switch(value: _dsp.postEqEnabled, onChanged: _dsp.setPostEqEnabled),
                      IconButton(
                        tooltip: 'Clear PostEQ Layer',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.delete_outline_rounded, size: 18, color: p.coralPeak),
                        onPressed: _dsp.clearPostEqLayer,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text('BUILT-IN STUDIO PRESETS', style: p.sectionLabelStyle),
        ),
        _studioCard(
          child: Wrap(
            spacing: 7,
            runSpacing: 7,
            children: DspController.builtInPresets.map((pr) {
              final isActive = _dsp.activePresetName == pr.name;
              return InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _dsp.applyPreset(pr);
                  _showSnack('Applied "${pr.name}"');
                },
                borderRadius: BorderRadius.circular(11),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  decoration: BoxDecoration(
                    color: isActive ? p.cyanAccent.withValues(alpha: 0.16) : p.bgCanvas,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: isActive ? p.cyanAccent : p.borderLine,
                      width: isActive ? 1.4 : 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isActive) ...[
                        Icon(Icons.check_circle_rounded, size: 13, color: p.cyanAccent),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        pr.name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                          color: isActive ? p.cyanAccent : p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),

        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text('MY SAVED PRESETS', style: p.sectionLabelStyle),
        ),
        _studioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _presetTitleCtrl,
                      decoration: const InputDecoration(hintText: 'Save current tuning as…'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: p.cyanAccent,
                      foregroundColor: p.onAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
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
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.bgCanvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.borderLine),
                  ),
                  child: Text(
                    'No custom presets saved yet. Dial in your EQ and tap Save above.',
                    style: TextStyle(fontSize: 12, color: p.textMuted),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                ..._dsp.savedPresets.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final preset = entry.value;
                  final isActive = _dsp.activePresetName == preset.name;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 7),
                    padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                    decoration: BoxDecoration(
                      color: isActive ? p.cyanAccent.withValues(alpha: 0.08) : p.bgCanvas,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isActive ? p.cyanAccent.withValues(alpha: 0.5) : p.borderLine),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isActive ? Icons.bookmark_added_rounded : Icons.bookmark_outline_rounded,
                          size: 18,
                          color: isActive ? p.cyanAccent : p.textMuted,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            preset.name,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                              color: p.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            backgroundColor: p.cyanAccent.withValues(alpha: 0.14),
                            foregroundColor: p.cyanAccent,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () {
                            _dsp.applyPreset(preset);
                            _showSnack('Loaded "${preset.name}"');
                          },
                          child: const Text('Apply', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'More options',
                          icon: Icon(Icons.more_vert_rounded, size: 19, color: p.textMuted),
                          onSelected: (action) async {
                            if (action == 'rename') {
                              await _openRenamePresetDialog(idx, preset.name);
                            } else if (action == 'duplicate') {
                              await _dsp.duplicatePreset(idx);
                              _showSnack('Duplicated "${preset.name}"');
                            } else if (action == 'delete') {
                              final ok = await _confirmAction(
                                title: 'Delete "${preset.name}"?',
                                message: 'This removes the saved preset from device storage.',
                                confirmLabel: 'Delete',
                                destructive: true,
                              );
                              if (ok) await _dsp.deletePreset(idx);
                            }
                          },
                          itemBuilder: (ctx) => [
                            PopupMenuItem(
                              value: 'rename',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 17, color: p.skyAccent),
                                  const SizedBox(width: 8),
                                  const Text('Rename'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'duplicate',
                              child: Row(
                                children: [
                                  Icon(Icons.copy_rounded, size: 17, color: p.textMuted),
                                  const SizedBox(width: 8),
                                  const Text('Duplicate'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline_rounded, size: 17, color: p.coralPeak),
                                  const SizedBox(width: 8),
                                  Text('Delete', style: TextStyle(color: p.coralPeak)),
                                ],
                              ),
                            ),
                          ],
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
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Reset Full Studio', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.textPrimary)),
                    Text('Return all consoles, Bass Tuner & Boost to neutral', style: TextStyle(fontSize: 11, color: p.textMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () async {
                  if (_dsp.hasNonNeutralSettings) {
                    final ok = await _confirmAction(
                      title: 'Reset All Settings?',
                      message:
                          'All EQ consoles, Bass Tuner, Preamp, Volume Boost, Compressor, and Limiter tweaks will return to neutral.',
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
                  side: BorderSide(color: p.coralPeak.withValues(alpha: 0.45)),
                ),
                child: const Text('Reset All', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        _studioCard(
          child: Row(
            children: [
              Icon(Icons.verified_user_outlined, size: 19, color: p.cyanAccent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SoundForge EQ • © 2026 Tausifonly001',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.textPrimary),
                    ),
                    Text(
                      'All Rights Reserved • Proprietary Software',
                      style: TextStyle(fontSize: 10.8, color: p.textMuted),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: _openSupportDeveloperScreen,
                child: Text('Support', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: p.skyAccent)),
              ),
              TextButton(
                onPressed: _openAboutCopyrightDialog,
                child: Text('License', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: p.cyanAccent)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actionPillButton(
    StudioPalette p,
    IconData icon,
    String label,
    Color accent,
    VoidCallback onTap,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: p.bgCanvas,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.borderLine),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: accent),
              const SizedBox(width: 5),
              Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.textPrimary)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconBadge(IconData icon, Color accent, StudioPalette p) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: p.isDark ? 0.14 : 0.11),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Icon(icon, size: 19, color: accent),
    );
  }

  void _openCompetingEffectsDialog() {
    final p = _p;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.cardBg,
        title: Text(
          'System Audio Effects (${_dsp.competingEffects.length})',
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.textPrimary),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'These effects were reported by Android AudioEffect.queryEffects(). If Dolby/Spatial audio competes with SoundForge, disable it in System Audio Settings.',
                  style: TextStyle(fontSize: 11.5, height: 1.4, color: p.textMuted),
                ),
                const SizedBox(height: 10),
                ..._dsp.competingEffects.map(
                  (name) => Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: p.bgCanvas,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.borderLine),
                    ),
                    child: Text(name, style: studioMonoStyle(fontSize: 11, color: p.textPrimary, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _dsp.openSystemEqSettings();
            },
            child: const Text('System EQ'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p.cyanAccent, foregroundColor: p.onAccent),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  void _openGamingModeScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GamingModeScreen(dsp: _dsp),
      ),
    );
  }

  void _openSupportDeveloperScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SupportDeveloperScreen(palette: _p),
      ),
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
            style: FilledButton.styleFrom(backgroundColor: p.cyanAccent, foregroundColor: p.onAccent),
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
      builder: (ctx) => _AutoEqFinderSheet(
        palette: _p,
        dsp: _dsp,
        onApplied: (name) => _showSnack('Applied AutoEQ for $name'),
      ),
    );
  }

  Future<void> _openRenamePresetDialog(int index, String currentName) async {
    final renamed = await showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        title: 'Rename Preset',
        initialText: currentName,
        confirmLabel: 'Save',
      ),
    );
    if (renamed != null && renamed.isNotEmpty) {
      await _dsp.renamePreset(index, renamed);
      _showSnack('Renamed preset to "$renamed"');
    }
  }

  void _openImportSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TextImportSheet(
        title: 'Import AutoEQ / JSON',
        hintText: 'Preamp: -5.2 dB\nFilter 1: ON LSC Fc 105 Hz Gain 5.0 dB Q 0.70',
        buttonLabel: 'Apply Profile',
        onPickFile: _dsp.pickTextFileFromDevice,
        onSubmit: (raw) async {
          try {
            await _dsp.importTextProfile(raw);
            _showSnack('Imported ${_dsp.parametricBands.length} parametric filters!');
            return true;
          } catch (e) {
            _showSnack('$e');
            return false;
          }
        },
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
    final pkg = await showDialog<String>(
      context: context,
      builder: (_) => const _TextPromptDialog(
        title: 'Add Media App Package',
        hintText: 'e.g. com.spotify.music',
        confirmLabel: 'Add',
        monospace: true,
      ),
    );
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
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TextImportSheet(
        title: 'Restore Full Studio Backup',
        hintText: 'Paste .soundforge.json backup contents…',
        buttonLabel: 'Restore Studio Backup',
        onPickFile: _dsp.pickTextFileFromDevice,
        onSubmit: (raw) async {
          try {
            await _dsp.importFullStudioBackup(raw);
            _showSnack('Restored studio backup (${_dsp.savedPresets.length} presets)!');
            return true;
          } catch (e) {
            _showSnack('$e');
            return false;
          }
        },
      ),
    );
  }

  Widget _studioCard({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(14),
    bool elevated = false,
    Color? borderColor,
  }) {
    return Container(
      padding: padding,
      decoration: _p.cardDecoration(elevated: elevated, borderColor: borderColor),
      child: child,
    );
  }
}

// ─── UNIFIED REUSABLE PILL SEGMENTED BAR ─────────────────────────────────────

class _PillItem<T> {
  final T value;
  final String label;
  final String? subtitle;
  final Color accent;
  final bool hasBadgeDot;

  const _PillItem({
    required this.value,
    required this.label,
    this.subtitle,
    required this.accent,
    this.hasBadgeDot = false,
  });
}

class _StudioPillBar<T> extends StatelessWidget {
  final StudioPalette palette;
  final T value;
  final List<_PillItem<T>> items;
  final ValueChanged<T>? onChanged;
  final bool compact;

  const _StudioPillBar({
    required this.palette,
    required this.value,
    required this.items,
    required this.onChanged,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: enabled ? 1.0 : 0.52,
      child: Container(
        padding: EdgeInsets.all(compact ? 3 : 4),
        decoration: BoxDecoration(
          color: palette.bgCanvas,
          borderRadius: BorderRadius.circular(compact ? 11 : 15),
          border: Border.all(color: palette.borderLine),
        ),
        child: Row(
          children: items.map((item) {
            final active = item.value == value;
            return Expanded(
              child: Semantics(
                button: true,
                selected: active,
                enabled: enabled,
                label: item.subtitle != null ? '${item.label}, ${item.subtitle}' : item.label,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(compact ? 8 : 11),
                    onTap: enabled ? () => onChanged!(item.value) : null,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 170),
                      curve: Curves.easeOutCubic,
                      padding: EdgeInsets.symmetric(
                        vertical: compact ? 6 : (item.subtitle != null ? 8 : 9),
                        horizontal: 4,
                      ),
                      decoration: BoxDecoration(
                        color: active ? item.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(compact ? 8 : 11),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  item.label,
                                  style: TextStyle(
                                    fontSize: compact ? 11 : 12.2,
                                    fontWeight: FontWeight.w800,
                                    color: active ? palette.onAccent : palette.textPrimary,
                                  ),
                                ),
                                if (item.hasBadgeDot) ...[
                                  const SizedBox(width: 5),
                                  Container(
                                    width: 5.5,
                                    height: 5.5,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: active ? palette.onAccent : item.accent,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (item.subtitle != null) ...[
                            const SizedBox(height: 1),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                item.subtitle!,
                                style: studioMonoStyle(
                                  fontSize: 9.0,
                                  fontWeight: FontWeight.w600,
                                  color: active
                                      ? palette.onAccent.withValues(alpha: 0.85)
                                      : palette.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

// ─── LIFECYCLE-SAFE DIALOGS & SHEETS ─────────────────────────────────────────

class _TextPromptDialog extends StatefulWidget {
  final String title;
  final String initialText;
  final String? hintText;
  final String confirmLabel;
  final bool monospace;

  const _TextPromptDialog({
    required this.title,
    this.initialText = '',
    this.hintText,
    required this.confirmLabel,
    this.monospace = false,
  });

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = StudioPalette.of(context);
    return AlertDialog(
      backgroundColor: p.cardBg,
      title: Text(widget.title, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.textPrimary)),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        style: widget.monospace
            ? studioMonoStyle(fontSize: 12.5, color: p.textPrimary, fontWeight: FontWeight.w600)
            : TextStyle(fontSize: 13.5, color: p.textPrimary),
        decoration: InputDecoration(hintText: widget.hintText),
        onSubmitted: (_) => Navigator.pop(context, _ctrl.text.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: p.cyanAccent, foregroundColor: p.onAccent),
          onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          child: Text(widget.confirmLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}

class _TextImportSheet extends StatefulWidget {
  final String title;
  final String hintText;
  final String buttonLabel;
  final Future<String?> Function() onPickFile;
  final Future<bool> Function(String raw) onSubmit;

  const _TextImportSheet({
    required this.title,
    required this.hintText,
    required this.buttonLabel,
    required this.onPickFile,
    required this.onSubmit,
  });

  @override
  State<_TextImportSheet> createState() => _TextImportSheetState();
}

class _TextImportSheetState extends State<_TextImportSheet> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = StudioPalette.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(context).viewInsets.bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(widget.title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textPrimary)),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final fileText = await widget.onPickFile();
                    if (fileText != null && mounted) _ctrl.text = fileText;
                  },
                  icon: Icon(Icons.folder_open_rounded, size: 17, color: p.cyanAccent),
                  label: Text('Pick File', style: TextStyle(color: p.cyanAccent, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _ctrl,
              maxLines: 7,
              style: studioMonoStyle(fontSize: 12, color: p.textPrimary, fontWeight: FontWeight.w400),
              decoration: InputDecoration(hintText: widget.hintText),
            ),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: p.cyanAccent,
                foregroundColor: p.onAccent,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () async {
                final ok = await widget.onSubmit(_ctrl.text);
                if (ok && context.mounted) Navigator.pop(context);
              },
              child: Text(widget.buttonLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── AUDIOGRAM WIZARD, LOGO & AUTOEQ SHEET ───────────────────────────────────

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
  late final List<double> _leftThresholdsDb =
      List<double>.filled(DspController.calibrationFreqsHz.length, -28.0);
  late final List<double> _rightThresholdsDb =
      List<double>.filled(DspController.calibrationFreqsHz.length, -28.0);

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
    final sum =
        _leftThresholdsDb.fold(0.0, (a, b) => a + b) + _rightThresholdsDb.fold(0.0, (a, b) => a + b);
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
        borderRadius: BorderRadius.circular(20),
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
                      style: studioMonoStyle(fontSize: 11, color: p.cyanAccent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Progress indicator bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (_stepIndex + 1) / _totalSteps,
                  minHeight: 4,
                  backgroundColor: p.sliderTrackBg,
                  color: earColor,
                ),
              ),
              const SizedBox(height: 8),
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
                                Text('${_currentLevelDb.toStringAsFixed(0)} dBFS', style: studioMonoStyle(fontSize: 14, color: p.emeraldOk)),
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
                                    backgroundColor: _tonePlaying
                                        ? p.coralPeak.withValues(alpha: 0.2)
                                        : p.cyanAccent.withValues(alpha: 0.18),
                                    foregroundColor: _tonePlaying ? p.coralPeak : p.cyanAccent,
                                  ),
                                  onPressed: _tonePlaying ? _stopTone : _playCurrentTone,
                                  icon: Icon(_tonePlaying ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 18),
                                  label: Text(
                                    _tonePlaying ? 'Stop Tone' : 'Play Pure Tone',
                                    style: const TextStyle(fontWeight: FontWeight.w800),
                                  ),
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
                          final label =
                              '${idx < _freqCount ? "L" : "R"} ${f >= 1000 ? "${(f / 1000).toStringAsFixed(f % 1000 == 0 ? 0 : 1)}k" : "${f.round()}"}';
                          final selected = idx == _stepIndex;
                          return ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                            label: Text(
                              label,
                              style: studioMonoStyle(
                                fontSize: 10.5,
                                color: selected ? p.onAccent : p.textPrimary,
                              ),
                            ),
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
                          style: FilledButton.styleFrom(backgroundColor: p.cyanAccent, foregroundColor: p.onAccent),
                          onPressed: () {
                            setState(() => _stepIndex++);
                            if (_tonePlaying) _playCurrentTone();
                          },
                          child: const Text('Next Tone'),
                        )
                      else
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: p.emeraldOk, foregroundColor: p.onAccent),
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
      ..strokeWidth = 2.6;

    const baseHeights = [0.26, 0.52, 0.72, 0.44, 0.60];
    final startX = cx - 8.4;
    for (int i = 0; i < baseHeights.length; i++) {
      final mod = isLive ? (0.85 + 0.25 * math.sin(pulsePhase * math.pi + i * 0.9)) : 1.0;
      final x = startX + i * 4.2;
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
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.74,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(context).viewInsets.bottom + 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Offline AutoEQ Headphone Finder', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textPrimary)),
              const SizedBox(height: 3),
              Text(
                'Search ${kOfflineAutoEqCatalog.length} bundled Harman/neutral headphone & IEM profiles (100% offline)',
                style: TextStyle(fontSize: 11, color: p.textMuted),
              ),
              const SizedBox(height: 10),
              _StudioPillBar<bool>(
                palette: p,
                compact: true,
                value: _applyToPostEq,
                onChanged: (v) => setState(() => _applyToPostEq = v),
                items: [
                  _PillItem(value: true, label: 'PostEQ Correction Stack', accent: p.emeraldOk),
                  _PillItem(value: false, label: 'Main EQ Console', accent: p.cyanAccent),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _queryCtrl,
                decoration: const InputDecoration(
                  hintText: 'Search Sony, Galaxy Buds, Moondrop, HD 600…',
                  prefixIcon: Icon(Icons.search_rounded),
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
                              '${item.category} • ${item.target.replaceAll('Over-Ear ', '').replaceAll('In-Ear ', '')} • ${item.preampDb.toStringAsFixed(1)} dB • ${item.bands.length}b',
                              style: TextStyle(fontSize: 11, color: p.textMuted),
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: _applyToPostEq ? p.emeraldOk : p.cyanAccent,
                                foregroundColor: p.onAccent,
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
      ),
    );
  }
}
