/**
 * SoundForge EQ — Interactive Studio Visualizer & Dual-Stage Parametric EQ Graph
 * Copyright © 2026 Tausifonly001. All Rights Reserved.
 *
 * Features:
 * - High-DPI (Retina / Mobile) canvas rendering with Cyan-Slate / AMOLED / Daylight themes
 * - Logarithmic 20 Hz - 20 kHz frequency mapping
 * - Real-time FFT Spectrum + Exact PreEQ & PostEQ Biquad Response Curves
 * - Oscilloscope & Spectrum Bars display modes
 * - Direct pointer & touch manipulation of EQ nodes (drag Freq/Gain, wheel Q, double-click Add Band)
 */

class Visualizer {
    constructor(canvas, audioEngine, callbacks = {}) {
        this.canvas = canvas;
        this.ctx = canvas.getContext('2d');
        this.audioEngine = audioEngine;
        this.callbacks = callbacks;

        this.mode = 'curve'; // 'curve' | 'bars' | 'scope'
        this.isPlaying = false;
        this.isRunning = false;
        this.animationId = null;

        // Selection & Dragging state
        this.selectedBandId = null;
        this.hoveredBandId = null;
        this.draggingBandId = null;
        this.lastTapTime = 0;

        // Display padding for axes
        this.pad = { top: 18, right: 16, bottom: 26, left: 38 };

        // Smoothed spectrum bars (64 log bands)
        this.barCount = 64;
        this.smoothedBars = new Float32Array(this.barCount);

        // Precomputed log frequency lookup for response curve (240 points)
        this.curvePoints = 240;
        this.curveFreqs = new Float32Array(this.curvePoints);
        for (let i = 0; i < this.curvePoints; i++) {
            const t = i / (this.curvePoints - 1);
            this.curveFreqs[i] = 20 * Math.pow(1000, t); // 20 * 1000^t -> 20 Hz .. 20,000 Hz
        }

        // Palette & Theme
        this.themeMode = 'cyanSlate';
        this.colors = {
            start: { r: 34, g: 211, b: 238 },   // Cyan #22d3ee
            mid:   { r: 56, g: 189, b: 248 },    // Sky #38bdf8
            end:   { r: 129, g: 140, b: 248 },   // Indigo #818cf8
        };

        this.resize();
        window.addEventListener('resize', () => this.resize());
        this.bindPointerEvents();
    }

    setAudioEngine(engine) {
        this.audioEngine = engine;
    }

    setMode(mode) {
        if (['curve', 'bars', 'scope'].includes(mode)) {
            this.mode = mode;
        }
    }

    setPlaying(playing) {
        this.isPlaying = Boolean(playing);
    }

    setTheme(themeMode) {
        this.themeMode = themeMode || 'cyanSlate';
    }

    setSelectedBand(bandId) {
        this.selectedBandId = bandId;
    }

    resize() {
        const rect = this.canvas.parentElement.getBoundingClientRect();
        const dpr = Math.min(window.devicePixelRatio || 1, 2);
        const cssWidth = Math.max(300, rect.width);
        const cssHeight = Math.max(180, rect.height || 260);
        this.width = cssWidth;
        this.height = cssHeight;
        this.canvas.width = Math.round(cssWidth * dpr);
        this.canvas.height = Math.round(cssHeight * dpr);
        this.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    }

