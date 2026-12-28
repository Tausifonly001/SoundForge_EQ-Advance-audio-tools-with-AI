/**
 * SoundForge EQ — Universal BYOK OpenAI-Compatible AI Chatbot Engine (Zero Backend)
 * Copyright © 2026 Tausifonly001. All Rights Reserved.
 */

const WEB_AI_PROVIDERS = [
    {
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
        hint: 'Bas apni OpenRouter key dalein — working free model khud select hoga',
        extraHeaders: {
            'X-Title': 'SoundForge EQ Studio',
        },
    },
    {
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
        extraHeaders: {},
    },
    {
        id: 'gemini',
        label: 'Google Gemini',
        baseUrl: 'https://generativelanguage.googleapis.com/v1beta/openai',
        defaultModel: 'gemini-2.5-flash',
        suggestedModels: [
            'gemini-2.5-flash',
            'gemini-2.5-flash-lite',
            'gemini-2.0-flash',
        ],
        hint: 'Bas Google AI Studio key dalein — best Gemini model khud select hoga',
        extraHeaders: {},
    },
    {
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
        extraHeaders: {},
    },
    {
        id: 'custom',
        label: 'Custom OpenAI',
        baseUrl: 'https://api.openai.com/v1',
        defaultModel: 'gpt-4o-mini',
        suggestedModels: ['gpt-4o-mini', 'deepseek-chat'],
        hint: 'Any OpenAI-compatible Base URL (blank Model ID auto-discovers via /models)',
        extraHeaders: {},
    },
];

const AI_VAULT_STORAGE_KEY = 'soundforge_web_ai_vault_v1';
const AI_CHATS_STORAGE_KEY = 'soundforge_web_ai_chats_v1';

// Retired Groq models mapped to Groq's current supported replacements (as of Dec 2026).
const GROQ_MODEL_MIGRATIONS = {
    'llama-3.3-70b-versatile': 'openai/gpt-oss-120b',
    'llama-3.1-8b-instant': 'openai/gpt-oss-20b',
    'meta-llama/llama-4-scout-17b-16e-instruct': 'openai/gpt-oss-120b',
    'qwen/qwen3-32b': 'openai/gpt-oss-120b',
    'qwen/qwen3.6-27b': 'qwen/qwen3.8-27b',
};

function isGroqEndpoint(providerId, baseUrl) {
    if (String(providerId || '').trim().toLowerCase() === 'groq') return true;
    try {
        const u = new URL(String(baseUrl || '').trim());
        return u.hostname.toLowerCase() === 'api.groq.com';
    } catch {
        return false;
    }
}

function isDeprecatedGroqModel(modelId) {
    return Object.prototype.hasOwnProperty.call(GROQ_MODEL_MIGRATIONS, String(modelId || '').trim());
}

function migrateDeprecatedWebAiModel(cfg) {
    const providerId = String(cfg?.providerId || 'openrouter').trim();
    const preset = findWebAiProvider(providerId);
    const baseUrl = String(cfg?.baseUrl || preset.baseUrl).trim();
    const autoSelectModel = typeof cfg?.autoSelectModel === 'boolean' ? cfg.autoSelectModel : providerId !== 'custom';
    const rawModel = String(cfg?.model || '').trim();
    const apiKey = String(cfg?.apiKey || '').trim();

    let model = rawModel || preset.defaultModel;
    let migrated = false;
    let previousModel = null;
    let notice = null;

    if (isGroqEndpoint(providerId, baseUrl) && isDeprecatedGroqModel(rawModel)) {
        const replacement = GROQ_MODEL_MIGRATIONS[rawModel];
        model = replacement;
        migrated = true;
        previousModel = rawModel;
        notice = autoSelectModel
            ? `Saved Groq model "${rawModel}" was shut down and updated to "${replacement}".`
            : `Your manually selected Groq model "${rawModel}" was shut down and switched to "${replacement}". You can change it in Provider & Key.`;
    } else if (autoSelectModel && rawModel === 'allam-2-7b') {
        model = preset.defaultModel;
        migrated = true;
        previousModel = rawModel;
        notice = `Legacy model "${rawModel}" was switched to "${preset.defaultModel}" (Auto-Model).`;
    }

    return {
        config: {
            providerId,
            baseUrl,
            model,
            apiKey,
            autoSelectModel,
        },
        migrated,
        previousModel,
        newModel: migrated ? model : null,
        notice,
    };
}

const WEB_GAIN_BEARING_FILTERS = new Set(['peaking', 'lowshelf', 'highshelf']);

function normalizeChatbotFilterType(raw) {
    if (typeof window.normalizeWebFilterType === 'function') {
        return window.normalizeWebFilterType(raw);
    }
    if (raw === null || raw === undefined || typeof raw === 'boolean' || typeof raw === 'number' || typeof raw === 'object') {
        return 'peaking';
    }
    const compact = String(raw).trim().toLowerCase().replace(/[^a-z]/g, '');
    const map = {
        peaking: 'peaking', peak: 'peaking', pk: 'peaking', bell: 'peaking', parametric: 'peaking', eq: 'peaking',
        lowshelf: 'lowshelf', lshelf: 'lowshelf', ls: 'lowshelf', lsc: 'lowshelf', bassshelf: 'lowshelf',
        highshelf: 'highshelf', hshelf: 'highshelf', hs: 'highshelf', hsc: 'highshelf', trebleshelf: 'highshelf',
        highpass: 'highpass', hp: 'highpass', hpf: 'highpass', lowcut: 'highpass',
        lowpass: 'lowpass', lp: 'lowpass', lpf: 'lowpass', highcut: 'lowpass',
        bandpass: 'bandpass', bp: 'bandpass', bpf: 'bandpass',
        notch: 'notch', bandstop: 'notch', bs: 'notch', bsf: 'notch', br: 'notch',
        allpass: 'allpass', ap: 'allpass', apf: 'allpass',
    };
    return map[compact] || 'peaking';
}

function parseFiniteWebNumber(raw) {
    if (raw === null || raw === undefined || typeof raw === 'boolean' || typeof raw === 'object') return null;
    if (typeof raw === 'string' && raw.trim() === '') return null;
    const n = Number(raw);
    return Number.isFinite(n) ? n : null;
}

function clampFiniteWeb(raw, min, max, fallback) {
    const n = parseFiniteWebNumber(raw);
    if (n === null) return fallback;
    return Math.min(max, Math.max(min, n));
}

function parseValidWebFreq(raw) {
    const n = parseFiniteWebNumber(raw);
    if (n === null || n < 10 || n > 22050) return null;
    return Math.min(20000, Math.max(20, n));
}

function findWebAiProvider(id) {
    return WEB_AI_PROVIDERS.find((p) => p.id === id) || WEB_AI_PROVIDERS[0];
}

function validateSecureWebEndpoint(rawUrl) {
    const trimmed = String(rawUrl || '').trim();
    if (!trimmed) return null;
    try {
        const u = new URL(trimmed);
        const scheme = u.protocol.toLowerCase();
        const host = u.hostname.toLowerCase();
        if (scheme === 'https:') return u;
        if (scheme === 'http:' && (host === 'localhost' || host === '127.0.0.1' || host === '::1')) return u;
        return null;
    } catch {
        return null;
    }
}

