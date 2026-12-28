// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
/**
 * Zero-dependency Web Audio & AI Sound Tuner Regression Suite.
 * Run with: node frontend/tests/dsp_ai_regression.test.js
 */

const vm = require('vm');
const fs = require('fs');
const path = require('path');
const assert = require('assert');
const { execSync } = require('child_process');

const rootDir = path.resolve(__dirname, '..', '..');
const jsDir = path.join(rootDir, 'frontend', 'assets', 'js');

// 1. Validate syntax across all frontend JS modules
for (const file of fs.readdirSync(jsDir).filter((f) => f.endsWith('.js'))) {
    execSync(`node --check "${path.join(jsDir, file)}"`, { stdio: 'inherit' });
}

// 2. Construct deterministic mocked Web Audio + Browser sandbox
function createAudioParam(initial = 0) {
    return {
        value: initial,
        cancelScheduledValues() {},
        setValueAtTime(v) { this.value = v; },
        setTargetAtTime(v) { this.value = v; },
        linearRampToValueAtTime(v) { this.value = v; },
    };
}

function createAudioNode(kind, extra = {}) {
    return {
        kind,
        connections: [],
        connect(dest) {
            this.connections.push(dest);
            return dest;
        },
        disconnect() {
            this.connections.length = 0;
        },
        ...extra,
    };
}

function createMockAudioContext() {
    const createdNodes = [];
    const ctx = {
        state: 'running',
        currentTime: 1.0,
        sampleRate: 48000,
        destination: createAudioNode('destination'),
        async resume() { this.state = 'running'; },
        createGain() {
            const n = createAudioNode('gain', { gain: createAudioParam(1.0) });
            createdNodes.push(n);
            return n;
        },
        createBiquadFilter() {
            const n = createAudioNode('biquad', {
                type: 'peaking',
                frequency: createAudioParam(1000),
                gain: createAudioParam(0),
                Q: createAudioParam(1.0),
                getFrequencyResponse(freqs, magOut) {
                    for (let i = 0; i < freqs.length; i++) magOut[i] = 1.0;
                },
            });
            createdNodes.push(n);
            return n;
        },
        createDynamicsCompressor() {
            const n = createAudioNode('compressor', {
                threshold: createAudioParam(-24),
                knee: createAudioParam(12),
                ratio: createAudioParam(4),
                attack: createAudioParam(0.01),
                release: createAudioParam(0.25),
                reduction: 0,
            });
            createdNodes.push(n);
            return n;
        },
        createWaveShaper() {
            const n = createAudioNode('waveshaper', { curve: null, oversample: 'none' });
            createdNodes.push(n);
            return n;
        },
        createConvolver() {
            const n = createAudioNode('convolver', { buffer: null });
            createdNodes.push(n);
            return n;
        },
        createDelay() {
            const n = createAudioNode('delay', { delayTime: createAudioParam(0) });
            createdNodes.push(n);
            return n;
        },
        createChannelSplitter(nCh) {
            const n = createAudioNode('splitter', { numberOfOutputs: nCh });
            createdNodes.push(n);
            return n;
        },
        createChannelMerger(nCh) {
            const n = createAudioNode('merger', { numberOfInputs: nCh });
            createdNodes.push(n);
            return n;
        },
        createAnalyser() {
            const n = createAudioNode('analyser', {
                fftSize: 2048,
                frequencyBinCount: 1024,
                smoothingTimeConstant: 0.8,
                getFloatTimeDomainData(arr) { arr.fill(0); },
                getByteFrequencyData(arr) { arr.fill(0); },
            });
            createdNodes.push(n);
            return n;
        },
        createStereoPanner() {
            const n = createAudioNode('panner', { pan: createAudioParam(0) });
            createdNodes.push(n);
            return n;
        },
        createOscillator() {
            const n = createAudioNode('oscillator', {
                type: 'sine',
                frequency: createAudioParam(440),
                start() {},
                stop() {},
            });
            createdNodes.push(n);
            return n;
        },
        createBuffer(ch, len, sr) {
            const data = Array.from({ length: ch }, () => new Float32Array(len));
            return {
                numberOfChannels: ch,
                length: len,
                sampleRate: sr,
                getChannelData: (c) => data[c],
            };
        },
        createBufferSource() {
            const n = createAudioNode('bufferSource', { buffer: null, loop: false, start() {}, stop() {} });
            createdNodes.push(n);
            return n;
        },
        createMediaElementSource() {
            const n = createAudioNode('mediaElementSource');
            createdNodes.push(n);
            return n;
        },
        createMediaStreamSource() {
            const n = createAudioNode('mediaStreamSource');
            createdNodes.push(n);
            return n;
        },
        __createdNodes: createdNodes,
    };
    return ctx;
}

const storage = new Map();
const fetchLog = [];
let mockFetchHandler = async () => ({ ok: true, status: 200, text: async () => '{}' });

const sandbox = {
    window: {},
    localStorage: {
        getItem: (k) => (storage.has(k) ? storage.get(k) : null),
        setItem: (k, v) => storage.set(k, String(v)),
        removeItem: (k) => storage.delete(k),
    },
    navigator: {
        mediaDevices: {
            async getUserMedia() {
                return { getTracks: () => [{ stop() {} }] };
            },
        },
    },
    AudioContext: function () { return createMockAudioContext(); },
    webkitAudioContext: function () { return createMockAudioContext(); },
    fetch: async (url, init) => {
        fetchLog.push({ url, init });
        return mockFetchHandler(url, init);
    },
    Float32Array, Uint8Array, Math, Date, Set, Map, JSON, URL, Error, Array, Object, Number, String, Boolean, RegExp, console, setTimeout, clearTimeout, TextEncoder,
};
sandbox.window = sandbox;
sandbox.window.AudioContext = sandbox.AudioContext;

