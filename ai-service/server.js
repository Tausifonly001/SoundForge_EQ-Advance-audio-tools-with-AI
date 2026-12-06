// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
/**
 * SoundForge AI Microservice
 * Express server that interfaces with Google Gemini API
 * to generate full Parametric EQ + DSP presets (independent ±24 dB range).
 */

import 'dotenv/config';
import express from 'express';
import cors from 'cors';
import { GoogleGenAI } from '@google/genai';

const app = express();
const PORT = process.env.PORT || 3001;
const GEMINI_MODEL = process.env.GEMINI_MODEL || 'gemini-2.5-flash';

// --- CORS: Allow configured origin(s) and local development origins ---
const configuredOrigins = (process.env.ALLOWED_ORIGIN || 'http://localhost')
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean);

const LOCAL_DEV_ORIGIN_RE = /^https?:\/\/(localhost|127\.0\.0\.1|192\.168\.\d{1,3}\.\d{1,3}|10\.\d{1,3}\.\d{1,3}\.\d{1,3})(:\d+)?$/;

app.use(cors({
    origin(origin, callback) {
        if (!origin) return callback(null, true);
        if (configuredOrigins.includes(origin) || LOCAL_DEV_ORIGIN_RE.test(origin)) {
            return callback(null, true);
        }
        return callback(new Error('Origin not allowed by CORS'));
    },
    methods: ['POST', 'GET', 'OPTIONS'],
    credentials: true,
}));

app.use(express.json({ limit: '64kb' }));

// --- Gemini Client ---
const genai = new GoogleGenAI({ apiKey: process.env.GEMINI_API_KEY });

// --- Parametric EQ + DSP Schema (Structured Output) ---
const VALID_FILTER_TYPES = ['peaking', 'lowshelf', 'highshelf', 'highpass', 'lowpass', 'notch'];

const eqResponseSchema = {
    type: 'object',
    properties: {
        preset_name: {
            type: 'string',
            description: 'A descriptive, creative name for this EQ and DSP preset',
        },
        reasoning: {
            type: 'string',
            description: 'A concise 1-2 sentence explanation of how the tuning compensates hardware and shapes the sound',
        },
        preamp: {
            type: 'number',
            description: 'Headroom preamp gain in dB between -24.0 and +24.0 (use negative preamp to offset boosts)',
        },
        bands: {
            type: 'array',
            description: 'Between 6 and 14 parametric EQ bands spanning 20Hz to 20000Hz',
            items: {
                type: 'object',
                properties: {
                    freq: { type: 'number', description: 'Center/cutoff frequency in Hz, 20 to 20000' },
                    gain: { type: 'number', description: 'Gain in dB, -24.0 to +24.0' },
                    Q:    { type: 'number', description: 'Bandwidth Q factor, 0.1 to 18.0' },
                    type: {
                        type: 'string',
                        enum: VALID_FILTER_TYPES,
                        description: 'Filter type: peaking, lowshelf, highshelf, highpass, lowpass, or notch',
                    },
                },
                required: ['freq', 'gain', 'Q', 'type'],
            },
        },
        stereo: {
            type: 'object',
            properties: {
                width:     { type: 'number', description: 'Mid-side stereo width (0.5 to 1.8, 1.0 = natural)' },
                crossfeed: { type: 'number', description: 'Headphone Bauer crossfeed (0.0 to 0.6)' },
            },
        },
        enhancer: {
            type: 'object',
            properties: {
                warmth:    { type: 'number', description: 'Tube warmth saturation (0.0 to 0.5)' },
                bassBoost: { type: 'number', description: 'Sub-bass shelf boost in dB (0.0 to 9.0)' },
                trebleAir: { type: 'number', description: 'High-frequency air shelf in dB (0.0 to 9.0)' },
            },
        },
    },
    required: ['preset_name', 'reasoning', 'preamp', 'bands'],
};

const MIN_GAIN = -24.0;
const MAX_GAIN = 24.0;
const MIN_FREQ = 20;
const MAX_FREQ = 20000;
const MIN_Q = 0.1;
const MAX_Q = 18.0;
const MAX_BANDS = 20;

function clamp(value, min, max, fallback = 0) {
    const num = Number(value);
    if (!Number.isFinite(num)) return fallback;
    return Math.min(max, Math.max(min, num));
}

function sanitizeTextField(val, maxLen = 160) {
    return typeof val === 'string' ? val.trim().slice(0, maxLen) : '';
}

// --- Routes ---

app.get('/', (req, res) => {
    res.json({
        status: 'ok',
        service: 'SoundForge AI Microservice',
        model: GEMINI_MODEL,
        message: 'AI API is running. Open the frontend EQ app in XAMPP instead of port 3001.',
        frontend_url: 'http://localhost/projects/SoundForge%20AI/frontend/index.php',
        endpoints: {
            health: 'GET /api/health',
            generatePreset: 'POST /api/generate-preset',
        },
    });
});