function normalizeWebChatCompletionsUrl(rawUrl) {
    const u = validateSecureWebEndpoint(rawUrl);
    if (!u) return null;
    let p = u.pathname.replace(/\/+$/, '');
    if (p.endsWith('/chat/completions')) return `${u.origin}${p}`;
    if (!p) return `${u.origin}/v1/chat/completions`;
    return `${u.origin}${p}/chat/completions`;
}

function normalizeWebModelsUrl(rawUrl) {
    const u = validateSecureWebEndpoint(rawUrl);
    if (!u) return null;
    let p = u.pathname.replace(/\/+$/, '');
    if (p.endsWith('/chat/completions')) p = p.slice(0, -'/chat/completions'.length);
    if (p.endsWith('/models')) return `${u.origin}${p}`;
    if (!p) return `${u.origin}/v1/models`;
    return `${u.origin}${p}/models`;
}

function extractJsonObjectFromWebLlm(rawContent) {
    let text = String(rawContent || '').replace(/<think>[\s\S]*?<\/think>/gi, '').trim();
    const fence = text.match(/```(?:json)?\s*([\s\S]*?)```/i);
    if (fence && fence[1]) text = fence[1].trim();
    const startIdx = text.indexOf('{');
    if (startIdx < 0) {
        throw new Error('AI did not return valid JSON settings. Retrying with next model...');
    }
    let depth = 0, inStr = false, esc = false, endIdx = null;
    for (let i = startIdx; i < text.length; i++) {
        const ch = text[i];
        if (esc) { esc = false; continue; }
        if (ch === '\\' && inStr) { esc = true; continue; }
        if (ch === '"') { inStr = !inStr; continue; }
        if (!inStr) {
            if (ch === '{') depth++;
            if (ch === '}') {
                depth--;
                if (depth === 0) { endIdx = i; break; }
            }
        }
    }
    const slice = endIdx !== null ? text.slice(startIdx, endIdx + 1) : text.slice(startIdx);
    const cleaned = slice.replace(/,\s*([}\]])/g, '$1');
    const parsed = JSON.parse(cleaned);
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
        throw new Error('AI returned non-object JSON payload');
    }
    return parsed;
}

class SoundForgeWebAiChatbot {
    constructor(audioEngine, options = {}) {
        this.audioEngine = audioEngine;
        this.getThemeMode = options.getThemeMode || (() => 'cyanSlate');
        this.setThemeMode = options.setThemeMode || (() => {});
        this.saveLocalPreset = options.saveLocalPreset || (() => {});
        this.getPresetNames = options.getPresetNames || (() => []);
        this.onStateChanged = options.onStateChanged || (() => {});

        this.migrationNotice = null;
        this.config = this.loadVaultConfig();
        this.sessions = [];
        this.activeChatId = '';
        this.lastUsedModel = '';
        this.availableModels = [];
        this.cachedModelsByEndpoint = {};
        this.lastWorkingModels = {};
        this.isBusy = false;
        this.isListening = false;
        this.listeningProgress = null;
        this.lastError = null;
        this.loadChats();
    }

    loadVaultConfig() {
        try {
            const raw = localStorage.getItem(AI_VAULT_STORAGE_KEY);
            if (raw) {
                const j = JSON.parse(raw);
                const result = migrateDeprecatedWebAiModel(j);
                if (result.migrated) {
                    this.migrationNotice = result.notice;
                    try {
                        localStorage.setItem(AI_VAULT_STORAGE_KEY, JSON.stringify(result.config));
                    } catch { }
                }
                return result.config;
            }
        } catch { }
        return {
            providerId: 'openrouter',
            baseUrl: 'https://openrouter.ai/api/v1',
            model: 'openrouter/free',
            apiKey: '',
            autoSelectModel: true,
        };
    }

    dismissMigrationNotice() {
        if (!this.migrationNotice) return;
        this.migrationNotice = null;
        this.onStateChanged();
    }

    saveVaultConfig(next) {
        if (next.providerId !== this.config.providerId || next.baseUrl.trim() !== this.config.baseUrl.trim()) {
            this.lastUsedModel = '';
            this.availableModels = [];
        }
        this.config = { ...next };
        this.lastError = null;
        try {
            localStorage.setItem(AI_VAULT_STORAGE_KEY, JSON.stringify(this.config));
        } catch { }
        this.onStateChanged();
    }

    clearApiKey() {
        this.saveVaultConfig({ ...this.config, apiKey: '' });
    }

    get isConfigReady() {
        return Boolean(
            this.config.apiKey.trim() &&
            normalizeWebChatCompletionsUrl(this.config.baseUrl) &&
            (this.config.autoSelectModel || this.config.model.trim()),
        );
    }

    // ─── Multi-Thread Persistent Chat History ─────────────────────────────────

    loadChats() {
        try {
            const raw = localStorage.getItem(AI_CHATS_STORAGE_KEY);
            if (raw) {
                const parsed = JSON.parse(raw);
                if (Array.isArray(parsed.sessions)) {
                    this.sessions = parsed.sessions.slice(0, 25);
                }
                if (typeof parsed.activeChatId === 'string') {
                    this.activeChatId = parsed.activeChatId;
                }
            }
        } catch { }
        this.ensureActiveSession();
    }

    persistChats() {
        try {
            const trimmed = this.sessions.slice(0, 25).map((s) => ({
                ...s,
                messages: Array.isArray(s.messages) ? s.messages.slice(-60) : [],
            }));
            localStorage.setItem(AI_CHATS_STORAGE_KEY, JSON.stringify({
                activeChatId: this.activeChatId,
                sessions: trimmed,
            }));
        } catch { }
    }

    ensureActiveSession() {
        if (!this.sessions.length) {
            const now = new Date().toISOString();
            const created = {
                id: `chat_${Date.now()}`,
                title: 'New Chat',
                createdAt: now,
                updatedAt: now,
                messages: [],
            };
            this.sessions = [created];
            this.activeChatId = created.id;
            return created;
        }
        const found = this.sessions.find((s) => s.id === this.activeChatId);
        if (found) return found;
        this.activeChatId = this.sessions[0].id;
        return this.sessions[0];
    }

    get activeSession() {
        return this.ensureActiveSession();
    }

    createNewChat() {
        const cur = this.ensureActiveSession();
        if (!cur.messages.length) {
            this.lastError = null;
            this.onStateChanged();
            return cur;
        }
        const now = new Date().toISOString();
        const created = {
            id: `chat_${Date.now()}`,
            title: 'New Chat',
            createdAt: now,
            updatedAt: now,
            messages: [],
        };
        this.sessions = [created, ...this.sessions].slice(0, 25);
        this.activeChatId = created.id;
        this.lastError = null;
        this.persistChats();
        this.onStateChanged();
        return created;
    }

    selectChat(chatId) {
        if (!this.sessions.some((s) => s.id === chatId)) return;
        this.activeChatId = chatId;
        this.lastError = null;
        this.persistChats();
        this.onStateChanged();
    }

    deleteChat(chatId) {
        this.sessions = this.sessions.filter((s) => s.id !== chatId);
        this.ensureActiveSession();
        this.lastError = null;
        this.persistChats();
        this.onStateChanged();
    }

    clearAllChats() {
        this.sessions = [];
        this.ensureActiveSession();
        this.lastError = null;
        this.persistChats();
        this.onStateChanged();
    }

    // ─── Model Filtering, Discovery & Multi-Model Self-Healing Fallback ───────