vm.runInNewContext(fs.readFileSync(path.join(jsDir, 'supportConfig.js'), 'utf8'), sandbox);
vm.runInNewContext(fs.readFileSync(path.join(jsDir, 'qrGenerator.js'), 'utf8'), sandbox);
vm.runInNewContext(fs.readFileSync(path.join(jsDir, 'autoeqCatalog.js'), 'utf8'), sandbox);
vm.runInNewContext(fs.readFileSync(path.join(jsDir, 'audioEngine.js'), 'utf8'), sandbox);
vm.runInNewContext(fs.readFileSync(path.join(jsDir, 'aiChatbot.js'), 'utf8'), sandbox);

async function runTests() {
    // ── Test 1: Filter-type normalization (all 8 Web Audio types + aliases + unknown rejection)
    assert.strictEqual(sandbox.normalizeWebFilterType('lowShelf'), 'lowshelf');
    assert.strictEqual(sandbox.normalizeWebFilterType('LOW_SHELF'), 'lowshelf');
    assert.strictEqual(sandbox.normalizeWebFilterType('LSC'), 'lowshelf');
    assert.strictEqual(sandbox.normalizeWebFilterType('highShelf'), 'highshelf');
    assert.strictEqual(sandbox.normalizeWebFilterType('high-shelf'), 'highshelf');
    assert.strictEqual(sandbox.normalizeWebFilterType('HPF'), 'highpass');
    assert.strictEqual(sandbox.normalizeWebFilterType('low_pass'), 'lowpass');
    assert.strictEqual(sandbox.normalizeWebFilterType('BPF'), 'bandpass');
    assert.strictEqual(sandbox.normalizeWebFilterType('bandstop'), 'notch');
    assert.strictEqual(sandbox.normalizeWebFilterType('APF'), 'allpass');
    assert.strictEqual(sandbox.normalizeWebFilterType('bell'), 'peaking');
    assert.strictEqual(sandbox.normalizeWebFilterType('unsupported_magic_filter'), 'peaking');
    assert.strictEqual(sandbox.normalizeWebFilterType(true), 'peaking');
    assert.strictEqual(sandbox.normalizeWebFilterType(null), 'peaking');

    // ── Test 2: Full Web Audio Engine Init, Source Paths (Element / Live Mic / Test Lab) & A/B Snapshots
    const mockEl = { playbackRate: 1.0 };
    const engine = new sandbox.AudioEngine(mockEl);
    engine.init();
    assert(engine.isInitialized, 'AudioEngine should initialize cleanly');
    assert(engine.mediaSource && engine.inputBus && engine.masterGainNode && engine.limiterNode && engine.mbcNodes.length === 3);

    await engine.startLiveInput('', true);
    assert.strictEqual(engine.activeSourceType, 'mic');
    assert(engine.micSource && engine.micGainNode && engine.micStream);
    engine.stopLiveInput();
    assert.strictEqual(engine.micSource, null);
    assert.strictEqual(engine.micStream, null);

    await engine.startTestSignal('sine', 1000, -18, 'L');
    assert.strictEqual(engine.testMode, 'sine');
    assert(engine.testSource && engine.testGainNode && engine.testPannerNode);
    const meterSample = engine.getMeterLevels();
    assert(Number.isFinite(meterSample.peakL) && Number.isFinite(meterSample.peakR), 'Meter L/R output path failed');
    engine.stopTestSignal();
    assert.strictEqual(engine.testMode, 'off');
    assert.strictEqual(engine.testSource, null);

    // A/B slot round-trip on Web
    engine.setGain(0, 5.5);
    const slotA = engine.exportPresetData();
    const slotB = sandbox.createDefaultDSPConfig();
    engine.applyPreset(slotB, { recordUndo: false });
    assert.strictEqual(engine.bands[0].gain, 0);
    engine.applyPreset(slotA, { recordUndo: false });
    assert.strictEqual(engine.bands[0].gain, 5.5);
    engine.resetAllDSP();
    assert.strictEqual(engine.bands[0].gain, 0);

    // ── Test 3: Chatbot Initialization + Every Web Filter Type in Custom & Fixed Modes
    let theme = 'cyanSlate';
    const savedPresets = [];
    const bot = new sandbox.SoundForgeWebAiChatbot(engine, {
        getThemeMode: () => theme,
        setThemeMode: (t) => { theme = t; },
        saveLocalPreset: (name, cfg) => savedPresets.push({ name, cfg }),
        getPresetNames: () => savedPresets.map((p) => p.name),
    });
    assert.strictEqual(sandbox.WEB_AI_PROVIDERS.length, 5);

    const allFilterRes = bot.sanitizeResponse({
        presetName: 'All 8 Filters',
        settings: {
            consoleMode: 'custom',
            bands: [
                { freq: 30, gain: 6, Q: 0.7, type: 'HPF' }, // gainless -> gain forced 0
                { freq: 80, gain: 4.5, Q: 0.71, type: 'lowShelf' },
                { freq: 400, gain: -2.5, Q: 1.5, type: 'Bell' },
                { freq: 1200, gain: 5, Q: 2.0, type: 'band_pass' }, // gainless -> gain forced 0
                { freq: 3500, gain: 9, Q: 8.0, type: 'notch' }, // gainless -> gain forced 0
                { freq: 6500, gain: 2, Q: 1.0, type: 'all_pass' }, // Web supports allpass, gain forced 0
                { freq: 10000, gain: 3.5, Q: 0.8, type: 'high_shelf' },
                { freq: 17000, gain: 4, Q: 0.7, type: 'lowPass' }, // gainless -> gain forced 0
                { freq: 18500, gain: 1.5, Q: 1.0, type: 'alienFilter' }, // invalid -> peaking
            ],
        },
    }, bot.buildStudioContext(), 'test-model');

    assert.strictEqual(allFilterRes.patch.consoleMode, 'custom');
    const cb = allFilterRes.patch.bands;
    assert.strictEqual(cb.length, 9);
    assert.deepStrictEqual(
        Array.from(cb, (b) => b.type),
        ['highpass', 'lowshelf', 'peaking', 'bandpass', 'notch', 'allpass', 'highshelf', 'lowpass', 'peaking'],
    );
    assert.strictEqual(cb[0].gain, 0, 'HPF gain must be 0');
    assert.strictEqual(cb[1].gain, 4.5, 'lowshelf gain must be kept');
    assert.strictEqual(cb[3].gain, 0, 'bandpass gain must be 0');
    assert.strictEqual(cb[4].gain, 0, 'notch gain must be 0');
    assert.strictEqual(cb[5].gain, 0, 'allpass gain must be 0');
    assert.strictEqual(cb[7].gain, 0, 'lowpass gain must be 0');

    // ── Test 4: Reject Malformed / NaN / Infinity / Boolean / Negative-Freq Payloads
    engine.applyPreset({ consoleMode: 'band10', bands: sandbox.createDefaultBands() }, { recordUndo: false });
    engine.setGain(1, 5.0); // 64 Hz = +5 dB
    const malformedBandRes = bot.sanitizeResponse({
        settings: {
            bands: [
                null,
                'garbage',
                42,
                { freq: -100, gain: 6, Q: 1.0, type: 'peaking' },
                { freq: 0, gain: 6, Q: 1.0 },
                { freq: NaN, gain: 6 },
                { freq: Infinity, gain: 6 },
                { freq: true, gain: 6 },
                { freq: 50000, gain: 6 },
            ],
        },
    }, bot.buildStudioContext(), 'test-model');
    assert(!('bands' in malformedBandRes.patch), 'All-invalid bands list must NOT wipe existing EQ');

    const clampTestRes = bot.sanitizeResponse({
        settings: {
            consoleMode: 'custom',
            preampDb: Infinity,
            bassGainDb: true,
            bassCutoffHz: Infinity,
            subRumbleHz: -99,
            volumeBoostDb: 25,
            balance: Infinity,
            stereo: ['not', 'an', 'object'],
            compressor: { enabled: true, threshold: -200, ratio: 99, attackMs: NaN },
            mbc: {
                enabled: true,
                bands: [
                    { cutoffHz: 4500, thresholdDb: -22, ratio: 4.0, postGainDb: 50 },
                    { cutoffHz: 3000, thresholdDb: NaN, ratio: Infinity },
                    null,
                ],
            },
            bands: [
                { freq: 1000, gain: Infinity, Q: NaN, type: 'lowShelf' },
                { freq: 2000, gain: 99, Q: 99, type: 'peaking' },
            ],
        },
    }, bot.buildStudioContext(), 'test-model');

    assert.strictEqual(clampTestRes.patch.bands[0].type, 'lowshelf');
    assert.strictEqual(clampTestRes.patch.bands[0].gain, 0, 'Infinity gain must fall back to 0, NOT clamp to +18');
    assert.strictEqual(clampTestRes.patch.bands[0].Q, 1.41, 'NaN Q must fall back to 1.41');
    assert.strictEqual(clampTestRes.patch.bands[1].gain, 18, 'Finite +99 dB clamps safely to +18');
    assert.strictEqual(clampTestRes.patch.bands[1].Q, 12, 'Finite Q 99 clamps to 12');
    assert(!('stereo' in clampTestRes.patch), 'Array stereo object must be rejected');
    assert.strictEqual(clampTestRes.patch.compressor.threshold, -60);
    assert.strictEqual(clampTestRes.patch.compressor.ratio, 20);
    assert(clampTestRes.patch.mbc.bands[0].cutoffHz <= clampTestRes.patch.mbc.bands[1].cutoffHz - 150, 'MBC crossover separation invariant');
    assert.strictEqual(clampTestRes.patch.mbc.bands[0].postGain, 18);

    // Ensure malformed objects never crash AudioEngine setters directly
    engine.updateMbc([1, 2, 3]);
    engine.updateMbc({ enabled: true, bands: [null, 'bad', {}] });

    // ── Test 5: Partial Fixed-Band Refinement Preserves Untouched Bands + No Multi-Band Smearing
    engine.resetAllDSP();
    engine.setGain(1, 6.0); // 64 Hz = +6.0 dB
    const ctxPartial = bot.buildStudioContext();
    const partialRes = bot.sanitizeResponse({
        settings: {
            bands: [
                { freq: 1000, gain: 3.5, Q: 1.4, type: 'peaking' },
            ],
        },
    }, ctxPartial, 'test-model');

    const pBands = partialRes.patch.bands;
    assert.strictEqual(pBands.length, 10);
    assert.strictEqual(pBands[1].gain, 6.0, 'Untouched 64Hz band must be preserved during partial tweak');
    assert.strictEqual(pBands[5].gain, 3.5, '1000Hz band must receive +3.5 dB');
    assert.strictEqual(pBands[4].gain, 0.0, '500Hz must NOT smear from 1000Hz input');
    assert.strictEqual(pBands[6].gain, 0.0, '2000Hz must NOT smear from 1000Hz input');

    // Question-only conversation must NOT mutate DSP or record Undo
    const undoBeforeQa = engine.undoStack.length;
    const qaRes = bot.sanitizeResponse({
        reply: 'Currently 64Hz is boosted by +6dB.',
        applySettings: false,
        settings: { bassGainDb: 12 }, // ignored when applySettings: false
    }, bot.buildStudioContext(), 'test-model');
    assert.strictEqual(qaRes.applySettings, false);
    assert.strictEqual(bot.applyResultToStudio(qaRes).length, 0);
    assert.strictEqual(engine.undoStack.length, undoBeforeQa);
    assert.strictEqual(engine.config.enhancer.bassBoost, 0);

    // ── Test 6: Headroom Shield + Atomic Apply + Single-Step Undo/Redo after AI + AutoEQ
    engine.resetAllDSP();
    engine.undoStack = [];
    engine.redoStack = [];
    engine.setGain(0, 4.0); // 32 Hz = +4.0 dB
    const preAiSnapshot = JSON.stringify(engine.exportPresetData());

    bot.saveVaultConfig({
        providerId: 'groq',
        baseUrl: 'https://api.groq.com/openai/v1',
        model: 'openai/gpt-oss-120b',
        autoSelectModel: true,
        apiKey: 'gsk_regression_test',
    });

    mockFetchHandler = async () => ({
        ok: true,
        status: 200,
        text: async () => JSON.stringify({
            choices: [{
                message: {
                    content: JSON.stringify({
                        reply: 'Sub-bass punch + HD 600 PostEQ + AMOLED applied safely.',
                        applySettings: true,
                        presetName: 'Punchy HD600',
                        actions: { autoEqQuery: 'HD 600', themeMode: 'amoledDark' },
                        settings: {
                            bassGainDb: 18,
                            volumeBoostDb: 6,
                            preampDb: 4,
                            limiterEnabled: false,
                            bands: [
                                { freq: 32, gain: 16, Q: 1.0, type: 'lowShelf' },
                                { freq: 4000, gain: -3.0, Q: 2.0, type: 'high_shelf' },
                            ],
                        },
                    }),
                },
            }],
        }),
    });

    await bot.sendMessage('Heavy bass aur HD600 PostEQ lagao');
    assert(engine.config.preamp < -8.0, 'Headroom shield must enforce safe negative preamp');
    assert.strictEqual(engine.config.limiterEnabled, true, 'Heavy boost must force limiter ON');
    assert.strictEqual(engine.config.postEqEnabled, true);
    assert.strictEqual(engine.bands[0].type, 'lowshelf');
    assert.strictEqual(theme, 'amoledDark');
    const postAiSnapshot = JSON.stringify(engine.exportPresetData());

    // ONE Undo must revert BOTH Main EQ, Bass, Preamp AND AutoEQ PostEQ layer atomically!
    assert.strictEqual(engine.undoStack.length, 1, 'Single AI turn must push exactly 1 Undo step');
    assert.strictEqual(engine.undo(), true);
    assert.strictEqual(JSON.stringify(engine.exportPresetData()), preAiSnapshot, 'Undo must restore exact pre-AI DSP snapshot');

    // ONE Redo must restore exact AI + AutoEQ state!
    assert.strictEqual(engine.redo(), true);
    assert.strictEqual(JSON.stringify(engine.exportPresetData()), postAiSnapshot, 'Redo must restore exact post-AI DSP snapshot');

    // ── Test 7: AutoEQ Catalog Search Matches Both Spaced and Compact Queries ("HD600" / "DT770")
    assert(sandbox.searchAutoEqCatalog('HD600').some((m) => m.model.includes('HD 600')), 'HD600 compact query must match HD 600');
    assert(sandbox.searchAutoEqCatalog('HD 600').some((m) => m.model.includes('HD 600')), 'HD 600 spaced query must match');
    assert(sandbox.searchAutoEqCatalog('DT770').some((m) => m.model.includes('DT 770')), 'DT770 compact query must match');

    // ── Test 8: Dead Groq Model Migration (auto + manual + persistence + notice + non-Groq untouched)
    const groqPreset = sandbox.findWebAiProvider('groq');
    assert.strictEqual(groqPreset.defaultModel, 'openai/gpt-oss-120b');
    assert.deepStrictEqual(
        Array.from(groqPreset.suggestedModels),
        ['openai/gpt-oss-120b', 'openai/gpt-oss-20b', 'qwen/qwen3.8-27b'],
    );
    const deadExpectations = [
        ['llama-3.3-70b-versatile', 'openai/gpt-oss-120b'],
        ['llama-3.1-8b-instant', 'openai/gpt-oss-20b'],
        ['meta-llama/llama-4-scout-17b-16e-instruct', 'openai/gpt-oss-120b'],
        ['qwen/qwen3-32b', 'openai/gpt-oss-120b'],
        ['qwen/qwen3.6-27b', 'qwen/qwen3.8-27b'],
    ];
    for (const [deadModel, replacement] of deadExpectations) {
        storage.set('soundforge_web_ai_vault_v1', JSON.stringify({
            providerId: 'groq',
            baseUrl: 'https://api.groq.com/openai/v1',
            model: deadModel,
            apiKey: 'gsk_keep_my_key',
            autoSelectModel: false,
        }));
        const migratedBot = new sandbox.SoundForgeWebAiChatbot(engine);
        assert.strictEqual(migratedBot.config.model, replacement, `${deadModel} must migrate to ${replacement}`);
        assert.strictEqual(migratedBot.config.autoSelectModel, false, 'Manual mode must remain manual after migration');
        assert.strictEqual(migratedBot.config.apiKey, 'gsk_keep_my_key', 'BYOK API key must be preserved');
        assert(migratedBot.migrationNotice && migratedBot.migrationNotice.includes(deadModel) && migratedBot.migrationNotice.includes(replacement),
            'Migration notice must explain old and new model IDs');
        const persisted = JSON.parse(storage.get('soundforge_web_ai_vault_v1'));
        assert.strictEqual(persisted.model, replacement, 'Migrated model must be persisted back to localStorage');
        assert.strictEqual(persisted.apiKey, 'gsk_keep_my_key');
        migratedBot.dismissMigrationNotice();
        assert.strictEqual(migratedBot.migrationNotice, null);
    }

    // Auto mode migration + legacy allam-2-7b
    storage.set('soundforge_web_ai_vault_v1', JSON.stringify({
        providerId: 'groq',
        baseUrl: 'https://api.groq.com/openai/v1',
        model: 'allam-2-7b',
        apiKey: 'gsk_auto_key',
        autoSelectModel: true,
    }));
    const legacyAutoBot = new sandbox.SoundForgeWebAiChatbot(engine);
    assert.strictEqual(legacyAutoBot.config.model, 'openai/gpt-oss-120b');
    assert.strictEqual(legacyAutoBot.config.autoSelectModel, true);
    assert(legacyAutoBot.migrationNotice && legacyAutoBot.migrationNotice.includes('allam-2-7b'));

    // Non-Groq custom endpoint with a matching model name must NOT be rewritten
    storage.set('soundforge_web_ai_vault_v1', JSON.stringify({
        providerId: 'custom',
        baseUrl: 'https://my-selfhost.example.com/v1',
        model: 'llama-3.3-70b-versatile',
        apiKey: 'sk_custom_key',
        autoSelectModel: false,
    }));
    const customBot = new sandbox.SoundForgeWebAiChatbot(engine);
    assert.strictEqual(customBot.config.model, 'llama-3.3-70b-versatile');
    assert.strictEqual(customBot.migrationNotice, null);

    // Custom provider pointing directly at api.groq.com SHOULD migrate
    storage.set('soundforge_web_ai_vault_v1', JSON.stringify({
        providerId: 'custom',
        baseUrl: 'https://api.groq.com/openai/v1',
        model: 'llama-3.1-8b-instant',
        apiKey: 'gsk_custom_groq',
        autoSelectModel: false,
    }));
    const customGroqBot = new sandbox.SoundForgeWebAiChatbot(engine);
    assert.strictEqual(customGroqBot.config.model, 'openai/gpt-oss-20b');
    assert(customGroqBot.migrationNotice);

    // fetchAvailableModels filters out dead Groq models
    mockFetchHandler = async () => ({
        ok: true,
        status: 200,
        text: async () => JSON.stringify({
            data: [
                { id: 'llama-3.3-70b-versatile' },
                { id: 'llama-3.1-8b-instant' },
                { id: 'qwen/qwen3-32b' },
                { id: 'qwen/qwen3.6-27b' },
                { id: 'openai/gpt-oss-20b' },
                { id: 'openai/gpt-oss-120b' },
                { id: 'qwen/qwen3.8-27b' },
                { id: 'openai/gpt-oss-safeguard-20b' },
            ],
        }),
    });
    const fetchedGroqModels = await customGroqBot.fetchAvailableModels({
        providerId: 'groq',
        baseUrl: 'https://api.groq.com/openai/v1',
        model: 'openai/gpt-oss-120b',
        apiKey: 'gsk_list',
        autoSelectModel: true,
    });
    assert.deepStrictEqual(
        Array.from(fetchedGroqModels),
        ['openai/gpt-oss-120b', 'openai/gpt-oss-20b', 'qwen/qwen3.8-27b'],
    );

    // ── Test 9: Combined Overlapping Boost Headroom Check (PreEQ + PostEQ + Bass + Treble + Comp/MBC + 1 Undo Step)
    engine.resetAllDSP();
    engine.undoStack = [];
    engine.redoStack = [];
    const preOverlapSnap = JSON.stringify(engine.exportPresetData());

    // Three overlapping wide peaking boosts at 500/800/1200 Hz (+6 dB each, Q=0.8) combine far above +6 dB!
    const overlapRes = bot.sanitizeResponse({
        presetName: 'Overlapping Mid Boost',
        settings: {
            consoleMode: 'custom',
            preampDb: 0,
            limiterEnabled: false,
            bands: [
                { freq: 500, gain: 6, Q: 0.8, type: 'peaking' },
                { freq: 800, gain: 6, Q: 0.8, type: 'peaking' },
                { freq: 1200, gain: 6, Q: 0.8, type: 'peaking' },
            ],
        },
    }, bot.buildStudioContext(), 'test-model');

    // sanitizeResponse() alone only sees maxBandGain=6 dB (~-4.3 dB preamp); applyResultToStudio must catch overlap!
    const overlapBadges = bot.applyResultToStudio(overlapRes);
    const combinedBoostOnly = engine.computeMaxCurveBoostDb();
    assert(combinedBoostOnly > 10.0, `Expected overlapping boost > 10 dB, got ${combinedBoostOnly.toFixed(2)} dB`);
    assert(engine.config.preamp <= -10.0, `Expected preamp lowered <= -10 dB, got ${engine.config.preamp} dB`);
    assert(engine.computeEstimatedPeakDb() <= 0.05, `Expected net peak <= 0 dB, got ${engine.computeEstimatedPeakDb().toFixed(2)} dB`);
    assert.strictEqual(engine.config.limiterEnabled, true, 'Limiter must engage when combined peak exceeds +2 dB');
    assert.strictEqual(overlapBadges.filter((b) => b.startsWith('Preamp:')).length, 1, 'Only one final Preamp badge should appear');
    assert.strictEqual(engine.undoStack.length, 1, 'Patch + post-patch headroom trim must remain 1 undo step');
    assert.strictEqual(engine.undo(), true);
    assert.strictEqual(JSON.stringify(engine.exportPresetData()), preOverlapSnap, 'Single undo must revert overlapping AI patch and headroom trim');

    // Verify trebleAir (highshelf ~100%), PostEQ stacking, compressor makeup, and MBC postGain are all included
    engine.resetAllDSP();
    engine.updateEnhancer({ trebleAir: 6.0 });
    assert(engine.computeMaxCurveBoostDb() > 5.5, 'trebleAir highshelf should count full boost near top octave, not 50%');

    engine.resetAllDSP();
    engine.setGain(5, 5.0); // 1kHz PreEQ +5 dB
    engine.applyToCorrectionLayer('Stack Test', { bands: [{ freq: 1000, gain: 4.0, Q: 1.4, type: 'peaking' }] }, { recordUndo: false });
    assert(engine.computeMaxCurveBoostDb() > 8.5, 'PreEQ + PostEQ boosts at same freq must stack');

    engine.resetAllDSP();
    engine.updateCompressor({ enabled: true, makeup: 4.5 });
    assert(Math.abs(engine.computeEstimatedPeakDb() - 4.5) < 0.1, 'Enabled compressor makeup gain must be included');
    engine.updateCompressor({ enabled: false, makeup: 4.5 });
    assert(Math.abs(engine.computeEstimatedPeakDb()) < 0.1, 'Bypassed compressor makeup must NOT be included');

    engine.resetAllDSP();
    engine.updateMbc({
        enabled: true,
        bands: [
            { enabled: true, cutoffHz: 220, threshold: -18, ratio: 3, postGain: 3.5 },
            { enabled: false, cutoffHz: 3200, threshold: -18, ratio: 3, postGain: 12.0 },
            { enabled: true, cutoffHz: 20000, threshold: -18, ratio: 3, postGain: 1.0 },
        ],
    });
    assert(Math.abs(engine.computeEstimatedPeakDb() - 3.5) < 0.1, 'Only enabled MBC band postGain should count');

    // ── Test 10: Audio Summary Function (Synthetic Sine, FFT Regions, Silence, Byte Fallback & Chatbot Integration)
    assert.strictEqual(sandbox.AUDIO_SUMMARY_REGIONS.length, 9, 'Expected 9 frequency regions (8-10 range)');
    const sr = 48000;
    const fftSize = 4096;
    const binCount = fftSize / 2;
    const binHz = sr / fftSize;

    // Synthetic 1 kHz sine at 0.5 peak amplitude => peak -6.0 dBFS, RMS -9.0 dBFS, crest ~3.0 dB
    const sineTime = new Float32Array(fftSize);
    for (let i = 0; i < fftSize; i++) {
        sineTime[i] = 0.5 * Math.sin((2 * Math.PI * 1000 * i) / sr);
    }
    const synthFreqDb = new Float32Array(binCount).fill(-90);
    for (let b = 0; b < binCount; b++) {
        const f = b * binHz;
        if (f >= 60 && f < 120) synthFreqDb[b] = -12;
        if (f >= 4000 && f < 8000) synthFreqDb[b] = -36;
    }
    const sineSummary = sandbox.summarizeAudioSnapshots(
        [{ timeDomain: sineTime, freqDb: synthFreqDb }, { timeDomain: sineTime, freqDb: synthFreqDb }],
        sr,
        { fftSize, binCount },
    );
    assert.strictEqual(sineSummary.silent, false);
    assert(Math.abs(sineSummary.peakDb - (-6.0)) <= 0.2, `Expected peak ~-6.0 dBFS, got ${sineSummary.peakDb}`);
    assert(Math.abs(sineSummary.rmsDb - (-9.0)) <= 0.2, `Expected rms ~-9.0 dBFS, got ${sineSummary.rmsDb}`);
    assert(Math.abs(sineSummary.crestFactorDb - 3.0) <= 0.2, `Expected crest ~3.0 dB, got ${sineSummary.crestFactorDb}`);
    assert.strictEqual(Object.keys(sineSummary.regionsDb).length, 9);
    assert(sineSummary.regionsDb['60-120Hz'] > -14 && sineSummary.regionsDb['60-120Hz'] < -10,
        `Unexpected 60-120Hz level: ${sineSummary.regionsDb['60-120Hz']}`);
    assert(sineSummary.regionsDb['4-8kHz'] > -38 && sineSummary.regionsDb['4-8kHz'] < -34,
        `Unexpected 4-8kHz level: ${sineSummary.regionsDb['4-8kHz']}`);
    assert(sineSummary.regionsDb['60-120Hz'] > sineSummary.regionsDb['4-8kHz'] + 20);

    // Byte FFT fallback check (Uint8Array 0..255 mapped over -100..-30 dBFS)
    const byteFreq = new Uint8Array(binCount).fill(0);
    for (let b = 0; b < binCount; b++) {
        const f = b * binHz;
        if (f >= 250 && f < 500) byteFreq[b] = 255; // -30 dBFS
    }
    const byteSummary = sandbox.summarizeAudioSnapshots(
        [{ timeDomain: sineTime, freqBytes: byteFreq }],
        sr,
        { fftSize, binCount, minDecibels: -100, maxDecibels: -30 },
    );
    assert.strictEqual(byteSummary.silent, false);
    assert(Math.abs(byteSummary.regionsDb['250-500Hz'] - (-30.0)) <= 0.5,
        `Expected byte FFT 250-500Hz ~-30 dBFS, got ${byteSummary.regionsDb['250-500Hz']}`);

    // Silence must NOT invent peak/rms/crest/region measurements
    const zeroTime = new Float32Array(fftSize);
    const silentFreq = new Float32Array(binCount).fill(-Infinity);
    const silentSummary = sandbox.summarizeAudioSnapshots(
        [{ timeDomain: zeroTime, freqDb: silentFreq }],
        sr,
        { fftSize, binCount },
    );
    assert.strictEqual(silentSummary.silent, true);
    assert.strictEqual(silentSummary.peakDb, undefined);
    assert.strictEqual(silentSummary.rmsDb, undefined);
    assert.strictEqual(silentSummary.crestFactorDb, undefined);
    assert.strictEqual(silentSummary.regionsDb, undefined);

    // Not playing returns immediately with status='not_playing' and no measurements
    const notPlayingSummary = await engine.sampleAudioSummary({ durationMs: 250, intervalMs: 50 });
    assert.strictEqual(notPlayingSummary.status, 'not_playing');
    assert.strictEqual(notPlayingSummary.input, undefined);
    assert.strictEqual(notPlayingSummary.output, undefined);

    // Playing silent audio reports status='silent' with no invented numbers
    const playingEl = { paused: false, ended: false, playbackRate: 1.0 };
    const listenEngine = new sandbox.AudioEngine(playingEl);
    listenEngine.init();
    const silentLive = await listenEngine.sampleAudioSummary({ durationMs: 200, intervalMs: 50 });
    assert.strictEqual(silentLive.status, 'silent');
    assert.strictEqual(silentLive.input, undefined);
    assert.strictEqual(silentLive.output, undefined);

    // Playing real synthetic pre/post signals reports distinct summaries & Listening state in chatbot
    const preSignal = new Float32Array(4096);
    const postSignal = new Float32Array(4096);
    for (let i = 0; i < 4096; i++) {
        preSignal[i] = 0.25 * Math.sin((2 * Math.PI * 100 * i) / 48000);
        postSignal[i] = 0.5 * Math.sin((2 * Math.PI * 100 * i) / 48000);
    }
    const preFreq = new Float32Array(2048).fill(-85);
    const postFreq = new Float32Array(2048).fill(-85);
    for (let b = 0; b < 2048; b++) {
        const f = b * (48000 / 4096);
        if (f >= 60 && f < 120) {
            preFreq[b] = -18;
            postFreq[b] = -12;
        }
    }
    listenEngine.preAnalyser.fftSize = 4096;
    listenEngine.preAnalyser.frequencyBinCount = 2048;
    listenEngine.preAnalyser.getFloatTimeDomainData = (arr) => arr.set(preSignal);
    listenEngine.preAnalyser.getFloatFrequencyData = (arr) => arr.set(preFreq);
    listenEngine.postAnalyser.fftSize = 4096;
    listenEngine.postAnalyser.frequencyBinCount = 2048;
    listenEngine.postAnalyser.getFloatTimeDomainData = (arr) => arr.set(postSignal);
    listenEngine.postAnalyser.getFloatFrequencyData = (arr) => arr.set(postFreq);

    let sawListeningState = false;
    let sentSystemPrompt = '';
    const listenBot = new sandbox.SoundForgeWebAiChatbot(listenEngine, {
        onStateChanged: () => {
            if (listenBot.isListening) sawListeningState = true;
        },
    });
    listenBot.saveVaultConfig({
        providerId: 'groq',
        baseUrl: 'https://api.groq.com/openai/v1',
        model: 'openai/gpt-oss-120b',
        autoSelectModel: true,
        apiKey: 'gsk_listen_test',
    });
    mockFetchHandler = async (_url, init) => {
        const body = JSON.parse(init.body);
        sentSystemPrompt = body.messages[0].content;
        return {
            ok: true,
            status: 200,
            text: async () => JSON.stringify({
                choices: [{ message: { content: JSON.stringify({ reply: 'Checked measurements.', applySettings: false }) } }],
            }),
        };
    };
    await listenBot.sendMessage('Check my bass level', null, { listenDurationMs: 220, listenIntervalMs: 50 });
    assert.strictEqual(sawListeningState, true, 'Chatbot must enter Listening state while sampling audio');
    assert.strictEqual(listenBot.isListening, false, 'Listening state must clear after sampling');
    assert(sentSystemPrompt.includes('"status":"ok"'), 'System prompt context must contain ok audioAnalysis');
    assert(sentSystemPrompt.includes('NEVER claim you heard the audio'), 'System prompt must forbid claiming to hear absent audio');
    assert(!sentSystemPrompt.includes('timeDomain'), 'Raw PCM timeDomain arrays must never be included in prompt');
    assert(sentSystemPrompt.includes('"60-120Hz":-18') && sentSystemPrompt.includes('"60-120Hz":-12'),
        'Pre and post 60-120Hz region levels must appear in system prompt context');

    // Stopped playback in chatbot sends not_playing without inventing measurements
    playingEl.paused = true;
    await listenBot.sendMessage('Now audio is stopped', null, { listenDurationMs: 220, listenIntervalMs: 50 });
    assert(sentSystemPrompt.includes('"status":"not_playing"'), 'Stopped playback must report not_playing');
    assert(!sentSystemPrompt.includes('"crestFactorDb"'), 'Stopped playback must not invent measurements');

    // ── Test 11: Support the Developer Config, Placeholder Detection, Static UPI URI & Offline QR Generator
    const supportState = sandbox.getSupportConfigState();
    assert.strictEqual(supportState.upiConfigured, true);
    assert.strictEqual(supportState.bmcConfigured, true);
    assert.strictEqual(supportState.upiId, '8584893458-2@ibl');
    assert.strictEqual(supportState.displayName, 'MD TAUSIF ALI ANSARI');
    assert.strictEqual(supportState.bmcUrl, 'https://buymeacoffee.com/mdtausif');
    assert.strictEqual(
        supportState.upiUri,
        'upi://pay?pa=8584893458-2@ibl&pn=MD%20TAUSIF%20ALI%20ANSARI&cu=INR&tn=Support%20SoundForge%20EQ',
    );
    assert(!supportState.upiUri.includes('am='), 'Static UPI URI must NOT encode a fixed amount');

    // Placeholder / malformed values disable payment actions and return null URI
    const placeholderState = sandbox.getSupportConfigState({
        upiId: 'yourname@bank',
        displayName: 'Your Name',
        buyMeACoffeeUrl: 'https://buymeacoffee.com/yourhandle',
    });
    assert.strictEqual(placeholderState.upiConfigured, false);
    assert.strictEqual(placeholderState.upiUri, null);
    assert.strictEqual(placeholderState.bmcConfigured, false);
    assert.strictEqual(placeholderState.bmcUrl, '');

    assert.strictEqual(sandbox.isValidSupportUpiId('user@bank&am=999'), false);
    assert.strictEqual(sandbox.isValidSupportUpiId('placeholder@okaxis'), false);
    assert.strictEqual(sandbox.isValidSupportBmcUrl('http://buymeacoffee.com/mdtausif'), false);
    assert.strictEqual(sandbox.isValidSupportBmcUrl('https://evil.example.com/mdtausif'), false);
    assert.strictEqual(sandbox.isValidSupportBmcUrl('https://buymeacoffee.com/mdtausif?foo=bar'), false);

    // Offline QR generation checks: version, size, finder patterns, timing, dark module, format copy match, SVG output
    const qr = sandbox.SoundForgeQr.encodeQrMatrix(supportState.upiUri);
    assert.strictEqual(qr.version, 6, '94-byte static UPI URI should encode cleanly into V6-M');
    assert.strictEqual(qr.size, 41);
    assert.strictEqual(qr.modules[0][0], 1, 'Top-left finder corner must be dark');
    assert.strictEqual(qr.modules[3][3], 1, 'Top-left finder center must be dark');
    assert.strictEqual(qr.modules[1][1], 0, 'Top-left finder inner ring must be light');
    assert.strictEqual(qr.modules[qr.size - 8][8], 1, 'ISO dark module must be dark');
    for (let i = 8; i < qr.size - 8; i++) {
        assert.strictEqual(qr.modules[6][i], i % 2 === 0 ? 1 : 0, 'Horizontal timing pattern mismatch');
        assert.strictEqual(qr.modules[i][6], i % 2 === 0 ? 1 : 0, 'Vertical timing pattern mismatch');
    }
    const fmtCopy1 = [0, 1, 2, 3, 4, 5, 7, 8].map((c) => qr.modules[8][c]).join('')
        + [7, 5, 4, 3, 2, 1, 0].map((r) => qr.modules[r][8]).join('');
    const fmtCopy2 = [0, 1, 2, 3, 4, 5, 6].map((i) => qr.modules[qr.size - 1 - i][8]).join('')
        + [0, 1, 2, 3, 4, 5, 6, 7].map((i) => qr.modules[8][qr.size - 8 + i]).join('');
    assert.strictEqual(fmtCopy1, fmtCopy2, 'Format info copies 1 and 2 must match identically');

    const qrSvg = sandbox.SoundForgeQr.renderQrSvg(supportState.upiUri, { size: 184, quietZone: 4 });
    assert(qrSvg.startsWith('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 49 49"'), 'SVG viewBox must include 4-module quiet zone');
    assert(qrSvg.includes('fill="#ffffff"') && qrSvg.includes('fill="#000000"'));
    assert.throws(() => sandbox.SoundForgeQr.encodeQrMatrix('X'.repeat(220)), /exceeds supported/);

    // Verify service worker caches both new offline support modules
    const swText = fs.readFileSync(path.join(rootDir, 'frontend', 'sw.js'), 'utf8');
    assert(swText.includes('./assets/js/supportConfig.js') && swText.includes('./assets/js/qrGenerator.js'));

    // ── Test 12: Pro Web Studio Telemetry (Pre FFT, Tone Curve, Phase Correlation, Note Label)
    assert(engine.getPreFrequencyData() instanceof Uint8Array);
    const stereoData = engine.getStereoTimeDomainData();
    assert(stereoData.left instanceof Float32Array && stereoData.right instanceof Float32Array);

    engine.analyserL.getFloatTimeDomainData = (arr) => { for (let i = 0; i < arr.length; i++) arr[i] = 0.5; };
    engine.analyserR.getFloatTimeDomainData = (arr) => { for (let i = 0; i < arr.length; i++) arr[i] = -0.5; };
    assert(Math.abs(engine.getMeterLevels().correlation - (-1.0)) < 0.01, 'Inverted L/R must yield -1.0 phase correlation');
    engine.analyserR.getFloatTimeDomainData = (arr) => { for (let i = 0; i < arr.length; i++) arr[i] = 0.5; };
    assert(Math.abs(engine.getMeterLevels().correlation - 1.0) < 0.01, 'Identical L/R must yield +1.0 phase correlation');

    engine.resetAllDSP();
    engine.updateEnhancer({ bassBoost: 6.0, bassCutoffHz: 100 });
    const toneResp = engine.getToneResponseDb(new Float32Array([30, 1000, 16000]));
    assert(toneResp[0] > 5.0 && Math.abs(toneResp[1]) < 0.5, 'Tone response curve must reflect low-shelf bass boost');

    vm.runInNewContext(fs.readFileSync(path.join(jsDir, 'visualizer.js'), 'utf8'), sandbox);
    assert.strictEqual(sandbox.freqToNoteLabel(440), 'A4', '440 Hz must map to A4');
    assert.strictEqual(sandbox.freqToNoteLabel(880), 'A5', '880 Hz must map to A5');

    console.log('WEB_REGRESSION_SUITE_PASSED_ALL_ASSERTIONS');
}

runTests().catch((err) => {
    console.error('WEB_REGRESSION_TEST_FAILED:', err);
    process.exit(1);
});
