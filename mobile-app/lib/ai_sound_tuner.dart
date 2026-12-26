// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

class AiProviderPreset {
  final String id;
  final String label;
  final String baseUrl;
  final String defaultModel;
  final List<String> suggestedModels;
  final String hint;
  final Map<String, String> extraHeaders;

  const AiProviderPreset({
    required this.id,
    required this.label,
    required this.baseUrl,
    required this.defaultModel,
    required this.suggestedModels,
    required this.hint,
    this.extraHeaders = const {},
  });
}

const List<AiProviderPreset> kAiProviders = [
  AiProviderPreset(
    id: 'openrouter',
    label: 'OpenRouter',
    baseUrl: 'https://openrouter.ai/api/v1',
    defaultModel: 'openrouter/free',
    suggestedModels: [
      'openrouter/free',
      'google/gemini-2.0-flash-exp:free',
      'meta-llama/llama-3.3-70b-instruct:free',
      'qwen/qwen-2.5-72b-instruct:free',
      'deepseek/deepseek-chat-v3-0324:free',
    ],
    hint: 'Bas apni OpenRouter key dalein — working free model khud select ho jayega',
    extraHeaders: {
      'HTTP-Referer': 'https://soundforge-eq.local',
      'X-Title': 'SoundForge EQ',
    },
  ),
  AiProviderPreset(
    id: 'groq',
    label: 'Groq',
    baseUrl: 'https://api.groq.com/openai/v1',
    defaultModel: 'openai/gpt-oss-120b',
    suggestedModels: [
      'openai/gpt-oss-120b',
      'openai/gpt-oss-20b',
      'qwen/qwen3.8-27b',
    ],
    hint: 'Bas apni Groq key dalein (console.groq.com/keys) — best model khud select hoga',
  ),
  AiProviderPreset(
    id: 'gemini',
    label: 'Google Gemini',
    baseUrl: 'https://generativelanguage.googleapis.com/v1beta/openai',
    defaultModel: 'gemini-2.5-flash',
    suggestedModels: [
      'gemini-2.5-flash',
      'gemini-2.5-flash-lite',
      'gemini-2.0-flash',
    ],
    hint: 'Bas apni Google AI Studio key dalein — best Gemini model khud select hoga',
  ),
  AiProviderPreset(
    id: 'opencode',
    label: 'OpenCode',
    baseUrl: 'https://opencode.ai/zen/v1',
    defaultModel: 'gpt-5-nano',
    suggestedModels: [
      'gpt-5-nano',
      'kimi-k2.5-free',
      'minimax-m2.5-free',
      'qwen3-coder',
      'grok-code',
    ],
    hint: 'Bas apni OpenCode Zen key dalein — active model khud select hoga',
  ),
  AiProviderPreset(
    id: 'custom',
    label: 'Custom OpenAI',
    baseUrl: 'https://api.openai.com/v1',
    defaultModel: 'gpt-4o-mini',
    suggestedModels: [
      'gpt-4o-mini',
      'deepseek-chat',
    ],
    hint: 'Koi bhi OpenAI-compatible Base URL dalein (Model blank chhodne par auto-discover hoga)',
  ),
];

// Retired Groq models mapped to Groq's current supported replacements (as of Dec 2026).
const Map<String, String> kDeprecatedGroqModelReplacements = {
  'llama-3.3-70b-versatile': 'openai/gpt-oss-120b',
  'llama-3.1-8b-instant': 'openai/gpt-oss-20b',
  'meta-llama/llama-4-scout-17b-16e-instruct': 'openai/gpt-oss-120b',
  'qwen/qwen3-32b': 'openai/gpt-oss-120b',
  'qwen/qwen3.6-27b': 'qwen/qwen3.8-27b',
};

bool isGroqEndpoint(String providerId, String baseUrl) {
  if (providerId.trim().toLowerCase() == 'groq') return true;
  final parsed = Uri.tryParse(baseUrl.trim());
  return parsed != null && parsed.host.toLowerCase() == 'api.groq.com';
}

bool isDeprecatedGroqModel(String modelId) {
  return kDeprecatedGroqModelReplacements.containsKey(modelId.trim());
}

class AiConfigMigrationResult {
  final AiProviderConfig config;
  final bool migrated;
  final String? previousModel;
  final String? newModel;
  final String? notice;

  const AiConfigMigrationResult({
    required this.config,
    required this.migrated,
    this.previousModel,
    this.newModel,
    this.notice,
  });
}

AiProviderPreset findAiProviderPreset(String id) {
  return kAiProviders.firstWhere(
    (p) => p.id == id,
    orElse: () => kAiProviders.first,
  );
}

class AiProviderConfig {
  final String providerId;
  final String baseUrl;
  final String model;
  final String apiKey;
  final bool autoSelectModel;

  const AiProviderConfig({
    this.providerId = 'openrouter',
    this.baseUrl = 'https://openrouter.ai/api/v1',
    this.model = 'openrouter/free',
    this.apiKey = '',
    this.autoSelectModel = true,
  });

  bool get hasApiKey => apiKey.trim().isNotEmpty;

  bool get isReady =>
      hasApiKey &&
      normalizeChatCompletionsUrl(baseUrl) != null &&
      (autoSelectModel || model.trim().isNotEmpty);

  AiProviderConfig copyWith({
    String? providerId,
    String? baseUrl,
    String? model,
    String? apiKey,
    bool? autoSelectModel,
  }) =>
      AiProviderConfig(
        providerId: providerId ?? this.providerId,
        baseUrl: baseUrl ?? this.baseUrl,
        model: model ?? this.model,
        apiKey: apiKey ?? this.apiKey,
        autoSelectModel: autoSelectModel ?? this.autoSelectModel,
      );

  Map<String, dynamic> toJson() => {
        'providerId': providerId,
        'baseUrl': baseUrl.trim(),
        'model': model.trim(),
        'apiKey': apiKey.trim(),
        'autoSelectModel': autoSelectModel,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiProviderConfig &&
          runtimeType == other.runtimeType &&
          providerId == other.providerId &&
          baseUrl.trim() == other.baseUrl.trim() &&
          model.trim() == other.model.trim() &&
          apiKey.trim() == other.apiKey.trim() &&
          autoSelectModel == other.autoSelectModel;

  @override
  int get hashCode => Object.hash(providerId, baseUrl.trim(), model.trim(), apiKey.trim(), autoSelectModel);

  factory AiProviderConfig.fromJson(Map<String, dynamic> json) =>
      AiProviderConfig.fromJsonWithMigration(json).config;

  static AiConfigMigrationResult fromJsonWithMigration(Map<String, dynamic> json) {
    final pid = (json['providerId']?.toString() ?? 'openrouter').trim();
    final preset = findAiProviderPreset(pid);
    final rawBase = json['baseUrl']?.toString().trim();
    final baseUrl = (rawBase != null && rawBase.isNotEmpty) ? rawBase : preset.baseUrl;
    final rawModel = json['model']?.toString().trim() ?? '';
    final auto = json['autoSelectModel'] is bool ? json['autoSelectModel'] as bool : (pid != 'custom');

    var cleanModel = rawModel.isEmpty ? preset.defaultModel : rawModel;
    var migrated = false;
    String? previousModel;
    String? notice;

    if (isGroqEndpoint(pid, baseUrl) && isDeprecatedGroqModel(rawModel)) {
      final replacement = kDeprecatedGroqModelReplacements[rawModel]!;
      cleanModel = replacement;
      migrated = true;
      previousModel = rawModel;
      notice = auto
          ? 'Saved Groq model "$rawModel" was shut down and updated to "$replacement".'
          : 'Your manually selected Groq model "$rawModel" was shut down and switched to "$replacement". You can change it in API Key Setup.';
    } else if (auto && rawModel == 'allam-2-7b') {
      cleanModel = preset.defaultModel;
      migrated = true;
      previousModel = rawModel;
      notice = 'Legacy model "$rawModel" was switched to "${preset.defaultModel}" (Auto-Model).';
    }

    return AiConfigMigrationResult(
      config: AiProviderConfig(
        providerId: pid,
        baseUrl: baseUrl,
        model: cleanModel,
        apiKey: json['apiKey']?.toString() ?? '',
        autoSelectModel: auto,
      ),
      migrated: migrated,
      previousModel: previousModel,
      newModel: migrated ? cleanModel : null,
      notice: notice,
    );
  }
}

class AiChatEntry {
  final String prompt;
  final String summary;
  final String presetName;
  final String usedModel;
  final DateTime timestamp;

