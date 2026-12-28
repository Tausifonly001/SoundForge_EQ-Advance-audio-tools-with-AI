/**
 * SoundForge EQ — Independent 32-Bit Web Audio DSP Engine
 * Copyright © 2026 Tausifonly001. All Rights Reserved.
 *
 * Signal Graph:
 *   InputSource (File/Stream/Raw Mic/Test & Calib Pure Tone)
 *     -> InputBus -> [PreAnalyser]
 *     -> DryPath (for instant A/B Master Bypass)
 *     -> WetPath -> Preamp (-24..+24 dB)
 *                -> Stage 1 PreEQ Console (7/10/12/31-Band ISO or Custom, 20Hz..20kHz, Q 0.1..18, Solo/Bypass)
 *                -> Stage 2 PostEQ Stack (Locked Headphone / AutoEQ Correction Layer)
 *                -> Sub-Rumble High-Pass Guard (18..65 Hz) & Tone Shaper (Sub-Bass -24..+24dB, Air, Tube Warmth)
 *                -> Master Dynamics Compressor
 *                -> 3-Band Multiband Compressor (Sub/Bass • Mids • Highs with Adjustable Crossovers)
 *                -> Stereo & Spatial Stage (Mid-Side Width 0..200%, Balance, L/R Swap, Mono, Bauer Crossfeed)
 *                -> Spatial Reverb (Synthesized Stereo IR Convolver: Booth/Studio/Hall)
 *                -> Toggleable Brickwall Safety Limiter
 *     -> Wet/Dry Crossfade -> Master Output Gain (0..200%) -> PostAnalyser & L/R Peak/RMS Meters -> Destination
 */

const DEFAULT_FREQUENCIES = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
const FREQ_LABELS = ['32Hz', '64Hz', '125Hz', '250Hz', '500Hz', '1kHz', '2kHz', '4kHz', '8kHz', '16kHz'];

const CONSOLE_FREQS = {
    band7: [63, 160, 400, 1000, 2500, 6300, 16000],
    band10: [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000],
    band12: [25, 45, 80, 140, 250, 450, 800, 1400, 2800, 5600, 10000, 16000],
    band31: [
        20, 25, 31.5, 40, 50, 63, 80, 100, 125, 160,
        200, 250, 315, 400, 500, 630, 800, 1000, 1250, 1600,
        2000, 2500, 3150, 4000, 5000, 6300, 8000, 10000, 12500, 16000, 20000,
    ],
};
const CALIBRATION_FREQS_HZ = [250, 500, 1000, 2000, 4000, 8000, 12500];
const AUDIO_SUMMARY_REGIONS = [
    { id: 'sub', label: '20-60Hz', minHz: 20, maxHz: 60 },
    { id: 'bass', label: '60-120Hz', minHz: 60, maxHz: 120 },
    { id: 'upperBass', label: '120-250Hz', minHz: 120, maxHz: 250 },
    { id: 'lowMid', label: '250-500Hz', minHz: 250, maxHz: 500 },
    { id: 'mid', label: '500Hz-1kHz', minHz: 500, maxHz: 1000 },
    { id: 'upperMid', label: '1-2kHz', minHz: 1000, maxHz: 2000 },
    { id: 'presence', label: '2-4kHz', minHz: 2000, maxHz: 4000 },
    { id: 'brilliance', label: '4-8kHz', minHz: 4000, maxHz: 8000 },
    { id: 'air', label: '8-20kHz', minHz: 8000, maxHz: 20000 },
];

/**
 * Streaming local audio summary accumulator.
 * Computes peak, RMS, crest factor, and power-averaged dBFS levels in 9 frequency regions
 * without retaining raw PCM audio buffers in memory.
 */
function createAudioSummaryAccumulator(sampleRate = 48000, fftSize = 4096, binCount = 2048, minDecibels = -100, maxDecibels = -30) {
    const sr = Number.isFinite(sampleRate) && sampleRate > 0 ? sampleRate : 48000;
    const effFft = Number.isFinite(fftSize) && fftSize > 0 ? fftSize : 4096;
    const effBins = Number.isFinite(binCount) && binCount > 0 ? binCount : Math.floor(effFft / 2);
    const binHz = sr / effFft;
    const regionCount = AUDIO_SUMMARY_REGIONS.length;
    const regionPowerSums = new Array(regionCount).fill(0);
    const regionBinCounts = new Array(regionCount).fill(0);

    const regionRanges = AUDIO_SUMMARY_REGIONS.map((r) => {
        const start = Math.max(0, Math.min(effBins - 1, Math.floor(r.minHz / binHz)));
        const end = Math.max(start, Math.min(effBins - 1, Math.ceil(r.maxHz / binHz) - 1));
        return { label: r.label, start, end };
    });

    let totalSamples = 0;
    let sumSq = 0;
    let maxAbs = 0;
    let frameCount = 0;

    return {
        pushFrame(timeDomain, freqData, isByteFreq = false) {
            frameCount++;
            if (timeDomain && timeDomain.length) {
                for (let i = 0; i < timeDomain.length; i++) {
                    const s = timeDomain[i];
                    if (!Number.isFinite(s)) continue;
                    const a = Math.abs(s);
                    if (a > maxAbs) maxAbs = a;
                    sumSq += s * s;
                    totalSamples++;
                }
            }
            if (freqData && freqData.length) {
                const limit = Math.min(freqData.length, effBins);
                const dbSpan = maxDecibels - minDecibels;
                for (let r = 0; r < regionCount; r++) {
                    const range = regionRanges[r];
                    const end = Math.min(range.end, limit - 1);
                    if (range.start > end) continue;
                    for (let bin = range.start; bin <= end; bin++) {
                        let db;
                        if (isByteFreq) {
                            const v = freqData[bin];
                            if (!Number.isFinite(v) || v <= 0) {
                                regionBinCounts[r]++;
                                continue;
                            }
                            db = minDecibels + (v / 255) * dbSpan;
                        } else {
                            db = freqData[bin];
                        }
                        if (Number.isFinite(db) && db > -140) {
                            regionPowerSums[r] += Math.pow(10, db / 10);
                        }
                        regionBinCounts[r]++;
                    }
                }
            }
        },
        finalize() {
            const rmsLin = totalSamples > 0 ? Math.sqrt(sumSq / totalSamples) : 0;
            const peakDbRaw = linearToDb(maxAbs);
            const rmsDbRaw = linearToDb(rmsLin);
            const isSilent = totalSamples === 0 || (peakDbRaw < -60 && rmsDbRaw < -70);

            if (isSilent) {
                return {
                    silent: true,
                    frames: frameCount,
                    sampleCount: totalSamples,
                };
            }

            const peakDb = Math.round(peakDbRaw * 10) / 10;
            const rmsDb = Math.round(rmsDbRaw * 10) / 10;
            const crestFactorDb = Math.round(Math.max(0, peakDbRaw - rmsDbRaw) * 10) / 10;
            const regionsDb = {};
            for (let r = 0; r < regionCount; r++) {
                const count = regionBinCounts[r];
                const meanPower = count > 0 ? regionPowerSums[r] / count : 0;
                const dbVal = meanPower > 1e-12 ? Math.max(-120, 10 * Math.log10(meanPower)) : -120;
                regionsDb[regionRanges[r].label] = Math.round(dbVal * 10) / 10;
            }

            return {
                silent: false,
                frames: frameCount,
                sampleCount: totalSamples,
                peakDb,
                rmsDb,
                crestFactorDb,
                regionsDb,
            };
        },
    };
}

/**
 * Summarizes an array of { timeDomain, freqDb | freqBytes } snapshots into compact stats.
 */
function summarizeAudioSnapshots(frames, sampleRate = 48000, options = {}) {
    const safeFrames = Array.isArray(frames) ? frames : [];
    const first = safeFrames[0] || {};
    const fftSize = options.fftSize || (first.timeDomain ? first.timeDomain.length : 4096);
    const freqArr = first.freqDb || first.freqBytes || null;
    const binCount = options.binCount || (freqArr ? freqArr.length : Math.floor(fftSize / 2));
    const minDb = Number.isFinite(options.minDecibels) ? options.minDecibels : -100;
    const maxDb = Number.isFinite(options.maxDecibels) ? options.maxDecibels : -30;
    const acc = createAudioSummaryAccumulator(sampleRate, fftSize, binCount, minDb, maxDb);
    for (const frame of safeFrames) {
        if (!frame || typeof frame !== 'object') continue;
        if (frame.freqDb) {
            acc.pushFrame(frame.timeDomain, frame.freqDb, false);
        } else if (frame.freqBytes) {
            acc.pushFrame(frame.timeDomain, frame.freqBytes, true);
        } else {
            acc.pushFrame(frame.timeDomain, null, false);
        }
    }
    return acc.finalize();
}

const MIN_GAIN = -24.0;
const MAX_GAIN = 24.0;
const MIN_PREAMP = -24.0;
const MAX_PREAMP = 24.0;
const MIN_FREQ = 20;
const MAX_FREQ = 20000;
const MIN_Q = 0.1;
const MAX_Q = 18.0;
const MAX_BANDS = 35;
const DEFAULT_Q = 1.0;

const FILTER_TYPES = [
    'peaking',
    'lowshelf',
    'highshelf',
    'highpass',
    'lowpass',
    'bandpass',
    'notch',
    'allpass',
];

const GAIN_BEARING_FILTER_TYPES = new Set(['peaking', 'lowshelf', 'highshelf']);

/**
 * Normalizes AI/preset/import filter type names and aliases into canonical Web Audio BiquadFilterType values.
 * Rejects unsupported identifiers safely to 'peaking'.
 */
function normalizeWebFilterType(raw) {
    if (raw === null || raw === undefined || typeof raw === 'boolean' || typeof raw === 'number' || typeof raw === 'object') {
        return 'peaking';
    }
    const compact = String(raw).trim().toLowerCase().replace(/[^a-z]/g, '');
    switch (compact) {
        case 'peaking':
        case 'peak':
        case 'pk':
        case 'bell':
        case 'parametric':
        case 'eq':
            return 'peaking';
        case 'lowshelf':
        case 'lshelf':
        case 'ls':
        case 'lsc':
        case 'bassshelf':
            return 'lowshelf';
        case 'highshelf':
        case 'hshelf':
        case 'hs':
        case 'hsc':
        case 'trebleshelf':
            return 'highshelf';
        case 'highpass':
        case 'hp':
        case 'hpf':
        case 'lowcut':
            return 'highpass';
        case 'lowpass':
        case 'lp':
        case 'lpf':
        case 'highcut':
            return 'lowpass';
        case 'bandpass':
        case 'bp':
        case 'bpf':
            return 'bandpass';
        case 'notch':
        case 'bandstop':
        case 'bs':
        case 'bsf':
        case 'br':
            return 'notch';
        case 'allpass':
        case 'ap':
        case 'apf':
            return 'allpass';
        default:
            return 'peaking';
    }
}

function clampNumber(value, min, max, fallback = 0) {
    if (value === null || value === undefined || typeof value === 'boolean' || typeof value === 'object') {
        return fallback;
    }
    if (typeof value === 'string' && value.trim() === '') return fallback;
    const num = Number(value);
    if (!Number.isFinite(num)) return fallback;
    return Math.min(max, Math.max(min, num));
}

function dbToLinear(db) {
    return Math.pow(10, db / 20);
}

function linearToDb(linear) {
    return linear > 1e-6 ? 20 * Math.log10(linear) : -120;
}

/**
 * Computes exact |H(e^jw)| magnitude for a W3C Web Audio BiquadFilter at evalFreqHz.
 * Uses RBJ Audio EQ Cookbook coefficients matching Web Audio BiquadFilterNode behavior
 * (S=1 for lowshelf/highshelf, Q in dB for lowpass/highpass).
 */
