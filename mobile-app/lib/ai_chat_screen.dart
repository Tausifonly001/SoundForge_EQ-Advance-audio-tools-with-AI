// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'ai_sound_tuner.dart';
import 'dsp_engine.dart';
import 'studio_theme.dart';

class AiChatScreen extends StatefulWidget {
  final DspController dsp;

  const AiChatScreen({super.key, required this.dsp});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _promptCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  late final TextEditingController _baseUrlCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _apiKeyCtrl;
  late String _providerId;
  late bool _autoSelectModel;
  bool _showSetup = false;
  bool _showAdvanced = false;
  bool _obscureKey = true;
  int _lastMsgCount = 0;

  DspController get _dsp => widget.dsp;

  @override
  void initState() {
    super.initState();
    final cfg = _dsp.aiConfig;
    _providerId = cfg.providerId;
    _autoSelectModel = cfg.autoSelectModel;
    _baseUrlCtrl = TextEditingController(text: cfg.baseUrl);
    _modelCtrl = TextEditingController(text: cfg.model);
    _apiKeyCtrl = TextEditingController(text: cfg.apiKey);
    _showSetup = !cfg.isReady;
    _showAdvanced = cfg.providerId == 'custom' || !cfg.autoSelectModel;
    _lastMsgCount = _dsp.aiMessages.length;
    _dsp.addListener(_onDspChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom(jump: true));
  }

  void _onDspChanged() {
    if (!mounted) return;
    final count = _dsp.aiMessages.length;
    setState(() {});
    if (count != _lastMsgCount || _dsp.aiBusy) {
      _lastMsgCount = count;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }
  }

