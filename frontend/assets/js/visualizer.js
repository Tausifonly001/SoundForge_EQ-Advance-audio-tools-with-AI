/**
 * SoundForge EQ — Mastering-Grade Studio Visualizer & Dual-Stage Parametric EQ Graph
 * Copyright © 2026 Tausifonly001. All Rights Reserved.
 *
 * Features:
 * - High-DPI canvas rendering with calibrated Cyan-Slate / AMOLED / Daylight palettes
 * - Logarithmic 20 Hz – 20 kHz frequency mapping with selectable ±12 / ±18 / ±24 dB scale
 * - Dual Pre-DSP vs Post-DSP FFT spectrum overlay + falling peak-hold envelope
 * - PreEQ composite, PostEQ correction overlay, and Tone Shaper curve preview
 * - Spectrum Bars, Oscilloscope, and Stereo Lissajous Vectorscope + Phase Correlation modes
 * - Cursor crosshair with live Hz + musical note/cents + dB readout
 * - Direct pointer & touch EQ node editing (drag Freq/Gain, wheel Q, double-click Add Band)
 */

const NOTE_NAMES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];

function freqToNoteLabel(freq) {
    if (!Number.isFinite(freq) || freq <= 0) return '';
    const midi = 69 + 12 * Math.log2(freq / 440);
    const nearest = Math.round(midi);
    const cents = Math.round((midi - nearest) * 100);
    const name = NOTE_NAMES[((nearest % 12) + 12) % 12];
    const octave = Math.floor(nearest / 12) - 1;
    const sign = cents >= 0 ? '+' : '';
    return `${name}${octave}${cents === 0 ? '' : `${sign}${cents}¢`}`;
}

class Visualizer {
    constructor(canvas, audioEngine, callbacks = {}) {
        this.canvas = canvas;
        this.ctx = canvas.getContext('2d');
        this.audioEngine = audioEngine;
        this.callbacks = callbacks;

        this.mode = 'curve'; // 'curve' | 'bars' | 'scope' | 'vector'
        this.dbRange = 24;   // 12 | 18 | 24
        this.showPreSpectrum = true;
        this.showPeakHold = true;
        this.isPlaying = false;
        this.isRunning = false;
        this.animationId = null;

        // Selection, hover, crosshair & dragging state
        this.selectedBandId = null;
        this.hoveredBandId = null;
        this.draggingBandId = null;
        this.cursorPos = null;
        this.lastTapTime = 0;

        // Display padding for calibrated axes
        this.pad = { top: 20, right: 16, bottom: 26, left: 42 };

        // Smoothed spectrum & peak-hold arrays (72 log bands)
        this.barCount = 72;
        this.smoothedPost = new Float32Array(this.barCount);
        this.smoothedPre = new Float32Array(this.barCount);
        this.peakHold = new Float32Array(this.barCount);
        this.peakDecay = new Float32Array(this.barCount);

        // Precomputed log frequency lookup for response curves (280 points)
        this.curvePoints = 280;
        this.curveFreqs = new Float32Array(this.curvePoints);
        for (let i = 0; i < this.curvePoints; i++) {
            const t = i / (this.curvePoints - 1);
            this.curveFreqs[i] = 20 * Math.pow(1000, t);
        }

        // Theme & palette
        this.themeMode = 'cyanSlate';
        this.colors = {
            start: { r: 34, g: 211, b: 238 },   // Cyan #22d3ee
            mid:   { r: 56, g: 189, b: 248 },   // Sky #38bdf8
            end:   { r: 99, g: 102, b: 241 },   // Indigo #6366f1
        };

        this.resize();
        window.addEventListener('resize', () => this.resize());
        this.bindPointerEvents();
    }

    setAudioEngine(engine) {
        this.audioEngine = engine;
    }

    setMode(mode) {
        if (['curve', 'bars', 'scope', 'vector'].includes(mode)) {
            this.mode = mode;
        }
    }

    setDbRange(range) {
        const safe = Number(range);
        if ([12, 18, 24].includes(safe)) {
            this.dbRange = safe;
        }
    }

    setShowPreSpectrum(enabled) {
        this.showPreSpectrum = Boolean(enabled);
    }

    setShowPeakHold(enabled) {
        this.showPeakHold = Boolean(enabled);
        if (!this.showPeakHold) {
            this.peakHold.fill(0);
            this.peakDecay.fill(0);
        }
    }

    resetPeakHold() {
        this.peakHold.fill(0);
        this.peakDecay.fill(0);
    }

    setPlaying(playing) {
        this.isPlaying = Boolean(playing);
    }

    setTheme(themeMode) {
        this.themeMode = themeMode || 'cyanSlate';
        if (this.themeMode === 'daylightStudio') {
            this.colors = {
                start: { r: 2, g: 132, b: 199 },  // #0284c7
                mid:   { r: 14, g: 165, b: 233 }, // #0ea5e9
                end:   { r: 79, g: 70, b: 229 },  // #4f46e5
            };
        } else {
            this.colors = {
                start: { r: 34, g: 211, b: 238 }, // #22d3ee
                mid:   { r: 56, g: 189, b: 248 }, // #38bdf8
                end:   { r: 129, g: 140, b: 248 },// #818cf8
            };
        }
    }

    setSelectedBand(bandId) {
        this.selectedBandId = bandId;
    }