function computeBiquadMagnitude(type, freqHz, qVal, gainDb, evalFreqHz, sampleRate = 48000) {
    const sr = Number.isFinite(sampleRate) && sampleRate > 0 ? sampleRate : 48000;
    const fc = Math.min(sr * 0.495, Math.max(10, Number(freqHz) || 1000));
    const f = Math.min(sr * 0.499, Math.max(1, Number(evalFreqHz) || 1000));
    const q = Math.max(0.0001, Number.isFinite(Number(qVal)) ? Number(qVal) : 0.707);
    const g = Number.isFinite(Number(gainDb)) ? Number(gainDb) : 0;

    if (type === 'allpass') return 1.0;

    const w0 = (2 * Math.PI * fc) / sr;
    const cosw0 = Math.cos(w0);
    const sinw0 = Math.sin(w0);
    const A = Math.pow(10, g / 40);

    let b0 = 1, b1 = 0, b2 = 0, a0 = 1, a1 = 0, a2 = 0;

    switch (type) {
        case 'peaking': {
            if (Math.abs(g) < 1e-4) return 1.0;
            const alpha = sinw0 / (2 * q);
            b0 = 1 + alpha * A;
            b1 = -2 * cosw0;
            b2 = 1 - alpha * A;
            a0 = 1 + alpha / A;
            a1 = -2 * cosw0;
            a2 = 1 - alpha / A;
            break;
        }
        case 'lowshelf': {
            if (Math.abs(g) < 1e-4) return 1.0;
            const beta = sinw0 * Math.sqrt(2 * A);
            b0 = A * ((A + 1) - (A - 1) * cosw0 + beta);
            b1 = 2 * A * ((A - 1) - (A + 1) * cosw0);
            b2 = A * ((A + 1) - (A - 1) * cosw0 - beta);
            a0 = (A + 1) + (A - 1) * cosw0 + beta;
            a1 = -2 * ((A - 1) + (A + 1) * cosw0);
            a2 = (A + 1) + (A - 1) * cosw0 - beta;
            break;
        }
        case 'highshelf': {
            if (Math.abs(g) < 1e-4) return 1.0;
            const beta = sinw0 * Math.sqrt(2 * A);
            b0 = A * ((A + 1) + (A - 1) * cosw0 + beta);
            b1 = -2 * A * ((A - 1) + (A + 1) * cosw0);
            b2 = A * ((A + 1) + (A - 1) * cosw0 - beta);
            a0 = (A + 1) - (A - 1) * cosw0 + beta;
            a1 = 2 * ((A - 1) - (A + 1) * cosw0);
            a2 = (A + 1) - (A - 1) * cosw0 - beta;
            break;
        }
        case 'highpass': {
            const qLin = Math.pow(10, q / 20);
            const alpha = sinw0 / (2 * Math.max(1e-4, qLin));
            b0 = (1 + cosw0) * 0.5;
            b1 = -(1 + cosw0);
            b2 = (1 + cosw0) * 0.5;
            a0 = 1 + alpha;
            a1 = -2 * cosw0;
            a2 = 1 - alpha;
            break;
        }
        case 'lowpass': {
            const qLin = Math.pow(10, q / 20);
            const alpha = sinw0 / (2 * Math.max(1e-4, qLin));
            b0 = (1 - cosw0) * 0.5;
            b1 = 1 - cosw0;
            b2 = (1 - cosw0) * 0.5;
            a0 = 1 + alpha;
            a1 = -2 * cosw0;
            a2 = 1 - alpha;
            break;
        }
        case 'bandpass': {
            const alpha = sinw0 / (2 * q);
            b0 = alpha;
            b1 = 0;
            b2 = -alpha;
            a0 = 1 + alpha;
            a1 = -2 * cosw0;
            a2 = 1 - alpha;
            break;
        }
        case 'notch': {
            const alpha = sinw0 / (2 * q);
            b0 = 1;
            b1 = -2 * cosw0;
            b2 = 1;
            a0 = 1 + alpha;
            a1 = -2 * cosw0;
            a2 = 1 - alpha;
            break;
        }
        default:
            return 1.0;
    }

    const w = (2 * Math.PI * f) / sr;
    const cw = Math.cos(w);
    const sw = Math.sin(w);
    const c2w = Math.cos(2 * w);
    const s2w = Math.sin(2 * w);

    const numRe = b0 + b1 * cw + b2 * c2w;
    const numIm = -(b1 * sw + b2 * s2w);
    const denRe = a0 + a1 * cw + a2 * c2w;
    const denIm = -(a1 * sw + a2 * s2w);

    const denMagSq = denRe * denRe + denIm * denIm;
    if (denMagSq < 1e-24) return 1.0;
    return Math.sqrt((numRe * numRe + numIm * numIm) / denMagSq);
}

function formatFreqLabel(freq) {
    const f = Math.round(freq);
    return f >= 1000 ? `${(f / 1000).toFixed(f % 1000 === 0 ? 0 : 1)}kHz` : `${f}Hz`;
}

function createDefaultBands() {
    return DEFAULT_FREQUENCIES.map((freq, index) => ({
        id: `band-${index + 1}`,
        freq,
        gain: 0,
        Q: DEFAULT_Q,
        type: 'peaking',
        enabled: true,
        solo: false,
    }));
}

function createBandsForConsole(mode = 'band10') {
    const freqs = CONSOLE_FREQS[mode] || CONSOLE_FREQS.band10;
    const defaultQ = mode === 'band31' ? 4.3 : (mode === 'band12' ? 1.55 : (mode === 'band7' ? 1.2 : DEFAULT_Q));
    return freqs.map((freq, index) => ({
        id: `${mode}-${index + 1}`,
        freq,
        gain: 0,
        Q: defaultQ,
        type: 'peaking',
        enabled: true,
        solo: false,
    }));
}

function createDefaultMbcConfig() {
    return {
        enabled: false,
        bands: [
            { enabled: true, cutoffHz: 220, threshold: -18, ratio: 3.5, knee: 8, attack: 0.012, release: 0.2, postGain: 0.0 },
            { enabled: true, cutoffHz: 3200, threshold: -18, ratio: 3.0, knee: 8, attack: 0.012, release: 0.2, postGain: 0.0 },
            { enabled: true, cutoffHz: 20000, threshold: -18, ratio: 2.5, knee: 8, attack: 0.012, release: 0.2, postGain: 0.0 },
        ],
    };
}

function createDefaultDSPConfig() {
    return {
        version: 3,
        consoleMode: 'band10',
        preamp: 0,
        outputGain: 1.0,
        limiterEnabled: true,
        bypassed: false,
        postEqEnabled: false,
        postEqName: '',
        postEqBands: [],
        bands: createDefaultBands(),
        compressor: {
            enabled: false,
            threshold: -18,
            knee: 12,
            ratio: 3.5,
            attack: 0.01,
            release: 0.25,
            makeup: 0,
        },
        mbc: createDefaultMbcConfig(),
        stereo: {
            width: 1.0,
            balance: 0.0,
            crossfeed: 0.0,
            mono: false,
            swapLR: false,
        },
        enhancer: {
            warmth: 0.0,
            bassBoost: 0.0,
            bassCutoffHz: 85,
            bassQ: 0.707,
            subRumbleGuard: false,
            subRumbleHz: 28,
            trebleAir: 0.0,
            reverbEnabled: false,
            reverbMix: 0.15,
            reverbSize: 'studio',
        },
    };
}

class AudioEngine {
    constructor(audioElement) {
        this.audioElement = audioElement;
        this.context = null;
        this.isInitialized = false;

        // Input sources
        this.mediaSource = null;
        this.micStream = null;
        this.micSource = null;
        this.micGainNode = null;
        this.testSource = null;
        this.testGainNode = null;
        this.testMode = 'off'; // 'off' | 'pink' | 'white' | 'sine' | 'sweep'
        this.testFreq = 1000;
        this.activeSourceType = 'file'; // 'file' | 'stream' | 'mic' | 'test'

        // State
        this.config = createDefaultDSPConfig();
        this.consoleMode = 'band10';
        this.consoleBanks = {
            band7: createBandsForConsole('band7'),
            band10: createBandsForConsole('band10'),
            band12: createBandsForConsole('band12'),
            band31: createBandsForConsole('band31'),
            custom: createBandsForConsole('band10'),
        };
        this.bandCounter = 100;
        this.bands = createDefaultBands().map((b) => ({ ...b, filterNode: null }));
        this.postEqBands = []; // { id, freq, gain, Q, type, enabled, filterNode }
        this._evalContext = null;
        this._evalFilter = null;

        // Undo / Redo History (25 Steps)
        this.undoStack = [];
        this.redoStack = [];
        this._lastUndoCheckpoint = null;
        this._lastUndoAt = 0;

        // Graph nodes
        this.inputBus = null;
        this.dryPathGain = null;
        this.wetPathGain = null;
        this.preampNode = null;
        this.eqOutputNode = null;
        this.postEqInputNode = null;
        this.postEqOutputNode = null;
        this.soloNodes = [];

        // Tone Shaper
        this.subRumbleFilter = null;
        this.bassBoostFilter = null;
        this.trebleAirFilter = null;
        this.warmthShaper = null;
        this.warmthDryGain = null;
        this.warmthWetGain = null;
        this.toneOutputNode = null;

        // Dynamics Compressor & 3-Band Multiband Compressor
        this.compressorNode = null;
        this.compMakeupGain = null;
        this.compDryGain = null;
        this.compWetGain = null;
        this.compOutputNode = null;
        this.mbcDryGain = null;
        this.mbcWetGain = null;
        this.mbcOutputNode = null;
        this.mbcNodes = []; // [{ filters: [...], comp, postGain }]

        // Stereo & Spatial Matrix
        this.stereoSplitter = null;
        this.stereoMerger = null;
        this.gainLL = null;
        this.gainRL = null;
        this.gainLR = null;
        this.gainRR = null;
        this.swapSwitch = false;
        this.crossfeedFilterL = null;
        this.crossfeedFilterR = null;
        this.crossfeedDelayL = null;
        this.crossfeedDelayR = null;
        this.crossfeedGainL = null;
        this.crossfeedGainR = null;
        this.stereoOutputNode = null;

        // Spatial Reverb
        this.reverbConvolver = null;
        this.reverbDryGain = null;
        this.reverbWetGain = null;
        this.reverbOutputNode = null;
        this.reverbBuffers = {};

        // Safety Limiter
        this.limiterNode = null;
        this.limiterDryGain = null;
        this.limiterWetGain = null;
        this.limiterOutputNode = null;

        // Output & Analysers
        this.postMixNode = null;
        this.masterGainNode = null;
        this.preAnalyser = null;
        this.postAnalyser = null;
        this.meterSplitter = null;
        this.analyserL = null;
        this.analyserR = null;
        this.meterBufferL = null;
        this.meterBufferR = null;
        this.clipHoldL = false;
        this.clipHoldR = false;
        this.onClipCallback = null;
    }