  void _scrollToBottom({bool jump = false}) {
    if (!_scrollCtrl.hasClients) return;
    final max = _scrollCtrl.position.maxScrollExtent;
    if (jump) {
      _scrollCtrl.jumpTo(max);
    } else {
      _scrollCtrl.animateTo(
        max,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _dsp.removeListener(_onDspChanged);
    _promptCtrl.dispose();
    _scrollCtrl.dispose();
    _baseUrlCtrl.dispose();
    _modelCtrl.dispose();
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  AiProviderConfig _draftConfig() => AiProviderConfig(
        providerId: _providerId,
        baseUrl: _baseUrlCtrl.text.trim(),
        model: _modelCtrl.text.trim(),
        apiKey: _apiKeyCtrl.text.trim(),
        autoSelectModel: _autoSelectModel,
      );

  Future<void> _saveSetup({bool collapseAfter = false}) async {
    final draft = _draftConfig();
    if (draft.baseUrl.isEmpty || normalizeChatCompletionsUrl(draft.baseUrl) == null) {
      _dsp.aiError = 'Enter a valid HTTPS OpenAI-compatible Base URL';
      setState(() {});
      return;
    }
    await _dsp.saveAiConfig(draft);
    if (mounted && collapseAfter && draft.isReady) {
      setState(() => _showSetup = false);
    }
  }

  Future<void> _sendMessage([String? presetText]) async {
    final raw = (presetText ?? _promptCtrl.text).trim();
    if (raw.isEmpty || _dsp.aiBusy) return;
    final draft = _draftConfig();
    if (draft != _dsp.aiConfig) {
      await _dsp.saveAiConfig(draft);
    }
    _promptCtrl.clear();
    try {
      await _dsp.sendAiChatMessage(raw, overrideConfig: draft);
    } catch (_) {
      // Failure message renders inline cleanly via _dsp.aiError
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = StudioPalette.forMode(_dsp.themeMode);
    final preset = findAiProviderPreset(_providerId);
    final msgs = _dsp.aiMessages;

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
        key: _scaffoldKey,
        backgroundColor: p.bgCanvas,
        drawer: _buildHistoryDrawer(p),
        appBar: AppBar(
          backgroundColor: p.cardBg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: p.borderLine),
          ),
          leading: IconButton(
            tooltip: 'Back to Studio',
            icon: Icon(Icons.arrow_back_rounded, color: p.textPrimary),
            onPressed: () => Navigator.of(context).pop(),
          ),
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome_rounded, size: 15, color: p.cyanAccent),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      'AI Engineer',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textPrimary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              Text(
                '${preset.label} • ${_autoSelectModel ? (_dsp.aiLastUsedModel.isNotEmpty ? _dsp.aiLastUsedModel.split('/').last : "Auto") : (_modelCtrl.text.trim().isEmpty ? "No Model" : _modelCtrl.text.trim())}',
                style: studioMonoStyle(fontSize: 10, color: p.textMuted),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Chat History',
              constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
              padding: EdgeInsets.zero,
              icon: Icon(Icons.history_rounded, size: 21, color: p.skyAccent),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            IconButton(
              tooltip: 'New Chat',
              constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
              padding: EdgeInsets.zero,
              icon: Icon(Icons.add_comment_outlined, size: 20, color: p.cyanAccent),
              onPressed: () => _dsp.createNewAiChat(),
            ),
            IconButton(
              tooltip: 'Undo Last Tuning',
              constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.undo_rounded,
                size: 20,
                color: _dsp.canUndo ? p.emeraldOk : p.textMuted.withValues(alpha: 0.35),
              ),
              onPressed: _dsp.canUndo && !_dsp.aiBusy ? () => _dsp.undo() : null,
            ),
            IconButton(
              tooltip: 'API Key Setup',
              constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
              padding: EdgeInsets.zero,
              icon: Icon(
                _draftConfig().isReady ? Icons.vpn_key_rounded : Icons.vpn_key_off_rounded,
                size: 20,
                color: _draftConfig().isReady ? p.emeraldOk : p.amberWarn,
              ),
              onPressed: () => setState(() => _showSetup = !_showSetup),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (_showSetup) _buildSetupPanel(p, preset),
              if (_dsp.aiMigrationNotice != null)
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.cyanAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.cyanAccent.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded, size: 16, color: p.cyanAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _dsp.aiMigrationNotice!,
                          style: TextStyle(fontSize: 11.5, color: p.textPrimary, fontWeight: FontWeight.w600),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        icon: Icon(Icons.close_rounded, size: 16, color: p.textMuted),
                        onPressed: () => _dsp.dismissAiMigrationNotice(),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: msgs.isEmpty && !_dsp.aiBusy
                    ? _buildEmptyChatWelcome(p)
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                        itemCount: msgs.length + (_dsp.aiBusy ? 1 : 0),
                        itemBuilder: (context, idx) {
                          if (idx >= msgs.length) {
                            return _buildThinkingBubble(p);
                          }
                          return _buildMessageBubble(p, msgs[idx]);
                        },
                      ),
              ),
              if (_dsp.aiError != null)
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.coralPeak.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.coralPeak.withValues(alpha: 0.55)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _dsp.aiError!,
                          style: TextStyle(fontSize: 11.5, color: p.coralPeak, fontWeight: FontWeight.w600),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        icon: Icon(Icons.close_rounded, size: 16, color: p.coralPeak),
                        onPressed: () {
                          _dsp.aiError = null;
                          setState(() {});
                        },
                      ),
                    ],
                  ),
                ),
              _buildComposerBar(p),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildHistoryDrawer(StudioPalette p) {
    final sessions = _dsp.aiSessions;
    return Drawer(
      backgroundColor: p.cardBg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Row(
                children: [
                  Icon(Icons.history_rounded, size: 19, color: p.cyanAccent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chat History (${sessions.length})',
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.textPrimary),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: p.cyanAccent.withValues(alpha: 0.18),
                      foregroundColor: p.cyanAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      _dsp.createNewAiChat();
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('New Chat', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: p.borderLine),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 6),
                itemCount: sessions.length,
                itemBuilder: (ctx, i) {
                  final s = sessions[i];
                  final selected = s.id == _dsp.activeAiChatId;
                  return ListTile(
                    selected: selected,
                    selectedTileColor: p.cyanAccent.withValues(alpha: 0.12),
                    leading: Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 18,
                      color: selected ? p.cyanAccent : p.textMuted,
                    ),
                    title: Text(
                      s.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      '${s.messages.length} msgs',
                      style: studioMonoStyle(fontSize: 10.5, color: p.textMuted),
                    ),
                    trailing: IconButton(
                      tooltip: 'Delete Chat',
                      icon: Icon(Icons.delete_outline_rounded, size: 18, color: p.textMuted),
                      onPressed: () => _dsp.deleteAiChatSession(s.id),
                    ),
                    onTap: () {
                      _dsp.selectAiChatSession(s.id);
                      Navigator.of(context).pop();
                    },
                  );
                },
              ),
            ),
            Divider(height: 1, color: p.borderLine),
            Padding(
              padding: const EdgeInsets.all(10),
              child: TextButton.icon(
                onPressed: () {
                  _dsp.clearAllAiChats();
                  Navigator.of(context).pop();
                },
                icon: Icon(Icons.delete_sweep_rounded, size: 17, color: p.coralPeak),
                label: Text('Clear All Chat History', style: TextStyle(color: p.coralPeak, fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSetupPanel(StudioPalette p, AiProviderPreset preset) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.all(14),
      decoration: p.cardDecoration(elevated: true, radius: 18),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.48),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '1. Provider Chunein  •  2. API Key Dalein',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textPrimary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    icon: Icon(Icons.expand_less_rounded, color: p.textMuted),
                    onPressed: () => setState(() => _showSetup = false),
                  ),
                ],
              ),
              Text(preset.hint, style: TextStyle(fontSize: 11, color: p.textMuted)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: kAiProviders.map((prov) {
                  final selected = _providerId == prov.id;
                  return ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      prov.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: selected ? (p.isDark ? p.bgCanvas : Colors.white) : p.textPrimary,
                      ),
                    ),
                    selected: selected,
                    selectedColor: p.cyanAccent,
                    backgroundColor: p.bgCanvas,
                    side: BorderSide(color: p.borderLine),
                    onSelected: (_) {
                      if (_providerId != prov.id) {
                        _dsp.aiAvailableModels = const [];
                        _dsp.aiError = null;
                      }
                      setState(() {
                        _providerId = prov.id;
                        _autoSelectModel = prov.id != 'custom';
                        _showAdvanced = prov.id == 'custom';
                        if (prov.baseUrl.isNotEmpty) _baseUrlCtrl.text = prov.baseUrl;
                        if (prov.defaultModel.isNotEmpty) _modelCtrl.text = prov.defaultModel;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _apiKeyCtrl,
                obscureText: _obscureKey,
                style: studioMonoStyle(fontSize: 12, color: p.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Your API Key (Encrypted on Phone)',
                  hintText: 'Paste key (gsk_..., sk-..., AIza...)',
                  isDense: true,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_obscureKey ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 18),
                    onPressed: () => setState(() => _obscureKey = !_obscureKey),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.verified_rounded, size: 14, color: p.emeraldOk),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _autoSelectModel
                          ? 'Auto-Model ON — working model khud adjust hoga'
                          : 'Manual model override active',
                      style: TextStyle(fontSize: 11, color: p.textMuted),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => setState(() => _showAdvanced = !_showAdvanced),
                    child: Text(
                      _showAdvanced ? 'Hide Advanced' : 'Advanced',
                      style: TextStyle(fontSize: 11, color: p.skyAccent),
                    ),
                  ),
                ],
              ),
              if (_showAdvanced) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Auto-Select Best Model', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.textPrimary)),
                    Switch(value: _autoSelectModel, onChanged: (v) => setState(() => _autoSelectModel = v)),
                  ],
                ),
                TextField(
                  controller: _baseUrlCtrl,
                  style: studioMonoStyle(fontSize: 11.5, color: p.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'OpenAI-Compatible Base URL',
                    hintText: 'https://openrouter.ai/api/v1',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                if (!_autoSelectModel || _providerId == 'custom') ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _modelCtrl,
                          style: studioMonoStyle(fontSize: 11.5, color: p.textPrimary),
                          decoration: const InputDecoration(
                            labelText: 'Model ID (blank = auto)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _dsp.aiFetchingModels
                            ? null
                            : () async {
                                try {
                                  await _dsp.fetchAiModels(_draftConfig());
                                } catch (_) {}
                              },
                        child: Text(_dsp.aiFetchingModels ? 'Loading...' : 'Fetch Models', style: const TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                  if (preset.suggestedModels.isNotEmpty || _dsp.aiAvailableModels.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <String>{
                        ...preset.suggestedModels,
                        ..._dsp.aiAvailableModels,
                      }
                          .take(18)
                          .map((m) => ActionChip(
                                backgroundColor: p.bgCanvas,
                                side: BorderSide(color: _modelCtrl.text.trim() == m ? p.cyanAccent : p.borderLine),
                                label: Text(
                                  m,
                                  style: studioMonoStyle(
                                    fontSize: 10,
                                    color: _modelCtrl.text.trim() == m ? p.cyanAccent : p.textMuted,
                                  ),
                                ),
                                onPressed: () => setState(() {
                                  _modelCtrl.text = m;
                                  _autoSelectModel = false;
                                }),
                              ))
                          .toList(),
                    ),
                  ],
                ],
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () async {
                      _apiKeyCtrl.clear();
                      await _dsp.clearAiApiKey();
                    },
                    child: Text('Clear Key', style: TextStyle(color: p.coralPeak, fontSize: 12)),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: p.cyanAccent,
                      foregroundColor: p.isDark ? p.bgCanvas : Colors.white,
                    ),
                    onPressed: () => _saveSetup(collapseAfter: true),
                    icon: const Icon(Icons.lock_rounded, size: 15),
                    label: const Text('Save Key', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyChatWelcome(StudioPalette p) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: p.cardDecoration(elevated: true, borderColor: p.cyanAccent.withValues(alpha: 0.3), radius: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: p.cyanAccent.withValues(alpha: p.isDark ? 0.14 : 0.11),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: p.cyanAccent.withValues(alpha: 0.3)),
                    ),
                    child: Icon(Icons.auto_awesome_rounded, size: 19, color: p.cyanAccent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'SoundForge AI Acoustic Engineer',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Yeh poori conversation yaad rakhta hai aur app ke sare settings access kar sakta hai: 7/10/12/31-band EQ, Bass Tuner, 3-Band MBC & Gate, Virtualizer, Equal-Loudness, Headphone AutoEQ Stack, Themes aur Presets.',
                style: TextStyle(fontSize: 12.2, height: 1.44, color: p.textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text('QUICK PROMPTS', style: p.sectionLabelStyle),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in const [
              ('Heavy Bass + Clear Vocals', 'Heavy deep bass chahiye par vocals ekdum clear rahe aur distortion na ho'),
              ('12-Band BGMI Footsteps', 'Console ko 12-Band par karke BGMI footsteps crisp karo aur heavy mud bass kam karo'),
              ('Explain Current Settings', 'Mere app me abhi kya audio settings aur EQ chal rahi hain explain karo bina kuch change kiye'),
              ('AMOLED + Night Warm', 'App ko AMOLED theme par kar do aur raat ke liye warm low-volume contour tune lagao'),
              ('Party Speaker + Save', 'Speaker par full punchy loud volume set karo bina distortion ke aur Party Mix naam se save karo'),
              ('Podcast Crisp + Noise Gate', 'Voice aur podcast clear karo aur background hiss hatane ke liye noise gate set karo'),
            ])
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _promptCtrl.text = item.$2),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: p.cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.borderLine),
                  ),
                  child: Text(
                    item.$1,
                    style: TextStyle(fontSize: 11.8, fontWeight: FontWeight.w600, color: p.textPrimary),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildMessageBubble(StudioPalette p, AiChatMessage msg) {
    final isUser = msg.isUser;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.88),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isUser ? p.cyanAccent.withValues(alpha: 0.15) : p.cardBgHi,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          border: Border.all(color: isUser ? p.cyanAccent.withValues(alpha: 0.55) : p.borderLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isUser ? Icons.person_rounded : Icons.auto_awesome_rounded,
                  size: 13,
                  color: isUser ? p.cyanAccent : p.skyAccent,
                ),
                const SizedBox(width: 5),
                Text(
                  isUser ? 'You' : 'SoundForge AI',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: isUser ? p.cyanAccent : p.skyAccent,
                  ),
                ),
                if (!isUser && msg.usedModel.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      msg.usedModel,
                      style: studioMonoStyle(fontSize: 9.5, color: p.textMuted),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            _buildRichMessageText(msg.text, p),
            if (!isUser && (msg.appliedPresetName != null || msg.appliedChanges.isNotEmpty)) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: p.bgCanvas,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.emeraldOk.withValues(alpha: 0.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Applied: ${msg.appliedPresetName ?? "App Settings Updated"}',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: p.emeraldOk),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (_dsp.canUndo)
                          GestureDetector(
                            onTap: _dsp.aiBusy ? null : () => _dsp.undo(),
                            child: Text(
                              'Undo',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.skyAccent),
                            ),
                          ),
                      ],
                    ),
                    if (msg.appliedChanges.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: msg.appliedChanges
                            .map((badge) => Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: p.cardBg,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: p.borderLine),
                                  ),
                                  child: Text(badge, style: studioMonoStyle(fontSize: 10, color: p.textPrimary)),
                                ))
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Renders inline **bold** and `code` spans cleanly without raw Markdown asterisks.
  Widget _buildRichMessageText(String raw, StudioPalette p) {
    final baseStyle = TextStyle(fontSize: 13, height: 1.44, color: p.textPrimary);
    final boldStyle = baseStyle.copyWith(fontWeight: FontWeight.w800);
    final codeStyle = studioMonoStyle(fontSize: 11.8, color: p.cyanAccent, fontWeight: FontWeight.w600);
    final pattern = RegExp(r'\*\*([^*]+)\*\*|`([^`]+)`');
    final spans = <InlineSpan>[];
    var pos = 0;
    for (final m in pattern.allMatches(raw)) {
      if (m.start > pos) {
        spans.add(TextSpan(text: raw.substring(pos, m.start)));
      }
      final boldText = m.group(1);
      final codeText = m.group(2);
      if (boldText != null) {
        spans.add(TextSpan(text: boldText, style: boldStyle));
      } else if (codeText != null) {
        spans.add(TextSpan(text: codeText, style: codeStyle));
      }
      pos = m.end;
    }
    if (pos < raw.length) {
      spans.add(TextSpan(text: raw.substring(pos)));
    }
    return SelectableText.rich(TextSpan(style: baseStyle, children: spans));
  }

  Widget _buildThinkingBubble(StudioPalette p) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: p.cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.borderLine),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: p.cyanAccent),
            ),
            const SizedBox(width: 8),
            Text(
              'Reading studio settings & crafting response...',
              style: TextStyle(fontSize: 12, color: p.textMuted, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposerBar(StudioPalette p) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      decoration: BoxDecoration(
        color: p.navBg,
        border: Border(top: BorderSide(color: p.borderLine)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _promptCtrl,
              minLines: 1,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.newline,
              style: TextStyle(fontSize: 13.5, color: p.textPrimary),
              decoration: InputDecoration(
                hintText: 'Ask AI to tune or explain your sound…',
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: p.borderLine),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: p.borderLine),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: p.cyanAccent, width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: p.cyanAccent,
              foregroundColor: p.onAccent,
              shape: const CircleBorder(),
              padding: const EdgeInsets.all(12),
              minimumSize: const Size(44, 44),
            ),
            onPressed: _dsp.aiBusy ? null : () => _sendMessage(),
            child: const Icon(Icons.arrow_upward_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}