    getThemeTokens() {
        if (this.themeMode === 'daylightStudio') {
            return {
                bgTop: '#f8fafc',
                bgBot: '#eef3f9',
                gridMinor: 'rgba(15, 23, 42, 0.06)',
                gridMajor: 'rgba(15, 23, 42, 0.14)',
                zeroLine: 'rgba(2, 132, 199, 0.42)',
                axisText: 'rgba(51, 65, 85, 0.8)',
                zeroText: '#0369a1',
                preStroke: 'rgba(71, 85, 105, 0.5)',
                postFillTop: 'rgba(2, 132, 199, 0.24)',
                postFillBot: 'rgba(79, 70, 229, 0.04)',
                postStroke: 'rgba(2, 132, 199, 0.55)',
                peakLine: 'rgba(15, 23, 42, 0.45)',
                curveStart: '#0284c7',
                curveMid: '#0ea5e9',
                curveEnd: '#4f46e5',
                curveFillA: 'rgba(2, 132, 199, 0.14)',
                curveFillB: 'rgba(79, 70, 229, 0.10)',
                hudBg: 'rgba(255, 255, 255, 0.94)',
                hudBorder: 'rgba(2, 132, 199, 0.42)',
                hudText: '#0f172a',
                crosshair: 'rgba(15, 23, 42, 0.18)',
                badgeBg: 'rgba(15, 23, 42, 0.06)',
                badgeText: '#475569',
            };
        }
        const isAmoled = this.themeMode === 'amoledDark';
        return {
            bgTop: isAmoled ? '#000000' : '#080c14',
            bgBot: isAmoled ? '#06080d' : '#0f1623',
            gridMinor: isAmoled ? 'rgba(255, 255, 255, 0.045)' : 'rgba(148, 163, 184, 0.06)',
            gridMajor: isAmoled ? 'rgba(255, 255, 255, 0.095)' : 'rgba(148, 163, 184, 0.13)',
            zeroLine: 'rgba(34, 211, 238, 0.34)',
            axisText: 'rgba(148, 163, 184, 0.72)',
            zeroText: 'rgba(103, 232, 249, 0.92)',
            preStroke: 'rgba(148, 163, 184, 0.42)',
            postFillTop: 'rgba(34, 211, 238, 0.24)',
            postFillBot: 'rgba(99, 102, 241, 0.03)',
            postStroke: 'rgba(56, 189, 248, 0.5)',
            peakLine: 'rgba(226, 232, 240, 0.48)',
            curveStart: '#22d3ee',
            curveMid: '#38bdf8',
            curveEnd: '#818cf8',
            curveFillA: 'rgba(34, 211, 238, 0.15)',
            curveFillB: 'rgba(99, 102, 241, 0.10)',
            hudBg: 'rgba(9, 13, 22, 0.92)',
            hudBorder: 'rgba(34, 211, 238, 0.5)',
            hudText: '#f1f5f9',
            crosshair: 'rgba(148, 163, 184, 0.22)',
            badgeBg: 'rgba(148, 163, 184, 0.1)',
            badgeText: 'rgba(148, 163, 184, 0.82)',
        };
    }

    resize() {
        const rect = this.canvas.parentElement.getBoundingClientRect();
        const dpr = Math.min(window.devicePixelRatio || 1, 2);
        const cssWidth = Math.max(300, rect.width);
        const cssHeight = Math.max(200, rect.height || 320);
        this.width = cssWidth;
        this.height = cssHeight;
        this.canvas.width = Math.round(cssWidth * dpr);
        this.canvas.height = Math.round(cssHeight * dpr);
        this.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    }

    // ─── Coordinate Helpers (Log Frequency & Scalable dB) ─────────────────────

    getPlotArea() {
        const x0 = this.pad.left;
        const y0 = this.pad.top;
        const w = Math.max(100, this.width - this.pad.left - this.pad.right);
        const h = Math.max(80, this.height - this.pad.top - this.pad.bottom);
        return { x0, y0, w, h };
    }

    freqToX(freq) {
        const { x0, w } = this.getPlotArea();
        const clamped = Math.min(20000, Math.max(20, freq));
        const t = Math.log10(clamped / 20) / Math.log10(1000);
        return x0 + t * w;
    }

    xToFreq(x) {
        const { x0, w } = this.getPlotArea();
        const t = Math.min(1, Math.max(0, (x - x0) / w));
        return Math.round(20 * Math.pow(1000, t));
    }

    dbToY(db) {
        const { y0, h } = this.getPlotArea();
        const minDb = -this.dbRange;
        const maxDb = this.dbRange;
        const clamped = Math.min(maxDb, Math.max(minDb, db));
        const t = (maxDb - clamped) / (maxDb - minDb);
        return y0 + t * h;
    }

    yToDb(y) {
        const { y0, h } = this.getPlotArea();
        const t = Math.min(1, Math.max(0, (y - y0) / h));
        const db = this.dbRange - t * (this.dbRange * 2);
        return Math.round(db * 10) / 10;
    }

    getBandDisplayY(band) {
        if (['peaking', 'lowshelf', 'highshelf'].includes(band.type)) {
            return this.dbToY(band.gain);
        }
        const normalizedQ = (Math.log10(band.Q / 0.1) / Math.log10(18 / 0.1)) * 2 - 1;
        return this.dbToY(normalizedQ * (this.dbRange * 0.58));
    }

    // ─── Pointer & Touch Events ───────────────────────────────────────────────

    getCanvasPoint(evt) {
        const rect = this.canvas.getBoundingClientRect();
        return {
            x: evt.clientX - rect.left,
            y: evt.clientY - rect.top,
        };
    }