    static isNonChatModel(id) {
        const l = id.toLowerCase();
        return ['whisper', 'tts', 'orpheus', 'guard', 'safeguard', 'embed', 'moderation', 'rerank', 'dall-e']
            .some((k) => l.includes(k));
    }

    static rankModel(id, preset) {
        const idx = preset.suggestedModels.indexOf(id);
        if (idx >= 0) return idx;
        const l = id.toLowerCase();
        if (l.endsWith(':free')) return 20;
        if (l.includes('gpt-oss-120b') || l.includes('llama-3.3-70b') || l.includes('gemini-2.5') || l.includes('gpt-4o')) return 30;
        if (l.includes('gpt-oss-20b') || l.includes('llama-3.1') || l.includes('qwen') || l.includes('deepseek') || l.includes('mistral')) return 40;
        if (l.startsWith('allam')) return 200;
        return 100;
    }

    buildHeaders(cfg) {
        const preset = findWebAiProvider(cfg.providerId);
        return {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': `Bearer ${cfg.apiKey.trim()}`,
            ...preset.extraHeaders,
        };
    }

    async fetchAvailableModels(overrideCfg = null) {
        const cfg = overrideCfg || this.config;
        if (!cfg.apiKey.trim()) throw new Error('Enter your API key first to fetch models.');
        const uri = normalizeWebModelsUrl(cfg.baseUrl);
        if (!uri) throw new Error('Invalid HTTPS Base URL.');

        const res = await fetch(uri, { method: 'GET', headers: this.buildHeaders(cfg) });
        const text = await res.text();
        if (!res.ok) throw new Error(this.parseError(res.status, text));
        const decoded = JSON.parse(text);
        if (!decoded || !Array.isArray(decoded.data)) return [];
        const preset = findWebAiProvider(cfg.providerId);
        const groqEndpoint = isGroqEndpoint(cfg.providerId, cfg.baseUrl);
        const ids = Array.from(new Set(
            decoded.data
                .map((m) => {
                    let id = (m && m.id ? String(m.id) : '').trim();
                    if (cfg.providerId === 'gemini' && id.startsWith('models/')) id = id.slice('models/'.length);
                    return id;
                })
                .filter((id) => id && !SoundForgeWebAiChatbot.isNonChatModel(id) && !(groqEndpoint && isDeprecatedGroqModel(id))),
        ));
        ids.sort((a, b) => {
            const r = SoundForgeWebAiChatbot.rankModel(a, preset) - SoundForgeWebAiChatbot.rankModel(b, preset);
            return r !== 0 ? r : a.localeCompare(b);
        });
        this.cachedModelsByEndpoint[`${cfg.providerId}|${cfg.baseUrl.trim()}`] = ids;
        this.availableModels = ids;
        this.onStateChanged();
        return ids;
    }

    parseError(status, body) {
        let detail = '';
        try {
            const j = JSON.parse(body);
            if (j.error && j.error.message) detail = j.error.message;
            else if (j.message) detail = j.message;
        } catch { }
        if (status === 401 || status === 403) {
            return `Invalid or unauthorized API key (${status}). ${detail || 'Check your provider key.'}`;
        }
        if (status === 404) return `Endpoint or model not found (404). ${detail}`;
        if (status === 429) return `Rate limit or quota reached (429). ${detail || 'Retrying or try another model.'}`;
        return `AI API error (${status})${detail ? `: ${detail}` : ''}`;
    }

    buildStudioContext(audioAnalysis = null) {
        const ae = this.audioEngine;
        const snap = ae.exportPresetData();
        const analysis = audioAnalysis && typeof audioAnalysis === 'object'
            ? audioAnalysis
            : {
                status: 'not_playing',
                sampledDurationSec: 0,
                message: 'No live audio analysis was captured for this request.',
            };
        return {
            themeMode: this.getThemeMode(),
            bypassed: ae.config.bypassed,
            activeSource: ae.activeSourceType,
            sampleRate: ae.getSampleRate(),
            consoleMode: ae.consoleMode,
            currentFreqs: ae.bands.map((b) => Math.round(b.freq * 10) / 10),
            currentBands: snap.bands,
            preampDb: snap.preamp,
            outputGainLinear: snap.outputGain,
            limiterEnabled: snap.limiterEnabled,
            postEqEnabled: snap.postEqEnabled,
            postEqName: snap.postEqName,
            postEqBandCount: snap.postEqBands.length,
            compressor: snap.compressor,
            mbc: snap.mbc,
            stereo: snap.stereo,
            enhancer: snap.enhancer,
            savedPresetNames: this.getPresetNames(),
            audioAnalysis: analysis,
        };
    }

    buildSystemPrompt(ctx) {
        return `You are SoundForge AI, a conversational audio engineer chatbot built directly into SoundForge EQ Studio (Web Audio 32-Bit DSP).
Respond naturally in the user's language (Hinglish, Hindi, Urdu, English, etc.). You remember the whole chat and can answer audio questions OR tune ANY app setting!

Live Studio Settings & State:
${JSON.stringify(ctx)}

Return ONLY ONE valid JSON object (no commentary outside JSON):
{
  "reply": "Friendly conversational message in user's language (can be multi-paragraph if explaining).",
  "applySettings": true,
  "presetName": "2-4 word profile name",
  "actions": {
    "autoEqQuery": "optional headphone/IEM name e.g. 'Sony WH-1000XM5' or 'clear' to turn off PostEQ",
    "savePresetTitle": "optional preset name to save",
    "bypassed": false,
    "resetFlat": false,
    "themeMode": "cyanSlate | amoledDark | daylightStudio",
    "postEqEnabled": true
  },
  "settings": {
    "consoleMode": "band7 | band10 | band12 | band31 | custom",
    "preampDb": -4.0,
    "outputGain": 1.15,
    "limiterEnabled": true,
    "bassBoost": 6.0,
    "bassCutoffHz": 85,
    "bassQ": 0.8,
    "subRumbleGuard": true,
    "subRumbleHz": 28,
    "trebleAir": 2.0,
    "warmth": 0.2,
    "reverbEnabled": false,
    "reverbSize": "studio",
    "reverbMix": 0.15,
    "compressor": {"enabled": false, "threshold": -18, "ratio": 3.5, "knee": 12, "attack": 0.01, "release": 0.25, "makeup": 0},
    "mbc": {
      "enabled": true,
      "bands": [
        {"enabled": true, "cutoffHz": 220, "threshold": -18, "ratio": 3.5, "postGain": 1.5},
        {"enabled": true, "cutoffHz": 3200, "threshold": -18, "ratio": 3.0, "postGain": 0},
        {"enabled": true, "cutoffHz": 20000, "threshold": -18, "ratio": 2.5, "postGain": 0}
      ]
    },
    "stereo": {"width": 1.2, "balance": 0.0, "crossfeed": 0.25, "mono": false, "swapLR": false},
    "bands": [{"freq": 32, "gain": 4.0, "Q": 1.4, "type": "peaking"}]
  }
}

Rules:
- If user only asks a question (no tuning requested), set "applySettings": false and omit "settings"/"actions".
- Build on current live settings without wiping unrelated user preferences.
- Valid band filter "type" values on Web Audio: "peaking", "lowshelf", "highshelf", "highpass", "lowpass", "bandpass", "notch", "allpass" (use gain: 0 for pass/notch/allpass filters).
- Keep EQ bands in [-18, +18] dB, Q in [0.35, 12.0], bassBoost in [-18, +18] dB, preampDb negative enough to prevent clipping, limiterEnabled: true on heavy boosts.
- Live audio analysis (audioAnalysis in the context above):
  - If audioAnalysis.status === "ok", use the provided ~10s local summary numbers for input (preAnalyser) and output (postAnalyser) — peakDb, rmsDb, crestFactorDb, and the 9 region levels (20-60Hz .. 8-20kHz, dBFS) — to guide tuning and explain what changed between input and output. Raw audio is never uploaded.
  - If audioAnalysis.status is "not_playing" or "silent" (or input/output measurements are missing or marked silent), NEVER claim you heard the audio and NEVER invent measurements. Briefly note that no live audio signal was measured, and base your answer only on the prompt and current DSP settings.`;
    }

