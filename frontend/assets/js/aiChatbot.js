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
        defaultModel: 'llama-3.3-70b-versatile',
        suggestedModels: [
            'llama-3.3-70b-versatile',
            'llama-3.1-8b-instant',
            'meta-llama/llama-4-scout-17b-16e-instruct',
            'qwen/qwen3-32b',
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

        this.config = this.loadVaultConfig();
        this.sessions = [];
        this.activeChatId = '';
        this.lastUsedModel = '';
        this.availableModels = [];
        this.cachedModelsByEndpoint = {};
        this.lastWorkingModels = {};
        this.isBusy = false;
        this.lastError = null;
        this.loadChats();
    }

    loadVaultConfig() {
        try {
            const raw = localStorage.getItem(AI_VAULT_STORAGE_KEY);
            if (raw) {
                const j = JSON.parse(raw);
                const pid = (j.providerId || 'openrouter').trim();
                const preset = findWebAiProvider(pid);
                const autoSelect = typeof j.autoSelectModel === 'boolean' ? j.autoSelectModel : pid !== 'custom';
                const model = (!j.model || (autoSelect && j.model === 'allam-2-7b')) ? preset.defaultModel : j.model;
                return {
                    providerId: pid,
                    baseUrl: (j.baseUrl || preset.baseUrl).trim(),
                    model,
                    apiKey: (j.apiKey || '').trim(),
                    autoSelectModel: autoSelect,
                };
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
        if (l.includes('llama-3.3-70b') || l.includes('gemini-2.5') || l.includes('gpt-4o')) return 30;
        if (l.includes('llama-3.1') || l.includes('qwen') || l.includes('deepseek') || l.includes('mistral')) return 40;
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
        const ids = Array.from(new Set(
            decoded.data
                .map((m) => {
                    let id = (m && m.id ? String(m.id) : '').trim();
                    if (cfg.providerId === 'gemini' && id.startsWith('models/')) id = id.slice('models/'.length);
                    return id;
                })
                .filter((id) => id && !SoundForgeWebAiChatbot.isNonChatModel(id)),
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

    buildStudioContext() {
        const ae = this.audioEngine;
        const snap = ae.exportPresetData();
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
- Keep EQ bands in [-18, +18] dB, preampDb negative enough to prevent clipping, limiterEnabled: true on heavy boosts.`;
    }

    async sendMessage(promptText, overrideCfg = null) {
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
            const studioCtx = this.buildStudioContext();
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
        const key = `${cfg.providerId}|${cfg.baseUrl.trim()}`;
        if (!cfg.autoSelectModel && cfg.model.trim()) return [cfg.model.trim()];
        const seen = new Set();
        const out = [];
        const add = (m) => {
            const t = String(m || '').trim();
            if (t && !SoundForgeWebAiChatbot.isNonChatModel(t) && !seen.has(t)) {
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
        const s = { ...raw, ...(raw.settings && typeof raw.settings === 'object' ? raw.settings : {}) };
        const a = raw.actions && typeof raw.actions === 'object' ? raw.actions : raw;
        const reply = String(raw.reply || raw.summary || raw.message || '').trim() || 'Done.';
        const presetName = String(raw.presetName || 'AI Studio Profile').trim().slice(0, 36);

        const dspKeys = ['consoleMode', 'bands', 'preampDb', 'preamp', 'outputGain', 'volumeBoostDb', 'limiterEnabled',
            'bassBoost', 'bassGainDb', 'bassCutoffHz', 'subRumbleGuard', 'trebleAir', 'warmth', 'reverbEnabled',
            'compressor', 'mbc', 'stereo', 'postEqEnabled'];
        const actionKeys = ['autoEqQuery', 'savePresetTitle', 'bypassed', 'resetFlat', 'themeMode'];
        const hasChanges = dspKeys.some((k) => k in s) || actionKeys.some((k) => k in a);
        const applySettings = raw.applySettings !== false && (raw.applySettings === true || hasChanges);

        const patch = {};
        const badges = [];
        let maxBandGain = 0;

        if (applySettings) {
            const prevMode = ctx.consoleMode || 'band10';
            const reqMode = typeof s.consoleMode === 'string' && ['band7', 'band10', 'band12', 'band31', 'custom'].includes(s.consoleMode)
                ? s.consoleMode
                : prevMode;
            if (reqMode !== prevMode) badges.push(`Console: ${reqMode}`);
            patch.consoleMode = reqMode;

            const freqs = window.CONSOLE_FREQS?.[reqMode] || ctx.currentFreqs || window.DEFAULT_FREQUENCIES;
            if (Array.isArray(s.bands) && s.bands.length) {
                const incoming = s.bands.slice(0, 35);
                if (reqMode !== 'custom' && freqs.length) {
                    patch.bands = freqs.map((tf, i) => {
                        let best = null, bestDist = Infinity;
                        for (const item of incoming) {
                            const f = Number(item?.freq);
                            if (!Number.isFinite(f) || f < 20) continue;
                            const dist = Math.abs(Math.log(f) - Math.log(tf));
                            if (dist < bestDist) { bestDist = dist; best = item; }
                        }
                        const g = best && bestDist < 0.7 ? Math.max(-18, Math.min(18, Number(best.gain) || 0)) : 0;
                        const q = best ? Math.max(0.35, Math.min(12, Number(best.Q || best.q) || 1.4)) : 1.4;
                        maxBandGain = Math.max(maxBandGain, g);
                        return {
                            id: `ai-${reqMode}-${i + 1}`,
                            freq: tf,
                            gain: Math.round(g * 10) / 10,
                            Q: Math.round(q * 100) / 100,
                            type: best?.type && window.FILTER_TYPES.includes(best.type) ? best.type : 'peaking',
                            enabled: true,
                            solo: false,
                        };
                    });
                } else {
                    patch.consoleMode = 'custom';
                    patch.bands = incoming.map((b, i) => {
                        const g = Math.max(-18, Math.min(18, Number(b?.gain) || 0));
                        maxBandGain = Math.max(maxBandGain, g);
                        return {
                            id: `ai-custom-${i + 1}`,
                            freq: Math.max(20, Math.min(20000, Number(b?.freq) || 1000)),
                            gain: Math.round(g * 10) / 10,
                            Q: Math.max(0.25, Math.min(18, Number(b?.Q || b?.q) || 1.4)),
                            type: b?.type && window.FILTER_TYPES.includes(b.type) ? b.type : 'peaking',
                            enabled: true,
                            solo: false,
                        };
                    });
                }
                badges.push(`EQ: ${patch.bands.length} bands`);
            }

            const bassVal = s.bassBoost !== undefined ? s.bassBoost : s.bassGainDb;
            const enh = {};
            if (bassVal !== undefined) {
                enh.bassBoost = Math.max(-24, Math.min(24, Number(bassVal) || 0));
                badges.push(`Bass: ${enh.bassBoost >= 0 ? '+' : ''}${enh.bassBoost.toFixed(1)} dB`);
            }
            if (s.bassCutoffHz !== undefined) enh.bassCutoffHz = Math.max(25, Math.min(250, Number(s.bassCutoffHz) || 85));
            if (s.bassQ !== undefined) enh.bassQ = Math.max(0.4, Math.min(2.5, Number(s.bassQ) || 0.707));
            if (typeof s.subRumbleGuard === 'boolean') {
                enh.subRumbleGuard = s.subRumbleGuard;
                badges.push(`Rumble Guard: ${s.subRumbleGuard ? 'ON' : 'Off'}`);
            }
            if (s.subRumbleHz !== undefined) enh.subRumbleHz = Math.max(18, Math.min(65, Number(s.subRumbleHz) || 28));
            if (s.trebleAir !== undefined) {
                enh.trebleAir = Math.max(0, Math.min(12, Number(s.trebleAir) || 0));
                badges.push(`Air: +${enh.trebleAir.toFixed(1)} dB`);
            }
            if (s.warmth !== undefined) {
                enh.warmth = Math.max(0, Math.min(1, Number(s.warmth) || 0));
                badges.push(`Warmth: ${Math.round(enh.warmth * 100)}%`);
            }
            if (typeof s.reverbEnabled === 'boolean') enh.reverbEnabled = s.reverbEnabled;
            if (s.reverbSize) enh.reverbSize = s.reverbSize;
            if (s.reverbMix !== undefined) enh.reverbMix = Math.max(0, Math.min(1, Number(s.reverbMix) || 0.15));
            if (Object.keys(enh).length) patch.enhancer = enh;

            if (s.stereo && typeof s.stereo === 'object') {
                patch.stereo = s.stereo;
                badges.push('Stereo Stage');
            }
            if (s.compressor && typeof s.compressor === 'object') {
                patch.compressor = s.compressor;
                badges.push(`Comp: ${s.compressor.enabled ? 'ON' : 'Off'}`);
            }
            if (s.mbc && typeof s.mbc === 'object') {
                patch.mbc = s.mbc;
                badges.push(`3-Band MBC: ${s.mbc.enabled ? 'ON' : 'Off'}`);
            }
            if (s.outputGain !== undefined) {
                patch.outputGain = Math.max(0.1, Math.min(2.0, Number(s.outputGain) || 1.0));
                badges.push(`Master Gain: ${Math.round(patch.outputGain * 100)}%`);
            } else if (s.volumeBoostDb !== undefined) {
                const db = Math.max(0, Math.min(6, Number(s.volumeBoostDb) || 0));
                patch.outputGain = Math.min(2.0, Math.pow(10, db / 20));
                badges.push(`Vol Boost: +${db.toFixed(1)} dB`);
            }

            const bassPeak = Math.max(0, enh.bassBoost ?? (ctx.enhancer?.bassBoost || 0));
            const airPeak = Math.max(0, enh.trebleAir ?? 0) * 0.5;
            const estPeak = maxBandGain + bassPeak + airPeak;
            let safePreamp = Math.max(-20, Math.min(6, Number(s.preampDb ?? s.preamp ?? ctx.preampDb ?? 0) || 0));
            if (estPeak > 3.0) {
                const minComp = -Math.min(estPeak * 0.72, 16);
                if (safePreamp > minComp) safePreamp = Math.round(minComp * 10) / 10;
            }
            if (dspKeys.some((k) => k in s)) {
                patch.preamp = safePreamp;
                patch.limiterEnabled = typeof s.limiterEnabled === 'boolean' ? (s.limiterEnabled || estPeak > 2) : true;
                badges.push(`Preamp: ${safePreamp.toFixed(1)} dB`);
                if (patch.limiterEnabled) badges.push('Limiter: ON');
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
                autoEqQuery: typeof a.autoEqQuery === 'string' ? a.autoEqQuery.trim() : null,
                savePresetTitle: typeof a.savePresetTitle === 'string' ? a.savePresetTitle.trim() : null,
                bypassed: typeof a.bypassed === 'boolean' ? a.bypassed : null,
                resetFlat: a.resetFlat === true,
                themeMode: ['cyanSlate', 'amoledDark', 'daylightStudio'].includes(a.themeMode) ? a.themeMode : null,
                postEqEnabled: typeof a.postEqEnabled === 'boolean' ? a.postEqEnabled : null,
            },
        };
    }

    applyResultToStudio(result) {
        if (!result.applySettings) return [];
        const ae = this.audioEngine;
        ae.recordUndoImmediate();
        const badges = [...result.badges];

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
            ae.setPostEqEnabled(result.actions.postEqEnabled);
            badges.push(`PostEQ: ${result.actions.postEqEnabled ? 'ON' : 'Off'}`);
        }
        if (result.actions.autoEqQuery) {
            const q = result.actions.autoEqQuery.toLowerCase();
            if (q === 'clear' || q === 'off' || q === 'none') {
                ae.clearPostEqLayer();
                badges.push('PostEQ Cleared');
            } else if (typeof window.searchAutoEqCatalog === 'function') {
                const matches = window.searchAutoEqCatalog(result.actions.autoEqQuery);
                if (matches.length) {
                    ae.applyToCorrectionLayer(matches[0].displayName, matches[0].toDspConfig());
                    badges.push(`AutoEQ: ${matches[0].displayName}`);
                }
            }
        }
        if (result.actions.themeMode) {
            this.setThemeMode(result.actions.themeMode);
            badges.push(`Theme: ${result.actions.themeMode}`);
        }
        if (result.actions.savePresetTitle) {
            this.saveLocalPreset(result.actions.savePresetTitle, ae.exportPresetData());
            badges.push(`Saved: ${result.actions.savePresetTitle}`);
        }
        return Array.from(new Set(badges));
    }
}

window.WEB_AI_PROVIDERS = WEB_AI_PROVIDERS;
window.findWebAiProvider = findWebAiProvider;
window.normalizeWebChatCompletionsUrl = normalizeWebChatCompletionsUrl;
window.normalizeWebModelsUrl = normalizeWebModelsUrl;
window.SoundForgeWebAiChatbot = SoundForgeWebAiChatbot;