  const AiChatEntry({
    required this.prompt,
    required this.summary,
    required this.presetName,
    this.usedModel = '',
    required this.timestamp,
  });
}

class AiChatMessage {
  final String id;
  final String role; // 'user' | 'assistant'
  final String text;
  final String usedModel;
  final DateTime timestamp;
  final String? appliedPresetName;
  final List<String> appliedChanges;

  const AiChatMessage({
    required this.id,
    required this.role,
    required this.text,
    this.usedModel = '',
    required this.timestamp,
    this.appliedPresetName,
    this.appliedChanges = const [],
  });

  bool get isUser => role == 'user';

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role,
        'text': text,
        'usedModel': usedModel,
        'timestamp': timestamp.toIso8601String(),
        if (appliedPresetName != null) 'appliedPresetName': appliedPresetName,
        if (appliedChanges.isNotEmpty) 'appliedChanges': appliedChanges,
      };

  factory AiChatMessage.fromJson(Map<String, dynamic> json) => AiChatMessage(
        id: json['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString(),
        role: json['role']?.toString() == 'assistant' ? 'assistant' : 'user',
        text: json['text']?.toString() ?? '',
        usedModel: json['usedModel']?.toString() ?? '',
        timestamp: DateTime.tryParse(json['timestamp']?.toString() ?? '') ?? DateTime.now(),
        appliedPresetName: json['appliedPresetName']?.toString(),
        appliedChanges: (json['appliedChanges'] is List)
            ? (json['appliedChanges'] as List).whereType<String>().toList()
            : const [],
      );
}

class AiChatSession {
  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<AiChatMessage> messages;

  const AiChatSession({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.messages,
  });

  AiChatSession copyWith({
    String? title,
    DateTime? updatedAt,
    List<AiChatMessage>? messages,
  }) =>
      AiChatSession(
        id: id,
        title: title ?? this.title,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        messages: messages ?? this.messages,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory AiChatSession.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return AiChatSession(
      id: json['id']?.toString() ?? now.microsecondsSinceEpoch.toString(),
      title: (json['title']?.toString().trim().isNotEmpty ?? false)
          ? json['title'].toString().trim()
          : 'New Chat',
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ?? now,
      messages: (json['messages'] is List)
          ? (json['messages'] as List)
              .whereType<Map>()
              .map((e) => AiChatMessage.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : <AiChatMessage>[],
    );
  }
}

class AiTuneResult {
  final String reply;
  final bool applySettings;
  final String presetName;
  final String usedModel;
  final Map<String, dynamic> sanitizedConfigPatch;
  final List<String> changeBadges;
  final String? autoEqQuery;
  final String? savePresetTitle;
  final bool? setBypassed;
  final bool resetFlat;
  final String? setThemeModeKey;
  final bool? setAutoSwitchByRoute;
  final bool? setAutoSwitchByApp;
  final bool? setManualOverride;

  const AiTuneResult({
    required this.reply,
    this.applySettings = true,
    required this.presetName,
    this.usedModel = '',
    required this.sanitizedConfigPatch,
    this.changeBadges = const [],
    this.autoEqQuery,
    this.savePresetTitle,
    this.setBypassed,
    this.resetFlat = false,
    this.setThemeModeKey,
    this.setAutoSwitchByRoute,
    this.setAutoSwitchByApp,
    this.setManualOverride,
  });

  String get summary => reply;
}

const Map<String, List<double>> kConsoleFreqsByMode = {
  'band7': [63, 160, 400, 1000, 2500, 6300, 16000],
  'band10': [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000],
  'band12': [25, 45, 80, 140, 250, 450, 800, 1400, 2800, 5600, 10000, 16000],
  'band31': [
    20, 25, 31.5, 40, 50, 63, 80, 100, 125, 160,
    200, 250, 315, 400, 500, 630, 800, 1000, 1250, 1600,
    2000, 2500, 3150, 4000, 5000, 6300, 8000, 10000, 12500, 16000, 20000,
  ],
};

class AiTuningException implements Exception {
  final String message;
  const AiTuningException(this.message);

  @override
  String toString() => message;
}

class AiHttpResponse {
  final int statusCode;
  final String body;