    findBandAtPoint(px, py, radius = 18) {
        if (!this.audioEngine || !this.audioEngine.bands) return null;
        let closest = null;
        let minDist = radius;
        for (const band of this.audioEngine.bands) {
            const bx = this.freqToX(band.freq);
            const by = this.getBandDisplayY(band);
            const dist = Math.hypot(px - bx, py - by);
            if (dist <= minDist) {
                minDist = dist;
                closest = band;
            }
        }
        return closest;
    }

    bindPointerEvents() {
        this.canvas.addEventListener('pointerdown', (e) => {
            if (this.mode !== 'curve' || !this.audioEngine) return;
            const { x, y } = this.getCanvasPoint(e);
            const hit = this.findBandAtPoint(x, y, e.pointerType === 'touch' ? 26 : 18);

            const now = Date.now();
            if (!hit && e.pointerType === 'touch' && now - this.lastTapTime < 320) {
                this.handleCreateBandAt(x, y);
                this.lastTapTime = 0;
                return;
            }
            this.lastTapTime = now;

            if (hit) {
                this.draggingBandId = hit.id;
                this.selectedBandId = hit.id;
                this.canvas.setPointerCapture(e.pointerId);
                if (this.callbacks.onBandSelect) {
                    this.callbacks.onBandSelect(hit.id);
                }
            }
        });

        this.canvas.addEventListener('pointermove', (e) => {
            const { x, y } = this.getCanvasPoint(e);
            this.cursorPos = { x, y };

            if (this.mode !== 'curve' || !this.audioEngine) {
                this.canvas.style.cursor = 'default';
                return;
            }

            if (this.draggingBandId) {
                const band = this.audioEngine.bands.find((b) => b.id === this.draggingBandId);
                if (!band) return;

                const nextFreq = this.xToFreq(x);
                const updates = { freq: nextFreq };

                if (['peaking', 'lowshelf', 'highshelf'].includes(band.type)) {
                    updates.gain = Math.max(-24, Math.min(24, this.yToDb(y)));
                } else {
                    const limit = this.dbRange * 0.58;
                    const dbProxy = Math.min(limit, Math.max(-limit, this.yToDb(y)));
                    const t = (dbProxy / limit + 1) / 2;
                    updates.Q = Math.round(0.1 * Math.pow(180, t) * 100) / 100;
                }

                this.audioEngine.updateBand(band.id, updates);
                this.canvas.style.cursor = 'grabbing';
                if (this.callbacks.onBandChange) {
                    this.callbacks.onBandChange(band);
                }
                return;
            }

            const hover = this.findBandAtPoint(x, y, 16);
            this.hoveredBandId = hover ? hover.id : null;
            this.canvas.style.cursor = hover ? 'grab' : 'crosshair';
        });

        this.canvas.addEventListener('pointerleave', () => {
            this.cursorPos = null;
            if (!this.draggingBandId) this.hoveredBandId = null;
        });

        const endDrag = (e) => {
            if (this.draggingBandId) {
                this.draggingBandId = null;
                try { this.canvas.releasePointerCapture(e.pointerId); } catch { }
                this.canvas.style.cursor = 'crosshair';
            }
        };
        this.canvas.addEventListener('pointerup', endDrag);
        this.canvas.addEventListener('pointercancel', endDrag);

        this.canvas.addEventListener('dblclick', (e) => {
            if (this.mode !== 'curve' || !this.audioEngine) return;
            const { x, y } = this.getCanvasPoint(e);
            const hit = this.findBandAtPoint(x, y, 16);
            if (!hit) {
                this.handleCreateBandAt(x, y);
            }
        });

        this.canvas.addEventListener('wheel', (e) => {
            if (this.mode !== 'curve' || !this.audioEngine) return;
            const targetId = this.hoveredBandId || this.selectedBandId;
            if (!targetId) return;
            const band = this.audioEngine.bands.find((b) => b.id === targetId);
            if (!band) return;

            e.preventDefault();
            const factor = e.deltaY < 0 ? 1.12 : 0.89;
            const nextQ = Math.min(18.0, Math.max(0.1, Math.round(band.Q * factor * 100) / 100));
            this.audioEngine.updateBand(band.id, { Q: nextQ });
            if (this.callbacks.onBandChange) {
                this.callbacks.onBandChange(band);
            }
        }, { passive: false });
    }

    handleCreateBandAt(x, y) {
        if (!this.audioEngine || !this.callbacks.onBandCreate) return;
        this.callbacks.onBandCreate({ freq: this.xToFreq(x), gain: this.yToDb(y) });
    }

    // ─── Color Helpers ─────────────────────────────────────────────────────────

    lerpColor(a, b, t) {
        return {
            r: Math.round(a.r + (b.r - a.r) * t),
            g: Math.round(a.g + (b.g - a.g) * t),
            b: Math.round(a.b + (b.b - a.b) * t),
        };
    }

    getBarColor(index, total) {
        const t = index / Math.max(1, total - 1);
        if (t < 0.5) return this.lerpColor(this.colors.start, this.colors.mid, t * 2);
        return this.lerpColor(this.colors.mid, this.colors.end, (t - 0.5) * 2);
    }

    // ─── Loop Control ──────────────────────────────────────────────────────────

    start() {
        if (this.isRunning) return;
        this.isRunning = true;
        this.draw();
    }

    stop() {
        this.isRunning = false;
        if (this.animationId) {
            cancelAnimationFrame(this.animationId);
            this.animationId = null;
        }
    }

    drawBackground(tokens) {
        const ctx = this.ctx;
        const grad = ctx.createLinearGradient(0, 0, 0, this.height);
        grad.addColorStop(0, tokens.bgTop);
        grad.addColorStop(1, tokens.bgBot);
        ctx.fillStyle = grad;
        ctx.fillRect(0, 0, this.width, this.height);
    }

