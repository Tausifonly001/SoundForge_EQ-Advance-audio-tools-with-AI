/* SoundForge EQ — Official Website Interactive Modules
 * Copyright © 2026 Tausifonly001 — All Rights Reserved.
 * Zero external dependencies. Strict CSP (script-src 'self') compatible.
 */
(() => {
  'use strict';

  const docEl = document.documentElement;
  docEl.classList.add('js-ready');

  const prefersReducedMotion =
    typeof window.matchMedia === 'function' &&
    window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  /* ── 1. Accessible Mobile Navigation Drawer ─────────────────── */
  const menuBtn = document.querySelector('[data-menu-toggle]');
  const drawer = document.querySelector('[data-mobile-drawer]');

  const setDrawerOpen = (open) => {
    if (!menuBtn || !drawer) return;
    menuBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
    menuBtn.setAttribute('aria-label', open ? 'Close navigation menu' : 'Open navigation menu');
    drawer.classList.toggle('is-open', open);
    drawer.setAttribute('aria-hidden', open ? 'false' : 'true');
  };

  if (menuBtn && drawer) {
    setDrawerOpen(false);
    menuBtn.addEventListener('click', () => {
      const expanded = menuBtn.getAttribute('aria-expanded') === 'true';
      setDrawerOpen(!expanded);
    });

    drawer.addEventListener('click', (event) => {
      const target = event.target;
      if (target instanceof Element && target.closest('a')) {
        setDrawerOpen(false);
      }
    });

    document.addEventListener('keydown', (event) => {
      if (event.key === 'Escape' && menuBtn.getAttribute('aria-expanded') === 'true') {
        setDrawerOpen(false);
        menuBtn.focus();
      }
    });

    window.addEventListener('resize', () => {
      if (window.innerWidth > 960 && menuBtn.getAttribute('aria-expanded') === 'true') {
        setDrawerOpen(false);
      }
    });
  }

  /* ── 2. Scroll Reveal (Progressive Enhancement) ─────────────── */
  const revealEls = Array.from(document.querySelectorAll('.reveal'));
  const revealInView = () => {
    const vh = window.innerHeight || 800;
    revealEls.forEach((el) => {
      if (el.classList.contains('is-visible')) return;
      const rect = el.getBoundingClientRect();
      if (rect.top <= vh + 60) {
        el.classList.add('is-visible');
      }
    });
  };

  if (prefersReducedMotion || !('IntersectionObserver' in window)) {
    revealEls.forEach((el) => el.classList.add('is-visible'));
  } else if (revealEls.length > 0) {
    const revealObs = new IntersectionObserver(
      (entries, obs) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add('is-visible');
            obs.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.01, rootMargin: '0px 0px 60px 0px' }
    );
    revealEls.forEach((el) => revealObs.observe(el));
    revealInView();
    window.addEventListener('scroll', revealInView, { passive: true });
    window.addEventListener('hashchange', () => window.setTimeout(revealInView, 80));
  }

  /* ── 3. Active Section Nav Highlight ────────────────────────── */
  const navLinks = Array.from(document.querySelectorAll('.nav-links a[href^="#"]'));
  const observedSections = navLinks
    .map((link) => {
      const id = link.getAttribute('href')?.slice(1);
      return id ? document.getElementById(id) : null;
    })
    .filter((el) => el !== null);

  if (observedSections.length > 0 && 'IntersectionObserver' in window) {
    const navObs = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (!entry.isIntersecting) return;
          const id = entry.target.id;
          navLinks.forEach((link) => {
            const active = link.getAttribute('href') === `#${id}`;
            link.classList.toggle('is-active', active);
          });
        });
      },
      { rootMargin: '-32% 0px -56% 0px', threshold: 0 }
    );
    observedSections.forEach((sec) => navObs.observe(sec));
    window.addEventListener('scroll', () => {
      if (window.scrollY < 160) {
        navLinks.forEach((link) => link.classList.remove('is-active'));
      }
    }, { passive: true });
  }

  /* ── 4. Interactive RBJ Parametric EQ Curve Preview Canvas ──── */
  const eqCanvas = document.getElementById('hero-eq-canvas');
  if (eqCanvas instanceof HTMLCanvasElement) {
    const ctx = eqCanvas.getContext('2d');
    const readoutPeak = document.getElementById('eq-peak-readout');
    const readoutPreamp = document.getElementById('eq-preamp-readout');
    const readoutPreset = document.getElementById('eq-preset-label');
    const preampChip = document.getElementById('eq-preamp-chip');
    const presetButtons = Array.from(document.querySelectorAll('[data-eq-preset]'));

    const SAMPLE_RATE = 48000;
    const MIN_FREQ = 20;
    const MAX_FREQ = 20000;
    const DB_RANGE = 12;

    const PRESETS = {
      harman: {
        label: 'Balanced Target',
        bands: [
          { type: 'lowshelf', f: 95, g: 3.2, q: 0.72 },
          { type: 'peaking', f: 240, g: -1.8, q: 1.25 },
          { type: 'peaking', f: 1400, g: 1.1, q: 1.4 },
          { type: 'peaking', f: 3200, g: 3.4, q: 1.65 },
          { type: 'peaking', f: 6500, g: -1.6, q: 2.2 },
          { type: 'highshelf', f: 10500, g: 2.2, q: 0.75 },
        ],
      },
      bass: {
        label: 'Bass Punch',
        bands: [
          { type: 'lowshelf', f: 75, g: 6.2, q: 0.75 },
          { type: 'peaking', f: 190, g: -2.4, q: 1.5 },
          { type: 'peaking', f: 1100, g: 0.4, q: 1.2 },
          { type: 'peaking', f: 3000, g: 1.8, q: 1.4 },
          { type: 'highshelf', f: 9500, g: 1.4, q: 0.72 },
        ],
      },
      vocal: {
        label: 'Vocal Clarity',
        bands: [
          { type: 'lowshelf', f: 110, g: -2.5, q: 0.75 },
          { type: 'peaking', f: 320, g: -1.6, q: 1.3 },
          { type: 'peaking', f: 1850, g: 3.6, q: 1.2 },
          { type: 'peaking', f: 3600, g: 2.8, q: 1.6 },
          { type: 'peaking', f: 7200, g: -1.8, q: 2.6 },
          { type: 'highshelf', f: 12000, g: 1.8, q: 0.72 },
        ],
      },
      gaming: {
        label: 'Footsteps Cue',
        bands: [
          { type: 'lowshelf', f: 100, g: -4.2, q: 0.75 },
          { type: 'peaking', f: 280, g: -2.5, q: 1.4 },
          { type: 'peaking', f: 1200, g: 2.6, q: 1.3 },
          { type: 'peaking', f: 2600, g: 4.8, q: 1.5 },
          { type: 'peaking', f: 5200, g: 3.4, q: 1.8 },
          { type: 'highshelf', f: 11000, g: 0.5, q: 0.75 },
        ],
      },
      flat: {
        label: 'Reference Flat',
        bands: [],
      },
    };

    const rbjMagDb = (band, freq) => {
      if (!band || Math.abs(band.g) < 0.001) return 0;
      const w0 = (2 * Math.PI * band.f) / SAMPLE_RATE;
      const cosW0 = Math.cos(w0);
      const sinW0 = Math.sin(w0);
      const A = Math.pow(10, band.g / 40);
      const alpha = sinW0 / (2 * band.q);

      let b0, b1, b2, a0, a1, a2;
      if (band.type === 'lowshelf') {
        const twoSqrtAAlpha = 2 * Math.sqrt(A) * alpha;
        b0 = A * ((A + 1) - (A - 1) * cosW0 + twoSqrtAAlpha);
        b1 = 2 * A * ((A - 1) - (A + 1) * cosW0);
        b2 = A * ((A + 1) - (A - 1) * cosW0 - twoSqrtAAlpha);
        a0 = (A + 1) + (A - 1) * cosW0 + twoSqrtAAlpha;
        a1 = -2 * ((A - 1) + (A + 1) * cosW0);
        a2 = (A + 1) + (A - 1) * cosW0 - twoSqrtAAlpha;
      } else if (band.type === 'highshelf') {
        const twoSqrtAAlpha = 2 * Math.sqrt(A) * alpha;
        b0 = A * ((A + 1) + (A - 1) * cosW0 + twoSqrtAAlpha);
        b1 = -2 * A * ((A - 1) + (A + 1) * cosW0);
        b2 = A * ((A + 1) + (A - 1) * cosW0 - twoSqrtAAlpha);
        a0 = (A + 1) - (A - 1) * cosW0 + twoSqrtAAlpha;
        a1 = 2 * ((A - 1) - (A + 1) * cosW0);
        a2 = (A + 1) - (A - 1) * cosW0 - twoSqrtAAlpha;
      } else {
        b0 = 1 + alpha * A;
        b1 = -2 * cosW0;
        b2 = 1 - alpha * A;
        a0 = 1 + alpha / A;
        a1 = -2 * cosW0;
        a2 = 1 - alpha / A;
      }

      const w = (2 * Math.PI * freq) / SAMPLE_RATE;
      const cw = Math.cos(w);
      const sw = Math.sin(w);
      const c2 = Math.cos(2 * w);
      const s2 = Math.sin(2 * w);

      const numR = b0 + b1 * cw + b2 * c2;
      const numI = -(b1 * sw + b2 * s2);
      const denR = a0 + a1 * cw + a2 * c2;
      const denI = -(a1 * sw + a2 * s2);

      const numSq = numR * numR + numI * numI;
      const denSq = denR * denR + denI * denI;
      if (denSq <= 1e-18 || numSq <= 1e-18) return 0;
      return 10 * Math.log10(numSq / denSq);
    };

    const sampleCount = 160;
    const freqs = Array.from({ length: sampleCount }, (_, i) => {
      const t = i / (sampleCount - 1);
      return MIN_FREQ * Math.pow(MAX_FREQ / MIN_FREQ, t);
    });

    const computeCurve = (bands) =>
      freqs.map((f) => bands.reduce((sum, b) => sum + rbjMagDb(b, f), 0));

    let activePresetKey = 'harman';
    let currentCurve = computeCurve(PRESETS.harman.bands);
    let targetCurve = currentCurve.slice();
    let specLevels = new Array(52).fill(0.18);
    let width = 600;
    let height = 268;
    let dpr = Math.min(window.devicePixelRatio || 1, 2);
    let phase = 0;
    let isVisible = true;
    let rafId = 0;

    const resizeCanvas = () => {
      const rect = eqCanvas.getBoundingClientRect();
      if (!rect.width || !rect.height) return;
      width = rect.width;
      height = rect.height;
      dpr = Math.min(window.devicePixelRatio || 1, 2);
      eqCanvas.width = Math.round(width * dpr);
      eqCanvas.height = Math.round(height * dpr);
      drawFrame(0);
    };

    const updateReadouts = () => {
      const maxDb = Math.max(0, ...targetCurve);
      const trimDb = maxDb > 0.05 ? -maxDb : 0;
      if (readoutPeak) {
        readoutPeak.textContent = `${maxDb > 0.05 ? '+' : ''}${maxDb.toFixed(1)} dB`;
      }
      if (readoutPreamp) {
        readoutPreamp.textContent = `${trimDb.toFixed(1)} dB`;
      }
      if (preampChip) {
        preampChip.classList.toggle('is-trim', trimDb < -0.5);
      }
      if (readoutPreset) {
        readoutPreset.textContent = PRESETS[activePresetKey].label;
      }
    };

    const freqToX = (freq, padL, plotW) => {
      const ratio = Math.log10(freq / MIN_FREQ) / Math.log10(MAX_FREQ / MIN_FREQ);
      return padL + ratio * plotW;
    };

    const dbToY = (db, padT, plotH) => {
      const clamped = Math.max(-DB_RANGE, Math.min(DB_RANGE, db));
      return padT + ((DB_RANGE - clamped) / (DB_RANGE * 2)) * plotH;
    };

    const drawFrame = (dt) => {
      if (!ctx) return;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.clearRect(0, 0, width, height);

      const padL = width < 380 ? 32 : 40;
      const padR = 14;
      const padT = 18;
      const padB = 26;
      const plotW = Math.max(10, width - padL - padR);
      const plotH = Math.max(10, height - padT - padB);

      // Subtle background gradient
      const bgGrad = ctx.createLinearGradient(0, padT, 0, padT + plotH);
      bgGrad.addColorStop(0, 'rgba(34, 211, 238, 0.04)');
      bgGrad.addColorStop(0.5, 'rgba(7, 11, 18, 0)');
      bgGrad.addColorStop(1, 'rgba(16, 185, 129, 0.03)');
      ctx.fillStyle = bgGrad;
      ctx.fillRect(padL, padT, plotW, plotH);

      // Horizontal dB grid
      const dbTicks = [12, 6, 0, -6, -12];
      ctx.font = '10px ui-monospace, SFMono-Regular, Menlo, Consolas, monospace';
      ctx.textAlign = 'right';
      ctx.textBaseline = 'middle';

      dbTicks.forEach((db) => {
        const y = Math.round(dbToY(db, padT, plotH)) + 0.5;
        ctx.beginPath();
        ctx.moveTo(padL, y);
        ctx.lineTo(padL + plotW, y);
        ctx.strokeStyle = db === 0 ? 'rgba(148, 163, 184, 0.34)' : 'rgba(148, 163, 184, 0.1)';
        ctx.lineWidth = 1;
        ctx.stroke();

        ctx.fillStyle = db === 0 ? '#94a3b8' : '#586980';
        ctx.fillText(`${db > 0 ? '+' : ''}${db}`, padL - 7, y);
      });

      // Vertical log frequency grid
      const freqTicks = width < 380 ? [50, 200, 1000, 5000, 20000] : [20, 50, 100, 250, 500, 1000, 2000, 5000, 10000, 20000];
      ctx.textAlign = 'center';
      ctx.textBaseline = 'top';
      freqTicks.forEach((f) => {
        const x = Math.round(freqToX(f, padL, plotW)) + 0.5;
        ctx.beginPath();
        ctx.moveTo(x, padT);
        ctx.lineTo(x, padT + plotH);
        ctx.strokeStyle = 'rgba(148, 163, 184, 0.08)';
        ctx.lineWidth = 1;
        ctx.stroke();

        const label = f >= 1000 ? `${f / 1000}k` : `${f}`;
        ctx.fillStyle = '#586980';
        ctx.fillText(label, x, padT + plotH + 7);
      });

      // Smooth curve interpolation toward target preset
      const lerpFactor = prefersReducedMotion ? 1 : Math.min(1, dt * 8 || 0.2);
      for (let i = 0; i < sampleCount; i++) {
        currentCurve[i] += (targetCurve[i] - currentCurve[i]) * lerpFactor;
      }

      // Stylized decorative spectrum bars (follows active curve contour)
      const barCount = specLevels.length;
      const barGap = plotW / barCount;
      const barW = Math.max(2, barGap * 0.56);
      for (let i = 0; i < barCount; i++) {
        const t = i / (barCount - 1);
        const curveIdx = Math.min(sampleCount - 1, Math.round(t * (sampleCount - 1)));
        const curveBoost = (currentCurve[curveIdx] + DB_RANGE) / (DB_RANGE * 2);
        const ripple = prefersReducedMotion
          ? 0.08
          : 0.09 * Math.sin(phase * 1.9 + i * 0.43) + 0.05 * Math.cos(phase * 1.15 - i * 0.27);
        const targetH = Math.max(0.06, Math.min(0.68, 0.14 + curveBoost * 0.34 - t * 0.08 + ripple));
        specLevels[i] += (targetH - specLevels[i]) * (prefersReducedMotion ? 1 : 0.14);

        const bh = specLevels[i] * plotH;
        const bx = padL + i * barGap + (barGap - barW) * 0.5;
        const by = padT + plotH - bh;
        ctx.fillStyle = 'rgba(56, 189, 248, 0.13)';
        ctx.fillRect(bx, by, barW, bh);
      }

      // Area fill relative to 0 dB line
      const zeroY = dbToY(0, padT, plotH);
      ctx.beginPath();
      ctx.moveTo(freqToX(freqs[0], padL, plotW), zeroY);
      for (let i = 0; i < sampleCount; i++) {
        ctx.lineTo(freqToX(freqs[i], padL, plotW), dbToY(currentCurve[i], padT, plotH));
      }
      ctx.lineTo(freqToX(freqs[sampleCount - 1], padL, plotW), zeroY);
      ctx.closePath();
      const fillGrad = ctx.createLinearGradient(0, padT, 0, padT + plotH);
      fillGrad.addColorStop(0, 'rgba(34, 211, 238, 0.28)');
      fillGrad.addColorStop(0.5, 'rgba(34, 211, 238, 0.06)');
      fillGrad.addColorStop(1, 'rgba(16, 185, 129, 0.20)');
      ctx.fillStyle = fillGrad;
      ctx.fill();

      // Main EQ response stroke
      ctx.beginPath();
      for (let i = 0; i < sampleCount; i++) {
        const x = freqToX(freqs[i], padL, plotW);
        const y = dbToY(currentCurve[i], padT, plotH);
        if (i === 0) ctx.moveTo(x, y);
        else ctx.lineTo(x, y);
      }
      ctx.strokeStyle = '#22d3ee';
      ctx.lineWidth = 2.4;
      ctx.lineJoin = 'round';
      ctx.stroke();

      // Band anchor nodes placed directly on the interpolated combined response curve
      const activeBands = PRESETS[activePresetKey].bands;
      activeBands.forEach((b) => {
        const x = freqToX(b.f, padL, plotW);
        const exactIdx = (Math.log10(b.f / MIN_FREQ) / Math.log10(MAX_FREQ / MIN_FREQ)) * (sampleCount - 1);
        const i0 = Math.max(0, Math.min(sampleCount - 1, Math.floor(exactIdx)));
        const i1 = Math.min(sampleCount - 1, i0 + 1);
        const frac = exactIdx - i0;
        const curveDb = currentCurve[i0] * (1 - frac) + currentCurve[i1] * frac;
        const y = dbToY(curveDb, padT, plotH);
        ctx.beginPath();
        ctx.arc(x, y, 4.5, 0, Math.PI * 2);
        ctx.fillStyle = '#070b12';
        ctx.fill();
        ctx.lineWidth = 2;
        ctx.strokeStyle = b.type === 'peaking' ? '#22d3ee' : '#38bdf8';
        ctx.stroke();
      });
    };

    const setPreset = (key) => {
      if (!PRESETS[key]) return;
      activePresetKey = key;
      targetCurve = computeCurve(PRESETS[key].bands);
      presetButtons.forEach((btn) => {
        const active = btn.getAttribute('data-eq-preset') === key;
        btn.classList.toggle('is-active', active);
        btn.setAttribute('aria-pressed', active ? 'true' : 'false');
      });
      updateReadouts();
      if (prefersReducedMotion || !isVisible) {
        currentCurve = targetCurve.slice();
        drawFrame(1);
      }
    };

    presetButtons.forEach((btn) => {
      btn.addEventListener('click', () => {
        const key = btn.getAttribute('data-eq-preset');
        if (key) setPreset(key);
      });
    });

    let lastTs = performance.now();
    const tick = (ts) => {
      const dt = Math.min(0.05, (ts - lastTs) / 1000);
      lastTs = ts;
      phase += dt;
      drawFrame(dt);
      if (isVisible && !prefersReducedMotion) {
        rafId = window.requestAnimationFrame(tick);
      } else {
        rafId = 0;
      }
    };

    const startLoop = () => {
      if (prefersReducedMotion || rafId) return;
      lastTs = performance.now();
      rafId = window.requestAnimationFrame(tick);
    };

    updateReadouts();
    resizeCanvas();
    window.addEventListener('resize', resizeCanvas);

    if ('IntersectionObserver' in window) {
      const canvasObs = new IntersectionObserver(
        (entries) => {
          entries.forEach((entry) => {
            isVisible = entry.isIntersecting;
            if (isVisible) startLoop();
            else if (rafId) {
              window.cancelAnimationFrame(rafId);
              rafId = 0;
            }
          });
        },
        { threshold: 0.05 }
      );
      canvasObs.observe(eqCanvas);
    } else {
      startLoop();
    }
  }

  /* ── 5. Interactive Signal Chain Stage Inspector ────────────── */
  const chainNodes = Array.from(document.querySelectorAll('[data-stage]'));
  const stageTitle = document.getElementById('stage-title');
  const stageDesc = document.getElementById('stage-desc');
  const stageMetaA = document.getElementById('stage-meta-a');
  const stageMetaB = document.getElementById('stage-meta-b');
  const stageMetaC = document.getElementById('stage-meta-c');
  const stageMetaD = document.getElementById('stage-meta-d');

  const STAGES = {
    input: {
      title: 'Input Gain & Headroom Trim',
      desc: 'Controls overall pre-EQ headroom so overlapping bass, mid, or AutoEQ boosts stay clean before hitting equalization and dynamics. In the Web Studio, AI tuning changes automatically compute the combined filter response and pull preamp down when needed.',
      aLabel: 'Android API', aVal: 'InputGain (API 28+)',
      bLabel: 'Web Studio', bVal: '32-bit Preamp Node',
      cLabel: 'Protection', cVal: 'Auto Headroom Check',
      dLabel: 'History', dVal: '25-Step Undo / Redo',
    },
    preeq: {
      title: 'PreEQ — Parametric & Graphic Equalizer',
      desc: 'Shape broad tonal balance or notch sharp resonances before dynamics processing. Choose 7, 10, 12, or Custom layouts up to 35 bands (plus 31-Band ISO in the Web Studio) with independent Left/Right channel control on Android.',
      aLabel: 'Modes', aVal: '7 / 10 / 12 / 35 Custom',
      bLabel: 'Channels', bVal: 'Linked or L/R Split',
      cLabel: 'Android Engine', cVal: 'DynamicsProcessing PreEQ',
      dLabel: 'Fallback', dVal: 'Equalizer (API 26–27)',
    },
    mbc: {
      title: '3-Band Multiband Compressor (MBC)',
      desc: 'Controls low, mid, and high frequency energy independently with adjustable crossover frequencies, threshold, ratio, attack, release, and band makeup gain — keeping sub-bass tight without pumping vocals or cymbals.',
      aLabel: 'Topology', aVal: 'Low / Mid / High Split',
      bLabel: 'Crossovers', bVal: 'User Adjustable',
      cLabel: 'Controls', cVal: 'Thresh, Ratio, Atk, Rel',
      dLabel: 'Gaming Mode', dVal: '5/10/20 ms Low-Latency',
    },
    posteq: {
      title: 'PostEQ — Dual-Stage Headphone Target Stack',
      desc: 'Separates corrective headphone calibration (such as an offline AutoEQ curve) from your personal taste EQ in PreEQ — so you can swap earphones or tweak bass without losing your base correction curve.',
      aLabel: 'Android DB', aVal: '30 Profiles / 18 Brands',
      bLabel: 'Web Studio DB', bVal: '15 Profiles / 11 Brands',
      cLabel: 'Architecture', cVal: 'Correction + Taste Split',
      dLabel: 'Offline', dVal: '100% Built-In',
    },
    tone: {
      title: 'Tone Shaper & Spatial Controls (Platform-Specific)',
      desc: 'Android features Bass Tuner Pro and Volume Booster controls alongside calibrated loudness enhancement. The Web Studio adds sub-rumble high-pass guard, air shelf, tube warmth saturation, Bauer crossfeed, and synthesized stereo IR reverb.',
      aLabel: 'Android', aVal: 'Bass Tuner Pro & Boost',
      bLabel: 'Web Warmth', bVal: 'Tube WaveShaper Stage',
      cLabel: 'Web Spatial', cVal: 'Crossfeed + M/S Width',
      dLabel: 'Web Reverb', dVal: 'Booth / Studio / Hall',
    },
    limiter: {
      title: 'Output Limiter & Safety Ceiling',
      desc: 'Guards against sudden digital overs and ear-fatiguing spikes after aggressive EQ or bass boosts. Limiter settings remain user-accessible, paired with clear hearing safety guidance across both apps.',
      aLabel: 'Android', aVal: 'DynamicsProcessing Limiter',
      bLabel: 'Web Studio', bVal: 'Peak Ceiling Stage',
      cLabel: 'Bypass', cVal: 'Instant Dry / Wet A/B',
      dLabel: 'Telemetry', dVal: 'Zero Data Uploaded',
    },
  };

  if (chainNodes.length > 0 && stageTitle && stageDesc) {
    const selectStage = (key) => {
      const info = STAGES[key];
      if (!info) return;
      chainNodes.forEach((btn) => {
        const active = btn.getAttribute('data-stage') === key;
        btn.classList.toggle('is-active', active);
        btn.setAttribute('aria-selected', active ? 'true' : 'false');
      });
      stageTitle.textContent = info.title;
      stageDesc.textContent = info.desc;
      const pairs = [
        [stageMetaA, info.aLabel, info.aVal],
        [stageMetaB, info.bLabel, info.bVal],
        [stageMetaC, info.cLabel, info.cVal],
        [stageMetaD, info.dLabel, info.dVal],
      ];
      pairs.forEach(([box, label, val]) => {
        if (!box) return;
        const lbl = box.querySelector('span');
        const strong = box.querySelector('strong');
        if (lbl) lbl.textContent = label;
        if (strong) strong.textContent = val;
      });
    };

    chainNodes.forEach((btn) => {
      btn.addEventListener('click', () => {
        const key = btn.getAttribute('data-stage');
        if (key) selectStage(key);
      });
    });
  }

  /* ── 6. Interactive BYOK AI Prompt Preview Switcher ─────────── */
  const aiTabs = Array.from(document.querySelectorAll('[data-ai-sample]'));
  const aiPromptEl = document.getElementById('ai-sample-prompt');
  const aiJsonEl = document.getElementById('ai-sample-json');
  const aiNoteEl = document.getElementById('ai-sample-note');

  const AI_SAMPLES = {
    hinglish: {
      prompt: '"Bhai bass thoda punchy aur deep chahiye, lekin vocals muddy bilkul na hon aur treble smooth rahe."',
      json: `{
  "reply": "Sub-bass lift with 240 Hz mud cut & gentle 6.5 kHz smoothing.",
  "patch": {
    "preamp": -4.2,
    "bands": [
      { "freq": 60,   "gain":  4.2, "Q": 0.75, "type": "lowshelf" },
      { "freq": 240,  "gain": -2.4, "Q": 1.40, "type": "peaking"  },
      { "freq": 2800, "gain":  1.5, "Q": 1.50, "type": "peaking"  },
      { "freq": 6500, "gain": -1.8, "Q": 2.40, "type": "peaking"  }
    ]
  }
}`,
      note: 'Illustrative example of the structured patch flow. Actual output comes directly from your chosen BYOK model (e.g., Groq openai/gpt-oss-120b, OpenRouter, or Gemini).',
    },
    gaming: {
      prompt: '"Tune my IEMs for FPS footsteps and directional clarity without harsh gunshots."',
      json: `{
  "reply": "Reduced sub-rumble masking, focused 1.2–5 kHz cue clarity.",
  "patch": {
    "preamp": -4.8,
    "bands": [
      { "freq": 100,  "gain": -4.0, "Q": 0.75, "type": "lowshelf" },
      { "freq": 1200, "gain":  2.4, "Q": 1.30, "type": "peaking"  },
      { "freq": 2600, "gain":  4.6, "Q": 1.50, "type": "peaking"  },
      { "freq": 7800, "gain": -2.2, "Q": 2.50, "type": "peaking"  }
    ]
  }
}`,
      note: 'Pair with Gaming Mode (5 / 10 / 20 ms Low-Latency DSP or Direct Zero-DSP) and the bonded Bluetooth LE Audio inspector on Android.',
    },
    vocal: {
      prompt: '"Make podcasts and acoustic vocals crisp and intimate with zero background boom."',
      json: `{
  "reply": "Trimmed low-end boom, lifted vocal presence, kept headroom clean.",
  "patch": {
    "preamp": -3.5,
    "bands": [
      { "freq": 110,  "gain": -2.8, "Q": 0.75, "type": "lowshelf" },
      { "freq": 320,  "gain": -1.6, "Q": 1.30, "type": "peaking"  },
      { "freq": 1850, "gain":  3.4, "Q": 1.20, "type": "peaking"  },
      { "freq": 3600, "gain":  2.5, "Q": 1.60, "type": "peaking"  }
    ]
  }
}`,
      note: 'On Web Studio, when audio is playing, optional ~10 s local frequency summaries (9 regions, peak, RMS, crest factor) are sent — never raw audio.',
    },
  };

  if (aiTabs.length > 0 && aiPromptEl && aiJsonEl) {
    aiTabs.forEach((tab) => {
      tab.addEventListener('click', () => {
        const key = tab.getAttribute('data-ai-sample');
        const sample = key ? AI_SAMPLES[key] : null;
        if (!sample) return;
        aiTabs.forEach((t) => {
          const active = t === tab;
          t.classList.toggle('is-active', active);
          t.setAttribute('aria-selected', active ? 'true' : 'false');
        });
        aiPromptEl.textContent = sample.prompt;
        aiJsonEl.textContent = sample.json;
        if (aiNoteEl) aiNoteEl.textContent = sample.note;
      });
    });
  }

  /* ── 7. Screenshot & Spec Card Lightbox ─────────────────────── */
  const lightbox = document.getElementById('lightbox');
  const lightboxImg = document.getElementById('lightbox-img');
  const lightboxCaption = document.getElementById('lightbox-caption');
  const lightboxClose = document.getElementById('lightbox-close');
  let lastTrigger = null;

  const closeLightbox = () => {
    if (!lightbox) return;
    lightbox.classList.remove('is-open');
    lightbox.setAttribute('aria-hidden', 'true');
    document.body.style.overflow = '';
    if (lastTrigger instanceof HTMLElement) lastTrigger.focus();
  };

  if (lightbox && lightboxImg instanceof HTMLImageElement) {
    document.querySelectorAll('[data-lightbox-src]').forEach((trigger) => {
      trigger.addEventListener('click', () => {
        const src = trigger.getAttribute('data-lightbox-src');
        const alt = trigger.getAttribute('data-lightbox-alt') || '';
        const cap = trigger.getAttribute('data-lightbox-caption') || alt;
        if (!src) return;
        lastTrigger = trigger;
        lightboxImg.src = src;
        lightboxImg.alt = alt;
        if (lightboxCaption) lightboxCaption.textContent = cap;
        lightbox.classList.add('is-open');
        lightbox.setAttribute('aria-hidden', 'false');
        document.body.style.overflow = 'hidden';
        if (lightboxClose instanceof HTMLElement) lightboxClose.focus();
      });
    });

    if (lightboxClose) {
      lightboxClose.addEventListener('click', closeLightbox);
    }

    lightbox.addEventListener('click', (event) => {
      if (event.target === lightbox) closeLightbox();
    });

    document.addEventListener('keydown', (event) => {
      if (event.key === 'Escape' && lightbox.classList.contains('is-open')) {
        closeLightbox();
      }
    });
  }

  /* ── 8. Copy SHA-256 Verify Command ─────────────────────────── */
  document.querySelectorAll('[data-copy-text]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const text = btn.getAttribute('data-copy-text');
      if (!text) return;
      const orig = btn.textContent;
      try {
        await navigator.clipboard.writeText(text);
        btn.textContent = 'Copied';
      } catch {
        btn.textContent = 'Select & Copy';
      }
      window.setTimeout(() => {
        btn.textContent = orig;
      }, 1800);
    });
  });
})();