  const AiHttpResponse({required this.statusCode, required this.body});
}

typedef AiHttpExchange = Future<AiHttpResponse> Function({
  required String method,
  required Uri uri,
  required Map<String, String> headers,
  String? body,
});

Uri? _validateSecureEndpoint(String rawUrl) {
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty) return null;
  final parsed = Uri.tryParse(trimmed);
  if (parsed == null || !parsed.hasAuthority || parsed.host.trim().isEmpty) {
    return null;
  }
  final scheme = parsed.scheme.toLowerCase();
  final host = parsed.host.toLowerCase();
  if (scheme == 'https') return parsed;
  if (scheme == 'http' && (host == 'localhost' || host == '127.0.0.1' || host == '::1')) {
    return parsed;
  }
  return null;
}

/// Normalizes any OpenAI-compatible Base URL or full endpoint into `/chat/completions`.
Uri? normalizeChatCompletionsUrl(String rawUrl) {
  final parsed = _validateSecureEndpoint(rawUrl);
  if (parsed == null) return null;
  var path = parsed.path;
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  if (path.endsWith('/chat/completions')) {
    return parsed.replace(path: path);
  }
  if (path.isEmpty) {
    return parsed.replace(path: '/v1/chat/completions');
  }
  return parsed.replace(path: '$path/chat/completions');
}

/// Normalizes any OpenAI-compatible Base URL into `/models` for listing available models.
Uri? normalizeModelsUrl(String rawUrl) {
  final parsed = _validateSecureEndpoint(rawUrl);
  if (parsed == null) return null;
  var path = parsed.path;
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  if (path.endsWith('/chat/completions')) {
    path = path.substring(0, path.length - '/chat/completions'.length);
  }
  if (path.endsWith('/models')) {
    return parsed.replace(path: path);
  }
  if (path.isEmpty) {
    return parsed.replace(path: '/v1/models');
  }
  return parsed.replace(path: '$path/models');
}

const Set<String> kAiSupportedFilterTypes = {
  'peaking',
  'lowshelf',
  'highshelf',
  'highpass',
  'lowpass',
  'bandpass',
  'notch',
};

const Set<String> kAiGainBearingFilterTypes = {
  'peaking',
  'lowshelf',
  'highshelf',
};

/// Normalizes case, separators, and common DSP aliases into canonical Android filter IDs.
/// Rejects unsupported types (e.g. Web-only allpass or unknown identifiers) safely to 'peaking'.
String normalizeAiFilterType(dynamic raw) {
  if (raw == null || raw is bool || raw is num || raw is Map || raw is Iterable) {
    return 'peaking';
  }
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

double? _parseValidFinite(dynamic raw) {
  if (raw == null || raw is bool || raw is Map || raw is Iterable) return null;
  final parsed = raw is num ? raw.toDouble() : double.tryParse(raw.toString().trim());
  if (parsed == null || parsed.isNaN || parsed.isInfinite) return null;
  return parsed;
}

double? _parseValidAiFreq(dynamic raw) {
  final parsed = _parseValidFinite(raw);
  if (parsed == null || parsed < 10.0 || parsed > 22050.0) return null;
  return parsed.clamp(20.0, 20000.0).toDouble();
}

double _clampFinite(dynamic raw, double min, double max, double fallback) {
  final parsed = _parseValidFinite(raw);
  if (parsed == null) return fallback;
  return parsed.clamp(min, max).toDouble();
}

/// Strips `<think>...</think>` blocks and Markdown fences to parse the outermost JSON object.
Map<String, dynamic> extractJsonObjectFromLlmText(String rawContent) {
  var text = rawContent.replaceAll(RegExp(r'<think>[\s\S]*?</think>', caseSensitive: false), '').trim();
  final fenceMatch = RegExp(r'```(?:json)?\s*([\s\S]*?)```', caseSensitive: false).firstMatch(text);
  if (fenceMatch != null && fenceMatch.group(1) != null) {
    text = fenceMatch.group(1)!.trim();
  }

  final startIdx = text.indexOf('{');
  if (startIdx < 0) {
    throw const AiTuningException('AI did not return valid JSON settings. Try another model or clearer prompt.');
  }

  var depth = 0;
  var inString = false;
  var escaped = false;
  int? endIdx;
  for (var i = startIdx; i < text.length; i++) {
    final ch = text[i];
    if (escaped) {
      escaped = false;
      continue;
    }
    if (ch == '\\' && inString) {
      escaped = true;
      continue;
    }
    if (ch == '"') {
      inString = !inString;
      continue;
    }
    if (!inString) {
      if (ch == '{') depth++;
      if (ch == '}') {
        depth--;
        if (depth == 0) {
          endIdx = i;
          break;
        }
      }
    }
  }
  final slice = endIdx != null ? text.substring(startIdx, endIdx + 1) : text.substring(startIdx);
  final cleaned = slice.replaceAll(RegExp(r',\s*([}\]])'), r'$1');
  try {
    final decoded = jsonDecode(cleaned);
    if (decoded is! Map) {
      throw const AiTuningException('AI returned a non-object JSON payload.');
    }
    return Map<String, dynamic>.from(decoded);
  } on FormatException {
    throw const AiTuningException('AI returned malformed JSON. Try tapping Tune again or pick openai/gpt-oss-120b / gemini-2.5-flash.');
  }
}

class _ModelCallException implements Exception {
  final int? statusCode;
  final bool retryableWithAnotherModel;
  final String message;

  const _ModelCallException({
    this.statusCode,
    required this.retryableWithAnotherModel,
    required this.message,
  });
}

class AiSoundTunerClient {
  final AiHttpExchange _exchange;
  final Map<String, String> _lastWorkingModels = {};
  final Map<String, List<String>> _cachedModelsByEndpoint = {};

  AiSoundTunerClient({AiHttpExchange? httpExchange}) : _exchange = httpExchange ?? _defaultHttpExchange;

  static Future<AiHttpResponse> _defaultHttpExchange({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    String? body,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client.openUrl(method, uri);
      headers.forEach((k, v) => request.headers.set(k, v));
      if (body != null) {
        final bytes = utf8.encode(body);
        request.contentLength = bytes.length;
        request.add(bytes);
      }
      final response = await request.close().timeout(const Duration(seconds: 45));
      final respBody = await response.transform(utf8.decoder).join().timeout(const Duration(seconds: 45));
      return AiHttpResponse(statusCode: response.statusCode, body: respBody);
    } on SocketException catch (e) {
      throw AiTuningException('Network error connecting to ${uri.host}: ${e.message}');
    } on HandshakeException catch (e) {
      throw AiTuningException('SSL/TLS error for ${uri.host}: ${e.message}');
    } catch (e) {
      if (e is AiTuningException) rethrow;
      throw AiTuningException('AI request timed out or failed: $e');
    } finally {
      client.close(force: true);
    }
  }

  Map<String, String> _buildHeaders(AiProviderConfig cfg) {
    final preset = findAiProviderPreset(cfg.providerId);
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'User-Agent': 'SoundForgeEQ-Android/1.0',
      'Authorization': 'Bearer ${cfg.apiKey.trim()}',
      ...preset.extraHeaders,
    };
  }

  static bool _isNonChatAudioOrSafetyModel(String id) {
    final lower = id.toLowerCase();
    return lower.contains('whisper') ||
        lower.contains('tts') ||
        lower.contains('orpheus') ||
        lower.contains('guard') ||
        lower.contains('safeguard') ||
        lower.contains('embed') ||
        lower.contains('moderation') ||
        lower.contains('rerank') ||
        lower.contains('dall-e');
  }

  static int _modelPriorityRank(String id, AiProviderPreset preset) {
    final suggestedIdx = preset.suggestedModels.indexOf(id);
    if (suggestedIdx >= 0) return suggestedIdx;
    final lower = id.toLowerCase();
    if (lower.endsWith(':free')) return 20;
    if (lower.contains('gpt-oss-120b') || lower.contains('llama-3.3-70b') || lower.contains('gemini-2.5') || lower.contains('gpt-4o')) return 30;
    if (lower.contains('gpt-oss-20b') || lower.contains('llama-3.1') || lower.contains('qwen') || lower.contains('deepseek') || lower.contains('mistral')) return 40;
    if (lower.startsWith('allam')) return 200;
    return 100;
  }

  Future<List<String>> fetchAvailableModels(AiProviderConfig cfg) async {
    if (!cfg.hasApiKey) {
      throw const AiTuningException('Enter your API key first to fetch models.');
    }
    final uri = normalizeModelsUrl(cfg.baseUrl);
    if (uri == null) {
      throw const AiTuningException('Enter a valid HTTPS Base URL (e.g. https://openrouter.ai/api/v1).');
    }

    final resp = await _exchange(
      method: 'GET',
      uri: uri,
      headers: _buildHeaders(cfg),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw AiTuningException(_parseProviderError(resp.statusCode, resp.body));
    }
    final decoded = jsonDecode(resp.body);
    if (decoded is Map && decoded['data'] is List) {
      final preset = findAiProviderPreset(cfg.providerId);
      final groqEndpoint = isGroqEndpoint(cfg.providerId, cfg.baseUrl);
      final ids = (decoded['data'] as List)
          .whereType<Map>()
          .map((m) {
            var id = m['id']?.toString() ?? '';
            if (cfg.providerId == 'gemini' && id.startsWith('models/')) {
              id = id.substring('models/'.length);
            }
            return id.trim();
          })
          .where((id) => id.isNotEmpty && !_isNonChatAudioOrSafetyModel(id) && !(groqEndpoint && isDeprecatedGroqModel(id)))
          .toSet()
          .toList();
      ids.sort((a, b) {
        final rankCmp = _modelPriorityRank(a, preset).compareTo(_modelPriorityRank(b, preset));
        return rankCmp != 0 ? rankCmp : a.compareTo(b);
      });
      _cachedModelsByEndpoint['${cfg.providerId}|${cfg.baseUrl.trim()}'] = ids;
      return ids;
    }
    return const [];
  }

  List<String> _buildInitialCandidates(AiProviderConfig config) {
    final preset = findAiProviderPreset(config.providerId);
    final groqEndpoint = isGroqEndpoint(config.providerId, config.baseUrl);
    final cacheKey = '${config.providerId}|${config.baseUrl.trim()}';
    final cached = _cachedModelsByEndpoint[cacheKey] ?? const <String>[];
    final lastGood = _lastWorkingModels[cacheKey];

    if (!config.autoSelectModel && config.model.trim().isNotEmpty) {
      return [config.model.trim()];
    }

    final seen = <String>{};
    final out = <String>[];
    void addCandidate(String? id) {
      final t = id?.trim() ?? '';
      if (t.isNotEmpty && !_isNonChatAudioOrSafetyModel(t) && !(groqEndpoint && isDeprecatedGroqModel(t)) && seen.add(t)) {
        out.add(t);
      }
    }

    addCandidate(lastGood);
    if (config.providerId == 'custom' && config.model.trim().isNotEmpty) {
      addCandidate(config.model);
    }
    for (final m in preset.suggestedModels) {
      addCandidate(m);
    }
    for (final m in cached) {
      if (config.providerId == 'openrouter' && !m.endsWith(':free') && m != 'openrouter/free') continue;
      addCandidate(m);
    }
    if (config.providerId == 'openrouter') {
      for (final m in cached) {
        addCandidate(m);
      }
    }
    return out;
  }

  Future<AiTuneResult> requestTuning({
    required AiProviderConfig config,
    required String userPrompt,
    required Map<String, dynamic> studioContext,
    required List<AiChatEntry> recentHistory,
  }) {
    final legacyMsgs = <AiChatMessage>[
      for (int i = 0; i < recentHistory.length; i++) ...[
        AiChatMessage(
          id: 'u_$i',
          role: 'user',
          text: recentHistory[i].prompt,
          timestamp: recentHistory[i].timestamp,
        ),
        AiChatMessage(
          id: 'a_$i',
          role: 'assistant',
          text: recentHistory[i].summary,
          usedModel: recentHistory[i].usedModel,
          appliedPresetName: recentHistory[i].presetName,
          timestamp: recentHistory[i].timestamp,
        ),
      ],
    ];
    return requestChat(
      config: config,
      userPrompt: userPrompt,
      studioContext: studioContext,
      historyMessages: legacyMsgs,
    );
  }

  /// Sends a full multi-turn chatbot request preserving up to 16 recent turns + digest of earlier chat.
  Future<AiTuneResult> requestChat({
    required AiProviderConfig config,
    required String userPrompt,
    required Map<String, dynamic> studioContext,
    required List<AiChatMessage> historyMessages,
  }) async {
    final trimmedPrompt = userPrompt.trim();
    if (trimmedPrompt.isEmpty) {
      throw const AiTuningException('Write a message or sound preference first.');
    }
    if (!config.hasApiKey) {
      throw const AiTuningException('Add your API key first (OpenRouter, Groq, Gemini, OpenCode, or Custom).');
    }
    final uri = normalizeChatCompletionsUrl(config.baseUrl);
    if (uri == null) {
      throw const AiTuningException('Invalid API Base URL. Must be a valid HTTPS endpoint.');
    }

    const windowSize = 16;
    final cleanHistory = historyMessages.where((m) => m.text.trim().isNotEmpty).toList();
    final older = cleanHistory.length > windowSize
        ? cleanHistory.sublist(0, cleanHistory.length - windowSize)
        : const <AiChatMessage>[];
    final recent = cleanHistory.length > windowSize
        ? cleanHistory.sublist(cleanHistory.length - windowSize)
        : cleanHistory;

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': _buildSystemPrompt(studioContext)},
    ];

    if (older.isNotEmpty) {
      final digestParts = older.take(12).map((m) {
        final snip = m.text.replaceAll('\n', ' ');
        final short = snip.length > 90 ? '${snip.substring(0, 90)}...' : snip;
        final tuned = (m.appliedPresetName != null && m.appliedPresetName!.isNotEmpty)
            ? ' [tuned:${m.appliedPresetName}]'
            : '';
        return '${m.isUser ? "U" : "A"}: $short$tuned';
      }).join(' | ');
      messages.add({
        'role': 'system',
        'content': 'Earlier chat memory digest (${older.length} older messages): $digestParts',
      });
    }

    for (final m in recent) {
      if (m.isUser) {
        messages.add({'role': 'user', 'content': m.text});
      } else {
        final summaryTag = m.appliedChanges.isNotEmpty
            ? ' [Applied: ${m.appliedChanges.join(", ")}]'
            : '';
        messages.add({'role': 'assistant', 'content': '${m.text}$summaryTag'});
      }
    }
    messages.add({'role': 'user', 'content': trimmedPrompt});

    final candidates = _buildInitialCandidates(config);
    final cacheKey = '${config.providerId}|${config.baseUrl.trim()}';
    var fetchedLiveModels = false;

    if (candidates.isEmpty) {
      fetchedLiveModels = true;
      try {
        final discovered = await fetchAvailableModels(config);
        candidates.addAll(discovered);
      } catch (_) {}
      if (candidates.isEmpty) {
        throw const AiTuningException('Could not auto-detect a model. Check your key or enter a Model ID under Advanced.');
      }
    }

    final tried = <String>{};
    AiTuningException? lastError;
    const maxModelsToTry = 5;

    for (var i = 0; i < candidates.length && tried.length < maxModelsToTry; i++) {
      final modelId = candidates[i];
      if (!tried.add(modelId)) continue;

      try {
        final result = await _trySingleModel(
          uri: uri,
          config: config,
          modelId: modelId,
          messages: messages,
          studioContext: studioContext,
        );
        _lastWorkingModels[cacheKey] = modelId;
        return result;
      } on _ModelCallException catch (e) {
        lastError = AiTuningException(e.message);
        if (!e.retryableWithAnotherModel || !config.autoSelectModel) {
          throw lastError;
        }
        // Before giving up on curated list, silently discover live healthy models from GET /models
        if (!fetchedLiveModels) {
          fetchedLiveModels = true;
          try {
            final live = await fetchAvailableModels(config);
            for (final m in live) {
              if (config.providerId == 'openrouter' && !m.endsWith(':free') && m != 'openrouter/free') {
                continue;
              }
              if (!candidates.contains(m)) candidates.add(m);
            }
            if (config.providerId == 'openrouter') {
              for (final m in live) {
                if (!candidates.contains(m)) candidates.add(m);
              }
            }
          } catch (_) {}
        }
      }
    }

    throw lastError ?? const AiTuningException('All auto-selected models failed to respond. Check API quota or key.');
  }