    drawStandbyBadge(tokens) {
        if (this.isPlaying) return;
        const ctx = this.ctx;
        const { x0, y0, w } = this.getPlotArea();
        const label = 'ANALYZER STANDBY';
        ctx.save();
        ctx.font = '600 9px "JetBrains Mono", monospace';
        const tw = ctx.measureText(label).width + 14;
        const bx = x0 + w - tw - 4;
        const by = y0 + 4;
        ctx.fillStyle = tokens.badgeBg;
        ctx.beginPath();
        ctx.roundRect(bx, by, tw, 18, 5);
        ctx.fill();
        ctx.fillStyle = tokens.badgeText;
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(label, bx + tw / 2, by + 9.5);
        ctx.restore();
    }

    draw() {
        if (!this.isRunning) return;
        const tokens = this.getThemeTokens();
        this.drawBackground(tokens);

        if (this.mode === 'vector') {
            this.drawVectorscope(tokens);
            this.drawStandbyBadge(tokens);
        } else if (this.mode === 'scope') {
            this.drawScopeGrid(tokens);
            this.drawWaveform(tokens);
            this.drawStandbyBadge(tokens);
        } else if (this.mode === 'bars') {
            this.drawGrid(tokens, true);
            this.drawSpectrumBars(tokens, 1.0);
            this.drawCompositeCurve(tokens, false);
            this.drawStandbyBadge(tokens);
        } else {
            this.drawGrid(tokens, true);
            this.drawSpectrumFill(tokens);
            this.drawCompositeCurve(tokens, true);
            this.drawCrosshair(tokens);
            this.drawStandbyBadge(tokens);
        }

        this.animationId = requestAnimationFrame(() => this.draw());
    }

    // ─── Grid & Axes ───────────────────────────────────────────────────────────

    drawGrid(tokens, showDbLabels = true) {
        const ctx = this.ctx;
        const { x0, y0, w, h } = this.getPlotArea();

        const minorFreqs = [30, 40, 60, 80, 300, 400, 600, 800, 3000, 4000, 6000, 8000, 15000];
        const majorFreqs = [20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000];
        const majorLabels = ['20', '50', '100', '200', '500', '1k', '2k', '5k', '10k', '20k'];

        ctx.save();
        ctx.lineWidth = 1;

        // Minor logarithmic grid lines
        ctx.strokeStyle = tokens.gridMinor;
        minorFreqs.forEach((f) => {
            const x = Math.round(this.freqToX(f)) + 0.5;
            ctx.beginPath();
            ctx.moveTo(x, y0);
            ctx.lineTo(x, y0 + h);
            ctx.stroke();
        });

        // Major labeled frequency lines
        ctx.font = '10px "JetBrains Mono", monospace';
        ctx.textAlign = 'center';
        ctx.textBaseline = 'top';
        majorFreqs.forEach((f, idx) => {
            const x = Math.round(this.freqToX(f)) + 0.5;
            ctx.strokeStyle = f === 1000 ? tokens.gridMajor : tokens.gridMinor;
            ctx.beginPath();
            ctx.moveTo(x, y0);
            ctx.lineTo(x, y0 + h);
            ctx.stroke();

            ctx.fillStyle = tokens.axisText;
            ctx.fillText(majorLabels[idx], x, y0 + h + 7);
        });

        if (showDbLabels) {
            const step = this.dbRange === 12 ? 3 : this.dbRange === 18 ? 6 : 6;
            ctx.textAlign = 'right';
            ctx.textBaseline = 'middle';
            for (let db = -this.dbRange; db <= this.dbRange; db += step) {
                const y = Math.round(this.dbToY(db)) + 0.5;
                ctx.strokeStyle = db === 0 ? tokens.zeroLine : tokens.gridMinor;
                ctx.lineWidth = db === 0 ? 1.2 : 1;
                ctx.beginPath();
                ctx.moveTo(x0, y);
                ctx.lineTo(x0 + w, y);
                ctx.stroke();

                const isMajor = db === 0 || Math.abs(db) === this.dbRange || Math.abs(db) === this.dbRange / 2;
                if (isMajor) {
                    ctx.fillStyle = db === 0 ? tokens.zeroText : tokens.axisText;
                    ctx.fillText(`${db > 0 ? '+' : ''}${db}`, x0 - 7, y);
                }
            }
        } else {
            const midY = Math.round(y0 + h / 2) + 0.5;
            ctx.strokeStyle = tokens.zeroLine;
            ctx.beginPath();
            ctx.moveTo(x0, midY);
            ctx.lineTo(x0 + w, midY);
            ctx.stroke();
        }

        ctx.restore();
    }

    // ─── Dual Pre/Post Logarithmic Spectrum + Peak Hold ────────────────────────

    sampleArrayToLogBars(rawData, outArr, active) {
        const sr = this.audioEngine ? this.audioEngine.getSampleRate() : 48000;
        const binCount = rawData.length;
        const nyquist = sr / 2;

        for (let i = 0; i < this.barCount; i++) {
            const fLow = 20 * Math.pow(1000, i / this.barCount);
            const fHigh = 20 * Math.pow(1000, (i + 1) / this.barCount);
            let target = 0;
            if (active && binCount > 0) {
                const binStart = Math.max(0, Math.floor((fLow / nyquist) * binCount));
                const binEnd = Math.min(binCount - 1, Math.max(binStart, Math.ceil((fHigh / nyquist) * binCount)));
                let sum = 0;
                let count = 0;
                for (let b = binStart; b <= binEnd; b++) {
                    sum += rawData[b];
                    count++;
                }
                target = count > 0 ? sum / count / 255 : 0;
            }
            const rate = target > outArr[i] ? 0.5 : 0.14;
            outArr[i] += (target - outArr[i]) * rate;
        }
    }