    /**
     * Initialize AudioContext and full independent DSP graph.
     * Safe to call multiple times.
     */
    init() {
        if (this.isInitialized) return;

        const AudioCtx = window.AudioContext || window.webkitAudioContext;
        this.context = new AudioCtx({ latencyHint: 'interactive' });

        // Keep HTML5 media volume independent of system lock; gain handled via Output Master
        this.audioElement.volume = 1.0;

        // Input Bus (explicit stereo speaker upmix so mono mics/files feed both L & R cleanly)
        this.inputBus = this.context.createGain();
        this.inputBus.gain.value = 1.0;
        this.inputBus.channelCount = 2;
        this.inputBus.channelCountMode = 'explicit';
        this.inputBus.channelInterpretation = 'speakers';

        // MediaElementSource (must be created once per <audio> element)
        if (!this.mediaSource) {
            this.mediaSource = this.context.createMediaElementSource(this.audioElement);
            this.mediaSource.connect(this.inputBus);
        }

        // Pre-DSP Analyser
        this.preAnalyser = this.context.createAnalyser();
        this.preAnalyser.fftSize = 4096;
        this.preAnalyser.smoothingTimeConstant = 0.78;
        this.inputBus.connect(this.preAnalyser);

        // Master Dry / Wet A-B Bypass Nodes
        this.dryPathGain = this.context.createGain();
        this.wetPathGain = this.context.createGain();
        this.inputBus.connect(this.dryPathGain);

        // 1. Preamp Stage
        this.preampNode = this.context.createGain();
        this.inputBus.connect(this.preampNode);

        // 2. Parametric PreEQ Stage + Stage 2 PostEQ Headphone Correction Stack
        this.eqOutputNode = this.context.createGain();
        this.postEqInputNode = this.context.createGain();
        this.postEqOutputNode = this.context.createGain();
        this.eqOutputNode.connect(this.postEqInputNode);
        this.setBandsFromArray(this.bands.length ? this.bands : createDefaultBands(), true);
        this.setPostEqBands(this.postEqBands, true);

        // 3. Tone Shaper Stage (Sub-Rumble Guard, Bass, Air, Tube Warmth)
        this.buildToneShaperStage();

        // 4. Dynamics Compressor & 3-Band MBC Stage
        this.buildCompressorStage();
        this.buildMbcStage();

        // 5. Stereo & Crossfeed Stage
        this.buildStereoStage();

        // 6. Spatial Reverb Stage
        this.buildReverbStage();

        // 7. Safety Limiter Stage
        this.buildLimiterStage();

        // 8. Final Mix, Master Gain, Analysers & Destination
        this.postMixNode = this.context.createGain();
        this.dryPathGain.connect(this.postMixNode);
        this.limiterOutputNode.connect(this.wetPathGain);
        this.wetPathGain.connect(this.postMixNode);

        this.masterGainNode = this.context.createGain();
        this.postMixNode.connect(this.masterGainNode);

        this.postAnalyser = this.context.createAnalyser();
        this.postAnalyser.fftSize = 4096;
        this.postAnalyser.smoothingTimeConstant = 0.8;

        this.masterGainNode.connect(this.postAnalyser);
        this.postAnalyser.connect(this.context.destination);

        // Stereo Peak/RMS Metering
        this.meterSplitter = this.context.createChannelSplitter(2);
        this.analyserL = this.context.createAnalyser();
        this.analyserR = this.context.createAnalyser();
        this.analyserL.fftSize = 1024;
        this.analyserR.fftSize = 1024;
        this.meterBufferL = new Float32Array(this.analyserL.fftSize);
        this.meterBufferR = new Float32Array(this.analyserR.fftSize);

        this.masterGainNode.connect(this.meterSplitter);
        this.meterSplitter.connect(this.analyserL, 0);
        this.meterSplitter.connect(this.analyserR, 1);

        this.isInitialized = true;
        this.syncAllDSPParameters(true);
    }

    buildToneShaperStage() {
        this.subRumbleFilter = this.context.createBiquadFilter();
        this.subRumbleFilter.type = 'highpass';
        this.subRumbleFilter.frequency.value = 10;
        this.subRumbleFilter.Q.value = 0.707;

        this.bassBoostFilter = this.context.createBiquadFilter();
        this.bassBoostFilter.type = 'lowshelf';
        this.bassBoostFilter.frequency.value = 85;
        this.bassBoostFilter.Q.value = 0.707;

        this.trebleAirFilter = this.context.createBiquadFilter();
        this.trebleAirFilter.type = 'highshelf';
        this.trebleAirFilter.frequency.value = 9500;
        this.trebleAirFilter.Q.value = 0.707;

        this.warmthShaper = this.context.createWaveShaper();
        this.warmthShaper.oversample = '4x';
        this.warmthShaper.curve = this.makeWarmthCurve(0);

        this.warmthDryGain = this.context.createGain();
        this.warmthWetGain = this.context.createGain();
        this.toneOutputNode = this.context.createGain();

        this.postEqOutputNode.connect(this.subRumbleFilter);
        this.subRumbleFilter.connect(this.bassBoostFilter);
        this.bassBoostFilter.connect(this.trebleAirFilter);

        this.trebleAirFilter.connect(this.warmthDryGain);
        this.trebleAirFilter.connect(this.warmthShaper);
        this.warmthShaper.connect(this.warmthWetGain);

        this.warmthDryGain.connect(this.toneOutputNode);
        this.warmthWetGain.connect(this.toneOutputNode);
    }

    makeWarmthCurve(amount) {
        const samples = 2048;
        const curve = new Float32Array(samples);
        const drive = 1 + amount * 5.5;
        for (let i = 0; i < samples; i++) {
            const x = (i * 2) / samples - 1;
            if (amount <= 0.001) {
                curve[i] = x;
            } else {
                // Warm asymmetric soft-clipping curve (subtle 2nd harmonic warmth)
                const shaped = Math.tanh((x + 0.06 * amount * (x * x)) * drive) / Math.tanh(drive);
                curve[i] = shaped;
            }
        }
        return curve;
    }

    buildCompressorStage() {
        this.compressorNode = this.context.createDynamicsCompressor();
        this.compMakeupGain = this.context.createGain();
        this.compDryGain = this.context.createGain();
        this.compWetGain = this.context.createGain();
        this.compOutputNode = this.context.createGain();

        this.toneOutputNode.connect(this.compDryGain);
        this.compDryGain.connect(this.compOutputNode);

        this.toneOutputNode.connect(this.compressorNode);
        this.compressorNode.connect(this.compMakeupGain);
        this.compMakeupGain.connect(this.compWetGain);
        this.compWetGain.connect(this.compOutputNode);
    }

    buildMbcStage() {
        this.mbcDryGain = this.context.createGain();
        this.mbcWetGain = this.context.createGain();
        this.mbcOutputNode = this.context.createGain();

        this.compOutputNode.connect(this.mbcDryGain);
        this.mbcDryGain.connect(this.mbcOutputNode);
        this.mbcWetGain.connect(this.mbcOutputNode);

        this.mbcNodes = [0, 1, 2].map((idx) => {
            const comp = this.context.createDynamicsCompressor();
            const postGain = this.context.createGain();
            const filters = [];

            if (idx === 0) {
                const lp = this.context.createBiquadFilter();
                lp.type = 'lowpass';
                lp.Q.value = 0.707;
                this.compOutputNode.connect(lp);
                lp.connect(comp);
                filters.push(lp);
            } else if (idx === 1) {
                const hp = this.context.createBiquadFilter();
                hp.type = 'highpass';
                hp.Q.value = 0.707;
                const lp = this.context.createBiquadFilter();
                lp.type = 'lowpass';
                lp.Q.value = 0.707;
                this.compOutputNode.connect(hp);
                hp.connect(lp);
                lp.connect(comp);
                filters.push(hp, lp);
            } else {
                const hp = this.context.createBiquadFilter();
                hp.type = 'highpass';
                hp.Q.value = 0.707;
                this.compOutputNode.connect(hp);
                hp.connect(comp);
                filters.push(hp);
            }
            comp.connect(postGain);
            postGain.connect(this.mbcWetGain);
            return { filters, comp, postGain };
        });
    }

    buildStereoStage() {
        this.stereoSplitter = this.context.createChannelSplitter(2);
        this.stereoMerger = this.context.createChannelMerger(2);
        this.stereoOutputNode = this.context.createGain();

        this.gainLL = this.context.createGain();
        this.gainRL = this.context.createGain();
        this.gainLR = this.context.createGain();
        this.gainRR = this.context.createGain();

        // Crossfeed network (Bauer lowpass + ~0.26ms interaural delay)
        this.crossfeedFilterL = this.context.createBiquadFilter();
        this.crossfeedFilterL.type = 'lowpass';
        this.crossfeedFilterL.frequency.value = 700;
        this.crossfeedFilterL.Q.value = 0.7;

        this.crossfeedFilterR = this.context.createBiquadFilter();
        this.crossfeedFilterR.type = 'lowpass';
        this.crossfeedFilterR.frequency.value = 700;
        this.crossfeedFilterR.Q.value = 0.7;

        this.crossfeedDelayL = this.context.createDelay(0.01);
        this.crossfeedDelayL.delayTime.value = 0.00026;
        this.crossfeedDelayR = this.context.createDelay(0.01);
        this.crossfeedDelayR.delayTime.value = 0.00026;

        this.crossfeedGainL = this.context.createGain();
        this.crossfeedGainR = this.context.createGain();

        this.mbcOutputNode.connect(this.stereoSplitter);

        // Matrix connections (L=0, R=1)
        this.stereoSplitter.connect(this.gainLL, 0);
        this.stereoSplitter.connect(this.gainRL, 1);
        this.stereoSplitter.connect(this.gainLR, 0);
        this.stereoSplitter.connect(this.gainRR, 1);

        this.gainLL.connect(this.stereoMerger, 0, 0);
        this.gainRL.connect(this.stereoMerger, 0, 0);
        this.gainLR.connect(this.stereoMerger, 0, 1);
        this.gainRR.connect(this.stereoMerger, 0, 1);

        // Contralateral crossfeed L -> R and R -> L
        this.stereoSplitter.connect(this.crossfeedFilterL, 0);
        this.crossfeedFilterL.connect(this.crossfeedDelayL);
        this.crossfeedDelayL.connect(this.crossfeedGainL);
        this.crossfeedGainL.connect(this.stereoMerger, 0, 1);

        this.stereoSplitter.connect(this.crossfeedFilterR, 1);
        this.crossfeedFilterR.connect(this.crossfeedDelayR);
        this.crossfeedDelayR.connect(this.crossfeedGainR);
        this.crossfeedGainR.connect(this.stereoMerger, 0, 0);

        this.stereoMerger.connect(this.stereoOutputNode);
    }

    buildReverbStage() {
        this.reverbConvolver = this.context.createConvolver();
        this.reverbDryGain = this.context.createGain();
        this.reverbWetGain = this.context.createGain();
        this.reverbOutputNode = this.context.createGain();

        // Pre-generate 3 clean algorithmic stereo room IRs
        this.reverbBuffers.booth = this.createImpulseResponse(0.45, 3.8);
        this.reverbBuffers.studio = this.createImpulseResponse(1.1, 3.0);
        this.reverbBuffers.hall = this.createImpulseResponse(2.4, 2.2);
        this.reverbConvolver.buffer = this.reverbBuffers.studio;

        this.stereoOutputNode.connect(this.reverbDryGain);
        this.reverbDryGain.connect(this.reverbOutputNode);

        this.stereoOutputNode.connect(this.reverbConvolver);
        this.reverbConvolver.connect(this.reverbWetGain);
        this.reverbWetGain.connect(this.reverbOutputNode);
    }

    createImpulseResponse(durationSec, decay) {
        const rate = this.context.sampleRate;
        const length = Math.floor(rate * durationSec);
        const impulse = this.context.createBuffer(2, length, rate);
        for (let ch = 0; ch < 2; ch++) {
            const data = impulse.getChannelData(ch);
            let lp = 0;
            for (let i = 0; i < length; i++) {
                const env = Math.pow(1 - i / length, decay);
                const white = Math.random() * 2 - 1;
                // Gentle lowpass damping on reverb tail for warm natural acoustics
                lp = lp * 0.6 + white * 0.4;
                data[i] = lp * env;
            }
        }
        return impulse;
    }

    buildLimiterStage() {
        this.limiterNode = this.context.createDynamicsCompressor();
        this.limiterNode.threshold.value = -0.5;
        this.limiterNode.knee.value = 0.0;
        this.limiterNode.ratio.value = 20.0;
        this.limiterNode.attack.value = 0.001;
        this.limiterNode.release.value = 0.05;

        this.limiterDryGain = this.context.createGain();
        this.limiterWetGain = this.context.createGain();
        this.limiterOutputNode = this.context.createGain();

        this.reverbOutputNode.connect(this.limiterDryGain);
        this.limiterDryGain.connect(this.limiterOutputNode);

        this.reverbOutputNode.connect(this.limiterNode);
        this.limiterNode.connect(this.limiterWetGain);
        this.limiterWetGain.connect(this.limiterOutputNode);
    }

    async resume() {
        if (this.context && this.context.state === 'suspended') {
            await this.context.resume();
        }
    }

    // ─── Parameter Smooth Setter ────────────────────────────────────────────────

    setSmoothParam(audioParam, targetValue, immediate = false) {
        if (!this.context || !audioParam) return;
        const now = this.context.currentTime;
        if (immediate) {
            audioParam.cancelScheduledValues(now);
            audioParam.setValueAtTime(targetValue, now);
        } else {
            audioParam.setTargetAtTime(targetValue, now, 0.015);
        }
    }