  Future<AiTuneResult> _trySingleModel({
    required Uri uri,
    required AiProviderConfig config,
    required String modelId,
    required List<Map<String, String>> messages,
    required Map<String, dynamic> studioContext,
  }) async {
    final payload = {
      'model': modelId,
      'temperature': 0.25,
      'max_tokens': 2400,
      'messages': messages,
    };

    var resp = await _exchange(
      method: 'POST',
      uri: uri,
      headers: _buildHeaders(config),
      body: jsonEncode({...payload, 'response_format': {'type': 'json_object'}}),
    );

    if (resp.statusCode == 400 || resp.statusCode == 422) {
      resp = await _exchange(
        method: 'POST',
        uri: uri,
        headers: _buildHeaders(config),
        body: jsonEncode(payload),
      );
    }

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final isAuth = resp.statusCode == 401 || resp.statusCode == 403;
      throw _ModelCallException(
        statusCode: resp.statusCode,
        retryableWithAnotherModel: !isAuth,
        message: _parseProviderError(resp.statusCode, resp.body),
      );
    }

    try {
      final rawContent = _extractMessageText(resp.body);
      final rawJson = extractJsonObjectFromLlmText(rawContent);
      return sanitizeAiTuningResponse(rawJson, studioContext, usedModel: modelId);
    } on AiTuningException catch (e) {
      throw _ModelCallException(
        statusCode: resp.statusCode,
        retryableWithAnotherModel: true,
        message: e.message,
      );
    }
  }

  String _extractMessageText(String responseBody) {
    final decoded = jsonDecode(responseBody);
    if (decoded is! Map) {
      throw const AiTuningException('Unexpected API response format.');
    }
    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) {
      throw const AiTuningException('Model returned no completion choices.');
    }
    final first = choices.first;
    if (first is! Map || first['message'] is! Map) {
      throw const AiTuningException('Missing assistant message in API response.');
    }
    final content = (first['message'] as Map)['content'];
    if (content is String) return content;
    if (content is List) {
      return content
          .whereType<Map>()
          .map((part) => part['text']?.toString() ?? '')
          .join('\n');
    }
    throw const AiTuningException('Empty assistant content returned by model.');
  }

  String _parseProviderError(int statusCode, String body) {
    String detail = '';
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        if (decoded['error'] is Map && (decoded['error'] as Map)['message'] != null) {
          detail = (decoded['error'] as Map)['message'].toString();
        } else if (decoded['message'] != null) {
          detail = decoded['message'].toString();
        }
      }
    } catch (_) {}
    if (statusCode == 401 || statusCode == 403) {
      return 'Invalid or unauthorized API key ($statusCode). ${detail.isNotEmpty ? detail : "Check your provider key."}';
    }
    if (statusCode == 404) {
      return 'Endpoint or Model ID not found (404). ${detail.isNotEmpty ? detail : "Tap Fetch Models to pick a valid ID."}';
    }
    if (statusCode == 429) {
      return 'Rate limit or quota reached (429). ${detail.isNotEmpty ? detail : "Try again in a moment or switch free model."}';
    }
    return 'AI API error ($statusCode)${detail.isNotEmpty ? ": $detail" : ""}';
  }

  static String _buildSystemPrompt(Map<String, dynamic> ctx) {
    return '''
You are SoundForge AI, a conversational audio engineer chatbot built directly into SoundForge EQ on Android.
Respond warmly and clearly in the user's language (Hinglish, Hindi, Urdu, English, etc.). You remember the whole conversation and can have long back-and-forth chats, answer questions about current settings, or tune ANY setting in the app!

Live Full App Settings & State:
${jsonEncode(ctx)}

Response Format: ALWAYS respond with ONE valid JSON object (no text outside JSON):
{
  "reply": "Full helpful conversational message in user's language (can be multi-paragraph if explaining or answering questions).",
  "applySettings": true,
  "presetName": "2-4 word name",
  "actions": {
    "autoEqQuery": "optional headphone/IEM name e.g. 'Sony WH-1000XM5' or 'clear' to turn off PostEQ stack",
    "savePresetTitle": "optional name to save into Saved Phone Presets",
    "bypassed": false,
    "resetFlat": false,
    "themeMode": "cyanSlate | amoledDark | daylightStudio",
    "autoSwitchByRoute": true,
    "autoSwitchByApp": true,
    "manualOverrideActive": false,
    "postEqEnabled": true
  },
  "settings": {
    "consoleMode": "band7 | band10 | band12 | band31 | custom",
    "preampDb": -4.0,
    "volumeBoostDb": 3.0,
    "balance": 0.0,
    "channelSplitMode": false,
    "bassEnabled": true,
    "bassGainDb": 6.0,
    "bassCutoffHz": 80,
    "bassShape": "punch",
    "bassQ": 1.0,
    "subRumbleGuard": true,
    "subRumbleHz": 28,
    "equalLoudnessEnabled": true,
    "equalLoudnessStrength": 0.8,
    "equalLoudnessRefRatio": 0.75,
    "virtualizerEnabled": false,
    "virtualizerStrengthPct": 35,
    "mbcEnabled": true,
    "mbcBands": [
      {"enabled": true, "cutoffHz": 220, "thresholdDb": -18, "ratio": 3.5, "kneeDb": 8, "attackMs": 12, "releaseMs": 200, "noiseGateDb": -75, "expanderRatio": 1.2, "preGainDb": 0, "postGainDb": 1.0},
      {"enabled": true, "cutoffHz": 3200, "thresholdDb": -18, "ratio": 3.0},
      {"enabled": true, "cutoffHz": 20000, "thresholdDb": -18, "ratio": 2.5}
    ],
    "limiterEnabled": true,
    "limiterThresholdDb": -1.5,
    "bands": [{"freq": 32, "gain": 4.0, "Q": 1.4, "type": "peaking"}]
  }
}

Rules:
- If the user is ONLY asking a question or chatting (e.g. "abhi kya settings hain?", "limiter kya karta hai?"), set "applySettings": false and omit "settings"/"actions".
- When changing settings, ONLY include fields that should change (or refined values building on previous turns + live state). Never reset controls user previously set unless asked.
- Valid band filter "type" values on Android: "peaking", "lowshelf", "highshelf", "highpass", "lowpass", "bandpass", "notch" (use gain: 0 for pass/notch filters).
- Safe gains: EQ bands [-18, +18] dB, Q [0.35, 12.0], bassGainDb [-18, +18] dB, volumeBoostDb [0, 15] dB, negative preampDb + limiterEnabled=true on heavy boosts.
- consoleMode options: band7 ([63..16k]), band10 ([32..16k]), band12 ([25..16k]), band31 (20..20k), or custom.
''';
  }
}