    async sendMessage(promptText, overrideCfg = null, options = {}) {
        const trimmed = String(promptText || '').trim();
        if (!trimmed) throw new Error('Write a message or tuning request first.');
        const cfg = overrideCfg || this.config;
        if (!cfg.apiKey.trim()) throw new Error('Add your API key first (OpenRouter, Groq, Gemini, OpenCode, or Custom).');
        const uri = normalizeWebChatCompletionsUrl(cfg.baseUrl);
        if (!uri) throw new Error('Enter a valid HTTPS OpenAI-compatible Base URL.');

        const session = this.activeSession;
        const prior = [...session.messages];
        const now = new Date().toISOString();
        const userMsg = {
            id: `u_${Date.now()}`,
            role: 'user',
            text: trimmed,
            timestamp: now,
        };
        if (session.title === 'New Chat' && prior.length === 0) {
            session.title = trimmed.length > 38 ? `${trimmed.slice(0, 38)}...` : trimmed;
        }
        session.messages.push(userMsg);
        session.updatedAt = now;
        this.persistChats();

        this.isBusy = true;
        this.lastError = null;
        this.onStateChanged();

        try {
            let audioAnalysis = {
                status: 'not_playing',
                sampledDurationSec: 0,
                message: 'No audio is currently playing (stopped or paused). No input/output measurements were captured.',
            };
            const ae = this.audioEngine;
            if (ae && typeof ae.isAudioActivelyPlaying === 'function' && ae.isAudioActivelyPlaying() && typeof ae.sampleAudioSummary === 'function') {
                const durationMs = Number.isFinite(options.listenDurationMs) ? options.listenDurationMs : 10000;
                const intervalMs = Number.isFinite(options.listenIntervalMs) ? options.listenIntervalMs : 200;
                const totalSec = Math.max(1, Math.round(durationMs / 1000));
                let lastElapsedSec = -1;
                this.isListening = true;
                this.listeningProgress = { elapsedSec: 0, durationSec: totalSec };
                this.onStateChanged();
                try {
                    audioAnalysis = await ae.sampleAudioSummary({
                        durationMs,
                        intervalMs,
                        onProgress: (p) => {
                            const sec = Math.min(totalSec, Math.floor(p.elapsedMs / 1000));
                            if (sec !== lastElapsedSec) {
                                lastElapsedSec = sec;
                                this.listeningProgress = { elapsedSec: sec, durationSec: totalSec };
                                this.onStateChanged();
                            }
                        },
                    });
                } finally {
                    this.isListening = false;
                    this.listeningProgress = null;
                    this.onStateChanged();
                }
            }

            const studioCtx = this.buildStudioContext(audioAnalysis);
            const messages = this.buildChatMessages(studioCtx, prior, trimmed);

            const candidates = this.buildCandidates(cfg);
            let fetchedLive = false;
            if (!candidates.length) {
                fetchedLive = true;
                try {
                    const live = await this.fetchAvailableModels(cfg);
                    candidates.push(...live);
                } catch { }
                if (!candidates.length) {
                    throw new Error('Could not auto-detect a working model. Open Advanced and pick a Model ID.');
                }
            }

            const cacheKey = `${cfg.providerId}|${cfg.baseUrl.trim()}`;
            const tried = new Set();
            let lastErr = null;
            let result = null;

            for (let i = 0; i < candidates.length && tried.size < 5; i++) {
                const modelId = candidates[i];
                if (tried.has(modelId)) continue;
                tried.add(modelId);
                try {
                    result = await this.tryModelOnce(uri, cfg, modelId, messages, studioCtx);
                    this.lastWorkingModels[cacheKey] = modelId;
                    this.lastUsedModel = modelId;
                    if (cfg.autoSelectModel && this.config.model !== modelId) {
                        this.config.model = modelId;
                        try { localStorage.setItem(AI_VAULT_STORAGE_KEY, JSON.stringify(this.config)); } catch { }
                    }
                    break;
                } catch (err) {
                    lastErr = err;
                    if (err.isAuthError || !cfg.autoSelectModel) throw err;
                    if (!fetchedLive) {
                        fetchedLive = true;
                        try {
                            const live = await this.fetchAvailableModels(cfg);
                            live.forEach((m) => {
                                if (cfg.providerId === 'openrouter' && !m.endsWith(':free') && m !== 'openrouter/free') return;
                                if (!candidates.includes(m)) candidates.push(m);
                            });
                            if (cfg.providerId === 'openrouter') {
                                live.forEach((m) => { if (!candidates.includes(m)) candidates.push(m); });
                            }
                        } catch { }
                    }
                }
            }

            if (!result) throw lastErr || new Error('All auto-selected models failed.');

            const appliedBadges = this.applyResultToStudio(result);
            const assistantMsg = {
                id: `a_${Date.now()}`,
                role: 'assistant',
                text: result.reply,
                usedModel: result.usedModel,
                appliedPresetName: result.applySettings ? result.presetName : null,
                appliedChanges: appliedBadges,
                timestamp: new Date().toISOString(),
            };
            session.messages.push(assistantMsg);
            session.updatedAt = assistantMsg.timestamp;
            if (session.messages.length > 60) session.messages = session.messages.slice(-60);
            this.persistChats();
            return result;
        } catch (err) {
            this.lastError = err.message || String(err);
            throw err;
        } finally {
            this.isListening = false;
            this.listeningProgress = null;
            this.isBusy = false;
            this.onStateChanged();
        }
    }

    buildChatMessages(studioCtx, priorMessages, currentPrompt) {
        const clean = priorMessages.filter((m) => m.text && m.text.trim());
        const windowSize = 16;
        const older = clean.length > windowSize ? clean.slice(0, clean.length - windowSize) : [];
        const recent = clean.length > windowSize ? clean.slice(-windowSize) : clean;

        const out = [{ role: 'system', content: this.buildSystemPrompt(studioCtx) }];
        if (older.length) {
            const digest = older.slice(0, 12).map((m) => {
                const s = m.text.replace(/\s+/g, ' ').slice(0, 90);
                return `${m.role === 'user' ? 'U' : 'A'}: ${s}`;
            }).join(' | ');
            out.push({ role: 'system', content: `Earlier chat memory digest (${older.length} older msgs): ${digest}` });
        }
        recent.forEach((m) => {
            if (m.role === 'user') {
                out.push({ role: 'user', content: m.text });
            } else {
                const tag = Array.isArray(m.appliedChanges) && m.appliedChanges.length
                    ? ` [Applied: ${m.appliedChanges.join(', ')}]`
                    : '';
                out.push({ role: 'assistant', content: `${m.text}${tag}` });
            }
        });
        out.push({ role: 'user', content: currentPrompt });
        return out;
    }