    // ─── Parametric EQ Management ───────────────────────────────────────────────

    initDefaultBands() {
        this.setBandsFromArray(createDefaultBands(), true);
    }

    createFilterForBand(bandData) {
        const filter = this.context.createBiquadFilter();
        const type = normalizeWebFilterType(bandData.type);
        filter.type = type;
        filter.frequency.value = clampNumber(bandData.freq, MIN_FREQ, MAX_FREQ, 1000);
        filter.Q.value = clampNumber(bandData.Q, MIN_Q, MAX_Q, DEFAULT_Q);
        filter.gain.value = GAIN_BEARING_FILTER_TYPES.has(type) ? clampNumber(bandData.gain, MIN_GAIN, MAX_GAIN, 0) : 0;
        return filter;
    }

    setBandsFromArray(bandConfigs, immediate = false) {
        // Disconnect old filter nodes
        this.bands.forEach((b) => {
            if (b.filterNode) {
                try { b.filterNode.disconnect(); } catch { }
            }
        });

        const safeList = (Array.isArray(bandConfigs) ? bandConfigs : createDefaultBands())
            .filter((b) => b && typeof b === 'object' && !Array.isArray(b))
            .slice(0, MAX_BANDS);
        this.bands = safeList.map((b, idx) => {
            const rawId = typeof b.id === 'string' ? b.id.replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 32) : '';
            const type = normalizeWebFilterType(b.type);
            const normalized = {
                id: rawId || `band-${++this.bandCounter}-${idx}`,
                freq: clampNumber(b.freq, MIN_FREQ, MAX_FREQ, 1000),
                gain: GAIN_BEARING_FILTER_TYPES.has(type) ? clampNumber(b.gain, MIN_GAIN, MAX_GAIN, 0) : 0,
                Q: clampNumber(b.Q ?? b.q, MIN_Q, MAX_Q, DEFAULT_Q),
                type,
                enabled: b.enabled !== false,
                solo: Boolean(b.solo),
                filterNode: null,
            };
            if (this.context) {
                normalized.filterNode = this.createFilterForBand(normalized);
            }
            return normalized;
        });