/// Validates, bounds-checks, and protects headroom on AI-generated chat/DSP payloads.
AiTuneResult sanitizeAiTuningResponse(
  Map<String, dynamic> raw,
  Map<String, dynamic> studioContext, {
  String usedModel = '',
}) {
  final settingsInput = <String, dynamic>{
    ...raw,
    if (raw['settings'] is Map) ...Map<String, dynamic>.from(raw['settings'] as Map),
  };
  final actionsMap = raw['actions'] is Map
      ? Map<String, dynamic>.from(raw['actions'] as Map)
      : raw;

  final rawReply = (raw['reply'] ?? raw['summary'] ?? raw['message'])?.toString().trim() ?? '';
  final rawName = raw['presetName']?.toString().trim() ?? '';
  final presetName = rawName.isNotEmpty
      ? rawName.substring(0, math.min(rawName.length, 36))
      : 'AI Assistant Profile';

  final nestedMbc = settingsInput['mbc'] is Map
      ? Map<String, dynamic>.from(settingsInput['mbc'] as Map)
      : null;
  final nestedStereo = settingsInput['stereo'] is Map
      ? Map<String, dynamic>.from(settingsInput['stereo'] as Map)
      : null;

  const gainDspKeys = {
    'bands',
    'consoleMode',
    'bassEnabled',
    'bassGainDb',
    'bassBoost',
    'bassCutoffHz',
    'bassShape',
    'bassQ',
    'subRumbleGuard',
    'subRumbleHz',
    'preampDb',
    'preamp',
    'volumeBoostDb',
    'outputGain',
    'equalLoudnessEnabled',
    'equalLoudnessStrength',
    'equalLoudnessRefRatio',
    'limiterEnabled',
    'limiterThresholdDb',
  };

  final hasDspKeys = settingsInput.keys.any(
    const {
      'bands',
      'consoleMode',
      'bassEnabled',
      'bassGainDb',
      'bassBoost',
      'bassCutoffHz',
      'bassShape',
      'bassQ',
      'subRumbleGuard',
      'subRumbleHz',
      'preampDb',
      'preamp',
      'volumeBoostDb',
      'outputGain',
      'balance',
      'stereo',
      'channelSplitMode',
      'virtualizerEnabled',
      'virtualizerStrengthPct',
      'equalLoudnessEnabled',
      'equalLoudnessStrength',
      'equalLoudnessRefRatio',
      'mbcEnabled',
      'mbcBands',
      'mbc',
      'limiterEnabled',
      'limiterThresholdDb',
      'postEqEnabled',
    }.contains,
  );
  final hasActionKeys = actionsMap['autoEqQuery'] != null ||
      actionsMap['savePresetTitle'] != null ||
      actionsMap['bypassed'] is bool ||
      actionsMap['resetFlat'] == true ||
      actionsMap['themeMode'] is String ||
      actionsMap['autoSwitchByRoute'] is bool ||
      actionsMap['autoSwitchByApp'] is bool ||
      actionsMap['manualOverrideActive'] is bool ||
      actionsMap['postEqEnabled'] is bool;

  final explicitlyDisabled = raw['applySettings'] == false;
  final applySettings = !explicitlyDisabled && (raw['applySettings'] == true || hasDspKeys || hasActionKeys);

  final patch = <String, dynamic>{};
  final badges = <String>[];

  String? autoEqQuery;
  String? savePresetTitle;
  bool? setBypassed;
  bool resetFlat = false;
  String? setThemeModeKey;
  bool? setAutoSwitchByRoute;
  bool? setAutoSwitchByApp;
  bool? setManualOverride;

  if (applySettings) {
    final prevConsole = studioContext['consoleMode']?.toString() ?? 'band10';
    final requestedConsole = settingsInput['consoleMode']?.toString();
    final targetConsole = (requestedConsole != null &&
            const {'band7', 'band10', 'band12', 'band31', 'custom'}.contains(requestedConsole))
        ? requestedConsole
        : prevConsole;

    if (requestedConsole != null && targetConsole != prevConsole) {
      patch['consoleMode'] = targetConsole;
      badges.add('Console: $targetConsole');
    }

    final targetFreqs = kConsoleFreqsByMode[targetConsole] ??
        ((studioContext['currentFreqs'] is List)
            ? (studioContext['currentFreqs'] as List).whereType<num>().map((e) => e.toDouble()).toList()
            : kConsoleFreqsByMode['band10']!);

    final actionResetFlat = actionsMap['resetFlat'] == true;
    double maxBandGain = 0.0;
    bool bandSetUpdated = false;

    if (!actionResetFlat && studioContext['currentBands'] is List && studioContext['preEqEnabled'] != false) {
      for (final rawExisting in (studioContext['currentBands'] as List).whereType<Map>()) {
        final enabled = rawExisting['enabled'] != false;
        final type = normalizeAiFilterType(rawExisting['type']);
        if (enabled && kAiGainBearingFilterTypes.contains(type)) {
          maxBandGain = math.max(maxBandGain, _clampFinite(rawExisting['gain'], -18.0, 18.0, 0.0));
        }
      }
    }

    if (settingsInput['bands'] is List && (settingsInput['bands'] as List).isNotEmpty) {
      final rawList = (settingsInput['bands'] as List).whereType<Map>().take(35).toList();
      final sanitizedIncoming = <Map<String, dynamic>>[];
      for (final item in rawList) {
        final freq = _parseValidAiFreq(item['freq']);
        if (freq == null) continue;
        final filterType = normalizeAiFilterType(item['type']);
        final gain = kAiGainBearingFilterTypes.contains(filterType)
            ? _clampFinite(item['gain'], -18.0, 18.0, 0.0)
            : 0.0;
        final q = _clampFinite(item['Q'] ?? item['q'], 0.35, 12.0, 1.41);
        final enabled = item['enabled'] != false;
        sanitizedIncoming.add({
          'freq': freq,
          'gain': double.parse(gain.toStringAsFixed(1)),
          'Q': double.parse(q.toStringAsFixed(2)),
          'type': filterType,
          'enabled': enabled,
        });
      }

      if (sanitizedIncoming.isNotEmpty) {
        bandSetUpdated = true;
        maxBandGain = 0.0;
        final safeBands = <Map<String, dynamic>>[];

        if (targetConsole != 'custom' && targetFreqs.isNotEmpty) {
          final slotAssign = <int, Map<String, dynamic>>{};
          final slotDist = <int, double>{};
          for (final item in sanitizedIncoming) {
            final f = item['freq'] as double;
            int bestIdx = -1;
            double bestDist = double.infinity;
            for (int i = 0; i < targetFreqs.length; i++) {
              final d = (math.log(f) - math.log(targetFreqs[i])).abs();
              if (d < bestDist) {
                bestDist = d;
                bestIdx = i;
              }
            }
            if (bestIdx >= 0 && bestDist < 0.7) {
              if (!slotDist.containsKey(bestIdx) || bestDist < slotDist[bestIdx]!) {
                slotDist[bestIdx] = bestDist;
                slotAssign[bestIdx] = item;
              }
            }
          }

          final preserveUntouched = targetConsole == prevConsole &&
              !actionResetFlat &&
              sanitizedIncoming.length < targetFreqs.length &&
              studioContext['currentBands'] is List &&
              (studioContext['currentBands'] as List).length == targetFreqs.length;
          final existingBands = preserveUntouched
              ? (studioContext['currentBands'] as List).whereType<Map>().toList()
              : const <Map>[];

          for (int i = 0; i < targetFreqs.length; i++) {
            final targetFreq = targetFreqs[i];
            final assigned = slotAssign[i];
            double g = 0.0;
            double q = 1.41;
            String type = 'peaking';
            bool enabled = true;
            if (assigned != null) {
              g = assigned['gain'] as double;
              q = assigned['Q'] as double;
              type = assigned['type'] as String;
              enabled = assigned['enabled'] as bool;
            } else if (preserveUntouched && i < existingBands.length) {
              final prev = existingBands[i];
              type = normalizeAiFilterType(prev['type']);
              g = kAiGainBearingFilterTypes.contains(type)
                  ? _clampFinite(prev['gain'], -18.0, 18.0, 0.0)
                  : 0.0;
              q = _clampFinite(prev['Q'] ?? prev['q'], 0.35, 12.0, 1.41);
              enabled = prev['enabled'] != false;
            }
            if (enabled && kAiGainBearingFilterTypes.contains(type)) {
              maxBandGain = math.max(maxBandGain, g);
            }
            safeBands.add({
              'id': 'ai_${targetConsole}_$i',
              'freq': targetFreq,
              'gain': double.parse(g.toStringAsFixed(1)),
              'Q': double.parse(q.toStringAsFixed(2)),
              'type': type,
              'enabled': enabled,
            });
          }
          patch['consoleMode'] = targetConsole;
        } else {
          for (int i = 0; i < sanitizedIncoming.length; i++) {
            final item = sanitizedIncoming[i];
            final g = item['gain'] as double;
            final type = item['type'] as String;
            final enabled = item['enabled'] as bool;
            if (enabled && kAiGainBearingFilterTypes.contains(type)) {
              maxBandGain = math.max(maxBandGain, g);
            }
            safeBands.add({
              'id': 'ai_custom_$i',
              'freq': item['freq'],
              'gain': g,
              'Q': item['Q'],
              'type': type,
              'enabled': enabled,
            });
          }
          patch['consoleMode'] = 'custom';
        }
        patch['bands'] = safeBands;
        patch['preEqEnabled'] = true;
        badges.add('EQ: ${safeBands.length} bands');
      }
    } else if (actionResetFlat) {
      maxBandGain = 0.0;
    }

    final rawBassGain = settingsInput.containsKey('bassGainDb')
        ? settingsInput['bassGainDb']
        : settingsInput['bassBoost'];
    final hasBassGain = rawBassGain != null;
    final bassEnabled = settingsInput['bassEnabled'] is bool
        ? settingsInput['bassEnabled'] as bool
        : (hasBassGain ? true : studioContext['bassEnabled'] == true);
    final prevBassDb = _clampFinite(studioContext['bassGainDb'], -18.0, 18.0, 0.0);
    final bassGainDb = hasBassGain ? _clampFinite(rawBassGain, -18.0, 18.0, prevBassDb) : prevBassDb;
    if (settingsInput['bassEnabled'] is bool || hasBassGain) {
      patch['bassEnabled'] = bassEnabled;
      patch['bassGainDb'] = bassGainDb;
      badges.add(
        bassEnabled
            ? 'Bass: ${bassGainDb >= 0 ? '+' : ''}${bassGainDb.toStringAsFixed(1)} dB'
            : 'Bass: Off',
      );
    }
    if (settingsInput.containsKey('bassCutoffHz')) {
      patch['bassCutoffHz'] = _clampFinite(
        settingsInput['bassCutoffHz'],
        25.0,
        250.0,
        _clampFinite(studioContext['bassCutoffHz'], 25.0, 250.0, 85.0),
      );
    }
    if (settingsInput['bassShape'] == 'shelf' || settingsInput['bassShape'] == 'punch') {
      patch['bassShape'] = settingsInput['bassShape'];
    }
    if (settingsInput.containsKey('bassQ')) {
      patch['bassQ'] = _clampFinite(
        settingsInput['bassQ'],
        0.4,
        2.5,
        _clampFinite(studioContext['bassQ'], 0.4, 2.5, 0.9),
      );
    }
    if (settingsInput['subRumbleGuard'] is bool) patch['subRumbleGuard'] = settingsInput['subRumbleGuard'];
    if (settingsInput.containsKey('subRumbleHz')) {
      patch['subRumbleHz'] = _clampFinite(
        settingsInput['subRumbleHz'],
        18.0,
        65.0,
        _clampFinite(studioContext['subRumbleHz'], 18.0, 65.0, 26.0),
      );
    }

    double? requestedVolBoost;
    final prevVol = _clampFinite(studioContext['volumeBoostDb'], 0.0, 15.0, 0.0);
    if (settingsInput.containsKey('volumeBoostDb')) {
      requestedVolBoost = _clampFinite(settingsInput['volumeBoostDb'], 0.0, 15.0, prevVol);
    } else if (settingsInput.containsKey('outputGain')) {
      final lin = _parseValidFinite(settingsInput['outputGain']);
      if (lin != null) {
        final safeLin = lin.clamp(1.0, 5.623);
        requestedVolBoost = safeLin > 1.0 ? (20.0 * math.log(safeLin) / math.ln10).clamp(0.0, 15.0) : 0.0;
      }
    }
    final volumeBoostDb = requestedVolBoost ?? prevVol;
    if (requestedVolBoost != null) {
      patch['volumeBoostDb'] = double.parse(volumeBoostDb.toStringAsFixed(1));
      badges.add('Vol Boost: +${volumeBoostDb.toStringAsFixed(1)} dB');
    }

    if (settingsInput.containsKey('balance') || (nestedStereo != null && nestedStereo.containsKey('balance'))) {
      final rawBal = settingsInput.containsKey('balance') ? settingsInput['balance'] : nestedStereo?['balance'];
      final parsedBal = _parseValidFinite(rawBal);
      if (parsedBal != null) {
        patch['balance'] = parsedBal.clamp(-1.0, 1.0).toDouble();
        badges.add('L/R Balance');
      }
    }
    if (settingsInput['channelSplitMode'] is bool) {
      patch['channelSplitMode'] = settingsInput['channelSplitMode'];
      badges.add('L/R Split: ${(settingsInput['channelSplitMode'] as bool) ? "ON" : "Off"}');
    }

    if (settingsInput['virtualizerEnabled'] is bool) {
      patch['virtualizerEnabled'] = settingsInput['virtualizerEnabled'];
    }
    if (settingsInput.containsKey('virtualizerStrengthPct')) {
      final strPct = _clampFinite(settingsInput['virtualizerStrengthPct'], 0.0, 100.0, 0.0);
      patch['virtualizerStrengthPct'] = strPct;
      if (patch['virtualizerEnabled'] == true || strPct > 0) {
        badges.add('Virtualizer: ${strPct.round()}%');
      }
    } else if (patch['virtualizerEnabled'] is bool) {
      badges.add('Virtualizer: ${(patch['virtualizerEnabled'] as bool) ? "ON" : "Off"}');
    }

    if (settingsInput['equalLoudnessEnabled'] is bool) {
      patch['equalLoudnessEnabled'] = settingsInput['equalLoudnessEnabled'];
      badges.add('Equal-Loudness: ${(patch['equalLoudnessEnabled'] as bool) ? "ON" : "Off"}');
    }
    if (settingsInput.containsKey('equalLoudnessStrength')) {
      patch['equalLoudnessStrength'] = _clampFinite(settingsInput['equalLoudnessStrength'], 0.0, 1.5, 0.8);
    }
    if (settingsInput.containsKey('equalLoudnessRefRatio')) {
      patch['equalLoudnessRefRatio'] = _clampFinite(settingsInput['equalLoudnessRefRatio'], 0.4, 1.0, 0.75);
    }

    final rawMbcEnabled = settingsInput['mbcEnabled'] ?? nestedMbc?['enabled'];
    final rawMbcBands = settingsInput['mbcBands'] ?? nestedMbc?['bands'];
    if (rawMbcEnabled is bool) {
      patch['mbcEnabled'] = rawMbcEnabled;
      if (rawMbcBands is! List) {
        badges.add('3-Band MBC: ${rawMbcEnabled ? "ON" : "Off"}');
      }
    }
    if (rawMbcBands is List && rawMbcBands.length >= 3) {
      final b1Cut = rawMbcBands[1] is Map ? _clampFinite((rawMbcBands[1] as Map)['cutoffHz'], 300.0, 12000.0, 3200.0) : 3200.0;
      final b0Cut = rawMbcBands[0] is Map
          ? _clampFinite((rawMbcBands[0] as Map)['cutoffHz'], 60.0, b1Cut - 150.0, 220.0)
          : 220.0;
      final cuts = [b0Cut, b1Cut, 20000.0];
      patch['mbcBands'] = List<Map<String, dynamic>>.generate(3, (i) {
        final m = rawMbcBands[i] is Map ? rawMbcBands[i] as Map : const {};
        final atkMs = m.containsKey('attackMs')
            ? _clampFinite(m['attackMs'], 1.0, 500.0, 12.0)
            : (m.containsKey('attack') ? _clampFinite(m['attack'], 0.001, 0.5, 0.012) * 1000.0 : 12.0);
        final relMs = m.containsKey('releaseMs')
            ? _clampFinite(m['releaseMs'], 20.0, 1000.0, 200.0)
            : (m.containsKey('release') ? _clampFinite(m['release'], 0.02, 1.0, 0.2) * 1000.0 : 200.0);
        return {
          'enabled': m['enabled'] != false,
          'cutoffHz': cuts[i],
          'thresholdDb': _clampFinite(m['thresholdDb'] ?? m['threshold'], -60.0, 0.0, -18.0),
          'ratio': _clampFinite(m['ratio'], 1.0, 20.0, 3.0),
          'kneeDb': _clampFinite(m['kneeDb'] ?? m['knee'], 0.0, 40.0, 8.0),
          'attackMs': atkMs,
          'releaseMs': relMs,
          'noiseGateDb': _clampFinite(m['noiseGateDb'], -90.0, -10.0, -75.0),
          'expanderRatio': _clampFinite(m['expanderRatio'], 1.0, 4.0, 1.2),
          'preGainDb': _clampFinite(m['preGainDb'] ?? m['preGain'], -18.0, 18.0, 0.0),
          'postGainDb': _clampFinite(m['postGainDb'] ?? m['postGain'], -18.0, 18.0, 0.0),
        };
      });
      badges.add('3-Band MBC tuned');
    }

    if (actionsMap['postEqEnabled'] is bool) {
      patch['postEqEnabled'] = actionsMap['postEqEnabled'];
      badges.add('PostEQ: ${(actionsMap['postEqEnabled'] as bool) ? "ON" : "Off"}');
    }

    if (actionsMap['autoEqQuery'] is String && (actionsMap['autoEqQuery'] as String).trim().isNotEmpty) {
      autoEqQuery = (actionsMap['autoEqQuery'] as String).trim();
    }
    if (actionsMap['savePresetTitle'] is String && (actionsMap['savePresetTitle'] as String).trim().isNotEmpty) {
      savePresetTitle = (actionsMap['savePresetTitle'] as String).trim();
    }
    if (actionsMap['bypassed'] is bool) {
      setBypassed = actionsMap['bypassed'] as bool;
      badges.add(setBypassed ? 'DSP Bypassed' : 'DSP Active');
    }
    if (actionResetFlat) {
      resetFlat = true;
      badges.add('Reset Flat');
    }
    final rawTheme = actionsMap['themeMode']?.toString().trim();
    if (rawTheme == 'cyanSlate' || rawTheme == 'amoledDark' || rawTheme == 'daylightStudio') {
      setThemeModeKey = rawTheme;
      badges.add('Theme: $rawTheme');
    }
    if (actionsMap['autoSwitchByRoute'] is bool) setAutoSwitchByRoute = actionsMap['autoSwitchByRoute'] as bool;
    if (actionsMap['autoSwitchByApp'] is bool) setAutoSwitchByApp = actionsMap['autoSwitchByApp'] as bool;
    if (actionsMap['manualOverrideActive'] is bool) setManualOverride = actionsMap['manualOverrideActive'] as bool;

    // Headroom safety shield whenever gain-affecting DSP settings change
    final hasGainChange = bandSetUpdated ||
        settingsInput.keys.any((k) => gainDspKeys.contains(k) && k != 'bands');
    if (hasGainChange) {
      final estPeak = maxBandGain + (bassEnabled ? math.max(0.0, bassGainDb) : 0.0) + volumeBoostDb;
      final prevPreamp = _clampFinite(studioContext['preampDb'], -20.0, 6.0, 0.0);
      double safePreamp = _clampFinite(
        settingsInput['preampDb'] ?? settingsInput['preamp'] ?? prevPreamp,
        -20.0,
        6.0,
        prevPreamp,
      );
      if (estPeak > 3.0) {
        final minCompensation = -math.min(estPeak * 0.72, 16.0);
        if (safePreamp > minCompensation) {
          safePreamp = double.parse(minCompensation.toStringAsFixed(1));
        }
      }
      if (safePreamp != prevPreamp ||
          settingsInput.containsKey('preampDb') ||
          settingsInput.containsKey('preamp') ||
          estPeak > 3.0) {
        patch['preamp'] = safePreamp;
        badges.add('Preamp: ${safePreamp.toStringAsFixed(1)} dB');
      }

      final prevLimThresh = _clampFinite(studioContext['limiterThresholdDb'], -24.0, -0.5, -1.5);
      final limiterThreshold = _clampFinite(
        settingsInput['limiterThresholdDb'] ?? prevLimThresh,
        -24.0,
        -0.5,
        prevLimThresh,
      );
      final prevLimOn = studioContext['limiterEnabled'] != false;
      final limiterOn = settingsInput['limiterEnabled'] is bool
          ? (settingsInput['limiterEnabled'] as bool || estPeak > 2.0)
          : (estPeak > 2.0 ? true : prevLimOn);
      patch['limiterEnabled'] = limiterOn;
      patch['limiterThresholdDb'] = limiterThreshold;
      if (limiterOn) {
        badges.add('Limiter: ${limiterThreshold.toStringAsFixed(1)} dBFS');
      }
    }
  }

  final replyText = rawReply.isNotEmpty
      ? rawReply
      : (applySettings
          ? 'Applied "$presetName" safely (${badges.take(4).join(", ")}).'
          : 'Done.');

  return AiTuneResult(
    reply: replyText,
    applySettings: applySettings,
    presetName: presetName,
    usedModel: usedModel,
    sanitizedConfigPatch: patch,
    changeBadges: badges,
    autoEqQuery: autoEqQuery,
    savePresetTitle: savePresetTitle,
    setBypassed: setBypassed,
    resetFlat: resetFlat,
    setThemeModeKey: setThemeModeKey,
    setAutoSwitchByRoute: setAutoSwitchByRoute,
    setAutoSwitchByApp: setAutoSwitchByApp,
    setManualOverride: setManualOverride,
  );
}