    buildCandidates(cfg) {
        const preset = findWebAiProvider(cfg.providerId);
        const groqEndpoint = isGroqEndpoint(cfg.providerId, cfg.baseUrl);
        const key = `${cfg.providerId}|${cfg.baseUrl.trim()}`;
        if (!cfg.autoSelectModel && cfg.model.trim()) return [cfg.model.trim()];
        const seen = new Set();
        const out = [];
        const add = (m) => {
            const t = String(m || '').trim();
            if (t && !SoundForgeWebAiChatbot.isNonChatModel(t) && !(groqEndpoint && isDeprecatedGroqModel(t)) && !seen.has(t)) {
                seen.add(t);
                out.push(t);
            }
        };
        add(this.lastWorkingModels[key]);
        if (cfg.providerId === 'custom' && cfg.model.trim()) add(cfg.model);
        preset.suggestedModels.forEach(add);
        (this.cachedModelsByEndpoint[key] || []).forEach((m) => {
            if (cfg.providerId === 'openrouter' && !m.endsWith(':free') && m !== 'openrouter/free') return;
            add(m);
        });
        return out;
    }

    async tryModelOnce(uri, cfg, modelId, messages, studioCtx) {
        const payload = {
            model: modelId,
            temperature: 0.25,
            max_tokens: 2400,
            messages,
        };
        let res = await fetch(uri, {
            method: 'POST',
            headers: this.buildHeaders(cfg),
            body: JSON.stringify({ ...payload, response_format: { type: 'json_object' } }),
        });
        if (res.status === 400 || res.status === 422) {
            res = await fetch(uri, {
                method: 'POST',
                headers: this.buildHeaders(cfg),
                body: JSON.stringify(payload),
            });
        }
        const bodyText = await res.text();
        if (!res.ok) {
            const err = new Error(this.parseError(res.status, bodyText));
            err.isAuthError = res.status === 401 || res.status === 403;
            throw err;
        }
        const decoded = JSON.parse(bodyText);
        const msg = decoded && decoded.choices && decoded.choices[0] && decoded.choices[0].message;
        const content = typeof msg?.content === 'string'
            ? msg.content
            : Array.isArray(msg?.content)
                ? msg.content.map((p) => p?.text || '').join('\n')
                : '';
        if (!content.trim()) throw new Error('Empty model response');
        const rawJson = extractJsonObjectFromWebLlm(content);
        return this.sanitizeResponse(rawJson, studioCtx, modelId);
    }