    sampleLogSpectrum() {
        const postData = this.audioEngine && this.isPlaying ? this.audioEngine.getFrequencyData() : new Uint8Array(0);
        const preData = this.audioEngine && this.isPlaying && this.showPreSpectrum && typeof this.audioEngine.getPreFrequencyData === 'function'
            ? this.audioEngine.getPreFrequencyData()
            : new Uint8Array(0);

        this.sampleArrayToLogBars(postData, this.smoothedPost, this.isPlaying);
        this.sampleArrayToLogBars(preData, this.smoothedPre, this.isPlaying && this.showPreSpectrum);

        if (this.showPeakHold) {
            for (let i = 0; i < this.barCount; i++) {
                const v = this.smoothedPost[i];
                if (v >= this.peakHold[i]) {
                    this.peakHold[i] = v;
                    this.peakDecay[i] = 0.0012;
                } else {
                    this.peakHold[i] = Math.max(0, this.peakHold[i] - this.peakDecay[i]);
                    this.peakDecay[i] = Math.min(0.014, this.peakDecay[i] * 1.07);
                }
            }
        }
    }

    drawSpectrumFill(tokens) {
        this.sampleLogSpectrum();
        const { x0, y0, w, h } = this.getPlotArea();
        const ctx = this.ctx;

        ctx.save();

        // Pre-DSP input ghost trace (subtle dashed line for instant A/B insight)
        if (this.showPreSpectrum && this.isPlaying) {
            ctx.beginPath();
            for (let i = 0; i < this.barCount; i++) {
                const x = x0 + (i / (this.barCount - 1)) * w;
                const y = y0 + h - this.smoothedPre[i] * h * 0.9;
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
            ctx.strokeStyle = tokens.preStroke;
            ctx.lineWidth = 1.1;
            ctx.setLineDash([4, 3]);
            ctx.stroke();
            ctx.setLineDash([]);
        }

        // Post-DSP smooth spectrum area
        ctx.beginPath();
        ctx.moveTo(x0, y0 + h);
        for (let i = 0; i < this.barCount; i++) {
            const x = x0 + (i / (this.barCount - 1)) * w;
            const y = y0 + h - this.smoothedPost[i] * h * 0.9;
            ctx.lineTo(x, y);
        }
        ctx.lineTo(x0 + w, y0 + h);
        ctx.closePath();

        const grad = ctx.createLinearGradient(x0, y0, x0, y0 + h);
        grad.addColorStop(0, tokens.postFillTop);
        grad.addColorStop(1, tokens.postFillBot);
        ctx.fillStyle = grad;
        ctx.fill();

        if (this.isPlaying) {
            ctx.beginPath();
            for (let i = 0; i < this.barCount; i++) {
                const x = x0 + (i / (this.barCount - 1)) * w;
                const y = y0 + h - this.smoothedPost[i] * h * 0.9;
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
            ctx.strokeStyle = tokens.postStroke;
            ctx.lineWidth = 1.25;
            ctx.stroke();
        }

        // Peak-hold envelope line
        if (this.showPeakHold && this.peakHold.some((v) => v > 0.01)) {
            ctx.beginPath();
            for (let i = 0; i < this.barCount; i++) {
                const x = x0 + (i / (this.barCount - 1)) * w;
                const y = y0 + h - this.peakHold[i] * h * 0.9;
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
            ctx.strokeStyle = tokens.peakLine;
            ctx.lineWidth = 1;
            ctx.stroke();
        }

        ctx.restore();
    }

    drawSpectrumBars(tokens, alphaScale = 1.0) {
        this.sampleLogSpectrum();
        const { x0, y0, w, h } = this.getPlotArea();
        const ctx = this.ctx;
        const slot = w / this.barCount;
        const barW = Math.max(2, slot * 0.7);

        ctx.save();
        for (let i = 0; i < this.barCount; i++) {
            const val = this.smoothedPost[i];
            const barH = Math.max(this.isPlaying ? 2 : 1, val * h * 0.9);
            const x = x0 + i * slot + (slot - barW) / 2;
            const y = y0 + h - barH;
            const color = this.getBarColor(i, this.barCount);

            const grad = ctx.createLinearGradient(x, y, x, y0 + h);
            grad.addColorStop(0, `rgba(${color.r}, ${color.g}, ${color.b}, ${0.92 * alphaScale})`);
            grad.addColorStop(1, `rgba(${color.r}, ${color.g}, ${color.b}, ${0.18 * alphaScale})`);
            ctx.fillStyle = grad;

            const r = Math.min(barW / 2, 2.5);
            ctx.beginPath();
            ctx.roundRect(x, y, barW, barH, [r, r, 0, 0]);
            ctx.fill();

            if (this.showPeakHold && this.peakHold[i] > 0.015) {
                const py = y0 + h - this.peakHold[i] * h * 0.9;
                ctx.fillStyle = tokens.peakLine;
                ctx.fillRect(x, py - 1.5, barW, 2);
            }
        }
        ctx.restore();
    }

    // ─── Parametric Frequency Response Curves & Nodes ──────────────────────────

    drawCompositeCurve(tokens, interactive = true) {
        if (!this.audioEngine) return;
        const ctx = this.ctx;
        const { x0, y0, w, h } = this.getPlotArea();
        const zeroY = this.dbToY(0);

        const responseDb = this.audioEngine.getCompositeResponseDb(this.curveFreqs);

        ctx.save();
        ctx.beginPath();
        ctx.rect(x0, y0, w, h);
        ctx.clip();

        // Selected band isolated response shading
        if (interactive && this.selectedBandId) {
            const bandDb = this.audioEngine.getBandResponseDb(this.selectedBandId, this.curveFreqs);
            ctx.beginPath();
            ctx.moveTo(this.freqToX(this.curveFreqs[0]), zeroY);
            for (let i = 0; i < this.curvePoints; i++) {
                ctx.lineTo(this.freqToX(this.curveFreqs[i]), this.dbToY(bandDb[i]));
            }
            ctx.lineTo(this.freqToX(this.curveFreqs[this.curvePoints - 1]), zeroY);
            ctx.closePath();
            ctx.fillStyle = this.themeMode === 'daylightStudio'
                ? 'rgba(2, 132, 199, 0.12)'
                : 'rgba(56, 189, 248, 0.13)';
            ctx.fill();
        }

        // Composite EQ curve fill to 0 dB axis
        ctx.beginPath();
        ctx.moveTo(this.freqToX(this.curveFreqs[0]), zeroY);
        for (let i = 0; i < this.curvePoints; i++) {
            ctx.lineTo(this.freqToX(this.curveFreqs[i]), this.dbToY(responseDb[i]));
        }
        ctx.lineTo(this.freqToX(this.curveFreqs[this.curvePoints - 1]), zeroY);
        ctx.closePath();
        const fillGrad = ctx.createLinearGradient(x0, y0, x0 + w, y0);
        fillGrad.addColorStop(0, tokens.curveFillA);
        fillGrad.addColorStop(1, tokens.curveFillB);
        ctx.fillStyle = fillGrad;
        ctx.fill();

        // PostEQ headphone correction overlay (dashed emerald)
        if (this.audioEngine.config.postEqEnabled && this.audioEngine.postEqBands.length > 0 && typeof this.audioEngine.getPostEqResponseDb === 'function') {
            const postDb = this.audioEngine.getPostEqResponseDb(this.curveFreqs);
            ctx.beginPath();
            for (let i = 0; i < this.curvePoints; i++) {
                const x = this.freqToX(this.curveFreqs[i]);
                const y = this.dbToY(postDb[i]);
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
            ctx.strokeStyle = 'rgba(16, 185, 129, 0.9)';
            ctx.lineWidth = 1.65;
            ctx.setLineDash([5, 4]);
            ctx.stroke();
            ctx.setLineDash([]);
        }

        // Tone Shaper overlay (amber dashed) when bass/air/rumble HPF active
        const enh = this.audioEngine.config.enhancer || {};
        if (typeof this.audioEngine.getToneResponseDb === 'function'
            && (enh.subRumbleGuard || Math.abs(enh.bassBoost || 0) > 0.05 || Math.abs(enh.trebleAir || 0) > 0.05)) {
            const toneDb = this.audioEngine.getToneResponseDb(this.curveFreqs);
            ctx.beginPath();
            for (let i = 0; i < this.curvePoints; i++) {
                const x = this.freqToX(this.curveFreqs[i]);
                const y = this.dbToY(toneDb[i]);
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
            ctx.strokeStyle = 'rgba(245, 158, 11, 0.78)';
            ctx.lineWidth = 1.4;
            ctx.setLineDash([3, 3]);
            ctx.stroke();
            ctx.setLineDash([]);
        }

        // Main PreEQ composite curve
        ctx.beginPath();
        for (let i = 0; i < this.curvePoints; i++) {
            const x = this.freqToX(this.curveFreqs[i]);
            const y = this.dbToY(responseDb[i]);
            if (i === 0) ctx.moveTo(x, y);
            else ctx.lineTo(x, y);
        }
        const strokeGrad = ctx.createLinearGradient(x0, y0, x0 + w, y0);
        strokeGrad.addColorStop(0, tokens.curveStart);
        strokeGrad.addColorStop(0.5, tokens.curveMid);
        strokeGrad.addColorStop(1, tokens.curveEnd);
        ctx.strokeStyle = this.audioEngine.config.bypassed ? 'rgba(148, 163, 184, 0.45)' : strokeGrad;
        ctx.lineWidth = interactive ? 2.6 : 1.5;
        ctx.shadowBlur = interactive && !this.audioEngine.config.bypassed ? 10 : 0;
        ctx.shadowColor = 'rgba(34, 211, 238, 0.45)';
        ctx.stroke();
        ctx.shadowBlur = 0;

        ctx.restore();

        if (!interactive) return;

        // Interactive Band Nodes
        this.audioEngine.bands.forEach((band, index) => {
            const bx = this.freqToX(band.freq);
            const by = this.getBandDisplayY(band);
            const isSelected = band.id === this.selectedBandId;
            const isHovered = band.id === this.hoveredBandId;
            const isDragging = band.id === this.draggingBandId;
            const radius = isSelected || isDragging ? 9.5 : isHovered ? 8.2 : 6.5;

            ctx.save();
            if (isSelected) {
                ctx.strokeStyle = 'rgba(34, 211, 238, 0.42)';
                ctx.setLineDash([3, 3]);
                ctx.beginPath();
                ctx.moveTo(bx, zeroY);
                ctx.lineTo(bx, by);
                ctx.stroke();
                ctx.setLineDash([]);
            }

            ctx.beginPath();
            ctx.arc(bx, by, radius, 0, Math.PI * 2);

            if (!band.enabled) {
                ctx.fillStyle = 'rgba(71, 85, 105, 0.65)';
                ctx.strokeStyle = 'rgba(148, 163, 184, 0.65)';
            } else if (band.solo) {
                ctx.fillStyle = '#f59e0b';
                ctx.strokeStyle = '#fef3c7';
                ctx.shadowBlur = 12;
                ctx.shadowColor = 'rgba(245, 158, 11, 0.75)';
            } else {
                const c = this.getBarColor(index, this.audioEngine.bands.length);
                ctx.fillStyle = `rgb(${c.r}, ${c.g}, ${c.b})`;
                ctx.strokeStyle = isSelected ? '#ffffff' : 'rgba(255,255,255,0.68)';
                ctx.shadowBlur = isSelected ? 12 : 5;
                ctx.shadowColor = `rgba(${c.r}, ${c.g}, ${c.b}, 0.75)`;
            }

            ctx.lineWidth = isSelected ? 2.2 : 1.3;
            ctx.fill();
            ctx.stroke();

            ctx.shadowBlur = 0;
            ctx.font = 'bold 9px "JetBrains Mono", monospace';
            ctx.fillStyle = '#ffffff';
            ctx.textAlign = 'center';
            ctx.textBaseline = 'middle';
            ctx.fillText(String(index + 1), bx, by);

            if (isDragging || isHovered) {
                const note = freqToNoteLabel(band.freq);
                const label = `${Math.round(band.freq)} Hz (${note})  ${band.gain >= 0 ? '+' : ''}${band.gain.toFixed(1)} dB  Q ${band.Q.toFixed(2)}`;
                ctx.font = '10px "JetBrains Mono", monospace';
                const textW = ctx.measureText(label).width + 16;
                const boxX = Math.min(this.width - textW - 8, Math.max(8, bx - textW / 2));
                const boxY = by > y0 + 38 ? by - 34 : by + 16;
                ctx.fillStyle = tokens.hudBg;
                ctx.strokeStyle = tokens.hudBorder;
                ctx.lineWidth = 1;
                ctx.beginPath();
                ctx.roundRect(boxX, boxY, textW, 22, 6);
                ctx.fill();
                ctx.stroke();
                ctx.fillStyle = tokens.hudText;
                ctx.textAlign = 'left';
                ctx.textBaseline = 'middle';
                ctx.fillText(label, boxX + 8, boxY + 11.5);
            }

            ctx.restore();
        });
    }

    drawCrosshair(tokens) {
        if (!this.cursorPos || this.draggingBandId || this.hoveredBandId) return;
        const { x0, y0, w, h } = this.getPlotArea();
        const { x, y } = this.cursorPos;
        if (x < x0 || x > x0 + w || y < y0 || y > y0 + h) return;

        const freq = this.xToFreq(x);
        const db = this.yToDb(y);
        const note = freqToNoteLabel(freq);
        const fText = freq >= 1000 ? `${(freq / 1000).toFixed(2)} kHz` : `${freq} Hz`;
        const readout = `${fText}  •  ${note}  •  ${db >= 0 ? '+' : ''}${db.toFixed(1)} dB`;

        const ctx = this.ctx;
        ctx.save();
        ctx.strokeStyle = tokens.crosshair;
        ctx.lineWidth = 1;
        ctx.setLineDash([2, 3]);
        ctx.beginPath();
        ctx.moveTo(x, y0);
        ctx.lineTo(x, y0 + h);
        ctx.moveTo(x0, y);
        ctx.lineTo(x0 + w, y);
        ctx.stroke();
        ctx.setLineDash([]);

        ctx.font = '10px "JetBrains Mono", monospace';
        const tw = ctx.measureText(readout).width + 14;
        const rx = x0 + 6;
        const ry = y0 + 4;
        ctx.fillStyle = tokens.hudBg;
        ctx.strokeStyle = tokens.gridMajor;
        ctx.beginPath();
        ctx.roundRect(rx, ry, tw, 18, 5);
        ctx.fill();
        ctx.stroke();
        ctx.fillStyle = tokens.hudText;
        ctx.textAlign = 'left';
        ctx.textBaseline = 'middle';
        ctx.fillText(readout, rx + 7, ry + 9.5);
        ctx.restore();
    }

    // ─── Oscilloscope Time-Domain Grid ────────────────────────────────────────

    drawScopeGrid(tokens) {
        const ctx = this.ctx;
        const { x0, y0, w, h } = this.getPlotArea();
        const midY = Math.round(y0 + h / 2) + 0.5;
        const fftSamples = this.audioEngine?.postAnalyser?.fftSize || 4096;
        const sr = this.audioEngine ? this.audioEngine.getSampleRate() : 48000;
        const totalMs = (fftSamples / sr) * 1000;

        ctx.save();
        ctx.font = '10px "JetBrains Mono", monospace';
        ctx.lineWidth = 1;

        // Horizontal amplitude lines (+1.0, +0.5, 0, -0.5, -1.0)
        ctx.textAlign = 'right';
        ctx.textBaseline = 'middle';
        [1.0, 0.5, 0, -0.5, -1.0].forEach((amp) => {
            const y = Math.round(midY - amp * (h * 0.44)) + 0.5;
            ctx.strokeStyle = amp === 0 ? tokens.zeroLine : tokens.gridMinor;
            ctx.beginPath();
            ctx.moveTo(x0, y);
            ctx.lineTo(x0 + w, y);
            ctx.stroke();
            ctx.fillStyle = amp === 0 ? tokens.zeroText : tokens.axisText;
            ctx.fillText(amp === 0 ? '0.0' : `${amp > 0 ? '+' : ''}${amp.toFixed(1)}`, x0 - 7, y);
        });

        // Vertical time divisions
        ctx.textAlign = 'center';
        ctx.textBaseline = 'top';
        const divs = 8;
        for (let i = 0; i <= divs; i++) {
            const x = Math.round(x0 + (w * i) / divs) + 0.5;
            ctx.strokeStyle = i === divs / 2 ? tokens.gridMajor : tokens.gridMinor;
            ctx.beginPath();
            ctx.moveTo(x, y0);
            ctx.lineTo(x, y0 + h);
            ctx.stroke();
            const ms = ((totalMs * i) / divs).toFixed(0);
            ctx.fillStyle = tokens.axisText;
            ctx.fillText(`${ms}ms`, x, y0 + h + 7);
        }

        ctx.restore();
    }

    // ─── Oscilloscope Mode ─────────────────────────────────────────────────────

    drawWaveform(tokens) {
        const { x0, y0, w, h } = this.getPlotArea();
        const ctx = this.ctx;
        const data = this.audioEngine && this.isPlaying ? this.audioEngine.getTimeDomainData() : new Float32Array(0);
        const midY = y0 + h / 2;

        ctx.save();
        ctx.beginPath();
        if (data.length > 0) {
            const step = Math.max(1, Math.floor(data.length / w));
            for (let px = 0; px < w; px++) {
                const idx = Math.min(data.length - 1, px * step);
                const y = midY - data[idx] * (h * 0.44);
                if (px === 0) ctx.moveTo(x0 + px, y);
                else ctx.lineTo(x0 + px, y);
            }
        } else {
            ctx.moveTo(x0, midY);
            ctx.lineTo(x0 + w, midY);
        }

        const grad = ctx.createLinearGradient(x0, 0, x0 + w, 0);
        grad.addColorStop(0, tokens.curveStart);
        grad.addColorStop(0.5, tokens.curveMid);
        grad.addColorStop(1, tokens.curveEnd);
        ctx.strokeStyle = this.isPlaying ? grad : tokens.preStroke;
        ctx.lineWidth = this.isPlaying ? 2 : 1.2;
        ctx.shadowBlur = this.isPlaying ? 10 : 0;
        ctx.shadowColor = 'rgba(34, 211, 238, 0.45)';
        ctx.stroke();
        ctx.restore();
    }

    // ─── Stereo Lissajous Vectorscope / Goniometer ────────────────────────────

    drawVectorscope(tokens) {
        const ctx = this.ctx;
        const cx = this.width / 2;
        const cy = this.height / 2 + 4;
        const r = Math.min(this.width, this.height) * 0.39;

        ctx.save();

        // Concentric dB rings & L/R/M/S axes
        ctx.strokeStyle = tokens.gridMinor;
        ctx.lineWidth = 1;
        [0.33, 0.66, 1.0].forEach((scale) => {
            ctx.beginPath();
            ctx.arc(cx, cy, r * scale, 0, Math.PI * 2);
            ctx.stroke();
        });

        ctx.strokeStyle = tokens.gridMajor;
        ctx.beginPath();
        // M (vertical) & S (horizontal)
        ctx.moveTo(cx, cy - r); ctx.lineTo(cx, cy + r);
        ctx.moveTo(cx - r, cy); ctx.lineTo(cx + r, cy);
        // L (-45°) & R (+45°)
        const d = r * Math.SQRT1_2;
        ctx.moveTo(cx - d, cy - d); ctx.lineTo(cx + d, cy + d);
        ctx.moveTo(cx + d, cy - d); ctx.lineTo(cx - d, cy + d);
        ctx.stroke();

        ctx.font = '600 10px "JetBrains Mono", monospace';
        ctx.fillStyle = tokens.axisText;
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText('M (+)', cx, cy - r - 11);
        ctx.fillText('S (L-R)', cx + r + 24, cy);
        ctx.fillText('L', cx - d - 11, cy - d - 9);
        ctx.fillText('R', cx + d + 11, cy - d - 9);

        if (this.audioEngine && this.isPlaying && typeof this.audioEngine.getStereoTimeDomainData === 'function') {
            const { left, right } = this.audioEngine.getStereoTimeDomainData();
            const len = Math.min(left.length, right.length);
            if (len > 0) {
                const grad = ctx.createRadialGradient(cx, cy, 4, cx, cy, r);
                grad.addColorStop(0, tokens.curveStart);
                grad.addColorStop(1, tokens.curveEnd);
                ctx.strokeStyle = grad;
                ctx.lineWidth = 1.4;
                ctx.globalAlpha = 0.85;
                ctx.beginPath();
                const step = Math.max(1, Math.floor(len / 512));
                for (let i = 0; i < len; i += step) {
                    const l = left[i];
                    const rg = right[i];
                    // Standard 45° rotated M/S projection
                    const mid = (l + rg) * 0.707;
                    const side = (rg - l) * 0.707;
                    const px = cx + Math.max(-1, Math.min(1, side)) * r;
                    const py = cy - Math.max(-1, Math.min(1, mid)) * r;
                    if (i === 0) ctx.moveTo(px, py);
                    else ctx.lineTo(px, py);
                }
                ctx.stroke();
            }
        }

        ctx.restore();
    }
}

window.Visualizer = Visualizer;
window.freqToNoteLabel = freqToNoteLabel;