        this.config.bands = this.bands.map(({ filterNode, ...rest }) => ({ ...rest }));
        if (this.isInitialized) {
            this.rebuildEQConnections(immediate);
        }
    }

    addBand(options = {}) {
        if (this.bands.length >= MAX_BANDS) {
            return null;
        }
        const safeOpts = options && typeof options === 'object' && !Array.isArray(options) ? options : {};
        const type = normalizeWebFilterType(safeOpts.type);
        const band = {
            id: `band-${++this.bandCounter}`,
            freq: clampNumber(safeOpts.freq, MIN_FREQ, MAX_FREQ, 1000),
            gain: GAIN_BEARING_FILTER_TYPES.has(type) ? clampNumber(safeOpts.gain, MIN_GAIN, MAX_GAIN, 0) : 0,
            Q: clampNumber(safeOpts.Q ?? safeOpts.q, MIN_Q, MAX_Q, 1.4),
            type,
            enabled: safeOpts.enabled !== false,
            solo: false,
            filterNode: null,
        };
        if (this.context) {
            band.filterNode = this.createFilterForBand(band);
        }
        this.bands.push(band);
        // Keep sorted by frequency for tidy UI & deterministic curve
        this.bands.sort((a, b) => a.freq - b.freq);
        this.syncBandConfigArray();
        if (this.isInitialized) {
            this.rebuildEQConnections();
        }
        return band;
    }

    removeBand(bandId) {
        const index = this.bands.findIndex((b) => b.id === bandId);
        if (index === -1) return false;
        const [removed] = this.bands.splice(index, 1);
        if (removed.filterNode) {
            try { removed.filterNode.disconnect(); } catch { }
        }
        this.syncBandConfigArray();
        if (this.isInitialized) {
            this.rebuildEQConnections();
        }
        return true;
    }

    updateBand(bandId, updates) {
        const band = this.bands.find((b) => b.id === bandId);
        if (!band) return null;

        let needsRewire = false;

        if ('freq' in updates) {
            band.freq = clampNumber(updates.freq, MIN_FREQ, MAX_FREQ, band.freq);
            if (band.filterNode) this.setSmoothParam(band.filterNode.frequency, band.freq);
        }
        if ('gain' in updates) {
            band.gain = clampNumber(updates.gain, MIN_GAIN, MAX_GAIN, band.gain);
            if (band.filterNode) this.setSmoothParam(band.filterNode.gain, band.gain);
        }
        if ('Q' in updates || 'q' in updates) {
            band.Q = clampNumber(updates.Q ?? updates.q, MIN_Q, MAX_Q, band.Q);
            if (band.filterNode) this.setSmoothParam(band.filterNode.Q, band.Q);
        }
        if ('type' in updates && updates.type !== undefined) {
            band.type = normalizeWebFilterType(updates.type);
            if (!GAIN_BEARING_FILTER_TYPES.has(band.type)) {
                band.gain = 0;
                if (band.filterNode) this.setSmoothParam(band.filterNode.gain, 0);
            }
            if (band.filterNode) band.filterNode.type = band.type;
        }
        if ('enabled' in updates) {
            const nextEnabled = Boolean(updates.enabled);
            if (band.enabled !== nextEnabled) {
                band.enabled = nextEnabled;
                needsRewire = true;
            }
        }
        if ('solo' in updates) {
            const nextSolo = Boolean(updates.solo);
            if (band.solo !== nextSolo) {
                band.solo = nextSolo;
                needsRewire = true;
            } else if (nextSolo) {
                needsRewire = true;
            }
        }

        // Update solo bandpass frequency/Q live if band is currently soloed
        if (band.solo && ('freq' in updates || 'Q' in updates)) {
            needsRewire = true;
        }

        this.syncBandConfigArray();
        if (this.isInitialized && needsRewire) {
            this.rebuildEQConnections();
        }
        return band;
    }

    setGain(bandIndexOrId, value) {
        const band = typeof bandIndexOrId === 'number'
            ? this.bands[bandIndexOrId]
            : this.bands.find((b) => b.id === bandIndexOrId);
        if (!band) return 0;
        const updated = this.updateBand(band.id, { gain: value });
        return updated ? updated.gain : 0;
    }

    syncBandConfigArray() {
        this.config.bands = this.bands.map(({ filterNode, ...rest }) => ({ ...rest }));
        if (this.consoleBanks[this.consoleMode]) {
            this.consoleBanks[this.consoleMode] = this.config.bands.map((b) => ({ ...b }));
        }
    }

    setConsoleMode(mode) {
        if (!['band7', 'band10', 'band12', 'band31', 'custom'].includes(mode)) return;
        if (this.consoleMode === mode) return;
        this.recordUndoImmediate();
        this.syncBandConfigArray();
        this.consoleMode = mode;
        this.config.consoleMode = mode;
        const bank = this.consoleBanks[mode] || createBandsForConsole(mode);
        this.setBandsFromArray(bank);
    }

    // ─── Dual-Stage PostEQ Correction Layer ────────────────────────────────────

    setPostEqBands(bandConfigs, immediate = false) {
        this.postEqBands.forEach((b) => {
            if (b.filterNode) {
                try { b.filterNode.disconnect(); } catch { }
            }
        });
        const list = (Array.isArray(bandConfigs) ? bandConfigs : [])
            .filter((b) => b && typeof b === 'object' && !Array.isArray(b))
            .slice(0, MAX_BANDS);
        this.postEqBands = list.map((b, idx) => {
            const type = normalizeWebFilterType(b.type);
            const norm = {
                id: b.id || `posteq-${idx + 1}`,
                freq: clampNumber(b.freq, MIN_FREQ, MAX_FREQ, 1000),
                gain: GAIN_BEARING_FILTER_TYPES.has(type) ? clampNumber(b.gain, MIN_GAIN, MAX_GAIN, 0) : 0,
                Q: clampNumber(b.Q ?? b.q, MIN_Q, MAX_Q, DEFAULT_Q),
                type,
                enabled: b.enabled !== false,
                filterNode: null,
            };
            if (this.context) norm.filterNode = this.createFilterForBand(norm);
            return norm;
        });
        this.config.postEqBands = this.postEqBands.map(({ filterNode, ...rest }) => ({ ...rest }));
        if (this.isInitialized) this.rebuildPostEQConnections(immediate);
    }

    rebuildPostEQConnections() {
        if (!this.context || !this.postEqInputNode || !this.postEqOutputNode) return;
        try { this.postEqInputNode.disconnect(); } catch { }
        this.postEqBands.forEach((b) => {
            if (b.filterNode) {
                try { b.filterNode.disconnect(); } catch { }
            }
        });
        const active = this.config.postEqEnabled ? this.postEqBands.filter((b) => b.enabled && b.filterNode) : [];
        if (active.length === 0) {
            this.postEqInputNode.connect(this.postEqOutputNode);
            return;
        }
        this.postEqInputNode.connect(active[0].filterNode);
        for (let i = 0; i < active.length - 1; i++) {
            active[i].filterNode.connect(active[i + 1].filterNode);
        }
        active[active.length - 1].filterNode.connect(this.postEqOutputNode);
    }

    applyToCorrectionLayer(name, presetConfig, options = { recordUndo: true }) {
        if (!presetConfig || !Array.isArray(presetConfig.bands)) return;
        if (options.recordUndo !== false) this.recordUndoImmediate();
        this.config.postEqEnabled = true;
        this.config.postEqName = String(name || 'Headphone Correction').slice(0, 48);
        this.setPostEqBands(presetConfig.bands);
        if (typeof presetConfig.preamp === 'number' && Number.isFinite(presetConfig.preamp)) {
            const targetPreamp = clampNumber(presetConfig.preamp, MIN_PREAMP, MAX_PREAMP, this.config.preamp);
            // Preserve deeper negative headroom attenuation when stacking PostEQ atop an active EQ boost
            this.setPreamp(Math.min(this.config.preamp, targetPreamp));
        }
    }

    setPostEqEnabled(enabled, options = { recordUndo: true }) {
        if (options.recordUndo !== false) this.recordUndoImmediate();
        this.config.postEqEnabled = Boolean(enabled);
        if (this.isInitialized) this.rebuildPostEQConnections();
        return this.config.postEqEnabled;
    }

    clearPostEqLayer(options = { recordUndo: true }) {
        if (options.recordUndo !== false) this.recordUndoImmediate();
        this.config.postEqEnabled = false;
        this.config.postEqName = '';
        this.setPostEqBands([]);
    }

    // ─── Undo / Redo History & Auto-Preamp Compensation ────────────────────────

    get canUndo() { return this.undoStack.length > 0; }
    get canRedo() { return this.redoStack.length > 0; }

    recordUndoImmediate() {
        const snap = this.exportPresetData();
        this.undoStack.push(snap);
        if (this.undoStack.length > 25) this.undoStack.shift();
        this.redoStack = [];
        this._lastUndoCheckpoint = snap;
        this._lastUndoAt = Date.now();
    }

    maybePushUndoCheckpoint() {
        const current = this.exportPresetData();
        if (!this._lastUndoCheckpoint) {
            this._lastUndoCheckpoint = current;
            return;
        }
        if (Date.now() - this._lastUndoAt >= 650) {
            this.undoStack.push(this._lastUndoCheckpoint);
            if (this.undoStack.length > 25) this.undoStack.shift();
            this.redoStack = [];
            this._lastUndoAt = Date.now();
        }
        this._lastUndoCheckpoint = current;
    }

    undo() {
        if (!this.undoStack.length) return false;
        this.redoStack.push(this.exportPresetData());
        if (this.redoStack.length > 25) this.redoStack.shift();
        const prev = this.undoStack.pop();
        this.applyPreset(prev, { recordUndo: false });
        this._lastUndoCheckpoint = this.exportPresetData();
        return true;
    }

    redo() {
        if (!this.redoStack.length) return false;
        this.undoStack.push(this.exportPresetData());
        if (this.undoStack.length > 25) this.undoStack.shift();
        const next = this.redoStack.pop();
        this.applyPreset(next, { recordUndo: false });
        this._lastUndoCheckpoint = this.exportPresetData();
        return true;
    }

    computeMaxCurveBoostDb() {
        const sr = this.getSampleRate();
        const filters = [];

        for (const b of this.bands) {
            if (b && b.enabled) {
                filters.push({ type: b.type, freq: b.freq, Q: b.Q, gain: GAIN_BEARING_FILTER_TYPES.has(b.type) ? b.gain : 0 });
            }
        }
        if (this.config.postEqEnabled) {
            for (const b of this.postEqBands) {
                if (b && b.enabled) {
                    filters.push({ type: b.type, freq: b.freq, Q: b.Q, gain: GAIN_BEARING_FILTER_TYPES.has(b.type) ? b.gain : 0 });
                }
            }
        }
        const enh = this.config.enhancer || {};
        if (enh.subRumbleGuard) {
            filters.push({ type: 'highpass', freq: enh.subRumbleHz || 28, Q: 0.707, gain: 0 });
        }
        if (Math.abs(enh.bassBoost || 0) > 1e-4) {
            filters.push({ type: 'lowshelf', freq: enh.bassCutoffHz || 85, Q: enh.bassQ || 0.707, gain: enh.bassBoost || 0 });
        }
        if (Math.abs(enh.trebleAir || 0) > 1e-4) {
            filters.push({ type: 'highshelf', freq: 9500, Q: 0.707, gain: enh.trebleAir || 0 });
        }

        if (!filters.length) return 0;

        // Dense log grid (20Hz..20kHz) plus each filter's exact center frequency so high-Q peaks are captured.
        const freqSet = new Set();
        const steps = 256;
        const logMin = Math.log(20);
        const logMax = Math.log(20000);
        for (let i = 0; i <= steps; i++) {
            freqSet.add(Math.exp(logMin + ((logMax - logMin) * i) / steps));
        }
        for (const flt of filters) {
            if (Number.isFinite(flt.freq) && flt.freq >= 20 && flt.freq <= 20000) {
                freqSet.add(flt.freq);
            }
        }

        let maxDb = 0;
        for (const evalF of freqSet) {
            let totalDb = 0;
            for (const flt of filters) {
                const mag = computeBiquadMagnitude(flt.type, flt.freq, flt.Q, flt.gain, evalF, sr);
                totalDb += linearToDb(mag);
            }
            if (totalDb > maxDb) maxDb = totalDb;
        }
        return maxDb;
    }

    computeEstimatedPeakDb() {
        const boost = this.computeMaxCurveBoostDb();
        const outDb = this.config.outputGain > 0.001 ? 20 * Math.log10(this.config.outputGain) : -60;
        const compMakeupDb = this.config.compressor?.enabled
            ? Math.max(0, clampNumber(this.config.compressor.makeup, -12, 24, 0))
            : 0;
        let mbcPostGainDb = 0;
        if (this.config.mbc?.enabled && Array.isArray(this.config.mbc.bands)) {
            for (const mb of this.config.mbc.bands) {
                if (mb && mb.enabled !== false) {
                    mbcPostGainDb = Math.max(mbcPostGainDb, clampNumber(mb.postGain, -18, 18, 0));
                }
            }
        }
        return boost + this.config.preamp + Math.max(0, outDb) + compMakeupDb + mbcPostGainDb;
    }

    autoCompensatePreamp() {
        this.recordUndoImmediate();
        const boost = this.computeMaxCurveBoostDb();
        const target = boost > 0.2 ? -Math.min(20, Math.round(boost * 10) / 10) : 0;
        this.setPreamp(target);
        return target;
    }

    // ─── Per-Band 3-Band Multiband Compressor ──────────────────────────────────

    updateMbc(updates, immediate = false) {
        if (!updates || typeof updates !== 'object' || Array.isArray(updates)) return this.config.mbc;
        const m = this.config.mbc;
        if ('enabled' in updates) m.enabled = Boolean(updates.enabled);
        if (Array.isArray(updates.bands) && updates.bands.length >= 3) {
            const b1Raw = updates.bands[1] && typeof updates.bands[1] === 'object' ? updates.bands[1] : {};
            const b0Raw = updates.bands[0] && typeof updates.bands[0] === 'object' ? updates.bands[0] : {};
            const b1Cut = clampNumber(b1Raw.cutoffHz, 300, 12000, m.bands[1].cutoffHz);
            const b0Cut = clampNumber(b0Raw.cutoffHz, 60, b1Cut - 150, m.bands[0].cutoffHz);
            const cuts = [b0Cut, b1Cut, 20000];
            m.bands = [0, 1, 2].map((i) => {
                const rawItem = updates.bands[i];
                const u = rawItem && typeof rawItem === 'object' && !Array.isArray(rawItem) ? rawItem : {};
                return {
                    enabled: u.enabled !== false,
                    cutoffHz: cuts[i],
                    threshold: clampNumber(u.threshold ?? u.thresholdDb, -60, 0, m.bands[i].threshold),
                    ratio: clampNumber(u.ratio, 1, 20, m.bands[i].ratio),
                    knee: clampNumber(u.knee ?? u.kneeDb, 0, 40, m.bands[i].knee),
                    attack: clampNumber(
                        u.attack !== undefined ? u.attack : (typeof u.attackMs === 'number' ? u.attackMs / 1000 : m.bands[i].attack),
                        0.001, 0.5, m.bands[i].attack,
                    ),
                    release: clampNumber(
                        u.release !== undefined ? u.release : (typeof u.releaseMs === 'number' ? u.releaseMs / 1000 : m.bands[i].release),
                        0.02, 1.0, m.bands[i].release,
                    ),
                    postGain: clampNumber(u.postGain ?? u.postGainDb, -18, 18, m.bands[i].postGain),
                };
            });
        }
        this.syncMbcToAudioNodes(immediate);
        return m;
    }

    updateMbcBand(index, updates, immediate = false) {
        const m = this.config.mbc;
        if (index < 0 || index > 2) return null;
        const b = m.bands[index];
        if ('enabled' in updates) b.enabled = Boolean(updates.enabled);
        if ('cutoffHz' in updates && index < 2) {
            b.cutoffHz = index === 0
                ? clampNumber(updates.cutoffHz, 60, m.bands[1].cutoffHz - 150, b.cutoffHz)
                : clampNumber(updates.cutoffHz, m.bands[0].cutoffHz + 150, 12000, b.cutoffHz);
        }
        if ('threshold' in updates) b.threshold = clampNumber(updates.threshold, -60, 0, b.threshold);
        if ('ratio' in updates) b.ratio = clampNumber(updates.ratio, 1, 20, b.ratio);
        if ('knee' in updates) b.knee = clampNumber(updates.knee, 0, 40, b.knee);
        if ('attackMs' in updates) b.attack = clampNumber(updates.attackMs / 1000, 0.001, 0.5, b.attack);
        if ('releaseMs' in updates) b.release = clampNumber(updates.releaseMs / 1000, 0.02, 1.0, b.release);
        if ('postGain' in updates) b.postGain = clampNumber(updates.postGain, -18, 18, b.postGain);
        this.syncMbcToAudioNodes(immediate);
        return b;
    }

    syncMbcToAudioNodes(immediate = false) {
        if (!this.isInitialized || !this.mbcNodes.length) return;
        const m = this.config.mbc;
        this.setSmoothParam(this.mbcDryGain.gain, m.enabled ? 0 : 1, immediate);
        this.setSmoothParam(this.mbcWetGain.gain, m.enabled ? 1 : 0, immediate);
        const lowMid = m.bands[0].cutoffHz;
        const midHigh = m.bands[1].cutoffHz;
        m.bands.forEach((b, i) => {
            const n = this.mbcNodes[i];
            if (!n) return;
            if (i === 0) this.setSmoothParam(n.filters[0].frequency, lowMid, immediate);
            if (i === 1) {
                this.setSmoothParam(n.filters[0].frequency, lowMid, immediate);
                this.setSmoothParam(n.filters[1].frequency, midHigh, immediate);
            }
            if (i === 2) this.setSmoothParam(n.filters[0].frequency, midHigh, immediate);
            this.setSmoothParam(n.comp.threshold, b.enabled ? b.threshold : 0, immediate);
            this.setSmoothParam(n.comp.ratio, b.enabled ? b.ratio : 1, immediate);
            this.setSmoothParam(n.comp.knee, b.knee, immediate);
            this.setSmoothParam(n.comp.attack, b.attack, immediate);
            this.setSmoothParam(n.comp.release, b.release, immediate);
            this.setSmoothParam(n.postGain.gain, b.enabled ? dbToLinear(b.postGain) : 1.0, immediate);
        });
    }

    applyAudiogramCalibration(leftThresholdsDb, rightThresholdsDb) {
        if (!Array.isArray(leftThresholdsDb) || !Array.isArray(rightThresholdsDb)) return;
        this.recordUndoImmediate();
        const n = Math.min(leftThresholdsDb.length, rightThresholdsDb.length, CALIBRATION_FREQS_HZ.length);
        let total = 0, sumL = 0, sumR = 0;
        for (let i = 0; i < n; i++) {
            sumL += Number(leftThresholdsDb[i]) || -28;
            sumR += Number(rightThresholdsDb[i]) || -28;
            total += 2;
        }
        const baseline = total > 0 ? (sumL + sumR) / total : -28;
        const bands = [];
        let maxGain = 0;
        for (let i = 0; i < n; i++) {
            const avgOff = (((Number(leftThresholdsDb[i]) || -28) - baseline) + ((Number(rightThresholdsDb[i]) || -28) - baseline)) * 0.5;
            const gain = clampNumber(avgOff, -12, 12, 0);
            if (gain > maxGain) maxGain = gain;
            bands.push({
                id: `cal-${i + 1}`,
                freq: CALIBRATION_FREQS_HZ[i],
                gain: Math.round(gain * 10) / 10,
                Q: 1.35,
                type: 'peaking',
                enabled: true,
                solo: false,
            });
        }
        this.consoleMode = 'custom';
        this.config.consoleMode = 'custom';
        this.setBandsFromArray(bands);
        this.consoleBanks.custom = this.bands.map(({ filterNode, ...rest }) => ({ ...rest }));
        if (maxGain > 0.5) this.setPreamp(-Math.min(18, Math.round(maxGain * 10) / 10));
        const balShift = clampNumber(((sumR / Math.max(1, n)) - (sumL / Math.max(1, n))) / 18, -0.5, 0.5, 0);
        this.updateStereo({ balance: Math.round(balShift * 100) / 100 });
    }

    rebuildEQConnections() {
        if (!this.context || !this.preampNode || !this.eqOutputNode) return;

        try { this.preampNode.disconnect(); } catch { }
        this.bands.forEach((b) => {
            if (b.filterNode) {
                try { b.filterNode.disconnect(); } catch { }
            }
        });
        this.soloNodes.forEach((n) => {
            try { n.disconnect(); } catch { }
        });
        this.soloNodes = [];

        const soloBands = this.bands.filter((b) => b.solo);
        if (soloBands.length > 0) {
            // Solo Audition Mode: route preamp in parallel through narrow bandpass filters
            soloBands.forEach((b) => {
                const bp = this.context.createBiquadFilter();
                bp.type = 'bandpass';
                bp.frequency.value = b.freq;
                bp.Q.value = Math.max(0.7, b.Q);
                this.preampNode.connect(bp);
                bp.connect(this.eqOutputNode);
                this.soloNodes.push(bp);
            });
            return;
        }

        const activeBands = this.bands.filter((b) => b.enabled && b.filterNode);
        if (activeBands.length === 0) {
            this.preampNode.connect(this.eqOutputNode);
            return;
        }

        this.preampNode.connect(activeBands[0].filterNode);
        for (let i = 0; i < activeBands.length - 1; i++) {
            activeBands[i].filterNode.connect(activeBands[i + 1].filterNode);
        }
        activeBands[activeBands.length - 1].filterNode.connect(this.eqOutputNode);
    }

    resetEQ() {
        this.consoleMode = 'band10';
        this.config.consoleMode = 'band10';
        this.setBandsFromArray(createDefaultBands());
    }

    resetAllDSP() {
        const defaults = createDefaultDSPConfig();
        this.consoleMode = defaults.consoleMode;
        this.config.consoleMode = defaults.consoleMode;
        this.config.preamp = defaults.preamp;
        this.config.outputGain = defaults.outputGain;
        this.config.limiterEnabled = defaults.limiterEnabled;
        this.config.bypassed = false;
        this.config.postEqEnabled = false;
        this.config.postEqName = '';
        this.setPostEqBands([]);
        this.setBandsFromArray(defaults.bands);
        this.updateCompressor(defaults.compressor);
        this.updateMbc(defaults.mbc);
        this.updateStereo(defaults.stereo);
        this.updateEnhancer(defaults.enhancer);
        this.syncAllDSPParameters();
    }

    // ─── Master & DSP Stage Setters ─────────────────────────────────────────────

    setPreamp(db) {
        this.config.preamp = clampNumber(db, MIN_PREAMP, MAX_PREAMP, 0);
        if (this.isInitialized) {
            this.setSmoothParam(this.preampNode.gain, dbToLinear(this.config.preamp));
        }
        return this.config.preamp;
    }

    setOutputGain(linearGain) {
        this.config.outputGain = clampNumber(linearGain, 0, 2.0, 1.0);
        if (this.isInitialized) {
            this.setSmoothParam(this.masterGainNode.gain, this.config.outputGain);
        }
        return this.config.outputGain;
    }

    setBypass(bypassed) {
        this.config.bypassed = Boolean(bypassed);
        if (this.isInitialized) {
            this.setSmoothParam(this.dryPathGain.gain, this.config.bypassed ? 1 : 0);
            this.setSmoothParam(this.wetPathGain.gain, this.config.bypassed ? 0 : 1);
        }
        return this.config.bypassed;
    }

    setLimiterEnabled(enabled) {
        this.config.limiterEnabled = Boolean(enabled);
        if (this.isInitialized) {
            this.setSmoothParam(this.limiterDryGain.gain, this.config.limiterEnabled ? 0 : 1);
            this.setSmoothParam(this.limiterWetGain.gain, this.config.limiterEnabled ? 1 : 0);
        }
        return this.config.limiterEnabled;
    }

    updateCompressor(updates, immediate = false) {
        const c = this.config.compressor;
        if ('enabled' in updates) c.enabled = Boolean(updates.enabled);
        if ('threshold' in updates) c.threshold = clampNumber(updates.threshold, -60, 0, c.threshold);
        if ('knee' in updates) c.knee = clampNumber(updates.knee, 0, 40, c.knee);
        if ('ratio' in updates) c.ratio = clampNumber(updates.ratio, 1, 20, c.ratio);
        if ('attack' in updates) c.attack = clampNumber(updates.attack, 0.001, 0.5, c.attack);
        if ('release' in updates) c.release = clampNumber(updates.release, 0.02, 1.0, c.release);
        if ('makeup' in updates) c.makeup = clampNumber(updates.makeup, -12, 24, c.makeup);

        if (this.isInitialized) {
            this.setSmoothParam(this.compressorNode.threshold, c.threshold, immediate);
            this.setSmoothParam(this.compressorNode.knee, c.knee, immediate);
            this.setSmoothParam(this.compressorNode.ratio, c.ratio, immediate);
            this.setSmoothParam(this.compressorNode.attack, c.attack, immediate);
            this.setSmoothParam(this.compressorNode.release, c.release, immediate);
            this.setSmoothParam(this.compMakeupGain.gain, dbToLinear(c.makeup), immediate);
            this.setSmoothParam(this.compDryGain.gain, c.enabled ? 0 : 1, immediate);
            this.setSmoothParam(this.compWetGain.gain, c.enabled ? 1 : 0, immediate);
        }
        return { ...c };
    }

    updateStereo(updates, immediate = false) {
        const s = this.config.stereo;
        if ('width' in updates) s.width = clampNumber(updates.width, 0, 2.0, s.width);
        if ('balance' in updates) s.balance = clampNumber(updates.balance, -1, 1, s.balance);
        if ('crossfeed' in updates) s.crossfeed = clampNumber(updates.crossfeed, 0, 1, s.crossfeed);
        if ('mono' in updates) s.mono = Boolean(updates.mono);
        if ('swapLR' in updates) s.swapLR = Boolean(updates.swapLR);

        if (this.isInitialized) {
            const w = s.mono ? 0 : s.width;
            const balL = s.balance > 0 ? (1 - s.balance) : 1;
            const balR = s.balance < 0 ? (1 + s.balance) : 1;
            // Attenuate direct feed subtly as crossfeed increases to keep perceived loudness flat
            const cfScale = 1 - 0.22 * s.crossfeed;

            let mLL = 0.5 * (1 + w) * balL * cfScale;
            let mRL = 0.5 * (1 - w) * balL * cfScale;
            let mLR = 0.5 * (1 - w) * balR * cfScale;
            let mRR = 0.5 * (1 + w) * balR * cfScale;

            if (s.swapLR) {
                [mLL, mRL] = [mRL, mLL];
                [mLR, mRR] = [mRR, mLR];
            }

            this.setSmoothParam(this.gainLL.gain, mLL, immediate);
            this.setSmoothParam(this.gainRL.gain, mRL, immediate);
            this.setSmoothParam(this.gainLR.gain, mLR, immediate);
            this.setSmoothParam(this.gainRR.gain, mRR, immediate);

            const cfGain = s.mono ? 0 : s.crossfeed * 0.42;
            this.setSmoothParam(this.crossfeedGainL.gain, cfGain * balR, immediate);
            this.setSmoothParam(this.crossfeedGainR.gain, cfGain * balL, immediate);
        }
        return { ...s };
    }

    updateEnhancer(updates, immediate = false) {
        const e = this.config.enhancer;
        if ('warmth' in updates) {
            e.warmth = clampNumber(updates.warmth, 0, 1, e.warmth);
            if (this.isInitialized) {
                this.warmthShaper.curve = this.makeWarmthCurve(e.warmth);
            }
        }
        if ('bassBoost' in updates) e.bassBoost = clampNumber(updates.bassBoost, -24, 24, e.bassBoost);
        if ('bassCutoffHz' in updates) e.bassCutoffHz = clampNumber(updates.bassCutoffHz, 25, 250, e.bassCutoffHz);
        if ('bassQ' in updates) e.bassQ = clampNumber(updates.bassQ, 0.4, 2.5, e.bassQ);
        if ('subRumbleGuard' in updates) e.subRumbleGuard = Boolean(updates.subRumbleGuard);
        if ('subRumbleHz' in updates) e.subRumbleHz = clampNumber(updates.subRumbleHz, 18, 65, e.subRumbleHz);
        if ('trebleAir' in updates) e.trebleAir = clampNumber(updates.trebleAir, 0, 12, e.trebleAir);
        if ('reverbEnabled' in updates) e.reverbEnabled = Boolean(updates.reverbEnabled);
        if ('reverbMix' in updates) e.reverbMix = clampNumber(updates.reverbMix, 0, 1, e.reverbMix);
        if ('reverbSize' in updates && ['booth', 'studio', 'hall'].includes(updates.reverbSize)) {
            e.reverbSize = updates.reverbSize;
            if (this.isInitialized && this.reverbBuffers[e.reverbSize]) {
                this.reverbConvolver.buffer = this.reverbBuffers[e.reverbSize];
            }
        }

        if (this.isInitialized) {
            this.setSmoothParam(this.subRumbleFilter.frequency, e.subRumbleGuard ? e.subRumbleHz : 10, immediate);
            this.setSmoothParam(this.bassBoostFilter.frequency, e.bassCutoffHz || 85, immediate);
            this.setSmoothParam(this.bassBoostFilter.Q, e.bassQ || 0.707, immediate);
            this.setSmoothParam(this.bassBoostFilter.gain, e.bassBoost, immediate);
            this.setSmoothParam(this.trebleAirFilter.gain, e.trebleAir, immediate);
            this.setSmoothParam(this.warmthDryGain.gain, 1 - e.warmth * 0.75, immediate);
            this.setSmoothParam(this.warmthWetGain.gain, e.warmth * 0.75, immediate);

            const revWet = e.reverbEnabled ? e.reverbMix : 0;
            this.setSmoothParam(this.reverbDryGain.gain, 1 - revWet * 0.5, immediate);
            this.setSmoothParam(this.reverbWetGain.gain, revWet, immediate);
        }
        return { ...e };
    }

    syncAllDSPParameters(immediate = false) {
        if (!this.isInitialized) return;
        this.setSmoothParam(this.preampNode.gain, dbToLinear(this.config.preamp), immediate);
        this.setSmoothParam(this.masterGainNode.gain, this.config.outputGain, immediate);
        this.setSmoothParam(this.dryPathGain.gain, this.config.bypassed ? 1 : 0, immediate);
        this.setSmoothParam(this.wetPathGain.gain, this.config.bypassed ? 0 : 1, immediate);
        this.setSmoothParam(this.limiterDryGain.gain, this.config.limiterEnabled ? 0 : 1, immediate);
        this.setSmoothParam(this.limiterWetGain.gain, this.config.limiterEnabled ? 1 : 0, immediate);
        this.updateCompressor({}, immediate);
        this.syncMbcToAudioNodes(immediate);
        this.updateStereo({}, immediate);
        this.updateEnhancer({}, immediate);
        this.rebuildEQConnections();
        this.rebuildPostEQConnections();
    }

    // ─── Presets (V3 Full Studio + V2 Backwards-Compatible + AutoEQ) ────────────

    applyPreset(presetConfig, options = { recordUndo: true }) {
        if (!presetConfig || typeof presetConfig !== 'object') return;
        if (options.recordUndo !== false) this.recordUndoImmediate();

        if (Array.isArray(presetConfig.bands) || presetConfig.version >= 2 || presetConfig.consoleMode) {
            if (typeof presetConfig.consoleMode === 'string' && ['band7', 'band10', 'band12', 'band31', 'custom'].includes(presetConfig.consoleMode)) {
                this.consoleMode = presetConfig.consoleMode;
                this.config.consoleMode = presetConfig.consoleMode;
            }
            if ('preamp' in presetConfig) this.config.preamp = clampNumber(presetConfig.preamp, MIN_PREAMP, MAX_PREAMP, 0);
            if ('outputGain' in presetConfig) {
                this.config.outputGain = clampNumber(presetConfig.outputGain, 0, 2.0, this.config.outputGain);
            }
            if ('limiterEnabled' in presetConfig) {
                this.config.limiterEnabled = Boolean(presetConfig.limiterEnabled);
            }
            if ('postEqEnabled' in presetConfig) this.config.postEqEnabled = Boolean(presetConfig.postEqEnabled);
            if (typeof presetConfig.postEqName === 'string') this.config.postEqName = presetConfig.postEqName;
            if (Array.isArray(presetConfig.postEqBands)) this.setPostEqBands(presetConfig.postEqBands);
            if (Array.isArray(presetConfig.bands)) {
                if (!presetConfig.consoleMode) {
                    const n = presetConfig.bands.length;
                    this.consoleMode = n === 7 ? 'band7' : n === 10 ? 'band10' : n === 12 ? 'band12' : n === 31 ? 'band31' : 'custom';
                    this.config.consoleMode = this.consoleMode;
                }
                this.setBandsFromArray(presetConfig.bands);
            }
            if (presetConfig.compressor) this.updateCompressor(presetConfig.compressor);
            if (presetConfig.mbc) this.updateMbc(presetConfig.mbc);
            if (presetConfig.stereo) this.updateStereo(presetConfig.stereo);
            if (presetConfig.enhancer) this.updateEnhancer(presetConfig.enhancer);
            if (this.isInitialized) {
                this.syncAllDSPParameters();
            }
            return;
        }

        // Legacy V1 10-band object: { "32Hz": 2.5, ... }
        const v1Bands = DEFAULT_FREQUENCIES.map((freq, idx) => {
            const label = FREQ_LABELS[idx];
            const gain = label in presetConfig ? clampNumber(presetConfig[label], MIN_GAIN, MAX_GAIN, 0) : 0;
            return {
                id: `band-${idx + 1}`,
                freq,
                gain,
                Q: DEFAULT_Q,
                type: 'peaking',
                enabled: true,
                solo: false,
            };
        });
        this.setBandsFromArray(v1Bands);
        if (this.isInitialized) {
            this.syncAllDSPParameters();
        }
    }

    exportPresetData() {
        return {
            version: 3,
            consoleMode: this.consoleMode,
            preamp: Number(this.config.preamp.toFixed(2)),
            outputGain: Number(this.config.outputGain.toFixed(3)),
            limiterEnabled: this.config.limiterEnabled,
            postEqEnabled: this.config.postEqEnabled,
            postEqName: this.config.postEqName,
            postEqBands: this.postEqBands.map((b) => ({
                id: b.id,
                freq: Math.round(b.freq * 100) / 100,
                gain: Math.round(b.gain * 100) / 100,
                Q: Math.round(b.Q * 1000) / 1000,
                type: b.type,
                enabled: b.enabled,
            })),
            bands: this.bands.map((b) => ({
                id: b.id,
                freq: Math.round(b.freq * 100) / 100,
                gain: Math.round(b.gain * 100) / 100,
                Q: Math.round(b.Q * 1000) / 1000,
                type: b.type,
                enabled: b.enabled,
            })),
            compressor: { ...this.config.compressor },
            mbc: {
                enabled: this.config.mbc.enabled,
                bands: this.config.mbc.bands.map((b) => ({ ...b })),
            },
            stereo: { ...this.config.stereo },
            enhancer: { ...this.config.enhancer },
        };
    }

    exportFullStudioBackup(localPresets = [], themeMode = 'cyanSlate') {
        return JSON.stringify({
            type: 'soundforge_full_backup',
            version: 6,
            copyright: 'Copyright © 2026 Tausifonly001. All Rights Reserved.',
            themeMode,
            activeConfig: this.exportPresetData(),
            savedPresets: Array.isArray(localPresets) ? localPresets.slice(0, 64) : [],
        }, null, 2);
    }

    getCurrentBands() {
        // Legacy convenience map if callers inspect 10-band keys
        const map = {};
        this.bands.forEach((b, idx) => {
            const label = FREQ_LABELS[idx] || formatFreqLabel(b.freq);
            map[label] = b.gain;
        });
        return map;
    }

    static parseEqualizerAPO(text) {
        const lines = String(text || '').split(/\r?\n/);
        let preamp = 0;
        const bands = [];
        const typeMap = {
            PK: 'peaking',
            PEQ: 'peaking',
            PEAKING: 'peaking',
            LS: 'lowshelf',
            LSC: 'lowshelf',
            LOW_SHELF: 'lowshelf',
            HS: 'highshelf',
            HSC: 'highshelf',
            HIGH_SHELF: 'highshelf',
            LP: 'lowpass',
            LPQ: 'lowpass',
            HP: 'highpass',
            HPQ: 'highpass',
            BP: 'bandpass',
            NO: 'notch',
            AP: 'allpass',
        };

        for (const rawLine of lines) {
            const line = rawLine.trim();
            if (!line || line.startsWith('#')) continue;

            const preampMatch = line.match(/^Preamp:\s*([+-]?\d+(?:\.\d+)?)\s*dB/i);
            if (preampMatch) {
                preamp = clampNumber(preampMatch[1], MIN_PREAMP, MAX_PREAMP, 0);
                continue;
            }

            const filterMatch = line.match(
                /^Filter\s+\d+:\s*(ON|OFF)\s+([A-Z_]+)\s+Fc\s+(\d+(?:\.\d+)?)\s*Hz(?:\s+Gain\s+([+-]?\d+(?:\.\d+)?)\s*dB)?(?:\s+Q\s+(\d+(?:\.\d+)?))?/i
            );
            if (filterMatch) {
                const enabled = filterMatch[1].toUpperCase() === 'ON';
                const rawType = filterMatch[2].toUpperCase();
                const type = typeMap[rawType] || 'peaking';
                const freq = clampNumber(filterMatch[3], MIN_FREQ, MAX_FREQ, 1000);
                const gain = filterMatch[4] !== undefined ? clampNumber(filterMatch[4], MIN_GAIN, MAX_GAIN, 0) : 0;
                const Q = filterMatch[5] !== undefined ? clampNumber(filterMatch[5], MIN_Q, MAX_Q, 1.0) : 0.707;
                bands.push({
                    id: `apo-${bands.length + 1}`,
                    freq,
                    gain,
                    Q,
                    type,
                    enabled,
                    solo: false,
                });
            }
        }

        if (bands.length === 0) {
            throw new Error('No valid EqualizerAPO / AutoEQ filters found');
        }
        return { version: 2, preamp, bands: bands.slice(0, MAX_BANDS) };
    }

    exportEqualizerAPO() {
        const reverseType = {
            peaking: 'PK',
            lowshelf: 'LSC',
            highshelf: 'HSC',
            lowpass: 'LPQ',
            highpass: 'HPQ',
            bandpass: 'BP',
            notch: 'NO',
            allpass: 'AP',
        };
        const lines = [`Preamp: ${this.config.preamp.toFixed(1)} dB`];
        this.bands.forEach((b, idx) => {
            const state = b.enabled ? 'ON' : 'OFF';
            const code = reverseType[b.type] || 'PK';
            lines.push(
                `Filter ${idx + 1}: ${state} ${code} Fc ${Math.round(b.freq)} Hz Gain ${b.gain.toFixed(1)} dB Q ${b.Q.toFixed(2)}`
            );
        });
        return lines.join('\n');
    }

    // ─── Input Sources: Live Mic / Line-In & Test Generator ─────────────────────

    async startLiveInput(deviceId = '', rawMode = true) {
        this.init();
        await this.resume();
        this.stopLiveInput();

        if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
            throw new Error('Live audio input is not supported in this browser/context (requires localhost or HTTPS)');
        }

        const audioConstraints = {
            echoCancellation: !rawMode,
            noiseSuppression: !rawMode,
            autoGainControl: !rawMode,
        };
        if (deviceId) {
            audioConstraints.deviceId = { exact: deviceId };
        }

        this.micStream = await navigator.mediaDevices.getUserMedia({ audio: audioConstraints });
        this.micSource = this.context.createMediaStreamSource(this.micStream);
        this.micGainNode = this.context.createGain();
        this.micGainNode.gain.value = 1.0;

        this.micSource.connect(this.micGainNode);
        this.micGainNode.connect(this.inputBus);
        this.activeSourceType = 'mic';
        return this.micStream;
    }

    setMicInputGain(linearGain) {
        if (this.micGainNode) {
            this.setSmoothParam(this.micGainNode.gain, clampNumber(linearGain, 0, 3.0, 1.0));
        }
    }

    stopLiveInput() {
        if (this.micSource) {
            try { this.micSource.disconnect(); } catch { }
            this.micSource = null;
        }
        if (this.micGainNode) {
            try { this.micGainNode.disconnect(); } catch { }
            this.micGainNode = null;
        }
        if (this.micStream) {
            this.micStream.getTracks().forEach((t) => t.stop());
            this.micStream = null;
        }
    }

    async startTestSignal(mode = 'pink', freq = 1000, levelDb = -18, calibChannel = 'C') {
        this.init();
        await this.resume();
        this.stopTestSignal();

        if (mode === 'off') {
            this.testMode = 'off';
            return;
        }

        this.testGainNode = this.context.createGain();
        this.testGainNode.gain.value = dbToLinear(clampNumber(levelDb, -48, -3, -18));

        if (calibChannel === 'L' || calibChannel === 'R') {
            this.testPannerNode = this.context.createStereoPanner();
            this.testPannerNode.pan.value = calibChannel === 'L' ? -1.0 : 1.0;
            this.testGainNode.connect(this.testPannerNode);
            this.testPannerNode.connect(this.inputBus);
        } else {
            this.testPannerNode = null;
            this.testGainNode.connect(this.inputBus);
        }

        this.testMode = mode;
        this.testFreq = clampNumber(freq, MIN_FREQ, MAX_FREQ, 1000);

        if (mode === 'sine' || mode === 'sweep' || mode === 'calib') {
            const osc = this.context.createOscillator();
            osc.type = 'sine';
            if (mode === 'sine' || mode === 'calib') {
                osc.frequency.value = this.testFreq;
            } else {
                const now = this.context.currentTime;
                osc.frequency.setValueAtTime(20, now);
                osc.frequency.exponentialRampToValueAtTime(20000, now + 8);
                osc.onended = () => {
                    if (this.testMode === 'sweep') {
                        this.startTestSignal('sweep', freq, levelDb);
                    }
                };
                osc.stop(now + 8.05);
            }
            osc.connect(this.testGainNode);
            osc.start();
            this.testSource = osc;
        } else {
            // White or Pink Noise loop buffer (4 seconds)
            const sr = this.context.sampleRate;
            const length = sr * 4;
            const buffer = this.context.createBuffer(2, length, sr);
            for (let ch = 0; ch < 2; ch++) {
                const data = buffer.getChannelData(ch);
                let b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0;
                for (let i = 0; i < length; i++) {
                    const white = Math.random() * 2 - 1;
                    if (mode === 'pink') {
                        b0 = 0.99886 * b0 + white * 0.0555179;
                        b1 = 0.99332 * b1 + white * 0.0750759;
                        b2 = 0.96900 * b2 + white * 0.1538520;
                        b3 = 0.86650 * b3 + white * 0.3104856;
                        b4 = 0.55000 * b4 + white * 0.5329522;
                        b5 = -0.7616 * b5 - white * 0.0168980;
                        data[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.11;
                        b6 = white * 0.115926;
                    } else {
                        data[i] = white * 0.5;
                    }
                }
            }
            const src = this.context.createBufferSource();
            src.buffer = buffer;
            src.loop = true;
            src.connect(this.testGainNode);
            src.start();
            this.testSource = src;
        }
    }

    setTestFrequency(freq) {
        this.testFreq = clampNumber(freq, MIN_FREQ, MAX_FREQ, 1000);
        if (this.testSource && this.testMode === 'sine' && this.testSource.frequency) {
            this.setSmoothParam(this.testSource.frequency, this.testFreq);
        }
    }

    stopTestSignal() {
        if (this.testSource) {
            try { this.testSource.stop(); } catch { }
            try { this.testSource.disconnect(); } catch { }
            this.testSource = null;
        }
        if (this.testGainNode) {
            try { this.testGainNode.disconnect(); } catch { }
            this.testGainNode = null;
        }
        if (this.testPannerNode) {
            try { this.testPannerNode.disconnect(); } catch { }
            this.testPannerNode = null;
        }
        this.testMode = 'off';
    }

    // ─── Analysis, Exact Frequency Response & Metering ──────────────────────────

    /**
     * Lazy OfflineAudioContext filter used to compute exact Biquad responses before AudioContext starts.
     */
    getEvalFilter(band) {
        if (band.filterNode) return band.filterNode;
        if (!this._evalFilter) {
            try {
                const OfflineCtx = window.OfflineAudioContext || window.webkitOfflineAudioContext;
                if (OfflineCtx) {
                    this._evalContext = new OfflineCtx(1, 1, 48000);
                    this._evalFilter = this._evalContext.createBiquadFilter();
                }
            } catch {
                return null;
            }
        }
        if (!this._evalFilter) return null;
        this._evalFilter.type = band.type;
        this._evalFilter.frequency.value = band.freq;
        this._evalFilter.Q.value = band.Q;
        this._evalFilter.gain.value = band.gain;
        return this._evalFilter;
    }

    getPostEqResponseDb(frequencyArray) {
        const len = frequencyArray.length;
        const dbOut = new Float32Array(len);
        if (!this.config.postEqEnabled || !this.postEqBands.length) return dbOut;
        const mag = new Float32Array(len);
        mag.fill(1.0);
        const tempMag = new Float32Array(len);
        const tempPhase = new Float32Array(len);
        for (const band of this.postEqBands) {
            if (!band.enabled) continue;
            const filter = this.getEvalFilter(band);
            if (!filter) continue;
            filter.getFrequencyResponse(frequencyArray, tempMag, tempPhase);
            for (let i = 0; i < len; i++) {
                mag[i] *= tempMag[i];
            }
        }
        for (let i = 0; i < len; i++) {
            dbOut[i] = linearToDb(mag[i]);
        }
        return dbOut;
    }

    /**
     * Computes exact composite EQ frequency response (including Preamp) over frequencyArray.
     */
    getCompositeResponseDb(frequencyArray) {
        const len = frequencyArray.length;
        const compositeMag = new Float32Array(len);
        const preampLinear = dbToLinear(this.config.preamp);
        compositeMag.fill(preampLinear);

        const tempMag = new Float32Array(len);
        const tempPhase = new Float32Array(len);
        for (const band of this.bands) {
            if (!band.enabled) continue;
            const filter = this.getEvalFilter(band);
            if (!filter) continue;
            filter.getFrequencyResponse(frequencyArray, tempMag, tempPhase);
            for (let i = 0; i < len; i++) {
                compositeMag[i] *= tempMag[i];
            }
        }

        const dbOut = new Float32Array(len);
        for (let i = 0; i < len; i++) {
            dbOut[i] = linearToDb(compositeMag[i]);
        }
        return dbOut;
    }

    getBandResponseDb(bandId, frequencyArray) {
        const len = frequencyArray.length;
        const dbOut = new Float32Array(len);
        const band = this.bands.find((b) => b.id === bandId);
        if (!band) return dbOut;

        const filter = this.getEvalFilter(band);
        if (!filter) return dbOut;

        const tempMag = new Float32Array(len);
        const tempPhase = new Float32Array(len);
        filter.getFrequencyResponse(frequencyArray, tempMag, tempPhase);
        for (let i = 0; i < len; i++) {
            dbOut[i] = linearToDb(tempMag[i]);
        }
        return dbOut;
    }

    getSampleRate() {
        return this.context ? this.context.sampleRate : 48000;
    }

    getFrequencyData() {
        const analyser = this.postAnalyser;
        if (!analyser) return new Uint8Array(0);
        const data = new Uint8Array(analyser.frequencyBinCount);
        analyser.getByteFrequencyData(data);
        return data;
    }

    getPreFrequencyData() {
        const analyser = this.preAnalyser;
        if (!analyser) return new Uint8Array(0);
        const data = new Uint8Array(analyser.frequencyBinCount);
        analyser.getByteFrequencyData(data);
        return data;
    }

    getStereoTimeDomainData() {
        if (!this.isInitialized || !this.analyserL || !this.analyserR) {
            return { left: new Float32Array(0), right: new Float32Array(0) };
        }
        this.analyserL.getFloatTimeDomainData(this.meterBufferL);
        this.analyserR.getFloatTimeDomainData(this.meterBufferR);
        return { left: this.meterBufferL, right: this.meterBufferR };
    }

    getToneResponseDb(frequencyArray) {
        const len = frequencyArray.length;
        const dbOut = new Float32Array(len);
        const enh = this.config.enhancer || {};
        const sr = this.getSampleRate();
        const filters = [];
        if (enh.subRumbleGuard) {
            filters.push({ type: 'highpass', freq: enh.subRumbleHz || 28, Q: 0.707, gain: 0 });
        }
        if (Math.abs(enh.bassBoost || 0) > 1e-4) {
            filters.push({ type: 'lowshelf', freq: enh.bassCutoffHz || 85, Q: enh.bassQ || 0.707, gain: enh.bassBoost || 0 });
        }
        if (Math.abs(enh.trebleAir || 0) > 1e-4) {
            filters.push({ type: 'highshelf', freq: 9500, Q: 0.707, gain: enh.trebleAir || 0 });
        }
        if (!filters.length) return dbOut;
        for (let i = 0; i < len; i++) {
            const f = frequencyArray[i];
            let sumDb = 0;
            for (const flt of filters) {
                sumDb += linearToDb(computeBiquadMagnitude(flt.type, flt.freq, flt.Q, flt.gain, f, sr));
            }
            dbOut[i] = sumDb;
        }
        return dbOut;
    }

    getTimeDomainData() {
        const analyser = this.postAnalyser;
        if (!analyser) return new Float32Array(0);
        const data = new Float32Array(analyser.fftSize);
        analyser.getFloatTimeDomainData(data);
        return data;
    }

    isAudioActivelyPlaying() {
        if (!this.isInitialized || !this.context || this.context.state !== 'running') return false;
        const mediaPlaying = Boolean(this.audioElement && this.audioElement.paused === false && !this.audioElement.ended);
        const micActive = Boolean(this.micStream && this.activeSourceType === 'mic');
        const testActive = Boolean(this.testSource && this.testMode !== 'off');
        return mediaPlaying || micActive || testActive;
    }

    async sampleAudioSummary(options = {}) {
        const sampleRate = this.getSampleRate();
        if (!this.isAudioActivelyPlaying() || !this.preAnalyser || !this.postAnalyser) {
            return {
                status: 'not_playing',
                sampledDurationSec: 0,
                sampleRate,
                message: 'No audio is currently playing (stopped or paused). No input/output measurements were captured.',
            };
        }

        const durationMs = Math.max(200, Number.isFinite(options.durationMs) ? options.durationMs : 10000);
        const intervalMs = Math.max(20, Number.isFinite(options.intervalMs) ? options.intervalMs : 200);
        const onProgress = typeof options.onProgress === 'function' ? options.onProgress : null;
        const signal = options.signal || null;

        const pre = this.preAnalyser;
        const post = this.postAnalyser;
        const preTime = new Float32Array(pre.fftSize || 4096);
        const postTime = new Float32Array(post.fftSize || 4096);
        const usePreFloatFreq = typeof pre.getFloatFrequencyData === 'function';
        const usePostFloatFreq = typeof post.getFloatFrequencyData === 'function';
        const preBins = pre.frequencyBinCount || Math.floor(preTime.length / 2);
        const postBins = post.frequencyBinCount || Math.floor(postTime.length / 2);
        const preFreq = usePreFloatFreq ? new Float32Array(preBins) : new Uint8Array(preBins);
        const postFreq = usePostFloatFreq ? new Float32Array(postBins) : new Uint8Array(postBins);

        const preAcc = createAudioSummaryAccumulator(
            sampleRate,
            preTime.length,
            preBins,
            Number.isFinite(pre.minDecibels) ? pre.minDecibels : -100,
            Number.isFinite(pre.maxDecibels) ? pre.maxDecibels : -30,
        );
        const postAcc = createAudioSummaryAccumulator(
            sampleRate,
            postTime.length,
            postBins,
            Number.isFinite(post.minDecibels) ? post.minDecibels : -100,
            Number.isFinite(post.maxDecibels) ? post.maxDecibels : -30,
        );

        const startedAt = Date.now();
        let elapsedMs = 0;

        while (true) {
            if (signal && signal.aborted) break;
            if (!this.isAudioActivelyPlaying() && preAcc.finalize().frames > 0) break;

            if (typeof pre.getFloatTimeDomainData === 'function') pre.getFloatTimeDomainData(preTime);
            if (typeof post.getFloatTimeDomainData === 'function') post.getFloatTimeDomainData(postTime);
            if (usePreFloatFreq) pre.getFloatFrequencyData(preFreq);
            else if (typeof pre.getByteFrequencyData === 'function') pre.getByteFrequencyData(preFreq);
            if (usePostFloatFreq) post.getFloatFrequencyData(postFreq);
            else if (typeof post.getByteFrequencyData === 'function') post.getByteFrequencyData(postFreq);

            preAcc.pushFrame(preTime, preFreq, !usePreFloatFreq);
            postAcc.pushFrame(postTime, postFreq, !usePostFloatFreq);

            elapsedMs = Date.now() - startedAt;
            if (onProgress) {
                onProgress({
                    elapsedMs: Math.min(elapsedMs, durationMs),
                    durationMs,
                    fraction: Math.min(1, elapsedMs / durationMs),
                });
            }
            if (elapsedMs >= durationMs) break;

            const waitMs = Math.min(intervalMs, durationMs - elapsedMs);
            await new Promise((resolve) => setTimeout(resolve, waitMs));
        }

        const sampledDurationSec = Math.round((Math.min(Date.now() - startedAt, durationMs) / 1000) * 10) / 10;
        const input = preAcc.finalize();
        const output = postAcc.finalize();

        if (input.silent && output.silent) {
            return {
                status: 'silent',
                sampledDurationSec,
                sampleRate,
                frames: input.frames,
                source: this.activeSourceType,
                message: 'Audio playback is active, but the sampled signal was silent (peak < -60 dBFS, RMS < -70 dBFS). No acoustic measurements were recorded.',
            };
        }

        return {
            status: 'ok',
            sampledDurationSec,
            sampleRate,
            frames: input.frames,
            source: this.activeSourceType,
            input,
            output,
        };
    }

    getMeterLevels() {
        if (!this.isInitialized || !this.analyserL || !this.analyserR) {
            return {
                peakL: -120, peakR: -120,
                rmsL: -120, rmsR: -120,
                clipL: false, clipR: false,
                compReduction: 0, limiterReduction: 0,
                correlation: 0,
            };
        }

        this.analyserL.getFloatTimeDomainData(this.meterBufferL);
        this.analyserR.getFloatTimeDomainData(this.meterBufferR);

        let maxL = 0, sumL = 0;
        let maxR = 0, sumR = 0;
        let sumLR = 0;
        const len = this.meterBufferL.length;

        for (let i = 0; i < len; i++) {
            const vL = this.meterBufferL[i];
            const vR = this.meterBufferR[i];
            const sL = Math.abs(vL);
            const sR = Math.abs(vR);
            if (sL > maxL) maxL = sL;
            if (sR > maxR) maxR = sR;
            sumL += vL * vL;
            sumR += vR * vR;
            sumLR += vL * vR;
        }

        const peakL = linearToDb(maxL);
        const peakR = linearToDb(maxR);
        const rmsL = linearToDb(Math.sqrt(sumL / len));
        const rmsR = linearToDb(Math.sqrt(sumR / len));
        const denom = Math.sqrt(sumL * sumR);
        const correlation = denom > 1e-9 ? Math.max(-1, Math.min(1, sumLR / denom)) : 0;

        if (peakL >= -0.1) this.clipHoldL = true;
        if (peakR >= -0.1) this.clipHoldR = true;

        return {
            peakL, peakR,
            rmsL, rmsR,
            clipL: this.clipHoldL,
            clipR: this.clipHoldR,
            compReduction: this.config.compressor.enabled && this.compressorNode ? this.compressorNode.reduction : 0,
            limiterReduction: this.config.limiterEnabled && this.limiterNode ? this.limiterNode.reduction : 0,
            correlation,
        };
    }

    resetClipHold() {
        this.clipHoldL = false;
        this.clipHoldR = false;
    }
}

