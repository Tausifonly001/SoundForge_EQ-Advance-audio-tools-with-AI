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
    Float32Array, Uint8Array, Math, Date, Set, Map, JSON, URL, Error, Array, Object, Number, String, Boolean, RegExp, console,
};
sandbox.window = sandbox;
sandbox.window.AudioContext = sandbox.AudioContext;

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
        model: 'llama-3.3-70b-versatile',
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

    console.log('WEB_REGRESSION_SUITE_PASSED_ALL_ASSERTIONS');
}

runTests().catch((err) => {
    console.error('WEB_REGRESSION_TEST_FAILED:', err);
    process.exit(1);
});