    sanitizeResponse(raw, ctx, usedModel) {
        const s = { ...raw, ...(raw.settings && typeof raw.settings === 'object' && !Array.isArray(raw.settings) ? raw.settings : {}) };
        const a = raw.actions && typeof raw.actions === 'object' && !Array.isArray(raw.actions) ? raw.actions : raw;
        const reply = String(raw.reply || raw.summary || raw.message || '').trim() || 'Done.';
        const presetName = String(raw.presetName || 'AI Studio Profile').trim().slice(0, 36);

        const gainDspKeys = new Set([
            'consoleMode', 'bands', 'preampDb', 'preamp', 'outputGain', 'volumeBoostDb',
            'limiterEnabled', 'bassBoost', 'bassGainDb', 'bassEnabled', 'bassCutoffHz', 'bassQ',
            'subRumbleGuard', 'subRumbleHz', 'trebleAir', 'warmth',
        ]);
        const dspKeys = [
            'consoleMode', 'bands', 'preampDb', 'preamp', 'outputGain', 'volumeBoostDb', 'limiterEnabled',
            'bassBoost', 'bassGainDb', 'bassEnabled', 'bassCutoffHz', 'bassShape', 'bassQ',
            'subRumbleGuard', 'subRumbleHz', 'trebleAir', 'warmth',
            'reverbEnabled', 'reverbSize', 'reverbMix', 'compressor', 'compressorEnabled',
            'mbc', 'mbcEnabled', 'mbcBands', 'stereo', 'balance', 'postEqEnabled',
        ];
        const actionKeys = ['autoEqQuery', 'savePresetTitle', 'bypassed', 'resetFlat', 'themeMode', 'postEqEnabled'];
        const hasDspKeys = dspKeys.some((k) => k in s);
        const hasChanges = hasDspKeys || actionKeys.some((k) => k in a);
        const explicitlyDisabled = raw.applySettings === false;
        const applySettings = !explicitlyDisabled && (raw.applySettings === true || hasChanges);

        const patch = {};
        const badges = [];
        let maxBandGain = 0;
        let bandSetUpdated = false;
        const actionResetFlat = a.resetFlat === true;

        if (applySettings) {
            if (!actionResetFlat && Array.isArray(ctx.currentBands)) {
                for (const rawB of ctx.currentBands) {
                    if (!rawB || typeof rawB !== 'object' || Array.isArray(rawB)) continue;
                    const t = normalizeChatbotFilterType(rawB.type);
                    if (rawB.enabled !== false && WEB_GAIN_BEARING_FILTERS.has(t)) {
                        maxBandGain = Math.max(maxBandGain, clampFiniteWeb(rawB.gain, -18, 18, 0));
                    }
                }
            }

            const prevMode = ctx.consoleMode || 'band10';
            const reqMode = typeof s.consoleMode === 'string' && ['band7', 'band10', 'band12', 'band31', 'custom'].includes(s.consoleMode)
                ? s.consoleMode
                : prevMode;
            if (typeof s.consoleMode === 'string' && reqMode !== prevMode) badges.push(`Console: ${reqMode}`);
            patch.consoleMode = reqMode;

            const freqs = window.CONSOLE_FREQS?.[reqMode] || ctx.currentFreqs || window.DEFAULT_FREQUENCIES;
            if (Array.isArray(s.bands) && s.bands.length) {
                const rawList = s.bands.filter((b) => b && typeof b === 'object' && !Array.isArray(b)).slice(0, 35);
                const validIncoming = [];
                for (const item of rawList) {
                    const freq = parseValidWebFreq(item.freq);
                    if (freq === null) continue;
                    const type = normalizeChatbotFilterType(item.type);
                    const gain = WEB_GAIN_BEARING_FILTERS.has(type)
                        ? clampFiniteWeb(item.gain, -18, 18, 0)
                        : 0;
                    const q = clampFiniteWeb(item.Q ?? item.q, 0.35, 12.0, 1.41);
                    const enabled = item.enabled !== false;
                    validIncoming.push({
                        freq,
                        gain: Math.round(gain * 10) / 10,
                        Q: Math.round(q * 100) / 100,
                        type,
                        enabled,
                    });
                }

                if (validIncoming.length > 0) {
                    bandSetUpdated = true;
                    maxBandGain = 0;

                    if (reqMode !== 'custom' && Array.isArray(freqs) && freqs.length) {
                        const slotAssign = new Map();
                        const slotDist = new Map();
                        for (const item of validIncoming) {
                            let bestIdx = -1;
                            let bestDist = Infinity;
                            for (let i = 0; i < freqs.length; i++) {
                                const d = Math.abs(Math.log(item.freq) - Math.log(freqs[i]));
                                if (d < bestDist) { bestDist = d; bestIdx = i; }
                            }
                            if (bestIdx >= 0 && bestDist < 0.7) {
                                if (!slotDist.has(bestIdx) || bestDist < slotDist.get(bestIdx)) {
                                    slotDist.set(bestIdx, bestDist);
                                    slotAssign.set(bestIdx, item);
                                }
                            }
                        }

                        const preserveUntouched = reqMode === prevMode
                            && !actionResetFlat
                            && validIncoming.length < freqs.length
                            && Array.isArray(ctx.currentBands)
                            && ctx.currentBands.length === freqs.length;
                        const existingBands = preserveUntouched ? ctx.currentBands : [];

                        patch.bands = freqs.map((tf, i) => {
                            const assigned = slotAssign.get(i);
                            let g = 0;
                            let q = 1.41;
                            let type = 'peaking';
                            let enabled = true;
                            if (assigned) {
                                g = assigned.gain;
                                q = assigned.Q;
                                type = assigned.type;
                                enabled = assigned.enabled;
                            } else if (preserveUntouched && existingBands[i] && typeof existingBands[i] === 'object') {
                                const prev = existingBands[i];
                                type = normalizeChatbotFilterType(prev.type);
                                g = WEB_GAIN_BEARING_FILTERS.has(type) ? clampFiniteWeb(prev.gain, -18, 18, 0) : 0;
                                q = clampFiniteWeb(prev.Q ?? prev.q, 0.35, 12.0, 1.41);
                                enabled = prev.enabled !== false;
                            }
                            if (enabled && WEB_GAIN_BEARING_FILTERS.has(type)) {
                                maxBandGain = Math.max(maxBandGain, g);
                            }
                            return {
                                id: `ai-${reqMode}-${i + 1}`,
                                freq: tf,
                                gain: Math.round(g * 10) / 10,
                                Q: Math.round(q * 100) / 100,
                                type,
                                enabled,
                                solo: false,
                            };
                        });
                    } else {
                        patch.consoleMode = 'custom';
                        patch.bands = validIncoming.map((b, i) => {
                            if (b.enabled && WEB_GAIN_BEARING_FILTERS.has(b.type)) {
                                maxBandGain = Math.max(maxBandGain, b.gain);
                            }
                            return {
                                id: `ai-custom-${i + 1}`,
                                freq: b.freq,
                                gain: b.gain,
                                Q: b.Q,
                                type: b.type,
                                enabled: b.enabled,
                                solo: false,
                            };
                        });
                    }
                    badges.push(`EQ: ${patch.bands.length} bands`);
                }
            } else if (actionResetFlat) {
                maxBandGain = 0;
            }

            const prevEnh = ctx.enhancer && typeof ctx.enhancer === 'object' ? ctx.enhancer : {};
            const bassVal = s.bassBoost !== undefined ? s.bassBoost : s.bassGainDb;
            const parsedBass = parseFiniteWebNumber(bassVal);
            const enh = {};
            if (s.bassEnabled === false && bassVal === undefined) {
                enh.bassBoost = 0;
                badges.push('Bass: Off');
            } else if (parsedBass !== null) {
                const clampedBass = Math.min(18, Math.max(-18, parsedBass));
                enh.bassBoost = s.bassEnabled === false ? 0 : clampedBass;
                badges.push(enh.bassBoost === 0 && s.bassEnabled === false ? 'Bass: Off' : `Bass: ${enh.bassBoost >= 0 ? '+' : ''}${enh.bassBoost.toFixed(1)} dB`);
            }
            const parsedBassCut = parseFiniteWebNumber(s.bassCutoffHz);
            if (parsedBassCut !== null) enh.bassCutoffHz = Math.min(250, Math.max(25, parsedBassCut));
            const parsedBassQ = parseFiniteWebNumber(s.bassQ);
            if (parsedBassQ !== null) enh.bassQ = Math.min(2.5, Math.max(0.4, parsedBassQ));
            if (typeof s.subRumbleGuard === 'boolean') {
                enh.subRumbleGuard = s.subRumbleGuard;
                badges.push(`Rumble Guard: ${s.subRumbleGuard ? 'ON' : 'Off'}`);
            }
            const parsedRumbleHz = parseFiniteWebNumber(s.subRumbleHz);
            if (parsedRumbleHz !== null) enh.subRumbleHz = Math.min(65, Math.max(18, parsedRumbleHz));
            const parsedAir = parseFiniteWebNumber(s.trebleAir);
            if (parsedAir !== null) {
                enh.trebleAir = Math.min(12, Math.max(0, parsedAir));
                badges.push(`Air: +${enh.trebleAir.toFixed(1)} dB`);
            }
            const parsedWarmth = parseFiniteWebNumber(s.warmth);
            if (parsedWarmth !== null) {
                enh.warmth = Math.min(1, Math.max(0, parsedWarmth));
                badges.push(`Warmth: ${Math.round(enh.warmth * 100)}%`);
            }
            if (typeof s.reverbEnabled === 'boolean') enh.reverbEnabled = s.reverbEnabled;
            if (['booth', 'studio', 'hall'].includes(s.reverbSize)) enh.reverbSize = s.reverbSize;
            const parsedRevMix = parseFiniteWebNumber(s.reverbMix);
            if (parsedRevMix !== null) enh.reverbMix = Math.min(1, Math.max(0, parsedRevMix));
            if (Object.keys(enh).length) patch.enhancer = enh;

            const st = {};
            if (s.stereo && typeof s.stereo === 'object' && !Array.isArray(s.stereo)) {
                const rawSt = s.stereo;
                const w = parseFiniteWebNumber(rawSt.width);
                const b = parseFiniteWebNumber(rawSt.balance);
                const cf = parseFiniteWebNumber(rawSt.crossfeed);
                if (w !== null) st.width = Math.min(2.0, Math.max(0, w));
                if (b !== null) st.balance = Math.min(1, Math.max(-1, b));
                if (cf !== null) st.crossfeed = Math.min(1, Math.max(0, cf));
                if (typeof rawSt.mono === 'boolean') st.mono = rawSt.mono;
                if (typeof rawSt.swapLR === 'boolean') st.swapLR = rawSt.swapLR;
            }
            const flatBal = parseFiniteWebNumber(s.balance);
            if (flatBal !== null && !('balance' in st)) {
                st.balance = Math.min(1, Math.max(-1, flatBal));
            }
            if (Object.keys(st).length) {
                patch.stereo = st;
                badges.push('Stereo Stage');
            }

            const prevComp = ctx.compressor && typeof ctx.compressor === 'object' ? ctx.compressor : {};
            if ((s.compressor && typeof s.compressor === 'object' && !Array.isArray(s.compressor)) || typeof s.compressorEnabled === 'boolean') {
                const rawC = s.compressor && typeof s.compressor === 'object' && !Array.isArray(s.compressor) ? s.compressor : {};
                const compPatch = {};
                if (typeof rawC.enabled === 'boolean') compPatch.enabled = rawC.enabled;
                else if (typeof s.compressorEnabled === 'boolean') compPatch.enabled = s.compressorEnabled;
                if ('threshold' in rawC || 'thresholdDb' in rawC) compPatch.threshold = clampFiniteWeb(rawC.threshold ?? rawC.thresholdDb, -60, 0, clampFiniteWeb(prevComp.threshold, -60, 0, -18));
                if ('ratio' in rawC) compPatch.ratio = clampFiniteWeb(rawC.ratio, 1, 20, clampFiniteWeb(prevComp.ratio, 1, 20, 3.5));
                if ('knee' in rawC || 'kneeDb' in rawC) compPatch.knee = clampFiniteWeb(rawC.knee ?? rawC.kneeDb, 0, 40, clampFiniteWeb(prevComp.knee, 0, 40, 12));
                if ('makeup' in rawC || 'makeupDb' in rawC) compPatch.makeup = clampFiniteWeb(rawC.makeup ?? rawC.makeupDb, -12, 24, clampFiniteWeb(prevComp.makeup, -12, 24, 0));
                if ('attack' in rawC) compPatch.attack = clampFiniteWeb(rawC.attack, 0.001, 0.5, clampFiniteWeb(prevComp.attack, 0.001, 0.5, 0.01));
                else if ('attackMs' in rawC) compPatch.attack = clampFiniteWeb(parseFiniteWebNumber(rawC.attackMs) !== null ? Number(rawC.attackMs) / 1000 : null, 0.001, 0.5, clampFiniteWeb(prevComp.attack, 0.001, 0.5, 0.01));
                if ('release' in rawC) compPatch.release = clampFiniteWeb(rawC.release, 0.02, 1.0, clampFiniteWeb(prevComp.release, 0.02, 1.0, 0.25));
                else if ('releaseMs' in rawC) compPatch.release = clampFiniteWeb(parseFiniteWebNumber(rawC.releaseMs) !== null ? Number(rawC.releaseMs) / 1000 : null, 0.02, 1.0, clampFiniteWeb(prevComp.release, 0.02, 1.0, 0.25));
                if (Object.keys(compPatch).length) {
                    patch.compressor = compPatch;
                    const effCompOn = 'enabled' in compPatch ? compPatch.enabled : Boolean(prevComp.enabled);
                    badges.push(`Comp: ${effCompOn ? 'ON' : 'Off'}`);
                }
            }

            const prevMbc = ctx.mbc && typeof ctx.mbc === 'object' ? ctx.mbc : {};
            const rawMbcObj = s.mbc && typeof s.mbc === 'object' && !Array.isArray(s.mbc) ? s.mbc : null;
            const rawMbcEnabled = rawMbcObj?.enabled !== undefined ? rawMbcObj.enabled : s.mbcEnabled;
            const rawMbcBands = Array.isArray(rawMbcObj?.bands) ? rawMbcObj.bands : (Array.isArray(s.mbcBands) ? s.mbcBands : null);
            if (typeof rawMbcEnabled === 'boolean' || (rawMbcBands && rawMbcBands.length >= 3)) {
                const prevBands = Array.isArray(prevMbc.bands) ? prevMbc.bands : [];
                const mbcPatch = {};
                if (typeof rawMbcEnabled === 'boolean') mbcPatch.enabled = rawMbcEnabled;
                if (rawMbcBands && rawMbcBands.length >= 3) {
                    const rawB1 = rawMbcBands[1] && typeof rawMbcBands[1] === 'object' ? rawMbcBands[1] : {};
                    const rawB0 = rawMbcBands[0] && typeof rawMbcBands[0] === 'object' ? rawMbcBands[0] : {};
                    const def1 = clampFiniteWeb(prevBands[1]?.cutoffHz, 300, 12000, 3200);
                    const b1Cut = clampFiniteWeb(rawB1.cutoffHz, 300, 12000, def1);
                    const def0 = clampFiniteWeb(prevBands[0]?.cutoffHz, 60, b1Cut - 150, 220);
                    const b0Cut = clampFiniteWeb(rawB0.cutoffHz, 60, b1Cut - 150, def0);
                    const cuts = [b0Cut, b1Cut, 20000];
                    mbcPatch.bands = [0, 1, 2].map((i) => {
                        const rawB = rawMbcBands[i] && typeof rawMbcBands[i] === 'object' && !Array.isArray(rawMbcBands[i]) ? rawMbcBands[i] : {};
                        const prevB = prevBands[i] && typeof prevBands[i] === 'object' ? prevBands[i] : {};
                        const rawAtkMs = parseFiniteWebNumber(rawB.attackMs);
                        const rawRelMs = parseFiniteWebNumber(rawB.releaseMs);
                        return {
                            enabled: rawB.enabled !== undefined ? Boolean(rawB.enabled) : (prevB.enabled !== false),
                            cutoffHz: cuts[i],
                            threshold: clampFiniteWeb(rawB.threshold ?? rawB.thresholdDb, -60, 0, clampFiniteWeb(prevB.threshold, -60, 0, -18)),
                            ratio: clampFiniteWeb(rawB.ratio, 1, 20, clampFiniteWeb(prevB.ratio, 1, 20, 3.0)),
                            knee: clampFiniteWeb(rawB.knee ?? rawB.kneeDb, 0, 40, clampFiniteWeb(prevB.knee, 0, 40, 8)),
                            attack: 'attack' in rawB
                                ? clampFiniteWeb(rawB.attack, 0.001, 0.5, clampFiniteWeb(prevB.attack, 0.001, 0.5, 0.012))
                                : (rawAtkMs !== null ? clampFiniteWeb(rawAtkMs / 1000, 0.001, 0.5, 0.012) : clampFiniteWeb(prevB.attack, 0.001, 0.5, 0.012)),
                            release: 'release' in rawB
                                ? clampFiniteWeb(rawB.release, 0.02, 1.0, clampFiniteWeb(prevB.release, 0.02, 1.0, 0.2))
                                : (rawRelMs !== null ? clampFiniteWeb(rawRelMs / 1000, 0.02, 1.0, 0.2) : clampFiniteWeb(prevB.release, 0.02, 1.0, 0.2)),
                            postGain: clampFiniteWeb(rawB.postGain ?? rawB.postGainDb, -18, 18, clampFiniteWeb(prevB.postGain, -18, 18, 0)),
                        };
                    });
                }
                patch.mbc = mbcPatch;
                const effMbcOn = 'enabled' in mbcPatch ? mbcPatch.enabled : Boolean(prevMbc.enabled);
                badges.push(mbcPatch.bands ? '3-Band MBC tuned' : `3-Band MBC: ${effMbcOn ? 'ON' : 'Off'}`);
            }

            if (s.outputGain !== undefined) {
                const prevOut = clampFiniteWeb(ctx.outputGainLinear, 0.1, 2.0, 1.0);
                const parsedOut = parseFiniteWebNumber(s.outputGain);
                if (parsedOut !== null) {
                    patch.outputGain = Math.min(2.0, Math.max(0.1, parsedOut));
                    badges.push(`Master Gain: ${Math.round(patch.outputGain * 100)}%`);
                } else {
                    patch.outputGain = prevOut;
                }
            } else if (s.volumeBoostDb !== undefined) {
                const parsedVol = parseFiniteWebNumber(s.volumeBoostDb);
                if (parsedVol !== null) {
                    const db = Math.max(0, Math.min(6, parsedVol));
                    patch.outputGain = Math.min(2.0, Math.pow(10, db / 20));
                    badges.push(`Vol Boost: +${db.toFixed(1)} dB`);
                }
            }

            const hasGainChange = bandSetUpdated || Object.keys(s).some((k) => gainDspKeys.has(k) && k !== 'bands');
            if (hasGainChange) {
                const bassPeak = Math.max(0, enh.bassBoost !== undefined ? enh.bassBoost : clampFiniteWeb(prevEnh.bassBoost, -18, 18, 0));
                const airPeak = Math.max(0, enh.trebleAir !== undefined ? enh.trebleAir : clampFiniteWeb(prevEnh.trebleAir, 0, 12, 0)) * 0.5;
                const effOutGain = patch.outputGain !== undefined ? patch.outputGain : clampFiniteWeb(ctx.outputGainLinear, 0.1, 2.0, 1.0);
                const outBoostDb = effOutGain > 1.0 ? 20 * Math.log10(effOutGain) : 0;
                const estPeak = maxBandGain + bassPeak + airPeak + outBoostDb;

                const prevPreamp = clampFiniteWeb(ctx.preampDb, -20, 6, 0);
                const rawPreamp = s.preampDb !== undefined ? s.preampDb : s.preamp;
                let safePreamp = rawPreamp !== undefined ? clampFiniteWeb(rawPreamp, -20, 6, prevPreamp) : prevPreamp;
                if (estPeak > 3.0) {
                    const minComp = -Math.min(estPeak * 0.72, 16);
                    if (safePreamp > minComp) safePreamp = Math.round(minComp * 10) / 10;
                }
                if (safePreamp !== prevPreamp || rawPreamp !== undefined || estPeak > 3.0) {
                    patch.preamp = safePreamp;
                    badges.push(`Preamp: ${safePreamp.toFixed(1)} dB`);
                }

                const prevLimOn = ctx.limiterEnabled !== false;
                const effLimOn = typeof s.limiterEnabled === 'boolean'
                    ? (s.limiterEnabled || estPeak > 2.0)
                    : (estPeak > 2.0 ? true : prevLimOn);
                patch.limiterEnabled = effLimOn;
                if (effLimOn) badges.push('Limiter: ON');
            }
        }

        return {
            reply,
            applySettings,
            presetName,
            usedModel,
            patch,
            badges,
            actions: {
                autoEqQuery: typeof a.autoEqQuery === 'string' && a.autoEqQuery.trim() ? a.autoEqQuery.trim() : null,
                savePresetTitle: typeof a.savePresetTitle === 'string' && a.savePresetTitle.trim() ? a.savePresetTitle.trim() : null,
                bypassed: typeof a.bypassed === 'boolean' ? a.bypassed : null,
                resetFlat: actionResetFlat,
                themeMode: ['cyanSlate', 'amoledDark', 'daylightStudio'].includes(a.themeMode) ? a.themeMode : null,
                postEqEnabled: typeof a.postEqEnabled === 'boolean' ? a.postEqEnabled : null,
            },
        };
    }