app.get('/api/health', (req, res) => {
    res.json({ status: 'ok', service: 'SoundForge AI Microservice', model: GEMINI_MODEL });
});

/**
 * POST /api/generate-preset
 * Body: { "headphone_model": "string", "target_genre": "string", "custom_goal": "string" }
 * Returns: Full V2 Parametric EQ + DSP preset.
 */
app.post('/api/generate-preset', async (req, res) => {
    try {
        const headphoneModel = sanitizeTextField(req.body?.headphone_model);
        const targetGenre = sanitizeTextField(req.body?.target_genre);
        const customGoal = sanitizeTextField(req.body?.custom_goal, 300);

        if (!headphoneModel && !targetGenre && !customGoal) {
            return res.status(400).json({
                error: 'Provide at least a headphone/speaker model, target genre, or custom sound goal',
            });
        }

        const prompt = `You are a mastering audio engineer and acoustic transducer tuning specialist.

Design an unrestricted, studio-grade parametric EQ and DSP preset for SoundForge AI (an independent 32-bit Web Audio engine free of phone hardware limits).

Listener Context:
- Playback Gear / Headphones: ${headphoneModel || 'Generic Studio / Consumer Headphones'}
- Music Genre / Content: ${targetGenre || 'All-Purpose Listening'}
- Custom Sound Goal: ${customGoal || 'Balanced, immersive, high-clarity tuning'}

Guidelines:
1. Generate 7 to 12 precise parametric EQ bands spanning 20 Hz to 20,000 Hz using appropriate filter types (lowshelf, highshelf, peaking, highpass, lowpass, notch).
2. Use precise Q values (0.4 to 1.2 for broad tonal shaping, 2.0 to 10.0 for surgical resonance/sibilance cuts) and gain values within -24.0 dB to +24.0 dB.
3. Set "preamp" (negative dB when boosting) so overall peak energy remains balanced without digital clipping.
4. Optionally tune "stereo" (width 0.5..1.8, crossfeed 0..0.5) and "enhancer" (warmth 0..0.45, bassBoost 0..8, trebleAir 0..8) when appropriate for the goal and gear.
5. Include a brief 1-2 sentence "reasoning" summarizing what acoustic traits you targeted.`;

        const response = await genai.models.generateContent({
            model: GEMINI_MODEL,
            contents: prompt,
            config: {
                responseMimeType: 'application/json',
                responseSchema: eqResponseSchema,
            },
        });

        const raw = JSON.parse(response.text);

        const sanitizedBands = (Array.isArray(raw.bands) ? raw.bands : [])
            .slice(0, MAX_BANDS)
            .map((b, idx) => ({
                id: `ai-${idx + 1}`,
                freq: Math.round(clamp(b.freq, MIN_FREQ, MAX_FREQ, 1000)),
                gain: Math.round(clamp(b.gain, MIN_GAIN, MAX_GAIN, 0) * 10) / 10,
                Q: Math.round(clamp(b.Q, MIN_Q, MAX_Q, 1.0) * 100) / 100,
                type: VALID_FILTER_TYPES.includes(b.type) ? b.type : 'peaking',
                enabled: true,
            }))
            .sort((a, b) => a.freq - b.freq);

        const preset = {
            version: 2,
            preset_name: sanitizeTextField(raw.preset_name, 90) || 'AI Studio Tuning',
            reasoning: sanitizeTextField(raw.reasoning, 320),
            preamp: Math.round(clamp(raw.preamp, MIN_GAIN, MAX_GAIN, 0) * 10) / 10,
            bands: sanitizedBands,
        };

        if (raw.stereo && typeof raw.stereo === 'object') {
            preset.stereo = {
                width: Math.round(clamp(raw.stereo.width, 0.0, 2.0, 1.0) * 100) / 100,
                crossfeed: Math.round(clamp(raw.stereo.crossfeed, 0.0, 1.0, 0.0) * 100) / 100,
                balance: 0,
                mono: false,
                swapLR: false,
            };
        }

        if (raw.enhancer && typeof raw.enhancer === 'object') {
            preset.enhancer = {
                warmth: Math.round(clamp(raw.enhancer.warmth, 0.0, 1.0, 0.0) * 100) / 100,
                bassBoost: Math.round(clamp(raw.enhancer.bassBoost, 0.0, 12.0, 0.0) * 10) / 10,
                trebleAir: Math.round(clamp(raw.enhancer.trebleAir, 0.0, 12.0, 0.0) * 10) / 10,
                reverbEnabled: false,
                reverbMix: 0.15,
                reverbSize: 'studio',
            };
        }

        res.json(preset);
    } catch (error) {
        console.error('Gemini API error:', error.message);
        res.status(500).json({
            error: 'Failed to generate preset. Please check your AI service configuration and try again.',
        });
    }
});

// --- Start Server ---
app.listen(PORT, () => {
    console.log(`SoundForge AI Microservice running on http://localhost:${PORT} (model: ${GEMINI_MODEL})`);
    console.log(`CORS allowed origins: ${configuredOrigins.join(', ')}`);
});