window.AudioEngine = AudioEngine;
window.FREQ_LABELS = FREQ_LABELS;
window.DEFAULT_FREQUENCIES = DEFAULT_FREQUENCIES;
window.CONSOLE_FREQS = CONSOLE_FREQS;
window.CALIBRATION_FREQS_HZ = CALIBRATION_FREQS_HZ;
window.AUDIO_SUMMARY_REGIONS = AUDIO_SUMMARY_REGIONS;
window.createAudioSummaryAccumulator = createAudioSummaryAccumulator;
window.summarizeAudioSnapshots = summarizeAudioSnapshots;
window.FILTER_TYPES = FILTER_TYPES;
window.GAIN_BEARING_FILTER_TYPES = GAIN_BEARING_FILTER_TYPES;
window.normalizeWebFilterType = normalizeWebFilterType;
window.MAX_GAIN = MAX_GAIN;
window.MIN_GAIN = MIN_GAIN;
window.MIN_PREAMP = MIN_PREAMP;
window.MAX_PREAMP = MAX_PREAMP;
window.MIN_FREQ = MIN_FREQ;
window.MAX_FREQ = MAX_FREQ;
window.MIN_Q = MIN_Q;
window.MAX_Q = MAX_Q;
window.MAX_BANDS = MAX_BANDS;
window.createDefaultBands = createDefaultBands;
window.createDefaultDSPConfig = createDefaultDSPConfig;
window.computeBiquadMagnitude = computeBiquadMagnitude;
window.formatFreqLabel = formatFreqLabel;
