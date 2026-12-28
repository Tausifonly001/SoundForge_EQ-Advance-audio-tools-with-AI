// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
/**
 * SoundForge AI — API Client
 * Handles HTTP communication with PHP backend and Node.js AI microservice.
 * Uses relative PHP API path and dynamic host resolution for desktop + mobile LAN access.
 */

const API_BASE = './api';
const AI_SERVICE_URL = `${window.location.protocol === 'https:' ? 'https:' : 'http:'}//${window.location.hostname || 'localhost'}:3001`;

const API = {
    // ─── Auth ────────────────────────────────────────

    async register(username, password) {
        const res = await fetch(`${API_BASE}/register.php`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ username, password }),
        });
        return { ok: res.ok, status: res.status, data: await res.json() };
    },

    async login(username, password) {
        const res = await fetch(`${API_BASE}/login.php`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ username, password }),
        });
        return { ok: res.ok, status: res.status, data: await res.json() };
    },

    async logout() {
        const res = await fetch(`${API_BASE}/logout.php`, {
            method: 'POST',
        });
        return { ok: res.ok, data: await res.json() };
    },

    async checkSession() {
        const res = await fetch(`${API_BASE}/session.php`);
        return { ok: res.ok, data: await res.json() };
    },

    // ─── Presets ─────────────────────────────────────

    async savePreset(title, bandsConfig) {
        const res = await fetch(`${API_BASE}/save_preset.php`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ title, bands_config: bandsConfig }),
        });
        return { ok: res.ok, status: res.status, data: await res.json() };
    },

    async loadPresets() {
        const res = await fetch(`${API_BASE}/load_presets.php`);
        return { ok: res.ok, data: await res.json() };
    },

    async deletePreset(id) {
        const res = await fetch(`${API_BASE}/delete_preset.php?id=${encodeURIComponent(id)}`, {
            method: 'DELETE',
        });
        return { ok: res.ok, data: await res.json() };
    },

    // ─── AI Service ──────────────────────────────────

    async generateAIPreset(headphoneModel, targetGenre, customGoal = '') {
        const res = await fetch(`${AI_SERVICE_URL}/api/generate-preset`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
                headphone_model: headphoneModel,
                target_genre: targetGenre,
                custom_goal: customGoal,
            }),
        });
        if (!res.ok) {
            let msg = 'AI service error';
            try {
                const err = await res.json();
                if (err.error) msg = err.error;
            } catch {}
            throw new Error(msg);
        }
        return await res.json();
    },
};

window.API = API;