    // ─── Coordinate Helpers (Log Frequency & dB) ───────────────────────────────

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
        const minDb = -24;
        const maxDb = 24;
        const clamped = Math.min(maxDb, Math.max(minDb, db));
        const t = (maxDb - clamped) / (maxDb - minDb);
        return y0 + t * h;
    }

    yToDb(y) {
        const { y0, h } = this.getPlotArea();
        const t = Math.min(1, Math.max(0, (y - y0) / h));
        const db = 24 - t * 48;
        return Math.round(db * 10) / 10;
    }

    getBandDisplayY(band) {
        if (['peaking', 'lowshelf', 'highshelf'].includes(band.type)) {
            return this.dbToY(band.gain);
        }
        // Pass/notch/allpass bands show Q resonance vertically around center
        const normalizedQ = (Math.log10(band.Q / 0.1) / Math.log10(18 / 0.1)) * 2 - 1;
        return this.dbToY(normalizedQ * 14);
    }

    // ─── Pointer & Touch Events for Direct Curve Manipulation ─────────────────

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

            // Detect touch double-tap to add a band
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
            if (this.mode !== 'curve' || !this.audioEngine) return;
            const { x, y } = this.getCanvasPoint(e);

            if (this.draggingBandId) {
                const band = this.audioEngine.bands.find((b) => b.id === this.draggingBandId);
                if (!band) return;

                const nextFreq = this.xToFreq(x);
                const updates = { freq: nextFreq };

                if (['peaking', 'lowshelf', 'highshelf'].includes(band.type)) {
                    updates.gain = this.yToDb(y);
                } else {
                    const dbProxy = Math.min(14, Math.max(-14, this.yToDb(y)));
                    const t = (dbProxy / 14 + 1) / 2;
                    updates.Q = Math.round(0.1 * Math.pow(180, t) * 100) / 100;
                }

                this.audioEngine.updateBand(band.id, updates);
                if (this.callbacks.onBandChange) {
                    this.callbacks.onBandChange(band);
                }
                return;
            }

            const hover = this.findBandAtPoint(x, y, 16);
            this.hoveredBandId = hover ? hover.id : null;
            this.canvas.style.cursor = hover ? 'grab' : 'crosshair';
        });

        const endDrag = (e) => {
            if (this.draggingBandId) {
                this.draggingBandId = null;
                try { this.canvas.releasePointerCapture(e.pointerId); } catch {}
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
        const freq = this.xToFreq(x);
        const gain = this.yToDb(y);
        this.callbacks.onBandCreate({ freq, gain });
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
        if (t < 0.5) {
            return this.lerpColor(this.colors.start, this.colors.mid, t * 2);
        }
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

    draw() {
        if (!this.isRunning) return;

        const ctx = this.ctx;
        ctx.clearRect(0, 0, this.width, this.height);

        if (this.mode === 'scope') {
            this.drawGrid(false);
            this.drawWaveform();
        } else if (this.mode === 'bars') {
            this.drawGrid(true);
            this.drawSpectrumBars(1.0);
            this.drawCompositeCurve(false);
        } else {
            this.drawGrid(true);
            this.drawSpectrumFill();
            this.drawCompositeCurve(true);
        }

        this.animationId = requestAnimationFrame(() => this.draw());
    }

    // ─── Grid & Axes ───────────────────────────────────────────────────────────

    drawGrid(showDbLabels = true) {
        const ctx = this.ctx;
        const { x0, y0, w, h } = this.getPlotArea();

        const freqMarkers = [20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000];
        const freqLabels = ['20', '50', '100', '200', '500', '1k', '2k', '5k', '10k', '20k'];

        ctx.save();
        ctx.font = '10px "JetBrains Mono", monospace';
        ctx.textAlign = 'center';
        ctx.textBaseline = 'top';

        freqMarkers.forEach((f, idx) => {
            const x = this.freqToX(f);
            const isLight = this.themeMode === 'daylightStudio';
            ctx.strokeStyle = isLight
                ? (f === 1000 ? 'rgba(15,23,42,0.14)' : 'rgba(15,23,42,0.06)')
                : (f === 1000 ? 'rgba(255,255,255,0.09)' : 'rgba(255,255,255,0.04)');
            ctx.lineWidth = 1;
            ctx.beginPath();
            ctx.moveTo(x, y0);
            ctx.lineTo(x, y0 + h);
            ctx.stroke();

            ctx.fillStyle = isLight ? 'rgba(51, 65, 85, 0.75)' : 'rgba(161, 161, 170, 0.65)';
            ctx.fillText(freqLabels[idx], x, y0 + h + 6);
        });

        if (showDbLabels) {
            const dbMarkers = [24, 12, 0, -12, -24];
            ctx.textAlign = 'right';
            ctx.textBaseline = 'middle';
            const isLight = this.themeMode === 'daylightStudio';

            dbMarkers.forEach((db) => {
                const y = this.dbToY(db);
                ctx.strokeStyle = db === 0
                    ? 'rgba(34, 211, 238, 0.30)'
                    : (isLight ? 'rgba(15,23,42,0.06)' : 'rgba(255,255,255,0.04)');
                ctx.lineWidth = db === 0 ? 1.2 : 1;
                ctx.beginPath();
                ctx.moveTo(x0, y);
                ctx.lineTo(x0 + w, y);
                ctx.stroke();

                ctx.fillStyle = db === 0
                    ? (isLight ? 'rgba(8, 145, 178, 0.9)' : 'rgba(103, 232, 249, 0.85)')
                    : (isLight ? 'rgba(71, 85, 105, 0.72)' : 'rgba(113, 113, 122, 0.7)');
                ctx.fillText(`${db > 0 ? '+' : ''}${db}`, x0 - 6, y);
            });
        }

        ctx.restore();
    }

    // ─── Logarithmic Spectrum ──────────────────────────────────────────────────

    sampleLogSpectrum() {
        const data = this.audioEngine ? this.audioEngine.getFrequencyData() : new Uint8Array(0);
        const sr = this.audioEngine ? this.audioEngine.getSampleRate() : 48000;
        const binCount = data.length;
        const nyquist = sr / 2;

        for (let i = 0; i < this.barCount; i++) {
            const fLow = 20 * Math.pow(1000, i / this.barCount);
            const fHigh = 20 * Math.pow(1000, (i + 1) / this.barCount);

            let target = 0;
            if (binCount > 0 && this.isPlaying) {
                const binStart = Math.max(0, Math.floor((fLow / nyquist) * binCount));
                const binEnd = Math.min(binCount - 1, Math.max(binStart, Math.ceil((fHigh / nyquist) * binCount)));
                let sum = 0;
                let count = 0;
                for (let b = binStart; b <= binEnd; b++) {
                    sum += data[b];
                    count++;
                }
                target = count > 0 ? sum / count / 255 : 0;
            } else {
                // Gentle ambient idle pulse
                target = 0.015 + 0.012 * Math.sin(Date.now() / 750 + i * 0.25);
            }

            // Fast attack, smooth decay
            const rate = target > this.smoothedBars[i] ? 0.45 : 0.16;
            this.smoothedBars[i] += (target - this.smoothedBars[i]) * rate;
        }
    }

    drawSpectrumFill() {
        this.sampleLogSpectrum();
        const { x0, y0, w, h } = this.getPlotArea();
        const ctx = this.ctx;

        ctx.save();
        ctx.beginPath();
        ctx.moveTo(x0, y0 + h);
        for (let i = 0; i < this.barCount; i++) {
            const t = i / (this.barCount - 1);
            const x = x0 + t * w;
            const y = y0 + h - this.smoothedBars[i] * h * 0.92;
            ctx.lineTo(x, y);
        }
        ctx.lineTo(x0 + w, y0 + h);
        ctx.closePath();

        const grad = ctx.createLinearGradient(x0, y0, x0 + w, y0 + h);
        grad.addColorStop(0, 'rgba(108, 99, 255, 0.22)');
        grad.addColorStop(0.5, 'rgba(168, 85, 247, 0.20)');
        grad.addColorStop(1, 'rgba(236, 72, 153, 0.18)');
        ctx.fillStyle = grad;
        ctx.fill();

        ctx.strokeStyle = 'rgba(168, 85, 247, 0.35)';
        ctx.lineWidth = 1;
        ctx.stroke();
        ctx.restore();
    }

    drawSpectrumBars(alphaScale = 1.0) {
        this.sampleLogSpectrum();
        const { x0, y0, w, h } = this.getPlotArea();
        const ctx = this.ctx;
        const slot = w / this.barCount;
        const barW = slot * 0.72;

        ctx.save();
        for (let i = 0; i < this.barCount; i++) {
            const barH = Math.max(2, this.smoothedBars[i] * h * 0.92);
            const x = x0 + i * slot + (slot - barW) / 2;
            const y = y0 + h - barH;
            const color = this.getBarColor(i, this.barCount);

            ctx.shadowBlur = 8;
            ctx.shadowColor = `rgba(${color.r}, ${color.g}, ${color.b}, ${0.45 * alphaScale})`;

            const grad = ctx.createLinearGradient(x, y, x, y0 + h);
            grad.addColorStop(0, `rgba(${color.r}, ${color.g}, ${color.b}, ${0.95 * alphaScale})`);
            grad.addColorStop(1, `rgba(${color.r}, ${color.g}, ${color.b}, ${0.2 * alphaScale})`);
            ctx.fillStyle = grad;

            const r = Math.min(barW / 2, 3);
            ctx.beginPath();
            ctx.moveTo(x + r, y);
            ctx.lineTo(x + barW - r, y);
            ctx.quadraticCurveTo(x + barW, y, x + barW, y + r);
            ctx.lineTo(x + barW, y0 + h);
            ctx.lineTo(x, y0 + h);
            ctx.lineTo(x, y + r);
            ctx.quadraticCurveTo(x, y, x + r, y);
            ctx.closePath();
            ctx.fill();
        }
        ctx.restore();
    }

    // ─── Parametric Frequency Response Curve & Draggable Nodes ─────────────────

    drawCompositeCurve(interactive = true) {
        if (!this.audioEngine) return;
        const ctx = this.ctx;
        const { x0, y0, w, h } = this.getPlotArea();
        const zeroY = this.dbToY(0);

        const responseDb = this.audioEngine.getCompositeResponseDb(this.curveFreqs);

        ctx.save();
        ctx.beginPath();
        ctx.rect(x0, y0, w, h);
        ctx.clip();

        // Draw selected band individual highlight curve
        if (interactive && this.selectedBandId) {
            const bandDb = this.audioEngine.getBandResponseDb(this.selectedBandId, this.curveFreqs);
            ctx.beginPath();
            ctx.moveTo(this.freqToX(this.curveFreqs[0]), zeroY);
            for (let i = 0; i < this.curvePoints; i++) {
                ctx.lineTo(this.freqToX(this.curveFreqs[i]), this.dbToY(bandDb[i]));
            }
            ctx.lineTo(this.freqToX(this.curveFreqs[this.curvePoints - 1]), zeroY);
            ctx.closePath();
            ctx.fillStyle = 'rgba(108, 99, 255, 0.14)';
            ctx.fill();
        }

        // Fill between 0 dB line and composite curve
        ctx.beginPath();
        ctx.moveTo(this.freqToX(this.curveFreqs[0]), zeroY);
        for (let i = 0; i < this.curvePoints; i++) {
            ctx.lineTo(this.freqToX(this.curveFreqs[i]), this.dbToY(responseDb[i]));
        }
        ctx.lineTo(this.freqToX(this.curveFreqs[this.curvePoints - 1]), zeroY);
        ctx.closePath();

        const fillGrad = ctx.createLinearGradient(x0, y0, x0 + w, y0);
        fillGrad.addColorStop(0, 'rgba(34, 211, 238, 0.14)');
        fillGrad.addColorStop(0.5, 'rgba(56, 189, 248, 0.16)');
        fillGrad.addColorStop(1, 'rgba(129, 140, 248, 0.14)');
        ctx.fillStyle = fillGrad;
        ctx.fill();

        // Draw Dual-Stage PostEQ Correction Curve Overlay (Dashed Emerald)
        if (this.audioEngine.config.postEqEnabled && this.audioEngine.postEqBands.length > 0 && typeof this.audioEngine.getPostEqResponseDb === 'function') {
            const postDb = this.audioEngine.getPostEqResponseDb(this.curveFreqs);
            ctx.beginPath();
            for (let i = 0; i < this.curvePoints; i++) {
                const x = this.freqToX(this.curveFreqs[i]);
                const y = this.dbToY(postDb[i]);
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
            ctx.strokeStyle = 'rgba(16, 185, 129, 0.85)';
            ctx.lineWidth = 1.75;
            ctx.setLineDash([5, 4]);
            ctx.stroke();
            ctx.setLineDash([]);
        }

        // Composite curve stroke
        ctx.beginPath();
        for (let i = 0; i < this.curvePoints; i++) {
            const x = this.freqToX(this.curveFreqs[i]);
            const y = this.dbToY(responseDb[i]);
            if (i === 0) ctx.moveTo(x, y);
            else ctx.lineTo(x, y);
        }
        const strokeGrad = ctx.createLinearGradient(x0, y0, x0 + w, y0);
        strokeGrad.addColorStop(0, '#22d3ee');
        strokeGrad.addColorStop(0.5, '#38bdf8');
        strokeGrad.addColorStop(1, '#818cf8');
        ctx.strokeStyle = this.audioEngine.config.bypassed ? 'rgba(161, 161, 170, 0.45)' : strokeGrad;
        ctx.lineWidth = interactive ? 2.5 : 1.5;
        ctx.shadowBlur = interactive ? 10 : 0;
        ctx.shadowColor = 'rgba(56, 189, 248, 0.55)';
        ctx.stroke();
        ctx.shadowBlur = 0;

        ctx.restore();

        if (!interactive) return;

        // Draw Band Nodes
        this.audioEngine.bands.forEach((band, index) => {
            const bx = this.freqToX(band.freq);
            const by = this.getBandDisplayY(band);
            const isSelected = band.id === this.selectedBandId;
            const isHovered = band.id === this.hoveredBandId;
            const isDragging = band.id === this.draggingBandId;
            const radius = isSelected || isDragging ? 9 : isHovered ? 8 : 6.5;

            ctx.save();
            // Stem to 0dB line when selected
            if (isSelected) {
                ctx.strokeStyle = 'rgba(168, 85, 247, 0.45)';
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
                ctx.fillStyle = 'rgba(63, 63, 70, 0.7)';
                ctx.strokeStyle = 'rgba(161, 161, 170, 0.6)';
            } else if (band.solo) {
                ctx.fillStyle = '#f59e0b';
                ctx.strokeStyle = '#fef3c7';
                ctx.shadowBlur = 14;
                ctx.shadowColor = 'rgba(245, 158, 11, 0.8)';
            } else {
                const c = this.getBarColor(index, this.audioEngine.bands.length);
                ctx.fillStyle = `rgb(${c.r}, ${c.g}, ${c.b})`;
                ctx.strokeStyle = isSelected ? '#ffffff' : 'rgba(255,255,255,0.65)';
                ctx.shadowBlur = isSelected ? 14 : 6;
                ctx.shadowColor = `rgba(${c.r}, ${c.g}, ${c.b}, 0.85)`;
            }

            ctx.lineWidth = isSelected ? 2.2 : 1.4;
            ctx.fill();
            ctx.stroke();

            // Band index label inside/above node
            ctx.shadowBlur = 0;
            ctx.font = 'bold 9px "JetBrains Mono", monospace';
            ctx.fillStyle = '#ffffff';
            ctx.textAlign = 'center';
            ctx.textBaseline = 'middle';
            ctx.fillText(String(index + 1), bx, by);

            // Floating HUD badge while hovered or dragging
            if (isDragging || isHovered) {
                const label = `${Math.round(band.freq)}Hz  ${band.gain >= 0 ? '+' : ''}${band.gain.toFixed(1)}dB  Q:${band.Q.toFixed(2)}`;
                ctx.font = '10px "JetBrains Mono", monospace';
                const textW = ctx.measureText(label).width + 14;
                const boxX = Math.min(this.width - textW - 8, Math.max(8, bx - textW / 2));
                const boxY = by > y0 + 34 ? by - 32 : by + 16;
                ctx.fillStyle = 'rgba(10, 10, 18, 0.9)';
                ctx.strokeStyle = 'rgba(168, 85, 247, 0.6)';
                ctx.lineWidth = 1;
                ctx.beginPath();
                ctx.roundRect(boxX, boxY, textW, 20, 6);
                ctx.fill();
                ctx.stroke();

                ctx.fillStyle = '#e4e4e7';
                ctx.textAlign = 'left';
                ctx.textBaseline = 'middle';
                ctx.fillText(label, boxX + 7, boxY + 10);
            }

            ctx.restore();
        });
    }

    // ─── Oscilloscope Mode ─────────────────────────────────────────────────────

    drawWaveform() {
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
            const t = Date.now() / 600;
            for (let px = 0; px < w; px += 3) {
                const y = midY + Math.sin(px * 0.03 + t) * 5;
                if (px === 0) ctx.moveTo(x0 + px, y);
                else ctx.lineTo(x0 + px, y);
            }
        }

        const grad = ctx.createLinearGradient(x0, 0, x0 + w, 0);
        grad.addColorStop(0, '#6c63ff');
        grad.addColorStop(0.5, '#a855f7');
        grad.addColorStop(1, '#ec4899');
        ctx.strokeStyle = grad;
        ctx.lineWidth = 2;
        ctx.shadowBlur = 10;
        ctx.shadowColor = 'rgba(168, 85, 247, 0.55)';
        ctx.stroke();
        ctx.restore();
    }
}

window.Visualizer = Visualizer;