    applyResultToStudio(result) {
        if (!result.applySettings) return [];
        const ae = this.audioEngine;
        const rollbackSnap = ae.exportPresetData();
        const rollbackTheme = this.getThemeMode();
        ae.recordUndoImmediate();
        const badges = [...result.badges];

        try {
            if (result.actions.resetFlat) {
                ae.resetEQ();
                badges.push('Reset Flat');
            }
            if (Object.keys(result.patch).length) {
                ae.applyPreset(result.patch, { recordUndo: false });
            }
            if (result.actions.bypassed !== null) {
                ae.setBypass(result.actions.bypassed);
                badges.push(result.actions.bypassed ? 'DSP Bypassed' : 'DSP Active');
            }
            if (result.actions.postEqEnabled !== null) {
                ae.setPostEqEnabled(result.actions.postEqEnabled, { recordUndo: false });
                badges.push(`PostEQ: ${result.actions.postEqEnabled ? 'ON' : 'Off'}`);
            }
            if (result.actions.autoEqQuery) {
                const q = result.actions.autoEqQuery.toLowerCase();
                if (q === 'clear' || q === 'off' || q === 'none') {
                    ae.clearPostEqLayer({ recordUndo: false });
                    badges.push('PostEQ Cleared');
                } else if (typeof window.searchAutoEqCatalog === 'function') {
                    const matches = window.searchAutoEqCatalog(result.actions.autoEqQuery);
                    if (matches.length) {
                        ae.applyToCorrectionLayer(matches[0].displayName, matches[0].toDspConfig(), { recordUndo: false });
                        badges.push(`AutoEQ: ${matches[0].displayName}`);
                    }
                }
            }
            if (result.actions.themeMode) {
                this.setThemeMode(result.actions.themeMode);
                badges.push(`Theme: ${result.actions.themeMode}`);
            }

            // Post-patch headroom guard using exact combined response (stays in the single undo step).
            const hasHeadroomRelevantChange = result.actions.resetFlat
                || result.actions.postEqEnabled !== null
                || Boolean(result.actions.autoEqQuery)
                || ['bands', 'consoleMode', 'preamp', 'outputGain', 'enhancer', 'compressor', 'mbc', 'limiterEnabled']
                    .some((k) => k in result.patch);
            if (hasHeadroomRelevantChange && !ae.config.bypassed) {
                const preTrimPeakDb = ae.computeEstimatedPeakDb();
                if (preTrimPeakDb > 0.0) {
                    const minPreamp = typeof window.MIN_PREAMP === 'number' ? window.MIN_PREAMP : -24;
                    const neededDrop = Math.ceil(preTrimPeakDb * 10) / 10;
                    const safePreamp = Math.max(minPreamp, Math.round((ae.config.preamp - neededDrop) * 10) / 10);
                    if (safePreamp < ae.config.preamp) {
                        ae.setPreamp(safePreamp);
                        for (let i = badges.length - 1; i >= 0; i--) {
                            if (badges[i].startsWith('Preamp:')) badges.splice(i, 1);
                        }
                        badges.push(`Preamp: ${safePreamp.toFixed(1)} dB`);
                    }
                    if (preTrimPeakDb > 2.0 && !ae.config.limiterEnabled) {
                        ae.setLimiterEnabled(true);
                        if (!badges.includes('Limiter: ON')) badges.push('Limiter: ON');
                    }
                }
            }

            if (result.actions.savePresetTitle) {
                this.saveLocalPreset(result.actions.savePresetTitle, ae.exportPresetData());
                badges.push(`Saved: ${result.actions.savePresetTitle}`);
            }
            ae._lastUndoCheckpoint = ae.exportPresetData();
            return Array.from(new Set(badges));
        } catch (err) {
            ae.applyPreset(rollbackSnap, { recordUndo: false });
            this.setThemeMode(rollbackTheme);
            if (ae.undoStack.length > 0) ae.undoStack.pop();
            throw err;
        }
    }
}

window.WEB_AI_PROVIDERS = WEB_AI_PROVIDERS;
window.GROQ_MODEL_MIGRATIONS = GROQ_MODEL_MIGRATIONS;
window.isGroqEndpoint = isGroqEndpoint;
window.isDeprecatedGroqModel = isDeprecatedGroqModel;
window.migrateDeprecatedWebAiModel = migrateDeprecatedWebAiModel;
window.findWebAiProvider = findWebAiProvider;
window.normalizeWebChatCompletionsUrl = normalizeWebChatCompletionsUrl;
window.normalizeWebModelsUrl = normalizeWebModelsUrl;
window.normalizeChatbotFilterType = normalizeChatbotFilterType;
window.SoundForgeWebAiChatbot = SoundForgeWebAiChatbot;
