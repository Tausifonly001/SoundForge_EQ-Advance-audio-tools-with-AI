/**
 * SoundForge EQ — Studio Application Controller
 * Copyright © 2026 Tausifonly001 — All Rights Reserved.
 * Coordinates AudioEngine, Interactive Visualizer, Multi-Source Playback,
 * 31-Band/Custom Parametric EQ, PostEQ, 3-Band MBC, Calibration Wizard,
 * BYOK AI Sound Tuner Chatbot, Offline AutoEQ, Backup/Restore, and PWA.
 */

document.addEventListener('DOMContentLoaded', () => {
    const LOCAL_PRESETS_KEY = 'soundforge_local_presets_v1';
    const THEME_STORAGE_KEY = 'soundforge_web_theme_v1';
    const THEME_ORDER = ['cyanSlate', 'amoledDark', 'daylightStudio'];
    const THEME_LABELS = {
        cyanSlate: 'Cyan-Slate',
        amoledDark: 'AMOLED',
        daylightStudio: 'Daylight',
    };

    // ─── Core DOM References ─────────────────────────
    const audioEl = document.getElementById('audio-player');
    const canvasEl = document.getElementById('visualizer-canvas');
    const footerStatus = document.getElementById('footer-engine-status');

    // Header / Undo / Theme / Bypass / A-B / About / PWA / Auth
    const btnUndo = document.getElementById('btn-undo');
    const btnRedo = document.getElementById('btn-redo');
    const btnMasterBypass = document.getElementById('btn-master-bypass');
    const bypassDot = document.getElementById('bypass-dot');
    const bypassLabel = document.getElementById('bypass-label');
    const btnSlotA = document.getElementById('btn-slot-a');
    const btnSlotB = document.getElementById('btn-slot-b');
    const btnThemeCycle = document.getElementById('btn-theme-cycle');
    const themeLabel = document.getElementById('theme-label');
    const btnJumpAi = document.getElementById('btn-jump-ai');
    const btnOpenAbout = document.getElementById('btn-open-about');
    const btnFooterAbout = document.getElementById('btn-footer-about');
    const btnOpenSupport = document.getElementById('btn-open-support');
    const btnFooterSupport = document.getElementById('btn-footer-support');
    const btnInstallPWA = document.getElementById('btn-install-pwa');
    const btnShowAuth = document.getElementById('btn-show-auth');
    const btnLogout = document.getElementById('btn-logout');
    const userDisplay = document.getElementById('user-display');
    const userNameDisplay = document.getElementById('user-name');
    const authRequired = document.querySelectorAll('.auth-required');

    // Source Tabs & Controls
    const sourceTabsWrap = document.getElementById('source-tabs');
    const fileInput = document.getElementById('file-input');
    const fileDropZone = document.getElementById('file-drop-zone');
    const trackQueueWrap = document.getElementById('track-queue-wrap');
    const streamUrlInput = document.getElementById('stream-url-input');
    const btnLoadStream = document.getElementById('btn-load-stream');
    const streamStatus = document.getElementById('stream-status');
    const micDeviceSelect = document.getElementById('mic-device-select');
    const micGainSlider = document.getElementById('mic-gain-slider');
    const micGainVal = document.getElementById('mic-gain-val');
    const micRawMode = document.getElementById('mic-raw-mode');
    const btnToggleMic = document.getElementById('btn-toggle-mic');
    const micStatus = document.getElementById('mic-status');
    const testSignalBtns = document.querySelectorAll('.test-signal-btn');
    const btnStopTest = document.getElementById('btn-stop-test');
    const testFreqSlider = document.getElementById('test-freq-slider');
    const testFreqVal = document.getElementById('test-freq-val');

    // Transport & Speed
    const fileNameEl = document.getElementById('file-name');
    const timeDisplay = document.getElementById('time-display');
    const seekSlider = document.getElementById('seek-slider');
    const btnPrev = document.getElementById('btn-prev');
    const btnStop = document.getElementById('btn-stop');
    const btnPlay = document.getElementById('btn-play');
    const btnNext = document.getElementById('btn-next');
    const btnLoop = document.getElementById('btn-loop');
    const speedSlider = document.getElementById('speed-slider');
    const speedVal = document.getElementById('speed-val');
    const preservePitchToggle = document.getElementById('preserve-pitch-toggle');

    // Master Gain & Meters
    const btnResetAllDSP = document.getElementById('btn-reset-all-dsp');
    const preampSlider = document.getElementById('preamp-slider');
    const preampVal = document.getElementById('preamp-val');
    const outputSlider = document.getElementById('output-slider');
    const outputVal = document.getElementById('output-val');
    const meterL = document.getElementById('meter-l');
    const meterR = document.getElementById('meter-r');
    const meterRmsL = document.getElementById('meter-rms-l');
    const meterRmsR = document.getElementById('meter-rms-r');
    const meterHoldL = document.getElementById('meter-hold-l');
    const meterHoldR = document.getElementById('meter-hold-r');
    const meterLDb = document.getElementById('meter-l-db');
    const meterRDb = document.getElementById('meter-r-db');
    const corrMarker = document.getElementById('corr-marker');
    const corrVal = document.getElementById('corr-val');
    const limiterGrFill = document.getElementById('limiter-gr-fill');
    const compGrFill = document.getElementById('comp-gr-fill');
    const headerSrPill = document.getElementById('header-sr-pill');
    const signalChainStrip = document.getElementById('signal-chain-strip');
    const btnOpenShortcuts = document.getElementById('btn-open-shortcuts');
    const shortcutsModal = document.getElementById('shortcuts-modal');
    const btnCloseShortcuts = document.getElementById('btn-close-shortcuts');
    const btnVizPre = document.getElementById('btn-viz-pre');
    const btnVizHold = document.getElementById('btn-viz-hold');
    const vizDbScale = document.getElementById('viz-db-scale');
    const vizExtraControls = document.getElementById('viz-extra-controls');
    const vizHintText = document.getElementById('viz-hint-text');
    const clipLedL = document.getElementById('clip-led-l');
    const clipLedR = document.getElementById('clip-led-r');
    const limiterToggle = document.getElementById('limiter-toggle');
    const limiterGrText = document.getElementById('limiter-gr-text');
    const limiterStatusPill = document.getElementById('limiter-status-pill');

    // Visualizer Tabs
    const vizModeTabs = document.getElementById('viz-mode-tabs');

    // DSP Rack Tabs, Console Modes & EQ Controls
    const dspRackTabs = document.getElementById('dsp-rack-tabs');
    const consoleModeTabs = document.getElementById('console-mode-tabs');
    const eqToolbar = document.getElementById('eq-toolbar');
    const btnEqViewMode = document.getElementById('btn-eq-view-mode');
    const btnAddBand = document.getElementById('btn-add-band');
    const btnAutoPreamp = document.getElementById('btn-auto-preamp');
    const eqPeakPill = document.getElementById('eq-peak-pill');
    const btnResetEQ = document.getElementById('btn-reset-eq');
    const postEqBanner = document.getElementById('posteq-banner');
    const postEqLabel = document.getElementById('posteq-label');
    const btnTogglePostEq = document.getElementById('btn-toggle-posteq');
    const btnClearPostEq = document.getElementById('btn-clear-posteq');
    const bandPills = document.getElementById('band-pills');
    const inspectorBandBadge = document.getElementById('inspector-band-badge');
    const bandTypeSelect = document.getElementById('band-type-select');
    const btnBandEnable = document.getElementById('btn-band-enable');
    const btnBandSolo = document.getElementById('btn-band-solo');
    const btnBandDelete = document.getElementById('btn-band-delete');
    const bandFreqSlider = document.getElementById('band-freq-slider');
    const bandFreqNum = document.getElementById('band-freq-num');
    const bandGainSlider = document.getElementById('band-gain-slider');
    const bandGainNum = document.getElementById('band-gain-num');
    const bandQSlider = document.getElementById('band-q-slider');
    const bandQNum = document.getElementById('band-q-num');
    const verticalFadersWrap = document.getElementById('vertical-faders-wrap');
    const eqSlidersWrap = document.getElementById('eq-sliders');

    // Dynamics Controls
    const compEnabled = document.getElementById('comp-enabled');
    const compGrText = document.getElementById('comp-gr-text');
    const compThreshold = document.getElementById('comp-threshold');
    const compThresholdVal = document.getElementById('comp-threshold-val');
    const compRatio = document.getElementById('comp-ratio');
    const compRatioVal = document.getElementById('comp-ratio-val');
    const compKnee = document.getElementById('comp-knee');
    const compKneeVal = document.getElementById('comp-knee-val');
    const compMakeup = document.getElementById('comp-makeup');
    const compMakeupVal = document.getElementById('comp-makeup-val');
    const compAttack = document.getElementById('comp-attack');
    const compAttackVal = document.getElementById('comp-attack-val');
    const compRelease = document.getElementById('comp-release');
    const compReleaseVal = document.getElementById('comp-release-val');

    // 3-Band Multiband Compressor (MBC)
    const mbcEnabled = document.getElementById('mbc-enabled');
    const mbcXoverLow = document.getElementById('mbc-xover-low');
    const mbcXoverLowVal = document.getElementById('mbc-xover-low-val');
    const mbcXoverHigh = document.getElementById('mbc-xover-high');
    const mbcXoverHighVal = document.getElementById('mbc-xover-high-val');
    const mbcBandDom = [0, 1, 2].map((i) => ({
        enabled: document.getElementById(`mbc-b${i}-enabled`),
        threshold: document.getElementById(`mbc-b${i}-threshold`),
        thresholdVal: document.getElementById(`mbc-b${i}-threshold-val`),
        ratio: document.getElementById(`mbc-b${i}-ratio`),
        ratioVal: document.getElementById(`mbc-b${i}-ratio-val`),
        makeup: document.getElementById(`mbc-b${i}-makeup`),
        makeupVal: document.getElementById(`mbc-b${i}-makeup-val`),
    }));

    // Stereo, Spatial, Bass Tuner & Calibration Controls
    const btnStereoMono = document.getElementById('btn-stereo-mono');
    const btnStereoSwap = document.getElementById('btn-stereo-swap');
    const stereoWidth = document.getElementById('stereo-width');
    const stereoWidthVal = document.getElementById('stereo-width-val');
    const stereoBalance = document.getElementById('stereo-balance');
    const stereoBalanceVal = document.getElementById('stereo-balance-val');
    const stereoCrossfeed = document.getElementById('stereo-crossfeed');
    const stereoCrossfeedVal = document.getElementById('stereo-crossfeed-val');
    const btnOpenAudiogram = document.getElementById('btn-open-audiogram');
    const audiogramStatusPill = document.getElementById('audiogram-status-pill');
    const enhancerBass = document.getElementById('enhancer-bass');
    const enhancerBassVal = document.getElementById('enhancer-bass-val');
    const enhancerBassCutoff = document.getElementById('enhancer-bass-cutoff');
    const enhancerBassCutoffVal = document.getElementById('enhancer-bass-cutoff-val');
    const subRumbleToggle = document.getElementById('sub-rumble-toggle');
    const subRumbleHz = document.getElementById('sub-rumble-hz');
    const subRumbleVal = document.getElementById('sub-rumble-val');
    const enhancerAir = document.getElementById('enhancer-air');
    const enhancerAirVal = document.getElementById('enhancer-air-val');
    const enhancerWarmth = document.getElementById('enhancer-warmth');
    const enhancerWarmthVal = document.getElementById('enhancer-warmth-val');
    const reverbEnabled = document.getElementById('reverb-enabled');
    const reverbSize = document.getElementById('reverb-size');
    const reverbMix = document.getElementById('reverb-mix');
    const reverbMixVal = document.getElementById('reverb-mix-val');

    // AI Chatbot Studio (BYOK)
    const aiSectionEl = document.getElementById('ai-chatbot-section');
    const aiProviderPill = document.getElementById('ai-provider-pill');
    const btnAiHistory = document.getElementById('btn-ai-history');
    const aiHistoryCount = document.getElementById('ai-history-count');
    const btnAiNewChat = document.getElementById('btn-ai-new-chat');
    const btnAiSettings = document.getElementById('btn-ai-settings');
    const aiConfigPanel = document.getElementById('ai-config-panel');
    const aiProviderSelect = document.getElementById('ai-provider-select');
    const aiModelSelect = document.getElementById('ai-model-select');
    const btnAiFetchModels = document.getElementById('btn-ai-fetch-models');
    const aiCustomUrlWrap = document.getElementById('ai-custom-url-wrap');
    const aiCustomUrl = document.getElementById('ai-custom-url');
    const aiCustomModel = document.getElementById('ai-custom-model');
    const aiApiKeyInput = document.getElementById('ai-api-key');
    const btnAiToggleKey = document.getElementById('btn-ai-toggle-key');
    const btnAiClearKey = document.getElementById('btn-ai-clear-key');
    const btnAiSaveConfig = document.getElementById('btn-ai-save-config');
    const aiHistoryPanel = document.getElementById('ai-history-panel');
    const aiMigrationNotice = document.getElementById('ai-migration-notice');
    const aiMigrationNoticeText = document.getElementById('ai-migration-notice-text');
    const btnAiDismissMigration = document.getElementById('btn-ai-dismiss-migration');
    const aiHistoryList = document.getElementById('ai-history-list');
    const btnAiClearHistory = document.getElementById('btn-ai-clear-history');
    const aiChatMessages = document.getElementById('ai-chat-messages');
    const aiStarterChips = document.getElementById('ai-starter-chips');
    const aiStatus = document.getElementById('ai-status');
    const aiChatForm = document.getElementById('ai-chat-form');
    const aiChatInput = document.getElementById('ai-chat-input');
    const btnAiUndoLast = document.getElementById('btn-ai-undo-last');
    const btnAiSend = document.getElementById('btn-ai-send');

    // Presets, AutoEQ, Local Save & Studio Backup
    const builtinPresetsWrap = document.getElementById('builtin-presets');
    const localPresetTitle = document.getElementById('local-preset-title');
    const btnSaveLocalPreset = document.getElementById('btn-save-local-preset');
    const localPresetsList = document.getElementById('local-presets-list');
    const presetTitle = document.getElementById('preset-title');
    const btnSavePreset = document.getElementById('btn-save-preset');
    const presetsList = document.getElementById('presets-list');
    const btnOpenAutoeq = document.getElementById('btn-open-autoeq');
    const btnOpenImport = document.getElementById('btn-open-import');
    const btnExportBackup = document.getElementById('btn-export-backup');
    const btnImportBackup = document.getElementById('btn-import-backup');
    const backupFileInput = document.getElementById('backup-file-input');
    const btnExportAPO = document.getElementById('btn-export-apo');
    const btnExportJSON = document.getElementById('btn-export-json');
    const importModal = document.getElementById('import-modal');
    const btnCloseImport = document.getElementById('btn-close-import');
    const importFileInput = document.getElementById('import-file-input');
    const importTextarea = document.getElementById('import-textarea');
    const importError = document.getElementById('import-error');
    const btnApplyImport = document.getElementById('btn-apply-import');

    // AutoEQ Finder, Audiogram Wizard & About Modals
    const autoeqModal = document.getElementById('autoeq-modal');
    const btnCloseAutoeq = document.getElementById('btn-close-autoeq');
    const autoeqSearchInput = document.getElementById('autoeq-search-input');
    const autoeqResultsList = document.getElementById('autoeq-results-list');
    const audiogramModal = document.getElementById('audiogram-modal');
    const btnCloseAudiogram = document.getElementById('btn-close-audiogram');
    const agEarL = document.getElementById('ag-ear-l');
    const agEarR = document.getElementById('ag-ear-r');
    const agToneStop = document.getElementById('ag-tone-stop');
    const agSlidersWrap = document.getElementById('ag-sliders-wrap');
    const btnAgReset = document.getElementById('btn-ag-reset');
    const btnAgApply = document.getElementById('btn-ag-apply');
    const aboutModal = document.getElementById('about-modal');
    const btnCloseAbout = document.getElementById('btn-close-about');
    const supportModal = document.getElementById('support-modal');
    const btnCloseSupport = document.getElementById('btn-close-support');
    const btnSupportReturn = document.getElementById('btn-support-return');
    const supportStatus = document.getElementById('support-status');
    const supportUpiConfigured = document.getElementById('support-upi-configured');
    const supportUpiPlaceholder = document.getElementById('support-upi-placeholder');
    const supportUpiQr = document.getElementById('support-upi-qr');
    const supportDisplayName = document.getElementById('support-display-name');
    const supportUpiId = document.getElementById('support-upi-id');
    const btnSupportCopyUpi = document.getElementById('btn-support-copy-upi');
    const btnSupportOpenUpi = document.getElementById('btn-support-open-upi');
    const supportBmcConfigured = document.getElementById('support-bmc-configured');
    const supportBmcPlaceholder = document.getElementById('support-bmc-placeholder');
    const supportBmcUrl = document.getElementById('support-bmc-url');
    const btnSupportCopyBmc = document.getElementById('btn-support-copy-bmc');
    const btnSupportBmc = document.getElementById('btn-support-bmc');

    // Auth Modal
    const authModal = document.getElementById('auth-modal');
    const authForm = document.getElementById('auth-form');
    const authTitle = document.getElementById('auth-title');
    const authUsername = document.getElementById('auth-username');
    const authPassword = document.getElementById('auth-password');
    const authSubmit = document.getElementById('auth-submit');
    const authToggleLink = document.getElementById('auth-toggle-link');
    const authError = document.getElementById('auth-error');

    // ─── Built-In Studio Presets ─────────────────────
    const BUILTIN_PROFILES = [
        {
            name: 'Reference Flat',
            config: createDefaultDSPConfig(),
        },
        {
            name: 'Harman Over-Ear',
            config: {
                version: 2, preamp: -5.5, limiterEnabled: true,
                bands: [
                    { freq: 35, gain: 5.5, Q: 0.7, type: 'lowshelf', enabled: true },
                    { freq: 105, gain: 4.0, Q: 0.71, type: 'lowshelf', enabled: true },
                    { freq: 210, gain: -2.0, Q: 0.9, type: 'peaking', enabled: true },
                    { freq: 1000, gain: 0.5, Q: 0.8, type: 'peaking', enabled: true },
                    { freq: 3100, gain: 3.5, Q: 1.1, type: 'peaking', enabled: true },
                    { freq: 6200, gain: -1.5, Q: 2.2, type: 'peaking', enabled: true },
                    { freq: 11500, gain: 2.5, Q: 0.8, type: 'highshelf', enabled: true },
                ],
                stereo: { width: 1.05, crossfeed: 0.15, balance: 0, mono: false, swapLR: false },
                enhancer: { warmth: 0.08, bassBoost: 0, trebleAir: 0, reverbEnabled: false, reverbMix: 0.15, reverbSize: 'studio' },
            },
        },
        {
            name: 'Deep Sub-Bass Club',
            config: {
                version: 2, preamp: -7.5, limiterEnabled: true,
                bands: [
                    { freq: 26, gain: -2.0, Q: 0.7, type: 'highpass', enabled: true },
                    { freq: 55, gain: 9.0, Q: 0.75, type: 'lowshelf', enabled: true },
                    { freq: 140, gain: 3.0, Q: 1.0, type: 'peaking', enabled: true },
                    { freq: 380, gain: -3.2, Q: 1.1, type: 'peaking', enabled: true },
                    { freq: 2400, gain: 2.8, Q: 1.0, type: 'peaking', enabled: true },
                    { freq: 12000, gain: 4.5, Q: 0.75, type: 'highshelf', enabled: true },
                ],
                compressor: { enabled: true, threshold: -16, knee: 10, ratio: 3.5, attack: 0.012, release: 0.18, makeup: 1.5 },
                enhancer: { warmth: 0.18, bassBoost: 4.0, trebleAir: 2.0, reverbEnabled: false, reverbMix: 0.15, reverbSize: 'studio' },
            },
        },
        {
            name: 'Vocal & Acoustic',
            config: {
                version: 2, preamp: -3.5, limiterEnabled: true,
                bands: [
                    { freq: 75, gain: 0, Q: 0.7, type: 'highpass', enabled: true },
                    { freq: 180, gain: -2.5, Q: 1.2, type: 'peaking', enabled: true },
                    { freq: 1400, gain: 2.5, Q: 1.0, type: 'peaking', enabled: true },
                    { freq: 3400, gain: 4.5, Q: 1.3, type: 'peaking', enabled: true },
                    { freq: 6500, gain: -2.5, Q: 3.5, type: 'peaking', enabled: true },
                    { freq: 11000, gain: 3.0, Q: 0.75, type: 'highshelf', enabled: true },
                ],
                enhancer: { warmth: 0.12, bassBoost: 0, trebleAir: 2.0, reverbEnabled: false, reverbMix: 0.1, reverbSize: 'booth' },
            },
        },
        {
            name: 'Late-Night Fletcher',
            config: {
                version: 2, preamp: -6.0, limiterEnabled: true,
                bands: [
                    { freq: 65, gain: 7.5, Q: 0.7, type: 'lowshelf', enabled: true },
                    { freq: 800, gain: -1.5, Q: 0.8, type: 'peaking', enabled: true },
                    { freq: 4000, gain: 2.0, Q: 1.0, type: 'peaking', enabled: true },
                    { freq: 10000, gain: 5.5, Q: 0.7, type: 'highshelf', enabled: true },
                ],
                compressor: { enabled: true, threshold: -24, knee: 18, ratio: 4.0, attack: 0.008, release: 0.3, makeup: 3.0 },
                stereo: { width: 1.0, crossfeed: 0.32, balance: 0, mono: false, swapLR: false },
            },
        },
        {
            name: 'Wide Stage IEM',
            config: {
                version: 2, preamp: -3.5, limiterEnabled: true,
                bands: [
                    { freq: 45, gain: 3.5, Q: 0.75, type: 'lowshelf', enabled: true },
                    { freq: 320, gain: -1.8, Q: 1.2, type: 'peaking', enabled: true },
                    { freq: 2800, gain: 2.2, Q: 1.2, type: 'peaking', enabled: true },
                    { freq: 13000, gain: 4.5, Q: 0.8, type: 'highshelf', enabled: true },
                ],
                stereo: { width: 1.4, crossfeed: 0.25, balance: 0, mono: false, swapLR: false },
                enhancer: { warmth: 0.06, bassBoost: 1.5, trebleAir: 3.0, reverbEnabled: true, reverbMix: 0.12, reverbSize: 'studio' },
            },
        },
    ];

    // ─── State ───────────────────────────────────────
    const audioEngine = new AudioEngine(audioEl);
    const visualizer = new Visualizer(canvasEl, audioEngine, {
        onBandSelect: (bandId) => {
            selectedBandId = bandId;
            syncEQEditorUI();
        },
        onBandChange: () => {
            audioEngine.maybePushUndoCheckpoint();
            syncEQEditorUI();
        },
        onBandCreate: ({ freq, gain }) => {
            ensureAudioReady();
            audioEngine.recordUndoImmediate();
            const created = audioEngine.addBand({ freq, gain, Q: 1.4, type: 'peaking' });
            if (created) {
                selectedBandId = created.id;
                syncEQEditorUI();
            } else {
                showAIStatus(`Maximum of ${MAX_BANDS} EQ bands reached`, 'error');
            }
        },
    });

    let selectedBandId = audioEngine.bands[0]?.id || null;
    let isVerticalView = false;
    let isPlaying = false;
    let isLooping = false;
    let isMicActive = false;
    let isSeeking = false;
    let currentUser = null;
    let isLoginMode = true;
    let deferredInstallPrompt = null;
    let themeMode = (() => {
        try {
            const saved = localStorage.getItem(THEME_STORAGE_KEY);
            return THEME_ORDER.includes(saved) ? saved : 'cyanSlate';
        } catch {
            return 'cyanSlate';
        }
    })();

    // Ear Calibration Wizard state (L/R 7 frequencies)
    const calibFreqs = typeof CALIBRATION_FREQS_HZ !== 'undefined'
        ? CALIBRATION_FREQS_HZ
        : [125, 250, 500, 1000, 2000, 4000, 8000];
    let calibEar = 'L';
    let calibLeftDb = calibFreqs.map(() => 0);
    let calibRightDb = calibFreqs.map(() => 0);
    let activeCalibFreq = 0;

    function applyTheme(nextTheme) {
        const safe = THEME_ORDER.includes(nextTheme) ? nextTheme : 'cyanSlate';
        themeMode = safe;
        document.documentElement.setAttribute('data-theme', safe);
        document.documentElement.classList.toggle('dark', safe !== 'daylightStudio');
        const metaTheme = document.querySelector('meta[name="theme-color"]');
        if (metaTheme) {
            metaTheme.setAttribute('content', safe === 'daylightStudio' ? '#f1f5f9' : safe === 'amoledDark' ? '#000000' : '#0b0f17');
        }
        themeLabel.textContent = THEME_LABELS[safe] || 'Cyan-Slate';
        visualizer.setTheme(safe);
        try { localStorage.setItem(THEME_STORAGE_KEY, safe); } catch { }
    }

    function updateUndoButtons() {
        const canU = audioEngine.canUndo;
        const canR = audioEngine.canRedo;
        btnUndo.disabled = !canU;
        btnRedo.disabled = !canR;
        if (btnAiUndoLast) btnAiUndoLast.disabled = !canU;
    }

    // Playlist queue: { name, url, isObjectUrl }
    const trackQueue = [];
    let currentTrackIndex = -1;

    // A / B Snapshots
    let activeSlot = 'A';
    const snapshots = {
        A: audioEngine.exportPresetData(),
        B: audioEngine.exportPresetData(),
    };

    // ─── Helpers ─────────────────────────────────────

    function ensureAudioReady() {
        if (!audioEngine.isInitialized) {
            audioEngine.init();
            footerStatus.textContent = `Active (${Math.round(audioEngine.getSampleRate() / 1000)} kHz / 32-bit Float)`;
        }
        return audioEngine.resume();
    }

    function freqToSlider(freq) {
        const f = Math.min(MAX_FREQ, Math.max(MIN_FREQ, freq));
        return Math.round((Math.log10(f / 20) / Math.log10(1000)) * 1000);
    }

    function sliderToFreq(val) {
        const t = Math.min(1, Math.max(0, Number(val) / 1000));
        return Math.round(20 * Math.pow(1000, t));
    }

    function qToSlider(q) {
        const clamped = Math.min(MAX_Q, Math.max(MIN_Q, q));
        return Math.round((Math.log10(clamped / 0.1) / Math.log10(180)) * 1000);
    }

    function sliderToQ(val) {
        const t = Math.min(1, Math.max(0, Number(val) / 1000));
        return Math.round(0.1 * Math.pow(180, t) * 100) / 100;
    }

    function formatTime(sec) {
        if (!Number.isFinite(sec) || sec < 0) return '00:00';
        const m = Math.floor(sec / 60);
        const s = Math.floor(sec % 60);
        return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`;
    }

    function escapeHtml(text) {
        const div = document.createElement('div');
        div.textContent = String(text);
        return div.innerHTML;
    }

    function setPlayButtonState(playing) {
        isPlaying = playing;
        visualizer.setPlaying(playing || isMicActive || audioEngine.testMode !== 'off');
        if (playing) {
            btnPlay.querySelector('.play-icon').classList.add('hidden');
            btnPlay.querySelector('.pause-icon').classList.remove('hidden');
        } else {
            btnPlay.querySelector('.play-icon').classList.remove('hidden');
            btnPlay.querySelector('.pause-icon').classList.add('hidden');
        }
        if ('mediaSession' in navigator) {
            navigator.mediaSession.playbackState = playing ? 'playing' : 'paused';
        }
    }

    // ─── Source Tabs ─────────────────────────────────
    sourceTabsWrap.addEventListener('click', (e) => {
        const btn = e.target.closest('[data-source-tab]');
        if (!btn) return;
        const tab = btn.dataset.sourceTab;
        sourceTabsWrap.querySelectorAll('[data-source-tab]').forEach((b) => b.classList.toggle('active', b === btn));
        ['file', 'stream', 'mic', 'test'].forEach((name) => {
            document.getElementById(`source-pane-${name}`).classList.toggle('hidden', name !== tab);
        });
        if (tab === 'mic') refreshAudioInputDevices();
    });

    // ─── File Queue & Playback ───────────────────────
    fileDropZone.addEventListener('click', () => fileInput.click());
    fileDropZone.addEventListener('dragover', (e) => {
        e.preventDefault();
        fileDropZone.classList.add('drag-over');
    });
    fileDropZone.addEventListener('dragleave', () => fileDropZone.classList.remove('drag-over'));
    fileDropZone.addEventListener('drop', (e) => {
        e.preventDefault();
        fileDropZone.classList.remove('drag-over');
        if (e.dataTransfer.files?.length) addFilesToQueue(e.dataTransfer.files);
    });
    fileInput.addEventListener('change', (e) => {
        if (e.target.files?.length) addFilesToQueue(e.target.files);
        fileInput.value = '';
    });

    function addFilesToQueue(fileList) {
        const startEmpty = trackQueue.length === 0;
        for (const file of fileList) {
            if (!file.type.startsWith('audio/') && !/\.(mp3|wav|flac|ogg|m4a|aac|opus)$/i.test(file.name)) {
                continue;
            }
            trackQueue.push({
                name: file.name,
                url: URL.createObjectURL(file),
                isObjectUrl: true,
            });
        }
        renderQueue();
        if (startEmpty && trackQueue.length > 0) {
            loadTrackAtIndex(0, false);
        }
    }

    function renderQueue() {
        if (trackQueue.length === 0) {
            trackQueueWrap.classList.add('hidden');
            trackQueueWrap.innerHTML = '';
            return;
        }
        trackQueueWrap.classList.remove('hidden');
        trackQueueWrap.innerHTML = trackQueue.map((t, idx) => `
            <div class="queue-item ${idx === currentTrackIndex ? 'active' : ''}" data-track-idx="${idx}">
                <span class="truncate">${idx + 1}. ${escapeHtml(t.name)}</span>
                <button class="text-zinc-500 hover:text-red-400 text-xs px-1.5" data-remove-idx="${idx}" title="Remove">&times;</button>
            </div>
        `).join('');

        trackQueueWrap.querySelectorAll('[data-track-idx]').forEach((el) => {
            el.addEventListener('click', (e) => {
                const removeBtn = e.target.closest('[data-remove-idx]');
                if (removeBtn) {
                    const rIdx = parseInt(removeBtn.dataset.removeIdx, 10);
                    const [removed] = trackQueue.splice(rIdx, 1);
                    if (removed?.isObjectUrl) URL.revokeObjectURL(removed.url);
                    if (currentTrackIndex === rIdx) {
                        currentTrackIndex = Math.min(currentTrackIndex, trackQueue.length - 1);
                        if (currentTrackIndex >= 0) loadTrackAtIndex(currentTrackIndex, isPlaying);
                    } else if (currentTrackIndex > rIdx) {
                        currentTrackIndex--;
                    }
                    renderQueue();
                    return;
                }
                const idx = parseInt(el.dataset.trackIdx, 10);
                loadTrackAtIndex(idx, true);
            });
        });
    }

    async function loadTrackAtIndex(idx, autoplay = true) {
        if (idx < 0 || idx >= trackQueue.length) return;
        currentTrackIndex = idx;
        const track = trackQueue[idx];
        audioEl.src = track.url;
        audioEl.playbackRate = parseFloat(speedSlider.value);
        applyPreservePitch();
        fileNameEl.textContent = track.name;
        seekSlider.disabled = false;
        renderQueue();
        updateMediaSession(track.name);

        if (autoplay) {
            await ensureAudioReady();
            await audioEl.play();
            setPlayButtonState(true);
        } else {
            setPlayButtonState(false);
        }
    }

    // ─── Stream URL Loader ───────────────────────────
    btnLoadStream.addEventListener('click', async () => {
        const url = streamUrlInput.value.trim();
        if (!url) return;
        try {
            const parsed = new URL(url);
            if (!['http:', 'https:'].includes(parsed.protocol)) {
                throw new Error('Only HTTP/HTTPS stream URLs are supported');
            }
            streamStatus.textContent = 'Loading stream...';
            audioEl.src = parsed.href;
            audioEl.playbackRate = parseFloat(speedSlider.value);
            applyPreservePitch();
            fileNameEl.textContent = parsed.hostname + parsed.pathname;
            seekSlider.disabled = false;
            updateMediaSession(fileNameEl.textContent);
            await ensureAudioReady();
            await audioEl.play();
            setPlayButtonState(true);
            streamStatus.textContent = 'Stream connected through 32-bit DSP pipeline.';
        } catch (err) {
            streamStatus.textContent = err.message || 'Unable to load stream (check CORS headers).';
        }
    });

    // ─── Live Mic / Line-In ──────────────────────────
    async function refreshAudioInputDevices() {
        if (!navigator.mediaDevices?.enumerateDevices) return;
        try {
            const devices = await navigator.mediaDevices.enumerateDevices();
            const inputs = devices.filter((d) => d.kind === 'audioinput');
            const current = micDeviceSelect.value;
            micDeviceSelect.innerHTML = '<option value="">Default Audio Input</option>';
            inputs.forEach((d, idx) => {
                const opt = document.createElement('option');
                opt.value = d.deviceId;
                opt.textContent = d.label || `Audio Input ${idx + 1}`;
                micDeviceSelect.appendChild(opt);
            });
            if (current) micDeviceSelect.value = current;
        } catch { }
    }

    btnToggleMic.addEventListener('click', async () => {
        if (isMicActive) {
            audioEngine.stopLiveInput();
            isMicActive = false;
            btnToggleMic.textContent = 'Start Live Input';
            micStatus.textContent = 'Live input stopped.';
            visualizer.setPlaying(isPlaying || audioEngine.testMode !== 'off');
            return;
        }
        try {
            await ensureAudioReady();
            await audioEngine.startLiveInput(micDeviceSelect.value, micRawMode.checked);
            audioEngine.setMicInputGain(parseFloat(micGainSlider.value) / 100);
            isMicActive = true;
            btnToggleMic.textContent = 'Stop Live Input';
            micStatus.textContent = micRawMode.checked
                ? 'Live Raw Input Active (OS AGC/NR/Echo disabled).'
                : 'Live Input Active (Standard OS voice mode).';
            visualizer.setPlaying(true);
            refreshAudioInputDevices();
        } catch (err) {
            micStatus.textContent = err.message || 'Microphone access denied.';
        }
    });

    micGainSlider.addEventListener('input', () => {
        const pct = parseInt(micGainSlider.value, 10);
        micGainVal.textContent = `${pct}%`;
        audioEngine.setMicInputGain(pct / 100);
    });

    // ─── Test Signal Generator ───────────────────────
    testFreqSlider.value = freqToSlider(1000);
    testSignalBtns.forEach((btn) => {
        btn.addEventListener('click', async () => {
            const mode = btn.dataset.test;
            await ensureAudioReady();
            await audioEngine.startTestSignal(mode, sliderToFreq(testFreqSlider.value));
            testSignalBtns.forEach((b) => b.classList.toggle('active', b === btn));
            visualizer.setPlaying(true);
            fileNameEl.textContent = `Test Generator: ${mode.toUpperCase()}`;
        });
    });

    btnStopTest.addEventListener('click', () => {
        audioEngine.stopTestSignal();
        testSignalBtns.forEach((b) => b.classList.remove('active'));
        visualizer.setPlaying(isPlaying || isMicActive);
        if (currentTrackIndex >= 0 && trackQueue[currentTrackIndex]) {
            fileNameEl.textContent = trackQueue[currentTrackIndex].name;
        }
    });

    testFreqSlider.addEventListener('input', () => {
        const hz = sliderToFreq(testFreqSlider.value);
        testFreqVal.textContent = `${hz} Hz`;
        audioEngine.setTestFrequency(hz);
    });

    // ─── Transport Controls & MediaSession ───────────
    btnPlay.addEventListener('click', async () => {
        if (!audioEl.src) {
            if (trackQueue.length > 0) {
                await loadTrackAtIndex(Math.max(0, currentTrackIndex), true);
            }
            return;
        }
        await ensureAudioReady();
        if (isPlaying) {
            audioEl.pause();
            setPlayButtonState(false);
        } else {
            await audioEl.play();
            setPlayButtonState(true);
        }
    });

    btnStop.addEventListener('click', () => {
        audioEl.pause();
        audioEl.currentTime = 0;
        setPlayButtonState(false);
    });

    btnPrev.addEventListener('click', () => {
        if (trackQueue.length === 0) return;
        const prev = (currentTrackIndex - 1 + trackQueue.length) % trackQueue.length;
        loadTrackAtIndex(prev, true);
    });

    btnNext.addEventListener('click', () => {
        if (trackQueue.length === 0) return;
        const next = (currentTrackIndex + 1) % trackQueue.length;
        loadTrackAtIndex(next, true);
    });

    btnLoop.addEventListener('click', () => {
        isLooping = !isLooping;
        audioEl.loop = isLooping;
        btnLoop.classList.toggle('active', isLooping);
    });

    function applyPreservePitch() {
        const preserve = preservePitchToggle.checked;
        if ('preservesPitch' in audioEl) audioEl.preservesPitch = preserve;
        else if ('webkitPreservesPitch' in audioEl) audioEl.webkitPreservesPitch = preserve;
    }

    speedSlider.addEventListener('input', () => {
        const rate = parseFloat(speedSlider.value);
        speedVal.textContent = `${rate.toFixed(2)}x`;
        audioEl.playbackRate = rate;
        applyPreservePitch();
    });

    preservePitchToggle.addEventListener('change', applyPreservePitch);

    seekSlider.addEventListener('input', () => {
        isSeeking = true;
        if (Number.isFinite(audioEl.duration)) {
            const previewTime = (parseFloat(seekSlider.value) / 1000) * audioEl.duration;
            timeDisplay.textContent = `${formatTime(previewTime)} / ${formatTime(audioEl.duration)}`;
        }
    });

    seekSlider.addEventListener('change', () => {
        if (Number.isFinite(audioEl.duration)) {
            audioEl.currentTime = (parseFloat(seekSlider.value) / 1000) * audioEl.duration;
        }
        isSeeking = false;
    });

    audioEl.addEventListener('timeupdate', () => {
        if (isSeeking || !Number.isFinite(audioEl.duration) || audioEl.duration <= 0) return;
        seekSlider.value = Math.round((audioEl.currentTime / audioEl.duration) * 1000);
        timeDisplay.textContent = `${formatTime(audioEl.currentTime)} / ${formatTime(audioEl.duration)}`;
    });

    audioEl.addEventListener('ended', () => {
        if (!isLooping && currentTrackIndex + 1 < trackQueue.length) {
            loadTrackAtIndex(currentTrackIndex + 1, true);
        } else {
            setPlayButtonState(false);
        }
    });

    audioEl.addEventListener('error', () => {
        if (audioEl.src) {
            setPlayButtonState(false);
            streamStatus.textContent = 'Playback error — unsupported format or remote stream blocked CORS.';
        }
    });

    function updateMediaSession(title) {
        if (!('mediaSession' in navigator)) return;
        navigator.mediaSession.metadata = new MediaMetadata({
            title: title || 'SoundForge Audio',
            artist: 'SoundForge AI — 32-Bit DSP',
            album: 'Independent EQ Studio',
        });
        navigator.mediaSession.setActionHandler('play', async () => {
            await ensureAudioReady();
            await audioEl.play();
            setPlayButtonState(true);
        });
        navigator.mediaSession.setActionHandler('pause', () => {
            audioEl.pause();
            setPlayButtonState(false);
        });
        navigator.mediaSession.setActionHandler('stop', () => {
            audioEl.pause();
            audioEl.currentTime = 0;
            setPlayButtonState(false);
        });
        navigator.mediaSession.setActionHandler('previoustrack', () => btnPrev.click());
        navigator.mediaSession.setActionHandler('nexttrack', () => btnNext.click());
        navigator.mediaSession.setActionHandler('seekto', (details) => {
            if (details.seekTime !== undefined && Number.isFinite(audioEl.duration)) {
                audioEl.currentTime = details.seekTime;
            }
        });
    }

    // ─── Theme, Undo/Redo, Bypass, A/B & About ───────
    btnThemeCycle.addEventListener('click', () => {
        const nextIdx = (THEME_ORDER.indexOf(themeMode) + 1) % THEME_ORDER.length;
        applyTheme(THEME_ORDER[nextIdx]);
    });

    function triggerUndo() {
        if (!audioEngine.canUndo) return;
        audioEngine.undo();
        selectedBandId = audioEngine.bands[0]?.id || null;
        syncAllUI();
        showAIStatus('Reverted last DSP adjustment', 'success');
    }

    function triggerRedo() {
        if (!audioEngine.canRedo) return;
        audioEngine.redo();
        selectedBandId = audioEngine.bands[0]?.id || null;
        syncAllUI();
        showAIStatus('Restored DSP adjustment', 'success');
    }

    btnUndo.addEventListener('click', triggerUndo);
    btnRedo.addEventListener('click', triggerRedo);
    btnAiUndoLast.addEventListener('click', triggerUndo);

    btnJumpAi.addEventListener('click', () => {
        aiSectionEl.scrollIntoView({ behavior: 'smooth', block: 'center' });
        setTimeout(() => aiChatInput.focus(), 250);
    });

    [btnOpenAbout, btnFooterAbout].forEach((btn) => {
        btn.addEventListener('click', () => aboutModal.classList.remove('hidden'));
    });
    btnCloseAbout.addEventListener('click', () => aboutModal.classList.add('hidden'));
    aboutModal.addEventListener('click', (e) => {
        if (e.target === aboutModal) aboutModal.classList.add('hidden');
    });

    // ─── Support the Developer Modal (Zero Backend, Optional) ────
    function showSupportStatus(msg, type = 'loading') {
        if (!supportStatus) return;
        supportStatus.textContent = msg;
        supportStatus.className = `ai-status ai-status-${type}`;
        supportStatus.classList.remove('hidden');
    }

    function renderSupportModal() {
        if (!supportModal || typeof window.getSupportConfigState !== 'function') return;
        const state = window.getSupportConfigState();

        if (state.upiConfigured && state.upiUri) {
            supportUpiConfigured?.classList.remove('hidden');
            supportUpiPlaceholder?.classList.add('hidden');
            if (supportDisplayName) supportDisplayName.textContent = state.displayName;
            if (supportUpiId) supportUpiId.textContent = state.upiId;
            if (btnSupportOpenUpi) btnSupportOpenUpi.href = state.upiUri;
            if (supportUpiQr && window.SoundForgeQr?.renderQrSvg) {
                try {
                    supportUpiQr.innerHTML = window.SoundForgeQr.renderQrSvg(state.upiUri, {
                        size: 184,
                        quietZone: 4,
                    });
                } catch {
                    supportUpiQr.textContent = 'Could not generate QR code locally.';
                }
            }
        } else {
            supportUpiConfigured?.classList.add('hidden');
            supportUpiPlaceholder?.classList.remove('hidden');
            if (supportUpiQr) supportUpiQr.innerHTML = '';
            if (btnSupportOpenUpi) btnSupportOpenUpi.setAttribute('href', '#');
        }

        if (state.bmcConfigured && state.bmcUrl) {
            supportBmcConfigured?.classList.remove('hidden');
            supportBmcPlaceholder?.classList.add('hidden');
            if (supportBmcUrl) supportBmcUrl.textContent = state.bmcUrl;
            if (btnSupportBmc) btnSupportBmc.href = state.bmcUrl;
        } else {
            supportBmcConfigured?.classList.add('hidden');
            supportBmcPlaceholder?.classList.remove('hidden');
            if (btnSupportBmc) btnSupportBmc.setAttribute('href', '#');
        }
    }

    function openSupportModal() {
        if (!supportModal) return;
        if (supportStatus) supportStatus.classList.add('hidden');
        renderSupportModal();
        supportModal.classList.remove('hidden');
    }

    function closeSupportModal() {
        supportModal?.classList.add('hidden');
    }

    async function copySupportText(text, label) {
        if (!text) return;
        try {
            if (navigator.clipboard?.writeText) {
                await navigator.clipboard.writeText(text);
            } else {
                const tmp = document.createElement('textarea');
                tmp.value = text;
                tmp.setAttribute('readonly', '');
                tmp.style.position = 'fixed';
                tmp.style.opacity = '0';
                document.body.appendChild(tmp);
                tmp.select();
                document.execCommand('copy');
                document.body.removeChild(tmp);
            }
            showSupportStatus(`${label} copied to clipboard.`, 'success');
        } catch {
            showSupportStatus(`Could not copy automatically. Please copy the ${label} manually.`, 'error');
        }
    }

    [btnOpenSupport, btnFooterSupport].forEach((btn) => {
        btn?.addEventListener('click', openSupportModal);
    });
    [btnCloseSupport, btnSupportReturn].forEach((btn) => {
        btn?.addEventListener('click', closeSupportModal);
    });
    supportModal?.addEventListener('click', (e) => {
        if (e.target === supportModal) closeSupportModal();
    });
    document.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && supportModal && !supportModal.classList.contains('hidden')) {
            closeSupportModal();
        }
    });
    btnSupportCopyUpi?.addEventListener('click', () => {
        const state = window.getSupportConfigState?.();
        if (state?.upiConfigured) copySupportText(state.upiId, 'UPI ID');
    });
    btnSupportCopyBmc?.addEventListener('click', () => {
        const state = window.getSupportConfigState?.();
        if (state?.bmcConfigured) copySupportText(state.bmcUrl, 'Buy Me a Coffee link');
    });
    btnSupportOpenUpi?.addEventListener('click', (e) => {
        const state = window.getSupportConfigState?.();
        if (!state?.upiConfigured || !state.upiUri) {
            e.preventDefault();
            showSupportStatus('UPI payment details need configuration in frontend/assets/js/supportConfig.js.', 'error');
            return;
        }
        showSupportStatus(
            'Requested your device to open a UPI app. Payment completion cannot be verified here — on desktop browsers, scan the QR code with your phone if no app opens.',
            'loading',
        );
    });
    btnSupportBmc?.addEventListener('click', (e) => {
        const state = window.getSupportConfigState?.();
        if (!state?.bmcConfigured || !state.bmcUrl) {
            e.preventDefault();
            showSupportStatus('Buy Me a Coffee URL needs configuration in frontend/assets/js/supportConfig.js.', 'error');
            return;
        }
        showSupportStatus(
            'Opening Buy Me a Coffee in a new browser tab. Payments are handled externally on their secure website — SoundForge EQ does not verify payments.',
            'loading',
        );
    });

    function updateBypassUI() {
        const b = audioEngine.config.bypassed;
        btnMasterBypass.classList.toggle('bypass-on', b);
        bypassDot.className = `w-2 h-2 rounded-full ${b ? 'bg-amber-400' : 'bg-emerald-400'}`;
        bypassLabel.textContent = b ? 'BYPASSED (Dry)' : 'DSP Active';
    }

    btnMasterBypass.addEventListener('click', () => {
        ensureAudioReady();
        audioEngine.setBypass(!audioEngine.config.bypassed);
        updateBypassUI();
    });

    function selectSlot(slot) {
        snapshots[activeSlot] = audioEngine.exportPresetData();
        activeSlot = slot;
        audioEngine.applyPreset(snapshots[slot]);
        btnSlotA.classList.toggle('bg-indigo-500/25', slot === 'A');
        btnSlotA.classList.toggle('text-white', slot === 'A');
        btnSlotA.classList.toggle('text-zinc-400', slot !== 'A');
        btnSlotB.classList.toggle('bg-indigo-500/25', slot === 'B');
        btnSlotB.classList.toggle('text-white', slot === 'B');
        btnSlotB.classList.toggle('text-zinc-400', slot !== 'B');
        syncAllUI();
    }

    btnSlotA.addEventListener('click', () => {
        if (activeSlot !== 'A') selectSlot('A');
    });
    btnSlotB.addEventListener('click', () => {
        if (activeSlot !== 'B') selectSlot('B');
    });
    btnSlotA.addEventListener('dblclick', () => {
        snapshots.A = audioEngine.exportPresetData();
        showAIStatus('Stored current DSP into Snapshot A', 'success');
    });
    btnSlotB.addEventListener('dblclick', () => {
        snapshots.B = audioEngine.exportPresetData();
        showAIStatus('Stored current DSP into Snapshot B', 'success');
    });

    preampSlider.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const db = parseFloat(preampSlider.value);
        audioEngine.setPreamp(db);
        preampVal.textContent = `${db > 0 ? '+' : ''}${db.toFixed(1)} dB`;
        updatePeakPill();
        updateUndoButtons();
    });

    outputSlider.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const pct = parseInt(outputSlider.value, 10);
        const lin = pct / 100;
        audioEngine.setOutputGain(lin);
        const db = lin > 0.001 ? 20 * Math.log10(lin) : -120;
        outputVal.textContent = `${pct}% (${db <= -60 ? '-∞' : (db >= 0 ? '+' : '') + db.toFixed(1)} dB)`;
        updateUndoButtons();
    });

    limiterToggle.addEventListener('change', () => {
        audioEngine.recordUndoImmediate();
        const on = limiterToggle.checked;
        audioEngine.setLimiterEnabled(on);
        limiterStatusPill.textContent = on ? 'PROTECTED' : 'RAW UN-LIMITED';
        limiterStatusPill.className = on
            ? 'text-[11px] font-mono-num px-2 py-0.5 rounded bg-emerald-500/15 text-emerald-300 border border-emerald-500/30'
            : 'text-[11px] font-mono-num px-2 py-0.5 rounded bg-amber-500/15 text-amber-300 border border-amber-500/30';
        updateUndoButtons();
    });

    clipLedL.addEventListener('click', () => audioEngine.resetClipHold());
    clipLedR.addEventListener('click', () => audioEngine.resetClipHold());

    btnResetAllDSP.addEventListener('click', () => {
        audioEngine.recordUndoImmediate();
        audioEngine.resetAllDSP();
        selectedBandId = audioEngine.bands[0]?.id || null;
        syncAllUI();
        showAIStatus('All EQ & DSP stages reset to neutral', 'success');
    });

    // ─── Console Mode & Parametric Toolbar ───────────
    consoleModeTabs.addEventListener('click', (e) => {
        const btn = e.target.closest('[data-console-mode]');
        if (!btn) return;
        const mode = btn.dataset.consoleMode;
        audioEngine.setConsoleMode(mode);
        selectedBandId = audioEngine.bands[0]?.id || null;
        syncAllUI();
    });

    btnAutoPreamp.addEventListener('click', () => {
        const p = audioEngine.autoCompensatePreamp();
        syncAllUI();
        showAIStatus(`Preamp auto-compensated to ${p.toFixed(1)} dB`, 'success');
    });

    btnTogglePostEq.addEventListener('click', () => {
        audioEngine.setPostEqEnabled(!audioEngine.config.postEqEnabled);
        syncAllUI();
    });

    btnClearPostEq.addEventListener('click', () => {
        audioEngine.clearPostEqLayer();
        syncAllUI();
        showAIStatus('Cleared Dual-Stage PostEQ headphone layer', 'success');
    });

    function updatePeakPill() {
        const net = audioEngine.computeEstimatedPeakDb();
        eqPeakPill.textContent = `Peak ${net >= 0 ? '+' : ''}${net.toFixed(1)} dB`;
        eqPeakPill.className = net > 1.2
            ? 'text-[11px] font-mono-num px-2 py-1 rounded-lg bg-amber-500/15 text-amber-300 border border-amber-500/35'
            : 'text-[11px] font-mono-num px-2 py-1 rounded-lg bg-cyan-500/10 text-cyan-300 border border-cyan-500/25';
    }

    // ─── Visualizer Mode Tabs & Mastering Controls ───
    const VIZ_HINTS = {
        curve: 'Drag nodes for Freq/Gain • Scroll wheel for Q • Double-click canvas to add band',
        bars: 'Logarithmic 72-band FFT spectrum with falling peak-hold & composite curve overlay',
        scope: 'Real-time post-DSP time-domain waveform (amplitude vs. window milliseconds)',
        vector: '45° rotated M/S Lissajous goniometer — vertical = Mono/Mid, horizontal = Side width',
    };

    function syncVizToolbar(mode) {
        if (vizExtraControls) {
            vizExtraControls.classList.toggle('hidden', mode === 'scope' || mode === 'vector');
        }
        if (btnVizPre) btnVizPre.classList.toggle('hidden', mode !== 'curve');
        const vizLegend = document.querySelector('.viz-legend');
        if (vizLegend) vizLegend.classList.toggle('hidden', mode === 'scope' || mode === 'vector');
        if (vizHintText) vizHintText.textContent = VIZ_HINTS[mode] || VIZ_HINTS.curve;
    }

    vizModeTabs.addEventListener('click', (e) => {
        const btn = e.target.closest('[data-viz-mode]');
        if (!btn) return;
        const mode = btn.dataset.vizMode;
        vizModeTabs.querySelectorAll('[data-viz-mode]').forEach((b) => b.classList.toggle('active', b === btn));
        visualizer.setMode(mode);
        syncVizToolbar(mode);
    });
    syncVizToolbar(visualizer.mode);

    if (btnVizPre) {
        btnVizPre.addEventListener('click', () => {
            const next = !visualizer.showPreSpectrum;
            visualizer.setShowPreSpectrum(next);
            btnVizPre.classList.toggle('active', next);
        });
    }
    if (btnVizHold) {
        btnVizHold.addEventListener('click', () => {
            const next = !visualizer.showPeakHold;
            visualizer.setShowPeakHold(next);
            btnVizHold.classList.toggle('active', next);
        });
    }
    if (vizDbScale) {
        vizDbScale.addEventListener('change', () => {
            visualizer.setDbRange(Number(vizDbScale.value));
        });
    }

    function activateDspTab(tab) {
        dspRackTabs.querySelectorAll('[data-dsp-tab]').forEach((b) => b.classList.toggle('active', b.dataset.dspTab === tab));
        ['eq', 'dynamics', 'spatial'].forEach((name) => {
            document.getElementById(`dsp-pane-${name}`).classList.toggle('hidden', name !== tab);
        });
        eqToolbar.classList.toggle('hidden', tab !== 'eq');
    }

    if (signalChainStrip) {
        signalChainStrip.addEventListener('click', (e) => {
            const node = e.target.closest('.chain-node');
            if (!node) return;
            if (node.dataset.jumpTab) {
                activateDspTab(node.dataset.jumpTab);
                document.getElementById(`dsp-pane-${node.dataset.jumpTab}`)?.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
            } else if (node.dataset.jumpTarget) {
                const target = document.getElementById(node.dataset.jumpTarget);
                target?.scrollIntoView({ behavior: 'smooth', block: 'center' });
                if (target && typeof target.focus === 'function') target.focus();
            }
        });
    }

    if (btnOpenShortcuts && shortcutsModal) {
        btnOpenShortcuts.addEventListener('click', () => shortcutsModal.classList.remove('hidden'));
    }
    if (btnCloseShortcuts && shortcutsModal) {
        btnCloseShortcuts.addEventListener('click', () => shortcutsModal.classList.add('hidden'));
    }
    shortcutsModal?.addEventListener('click', (e) => {
        if (e.target === shortcutsModal) shortcutsModal.classList.add('hidden');
    });

    function updateSignalChainUI() {
        if (!signalChainStrip) return;
        const cfg = audioEngine.config;
        const enh = cfg.enhancer || {};
        const st = cfg.stereo || {};
        const hasEqMove = audioEngine.bands.some((b) => b.enabled && (Math.abs(b.gain) > 0.05 || !['peaking', 'lowshelf', 'highshelf'].includes(b.type)));
        const toneActive = Boolean(enh.subRumbleGuard || Math.abs(enh.bassBoost || 0) > 0.05 || Math.abs(enh.trebleAir || 0) > 0.05 || (enh.warmth || 0) > 0.01);
        const msActive = Boolean(st.mono || st.swapLR || Math.abs((st.width ?? 1) - 1) > 0.01 || Math.abs(st.balance || 0) > 0.01 || (st.crossfeed || 0) > 0.01);
        const states = {
            src: true,
            preamp: Math.abs(cfg.preamp || 0) > 0.05,
            eq: hasEqMove,
            posteq: Boolean(cfg.postEqEnabled && audioEngine.postEqBands.length > 0),
            tone: toneActive,
            comp: Boolean(cfg.compressor?.enabled),
            mbc: Boolean(cfg.mbc?.enabled),
            stereo: msActive,
            reverb: Boolean(enh.reverbEnabled && (enh.reverbMix || 0) > 0.01),
            limiter: Boolean(cfg.limiterEnabled),
            out: Math.abs((cfg.outputGain ?? 1) - 1) > 0.01,
        };
        signalChainStrip.querySelectorAll('.chain-node').forEach((btn) => {
            const stage = btn.dataset.chainStage;
            const on = Boolean(states[stage]);
            const led = btn.querySelector('.chain-led');
            const bypassDim = cfg.bypassed && stage !== 'src' && stage !== 'out';
            btn.classList.toggle('is-active', on && !bypassDim);
            btn.classList.toggle('is-bypassed', bypassDim);
            if (led) {
                led.classList.toggle('active', on && !bypassDim);
                led.classList.toggle('warn', stage === 'limiter' && !cfg.limiterEnabled && !bypassDim);
            }
        });
        if (headerSrPill) {
            const khz = (audioEngine.getSampleRate() / 1000).toFixed(audioEngine.getSampleRate() % 1000 === 0 ? 0 : 1);
            headerSrPill.textContent = `32-BIT • ${khz} kHz`;
        }
    }

    // Double-click neutral reset for key studio sliders
    [
        [preampSlider, 0],
        [outputSlider, 100],
        [speedSlider, 1.0],
        [stereoWidth, 100],
        [stereoBalance, 0],
        [stereoCrossfeed, 0],
        [enhancerBass, 0],
        [enhancerAir, 0],
        [enhancerWarmth, 0],
        [compMakeup, 0],
        [bandGainSlider, 0],
    ].forEach(([el, defVal]) => {
        if (!el) return;
        el.title = el.title ? `${el.title} (double-click to reset)` : 'Double-click to reset to default';
        el.addEventListener('dblclick', () => {
            el.value = defVal;
            el.dispatchEvent(new Event('input', { bubbles: true }));
            el.dispatchEvent(new Event('change', { bubbles: true }));
        });
    });

    // Pro keyboard shortcuts (ignored while editing text fields)
    document.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && shortcutsModal && !shortcutsModal.classList.contains('hidden')) {
            shortcutsModal.classList.add('hidden');
            return;
        }
        const tag = (e.target && e.target.tagName) ? e.target.tagName.toLowerCase() : '';
        if (tag === 'input' || tag === 'textarea' || tag === 'select' || e.target?.isContentEditable) return;

        if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'z') {
            e.preventDefault();
            if (e.shiftKey) triggerRedo();
            else triggerUndo();
            return;
        }
        if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'y') {
            e.preventDefault();
            triggerRedo();
            return;
        }
        if (e.ctrlKey || e.metaKey || e.altKey) return;

        if (e.code === 'Space') {
            e.preventDefault();
            btnPlay?.click();
        } else if (e.key.toLowerCase() === 'b') {
            btnMasterBypass?.click();
        } else if (e.key.toLowerCase() === 'm') {
            btnStereoMono?.click();
        } else if (e.key === '?') {
            shortcutsModal?.classList.toggle('hidden');
        }
    });

    // ─── DSP Rack Tabs ───────────────────────────────
    dspRackTabs.addEventListener('click', (e) => {
        const btn = e.target.closest('[data-dsp-tab]');
        if (!btn) return;
        const tab = btn.dataset.dspTab;
        dspRackTabs.querySelectorAll('[data-dsp-tab]').forEach((b) => b.classList.toggle('active', b === btn));
        ['eq', 'dynamics', 'spatial'].forEach((name) => {
            document.getElementById(`dsp-pane-${name}`).classList.toggle('hidden', name !== tab);
        });
        eqToolbar.classList.toggle('hidden', tab !== 'eq');
    });

    // ─── Parametric EQ Editor & Vertical Faders ──────
    btnEqViewMode.addEventListener('click', () => {
        isVerticalView = !isVerticalView;
        verticalFadersWrap.classList.toggle('hidden', !isVerticalView);
        btnEqViewMode.classList.toggle('active', isVerticalView);
        btnEqViewMode.textContent = isVerticalView ? 'Hide Vertical Faders' : 'Show Vertical Faders';
        if (isVerticalView) renderVerticalFaders();
    });

    btnAddBand.addEventListener('click', () => {
        audioEngine.recordUndoImmediate();
        const defaultNewFreq = 1000;
        const created = audioEngine.addBand({ freq: defaultNewFreq, gain: 0, Q: 1.4, type: 'peaking' });
        if (created) {
            selectedBandId = created.id;
            syncEQEditorUI();
        } else {
            showAIStatus(`Maximum of ${MAX_BANDS} EQ bands reached`, 'error');
        }
    });

    btnResetEQ.addEventListener('click', () => {
        audioEngine.recordUndoImmediate();
        audioEngine.resetEQ();
        selectedBandId = audioEngine.bands[0]?.id || null;
        syncEQEditorUI();
    });

    function getSelectedBand() {
        if (!audioEngine.bands.length) return null;
        let band = audioEngine.bands.find((b) => b.id === selectedBandId);
        if (!band) {
            band = audioEngine.bands[0];
            selectedBandId = band.id;
        }
        return band;
    }

    function syncEQEditorUI() {
        const bands = audioEngine.bands;
        const active = getSelectedBand();
        visualizer.setSelectedBand(active ? active.id : null);

        // Console tabs + PostEQ banner + Peak readout + Undo buttons
        const activeConsole = audioEngine.config.consoleMode || 'band10';
        consoleModeTabs.querySelectorAll('[data-console-mode]').forEach((b) => {
            b.classList.toggle('active', b.dataset.consoleMode === activeConsole);
        });
        const postEnabled = !!audioEngine.config.postEqEnabled;
        const postName = audioEngine.config.postEqName || '';
        const postBands = audioEngine.config.postEqBands || [];
        const hasPostEq = postEnabled || postBands.length > 0;
        postEqBanner.classList.toggle('hidden', !hasPostEq);
        if (hasPostEq) {
            postEqLabel.textContent = `PostEQ: ${postName || 'Correction'} (${postBands.length} bands)`;
            btnTogglePostEq.classList.toggle('active', postEnabled);
            btnTogglePostEq.textContent = postEnabled ? 'Enabled' : 'Bypassed';
        }
        updatePeakPill();
        updateUndoButtons();

        // Render Band Pills
        bandPills.innerHTML = bands.map((b, idx) => {
            const cls = [
                'band-pill',
                active && b.id === active.id ? 'selected' : '',
                !b.enabled ? 'disabled' : '',
                b.solo ? 'solo' : '',
            ].filter(Boolean).join(' ');
            const valLabel = ['peaking', 'lowshelf', 'highshelf'].includes(b.type)
                ? `${b.gain > 0 ? '+' : ''}${b.gain.toFixed(1)}dB`
                : escapeHtml(b.type.toUpperCase());
            return `<button class="${cls}" data-band-id="${escapeHtml(b.id)}"><span>#${idx + 1}</span><span>${escapeHtml(formatFreqLabel(b.freq))}</span><span class="text-purple-300">${valLabel}</span></button>`;
        }).join('');

        bandPills.querySelectorAll('[data-band-id]').forEach((pill) => {
            pill.addEventListener('click', () => {
                selectedBandId = pill.dataset.bandId;
                syncEQEditorUI();
            });
        });

        // Sync Inspector
        const inspectorDisabled = !active;
        bandTypeSelect.disabled = inspectorDisabled;
        bandFreqSlider.disabled = inspectorDisabled;
        bandFreqNum.disabled = inspectorDisabled;
        bandQSlider.disabled = inspectorDisabled;
        bandQNum.disabled = inspectorDisabled;

        if (active) {
            const idx = bands.indexOf(active);
            inspectorBandBadge.textContent = `Band ${idx + 1}`;
            bandTypeSelect.value = active.type;
            btnBandEnable.classList.toggle('active', active.enabled);
            btnBandEnable.textContent = active.enabled ? 'Enabled' : 'Bypassed';
            btnBandSolo.classList.toggle('active', active.solo);
            btnBandSolo.textContent = active.solo ? 'Solo ON' : 'Solo Band';

            bandFreqSlider.value = freqToSlider(active.freq);
            bandFreqNum.value = Math.round(active.freq);

            const gainApplicable = ['peaking', 'lowshelf', 'highshelf'].includes(active.type);
            bandGainSlider.disabled = !gainApplicable;
            bandGainNum.disabled = !gainApplicable;
            bandGainSlider.value = active.gain;
            bandGainNum.value = active.gain.toFixed(1);

            bandQSlider.value = qToSlider(active.Q);
            bandQNum.value = active.Q.toFixed(2);
        }

        if (isVerticalView) {
            renderVerticalFaders();
        }
    }

    function renderVerticalFaders() {
        const active = getSelectedBand();
        eqSlidersWrap.innerHTML = audioEngine.bands.map((b, idx) => {
            const gainEditable = ['peaking', 'lowshelf', 'highshelf'].includes(b.type);
            const safeId = escapeHtml(b.id);
            return `
                <div class="eq-band ${active && b.id === active.id ? 'selected' : ''}" data-vf-wrap="${safeId}">
                    <span class="band-value" data-vf-val="${safeId}">${gainEditable ? (b.gain > 0 ? '+' : '') + b.gain.toFixed(1) : escapeHtml(b.type.slice(0, 3).toUpperCase())}</span>
                    <input type="range" class="eq-slider" data-vf-id="${safeId}" min="-24" max="24" step="0.1" value="${b.gain}" ${gainEditable ? '' : 'disabled'} orient="vertical">
                    <label>${escapeHtml(formatFreqLabel(b.freq).replace('Hz', ''))}</label>
                </div>
            `;
        }).join('');

        eqSlidersWrap.querySelectorAll('[data-vf-id]').forEach((slider) => {
            slider.addEventListener('pointerdown', () => {
                selectedBandId = slider.dataset.vfId;
                visualizer.setSelectedBand(selectedBandId);
            });
            slider.addEventListener('input', () => {
                const id = slider.dataset.vfId;
                selectedBandId = id;
                const val = parseFloat(slider.value);
                audioEngine.updateBand(id, { gain: val });
                const valEl = eqSlidersWrap.querySelector(`[data-vf-val="${id}"]`);
                if (valEl) valEl.textContent = `${val > 0 ? '+' : ''}${val.toFixed(1)}`;
                // Sync inspector without rebuilding DOM mid-drag
                bandGainSlider.value = val;
                bandGainNum.value = val.toFixed(1);
                const pill = bandPills.querySelector(`[data-band-id="${id}"] span:last-child`);
                if (pill) pill.textContent = `${val > 0 ? '+' : ''}${val.toFixed(1)}dB`;
            });
        });
    }

    bandTypeSelect.addEventListener('change', () => {
        const b = getSelectedBand();
        if (!b) return;
        audioEngine.recordUndoImmediate();
        audioEngine.updateBand(b.id, { type: bandTypeSelect.value });
        syncEQEditorUI();
    });

    btnBandEnable.addEventListener('click', () => {
        const b = getSelectedBand();
        if (!b) return;
        audioEngine.recordUndoImmediate();
        audioEngine.updateBand(b.id, { enabled: !b.enabled });
        syncEQEditorUI();
    });

    btnBandSolo.addEventListener('click', () => {
        const b = getSelectedBand();
        if (!b) return;
        audioEngine.recordUndoImmediate();
        audioEngine.updateBand(b.id, { solo: !b.solo });
        syncEQEditorUI();
    });

    btnBandDelete.addEventListener('click', () => {
        const b = getSelectedBand();
        if (!b) return;
        audioEngine.recordUndoImmediate();
        audioEngine.removeBand(b.id);
        selectedBandId = audioEngine.bands[0]?.id || null;
        syncEQEditorUI();
    });

    bandFreqSlider.addEventListener('input', () => {
        const b = getSelectedBand();
        if (!b) return;
        audioEngine.maybePushUndoCheckpoint();
        const hz = sliderToFreq(bandFreqSlider.value);
        audioEngine.updateBand(b.id, { freq: hz });
        bandFreqNum.value = hz;
        syncEQEditorUI();
    });

    bandFreqNum.addEventListener('change', () => {
        const b = getSelectedBand();
        if (!b) return;
        audioEngine.recordUndoImmediate();
        audioEngine.updateBand(b.id, { freq: parseFloat(bandFreqNum.value) });
        syncEQEditorUI();
    });

    bandGainSlider.addEventListener('input', () => {
        const b = getSelectedBand();
        if (!b) return;
        audioEngine.maybePushUndoCheckpoint();
        const db = parseFloat(bandGainSlider.value);
        audioEngine.updateBand(b.id, { gain: db });
        bandGainNum.value = db.toFixed(1);
        syncEQEditorUI();
    });

    bandGainNum.addEventListener('change', () => {
        const b = getSelectedBand();
        if (!b) return;
        audioEngine.recordUndoImmediate();
        audioEngine.updateBand(b.id, { gain: parseFloat(bandGainNum.value) });
        syncEQEditorUI();
    });

    bandQSlider.addEventListener('input', () => {
        const b = getSelectedBand();
        if (!b) return;
        audioEngine.maybePushUndoCheckpoint();
        const q = sliderToQ(bandQSlider.value);
        audioEngine.updateBand(b.id, { Q: q });
        bandQNum.value = q.toFixed(2);
        updateUndoButtons();
    });

    bandQNum.addEventListener('change', () => {
        const b = getSelectedBand();
        if (!b) return;
        audioEngine.recordUndoImmediate();
        audioEngine.updateBand(b.id, { Q: parseFloat(bandQNum.value) });
        bandQSlider.value = qToSlider(b.Q);
        updateUndoButtons();
    });

    // ─── Dynamics Compressor & 3-Band MBC Controls ────
    compEnabled.addEventListener('change', () => {
        audioEngine.recordUndoImmediate();
        audioEngine.updateCompressor({ enabled: compEnabled.checked });
        updateUndoButtons();
    });
    compThreshold.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const v = parseFloat(compThreshold.value);
        compThresholdVal.textContent = `${v.toFixed(1)} dB`;
        audioEngine.updateCompressor({ threshold: v });
        updateUndoButtons();
    });
    compRatio.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const v = parseFloat(compRatio.value);
        compRatioVal.textContent = `${v.toFixed(1)}:1`;
        audioEngine.updateCompressor({ ratio: v });
        updateUndoButtons();
    });
    compKnee.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const v = parseFloat(compKnee.value);
        compKneeVal.textContent = `${v} dB`;
        audioEngine.updateCompressor({ knee: v });
        updateUndoButtons();
    });
    compMakeup.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const v = parseFloat(compMakeup.value);
        compMakeupVal.textContent = `${v > 0 ? '+' : ''}${v.toFixed(1)} dB`;
        audioEngine.updateCompressor({ makeup: v });
        updateUndoButtons();
    });
    compAttack.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const ms = parseInt(compAttack.value, 10);
        compAttackVal.textContent = `${ms} ms`;
        audioEngine.updateCompressor({ attack: ms / 1000 });
        updateUndoButtons();
    });
    compRelease.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const ms = parseInt(compRelease.value, 10);
        compReleaseVal.textContent = `${ms} ms`;
        audioEngine.updateCompressor({ release: ms / 1000 });
        updateUndoButtons();
    });

    mbcEnabled.addEventListener('change', () => {
        audioEngine.recordUndoImmediate();
        audioEngine.updateMbc({ enabled: mbcEnabled.checked });
        updateUndoButtons();
    });
    mbcXoverLow.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const lowHz = parseFloat(mbcXoverLow.value);
        const curHigh = parseFloat(mbcXoverHigh.value);
        const clampedLow = Math.min(lowHz, curHigh - 200);
        mbcXoverLow.value = clampedLow;
        mbcXoverLowVal.textContent = `${Math.round(clampedLow)} Hz`;
        audioEngine.updateMbcBand(0, { cutoffHz: clampedLow });
        updateUndoButtons();
    });
    mbcXoverHigh.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const highHz = parseFloat(mbcXoverHigh.value);
        const curLow = parseFloat(mbcXoverLow.value);
        const clampedHigh = Math.max(highHz, curLow + 200);
        mbcXoverHigh.value = clampedHigh;
        mbcXoverHighVal.textContent = `${Math.round(clampedHigh)} Hz`;
        audioEngine.updateMbcBand(1, { cutoffHz: clampedHigh });
        updateUndoButtons();
    });
    mbcBandDom.forEach((dom, idx) => {
        dom.enabled.addEventListener('change', () => {
            audioEngine.recordUndoImmediate();
            audioEngine.updateMbcBand(idx, { enabled: dom.enabled.checked });
            updateUndoButtons();
        });
        dom.threshold.addEventListener('input', () => {
            audioEngine.maybePushUndoCheckpoint();
            const v = parseFloat(dom.threshold.value);
            dom.thresholdVal.textContent = `${v.toFixed(1)} dB`;
            audioEngine.updateMbcBand(idx, { threshold: v });
            updateUndoButtons();
        });
        dom.ratio.addEventListener('input', () => {
            audioEngine.maybePushUndoCheckpoint();
            const v = parseFloat(dom.ratio.value);
            dom.ratioVal.textContent = `${v.toFixed(1)}:1`;
            audioEngine.updateMbcBand(idx, { ratio: v });
            updateUndoButtons();
        });
        dom.makeup.addEventListener('input', () => {
            audioEngine.maybePushUndoCheckpoint();
            const v = parseFloat(dom.makeup.value);
            dom.makeupVal.textContent = `${v >= 0 ? '+' : ''}${v.toFixed(1)} dB`;
            audioEngine.updateMbcBand(idx, { postGain: v });
            updateUndoButtons();
        });
    });

    // ─── Stereo, Spatial, Bass Tuner & Rumble Guard ──
    btnStereoMono.addEventListener('click', () => {
        audioEngine.recordUndoImmediate();
        const next = !audioEngine.config.stereo.mono;
        audioEngine.updateStereo({ mono: next });
        btnStereoMono.classList.toggle('active', next);
        updateUndoButtons();
    });

    btnStereoSwap.addEventListener('click', () => {
        audioEngine.recordUndoImmediate();
        const next = !audioEngine.config.stereo.swapLR;
        audioEngine.updateStereo({ swapLR: next });
        btnStereoSwap.classList.toggle('active', next);
        updateUndoButtons();
    });

    stereoWidth.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const pct = parseInt(stereoWidth.value, 10);
        stereoWidthVal.textContent = `${pct}%`;
        audioEngine.updateStereo({ width: pct / 100 });
        updateUndoButtons();
    });

    stereoBalance.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const val = parseInt(stereoBalance.value, 10);
        stereoBalanceVal.textContent = val === 0 ? 'Center' : val < 0 ? `${Math.abs(val)}% L` : `${val}% R`;
        audioEngine.updateStereo({ balance: val / 100 });
        updateUndoButtons();
    });

    stereoCrossfeed.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const pct = parseInt(stereoCrossfeed.value, 10);
        stereoCrossfeedVal.textContent = `${pct}%`;
        audioEngine.updateStereo({ crossfeed: pct / 100 });
        updateUndoButtons();
    });

    enhancerBass.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const db = parseFloat(enhancerBass.value);
        enhancerBassVal.textContent = `${db >= 0 ? '+' : ''}${db.toFixed(1)} dB`;
        audioEngine.updateEnhancer({ bassBoost: db });
        updatePeakPill();
        updateUndoButtons();
    });

    enhancerBassCutoff.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const hz = parseInt(enhancerBassCutoff.value, 10);
        enhancerBassCutoffVal.textContent = `${hz} Hz`;
        audioEngine.updateEnhancer({ bassCutoffHz: hz });
        updateUndoButtons();
    });

    subRumbleToggle.addEventListener('change', () => {
        audioEngine.recordUndoImmediate();
        audioEngine.updateEnhancer({ subRumbleGuard: subRumbleToggle.checked });
        updateUndoButtons();
    });

    subRumbleHz.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const hz = parseInt(subRumbleHz.value, 10);
        subRumbleVal.textContent = `${hz} Hz`;
        audioEngine.updateEnhancer({ subRumbleHz: hz });
        updateUndoButtons();
    });

    enhancerAir.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const db = parseFloat(enhancerAir.value);
        enhancerAirVal.textContent = `${db.toFixed(1)} dB`;
        audioEngine.updateEnhancer({ trebleAir: db });
        updatePeakPill();
        updateUndoButtons();
    });

    enhancerWarmth.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const pct = parseInt(enhancerWarmth.value, 10);
        enhancerWarmthVal.textContent = `${pct}%`;
        audioEngine.updateEnhancer({ warmth: pct / 100 });
        updateUndoButtons();
    });

    reverbEnabled.addEventListener('change', () => {
        audioEngine.recordUndoImmediate();
        audioEngine.updateEnhancer({ reverbEnabled: reverbEnabled.checked });
        updateUndoButtons();
    });
    reverbSize.addEventListener('change', () => {
        audioEngine.recordUndoImmediate();
        audioEngine.updateEnhancer({ reverbSize: reverbSize.value });
        updateUndoButtons();
    });
    reverbMix.addEventListener('input', () => {
        audioEngine.maybePushUndoCheckpoint();
        const pct = parseInt(reverbMix.value, 10);
        reverbMixVal.textContent = `${pct}%`;
        audioEngine.updateEnhancer({ reverbMix: pct / 100 });
        updateUndoButtons();
    });

    // ─── Sync Full DSP UI State ──────────────────────
    function syncAllUI() {
        const cfg = audioEngine.config;

        preampSlider.value = cfg.preamp;
        preampVal.textContent = `${cfg.preamp > 0 ? '+' : ''}${cfg.preamp.toFixed(1)} dB`;

        const outPct = Math.round(cfg.outputGain * 100);
        outputSlider.value = outPct;
        const outDb = cfg.outputGain > 0.001 ? 20 * Math.log10(cfg.outputGain) : -120;
        outputVal.textContent = `${outPct}% (${outDb <= -60 ? '-∞' : (outDb >= 0 ? '+' : '') + outDb.toFixed(1)} dB)`;

        limiterToggle.checked = cfg.limiterEnabled;
        limiterStatusPill.textContent = cfg.limiterEnabled ? 'PROTECTED' : 'RAW UN-LIMITED';
        limiterStatusPill.className = cfg.limiterEnabled
            ? 'text-[11px] font-mono-num px-2 py-0.5 rounded bg-emerald-500/15 text-emerald-300 border border-emerald-500/30'
            : 'text-[11px] font-mono-num px-2 py-0.5 rounded bg-amber-500/15 text-amber-300 border border-amber-500/30';

        updateBypassUI();

        // Compressor
        const c = cfg.compressor;
        compEnabled.checked = c.enabled;
        compThreshold.value = c.threshold;
        compThresholdVal.textContent = `${c.threshold.toFixed(1)} dB`;
        compRatio.value = c.ratio;
        compRatioVal.textContent = `${c.ratio.toFixed(1)}:1`;
        compKnee.value = c.knee;
        compKneeVal.textContent = `${c.knee} dB`;
        compMakeup.value = c.makeup;
        compMakeupVal.textContent = `${c.makeup > 0 ? '+' : ''}${c.makeup.toFixed(1)} dB`;
        compAttack.value = Math.round(c.attack * 1000);
        compAttackVal.textContent = `${Math.round(c.attack * 1000)} ms`;
        compRelease.value = Math.round(c.release * 1000);
        compReleaseVal.textContent = `${Math.round(c.release * 1000)} ms`;

        // MBC
        const mbc = cfg.mbc || { enabled: false, bands: [] };
        mbcEnabled.checked = !!mbc.enabled;
        const b0 = mbc.bands?.[0] || { enabled: true, cutoffHz: 220, threshold: -18, ratio: 2.5, postGain: 0 };
        const b1 = mbc.bands?.[1] || { enabled: true, cutoffHz: 2600, threshold: -20, ratio: 2.0, postGain: 0 };
        const b2 = mbc.bands?.[2] || { enabled: true, cutoffHz: 20000, threshold: -22, ratio: 2.2, postGain: 0 };
        mbcXoverLow.value = b0.cutoffHz;
        mbcXoverLowVal.textContent = `${Math.round(b0.cutoffHz)} Hz`;
        mbcXoverHigh.value = b1.cutoffHz;
        mbcXoverHighVal.textContent = `${Math.round(b1.cutoffHz)} Hz`;
        [b0, b1, b2].forEach((b, idx) => {
            const dom = mbcBandDom[idx];
            if (!dom) return;
            dom.enabled.checked = b.enabled !== false;
            dom.threshold.value = b.threshold;
            dom.thresholdVal.textContent = `${Number(b.threshold).toFixed(1)} dB`;
            dom.ratio.value = b.ratio;
            dom.ratioVal.textContent = `${Number(b.ratio).toFixed(1)}:1`;
            dom.makeup.value = b.postGain;
            dom.makeupVal.textContent = `${b.postGain >= 0 ? '+' : ''}${Number(b.postGain).toFixed(1)} dB`;
        });

        // Stereo
        const s = cfg.stereo;
        btnStereoMono.classList.toggle('active', s.mono);
        btnStereoSwap.classList.toggle('active', s.swapLR);
        stereoWidth.value = Math.round(s.width * 100);
        stereoWidthVal.textContent = `${Math.round(s.width * 100)}%`;
        const balPct = Math.round(s.balance * 100);
        stereoBalance.value = balPct;
        stereoBalanceVal.textContent = balPct === 0 ? 'Center' : balPct < 0 ? `${Math.abs(balPct)}% L` : `${balPct}% R`;
        stereoCrossfeed.value = Math.round(s.crossfeed * 100);
        stereoCrossfeedVal.textContent = `${Math.round(s.crossfeed * 100)}%`;

        // Enhancer + Sub-Rumble
        const e = cfg.enhancer;
        enhancerBass.value = e.bassBoost;
        enhancerBassVal.textContent = `${e.bassBoost >= 0 ? '+' : ''}${e.bassBoost.toFixed(1)} dB`;
        const bassHz = e.bassCutoffHz || 85;
        enhancerBassCutoff.value = bassHz;
        enhancerBassCutoffVal.textContent = `${Math.round(bassHz)} Hz`;
        subRumbleToggle.checked = !!e.subRumbleGuard;
        const rumbleHz = e.subRumbleHz || 28;
        subRumbleHz.value = rumbleHz;
        subRumbleVal.textContent = `${Math.round(rumbleHz)} Hz`;
        enhancerAir.value = e.trebleAir;
        enhancerAirVal.textContent = `${e.trebleAir.toFixed(1)} dB`;
        enhancerWarmth.value = Math.round(e.warmth * 100);
        enhancerWarmthVal.textContent = `${Math.round(e.warmth * 100)}%`;
        reverbEnabled.checked = e.reverbEnabled;
        reverbSize.value = e.reverbSize;
        reverbMix.value = Math.round(e.reverbMix * 100);
        reverbMixVal.textContent = `${Math.round(e.reverbMix * 100)}%`;

        syncEQEditorUI();
        updateSignalChainUI();
    }

    // ─── Real-Time Metering Loop ─────────────────────
    function dbToMeterWidth(db) {
        return Math.max(0, Math.min(100, ((db + 60) / 60) * 100));
    }

    let meterHoldLVal = 0;
    let meterHoldRVal = 0;
    let meterHoldLDecay = 0;
    let meterHoldRDecay = 0;

    function meterTick() {
        const m = audioEngine.getMeterLevels();
        const peakLW = dbToMeterWidth(m.peakL);
        const peakRW = dbToMeterWidth(m.peakR);
        const rmsLW = dbToMeterWidth(m.rmsL);
        const rmsRW = dbToMeterWidth(m.rmsR);

        meterL.style.width = `${peakLW}%`;
        meterR.style.width = `${peakRW}%`;
        if (meterRmsL) meterRmsL.style.width = `${rmsLW}%`;
        if (meterRmsR) meterRmsR.style.width = `${rmsRW}%`;

        if (peakLW >= meterHoldLVal) { meterHoldLVal = peakLW; meterHoldLDecay = 0.08; }
        else { meterHoldLVal = Math.max(0, meterHoldLVal - meterHoldLDecay); meterHoldLDecay = Math.min(1.8, meterHoldLDecay * 1.06); }
        if (peakRW >= meterHoldRVal) { meterHoldRVal = peakRW; meterHoldRDecay = 0.08; }
        else { meterHoldRVal = Math.max(0, meterHoldRVal - meterHoldRDecay); meterHoldRDecay = Math.min(1.8, meterHoldRDecay * 1.06); }
        if (meterHoldL) {
            meterHoldL.style.left = `${Math.min(99, meterHoldLVal)}%`;
            meterHoldL.style.opacity = meterHoldLVal > 1 ? '1' : '0';
        }
        if (meterHoldR) {
            meterHoldR.style.left = `${Math.min(99, meterHoldRVal)}%`;
            meterHoldR.style.opacity = meterHoldRVal > 1 ? '1' : '0';
        }

        meterLDb.textContent = m.peakL <= -60 ? '-∞' : `${m.peakL.toFixed(1)}`;
        meterRDb.textContent = m.peakR <= -60 ? '-∞' : `${m.peakR.toFixed(1)}`;
        clipLedL.classList.toggle('clipped', m.clipL);
        clipLedR.classList.toggle('clipped', m.clipR);

        const limGr = Math.max(0, -m.limiterReduction);
        const compGr = Math.max(0, -m.compReduction);
        limiterGrText.textContent = `${m.limiterReduction.toFixed(1)} dB GR`;
        compGrText.textContent = `${m.compReduction.toFixed(1)} dB GR`;
        if (limiterGrFill) limiterGrFill.style.width = `${Math.min(100, (limGr / 18) * 100)}%`;
        if (compGrFill) compGrFill.style.width = `${Math.min(100, (compGr / 18) * 100)}%`;

        if (corrMarker && corrVal) {
            const c = Number.isFinite(m.correlation) ? Math.max(-1, Math.min(1, m.correlation)) : 0;
            corrMarker.style.left = `${((c + 1) * 50).toFixed(1)}%`;
            corrMarker.style.backgroundColor = c < -0.2 ? '#ef4444' : c < 0.25 ? '#f59e0b' : '#22d3ee';
            corrVal.textContent = `${c >= 0 ? '+' : ''}${c.toFixed(2)}`;
        }
        requestAnimationFrame(meterTick);
    }

    // ─── Local Presets Helper + AI Sound Tuner Chatbot ─
    function loadLocalPresets() {
        try {
            const raw = localStorage.getItem(LOCAL_PRESETS_KEY);
            const parsed = raw ? JSON.parse(raw) : [];
            return Array.isArray(parsed) ? parsed : [];
        } catch {
            return [];
        }
    }

    function persistLocalPresets(list) {
        try { localStorage.setItem(LOCAL_PRESETS_KEY, JSON.stringify(list)); } catch { }
    }

    function saveLocalPreset(name, customConfig = null) {
        const cleanName = (name || '').trim() || `Custom Studio ${loadLocalPresets().length + 1}`;
        const list = loadLocalPresets().filter((p) => p.name.toLowerCase() !== cleanName.toLowerCase());
        list.unshift({
            id: `loc_${Date.now()}`,
            name: cleanName,
            savedAt: new Date().toISOString(),
            config: customConfig || audioEngine.exportPresetData(),
        });
        persistLocalPresets(list.slice(0, 40));
        renderLocalPresets();
        return cleanName;
    }

    function renderLocalPresets() {
        const list = loadLocalPresets();
        if (!list.length) {
            localPresetsList.innerHTML = '<p class="text-zinc-500 text-xs text-center py-2">No offline local presets yet — save any tuning above without signing in.</p>';
            return;
        }
        localPresetsList.innerHTML = list.map((p) => `
            <div class="preset-item" data-local-id="${escapeHtml(p.id)}">
                <div class="min-w-0 pr-2">
                    <div class="text-xs font-medium text-zinc-200 truncate">${escapeHtml(p.name)}</div>
                    <div class="text-[10px] text-zinc-500">Offline Local • ${p.config?.bands?.length || 10} bands</div>
                </div>
                <div class="preset-actions shrink-0">
                    <button class="btn-preset-load" data-local-load="${escapeHtml(p.id)}" title="Load offline preset">
                        <svg xmlns="http://www.w3.org/2000/svg" width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 5v14M5 12l7 7 7-7"/></svg>
                    </button>
                    <button class="btn-preset-delete" data-local-del="${escapeHtml(p.id)}" title="Delete offline preset">
                        <svg xmlns="http://www.w3.org/2000/svg" width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M3 6h18M8 6V4a2 2 0 012-2h4a2 2 0 012 2v2m3 0v14a2 2 0 01-2 2H7a2 2 0 01-2-2V6h14"/></svg>
                    </button>
                </div>
            </div>
        `).join('');

        localPresetsList.querySelectorAll('[data-local-load]').forEach((btn) => {
            btn.addEventListener('click', () => {
                const target = loadLocalPresets().find((p) => p.id === btn.dataset.localLoad);
                if (!target?.config) return;
                audioEngine.applyPreset(target.config);
                selectedBandId = audioEngine.bands[0]?.id || null;
                syncAllUI();
                showAIStatus(`Loaded offline preset "${target.name}"`, 'success');
            });
        });

        localPresetsList.querySelectorAll('[data-local-del]').forEach((btn) => {
            btn.addEventListener('click', () => {
                const updated = loadLocalPresets().filter((p) => p.id !== btn.dataset.localDel);
                persistLocalPresets(updated);
                renderLocalPresets();
            });
        });
    }

    let wasAiListening = false;

    const aiChatbot = new SoundForgeWebAiChatbot(audioEngine, {
        getThemeMode: () => themeMode,
        setThemeMode: (t) => applyTheme(t),
        saveLocalPreset: (n) => saveLocalPreset(n),
        getPresetNames: () => [...BUILTIN_PROFILES.map((p) => p.name), ...loadLocalPresets().map((p) => p.name)],
        onStateChanged: () => {
            renderAiChatState();
            syncAllUI();
        },
    });

    function populateAiConfigForm() {
        const cfg = aiChatbot.config;
        aiProviderSelect.value = cfg.providerId || 'openrouter';
        aiCustomUrlWrap.classList.toggle('hidden', aiProviderSelect.value !== 'custom');
        aiCustomUrl.value = cfg.baseUrl || '';
        aiCustomModel.value = cfg.autoSelectModel ? '' : (cfg.model || '');
        if (cfg.apiKey && !aiApiKeyInput.value) {
            aiApiKeyInput.value = cfg.apiKey;
        }
        rebuildAiModelSelect(aiProviderSelect.value, cfg.autoSelectModel ? '' : (cfg.model || ''));
    }

    function rebuildAiModelSelect(providerId, selectedModel) {
        const provider = findWebAiProvider(providerId);
        const suggested = provider.suggestedModels || [];
        const autoLabel = providerId === 'custom'
            ? 'Auto (Custom endpoint / fallback)'
            : `Auto (${suggested[0] || provider.defaultModel || 'Best'} + smart fallback)`;
        const options = [{ value: '', label: autoLabel }];
        const seen = new Set(['']);
        for (const m of suggested) {
            if (seen.has(m)) continue;
            seen.add(m);
            options.push({ value: m, label: m });
        }
        for (const m of aiChatbot.availableModels || []) {
            if (seen.has(m)) continue;
            seen.add(m);
            options.push({ value: m, label: `${m} (Fetched)` });
        }
        if (selectedModel && !seen.has(selectedModel)) {
            options.push({ value: selectedModel, label: `${selectedModel} (Custom)` });
        }
        aiModelSelect.innerHTML = options
            .map((o) => `<option value="${escapeHtml(o.value)}">${escapeHtml(o.label)}</option>`)
            .join('');
        aiModelSelect.value = selectedModel || '';
    }

    function readAiFormConfig() {
        const pid = aiProviderSelect.value;
        const p = findWebAiProvider(pid);
        const customModel = pid === 'custom' ? aiCustomModel.value.trim() : '';
        const selectedVal = customModel || aiModelSelect.value.trim();
        const autoSelectModel = !selectedVal;
        return {
            providerId: pid,
            baseUrl: pid === 'custom' ? aiCustomUrl.value.trim() : p.baseUrl,
            model: selectedVal || p.defaultModel || '',
            autoSelectModel,
            apiKey: aiApiKeyInput.value.trim(),
        };
    }

    function renderAiChatState() {
        const cfg = aiChatbot.config;
        const provider = findWebAiProvider(cfg.providerId);
        if (aiChatbot.isConfigReady) {
            const activeModelLabel = aiChatbot.lastUsedModel || (cfg.autoSelectModel ? 'Auto-Model' : cfg.model);
            aiProviderPill.textContent = `${provider.label} • ${activeModelLabel}`;
            aiProviderPill.className = 'text-[10px] font-mono-num px-2 py-0.5 rounded-full bg-emerald-500/15 text-emerald-300 border border-emerald-500/30 whitespace-nowrap shrink-0';
        } else {
            aiProviderPill.textContent = 'Add API Key';
            aiProviderPill.className = 'text-[10px] font-mono-num px-2 py-0.5 rounded-full bg-amber-500/15 text-amber-300 border border-amber-500/30 whitespace-nowrap shrink-0';
        }

        aiHistoryCount.textContent = `${aiChatbot.sessions.length}`;
        if (aiMigrationNotice && aiMigrationNoticeText) {
            if (aiChatbot.migrationNotice) {
                aiMigrationNoticeText.textContent = aiChatbot.migrationNotice;
                aiMigrationNotice.classList.remove('hidden');
            } else {
                aiMigrationNotice.classList.add('hidden');
            }
        }
        btnAiSend.disabled = aiChatbot.isBusy;
        if (aiChatbot.isListening) {
            wasAiListening = true;
            const prog = aiChatbot.listeningProgress;
            btnAiSend.textContent = prog && prog.durationSec
                ? `Listening (${prog.elapsedSec}/${prog.durationSec}s)...`
                : 'Listening...';
            showAIStatus(
                prog && prog.durationSec
                    ? `Listening... sampling input & output levels locally (${prog.elapsedSec}/${prog.durationSec}s). Summary measurements (no raw audio) will be sent to your chosen AI provider.`
                    : 'Listening... sampling input & output levels locally. Summary measurements (no raw audio) will be sent to your chosen AI provider.',
                'loading',
            );
        } else if (aiChatbot.isBusy) {
            btnAiSend.textContent = 'Tuning...';
            if (wasAiListening) {
                wasAiListening = false;
                showAIStatus('Sending summary measurements & calibrating live 32-bit DSP...', 'loading');
            }
        } else {
            wasAiListening = false;
            btnAiSend.textContent = 'Send';
        }
        updateUndoButtons();

        // History Drawer
        aiHistoryList.innerHTML = aiChatbot.sessions.map((s) => `
            <div class="ai-history-item ${s.id === aiChatbot.activeChatId ? 'active' : ''}" data-chat-select="${escapeHtml(s.id)}">
                <div class="min-w-0 pr-2">
                    <div class="text-xs font-medium text-zinc-200 truncate">${escapeHtml(s.title)}</div>
                    <div class="text-[10px] text-zinc-500">${s.messages.length} msgs • ${new Date(s.updatedAt).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}</div>
                </div>
                <button class="btn-ghost !py-1 !px-2 text-[10px] danger-hover" data-chat-del="${escapeHtml(s.id)}" title="Delete chat">&times;</button>
            </div>
        `).join('');

        aiHistoryList.querySelectorAll('[data-chat-select]').forEach((row) => {
            row.addEventListener('click', (e) => {
                const delBtn = e.target.closest('[data-chat-del]');
                if (delBtn) {
                    aiChatbot.deleteChat(delBtn.dataset.chatDel);
                    return;
                }
                aiChatbot.selectChat(row.dataset.chatSelect);
                aiHistoryPanel.classList.add('hidden');
            });
        });

        // Messages Thread
        const session = aiChatbot.activeSession;
        const msgs = session?.messages || [];
        if (!msgs.length) {
            aiChatMessages.innerHTML = `
                <div class="m-auto text-center max-w-md space-y-2 py-6">
                    <div class="text-sm font-semibold text-cyan-300">SoundForge AI Sound Engineer Ready</div>
                    <p class="text-xs text-zinc-400 leading-relaxed">
                        Add your own free or pro API key (Groq, OpenRouter, Gemini, OpenCode, or custom OpenAI URL) in <strong>Provider &amp; Key</strong>, then chat naturally in Hinglish or English. I remember this thread and tune EQ, PostEQ, 3-Band MBC, Bass, Preamp, Limiter, Spatial &amp; Themes live!
                    </p>
                </div>
            `;
            return;
        }

        aiChatMessages.innerHTML = msgs.map((m) => {
            const cls = m.role === 'user' ? 'user' : 'assistant';
            const changes = Array.isArray(m.appliedChanges) ? m.appliedChanges : [];
            const tagsHtml = changes.length
                ? `<div class="ai-applied-tags">${changes.map((a) => `<span class="ai-applied-tag">&#10003; ${escapeHtml(a)}</span>`).join('')}</div>`
                : '';
            const modelMeta = m.usedModel ? `<div class="text-[10px] font-mono-num text-zinc-500">${escapeHtml(m.usedModel)}</div>` : '';
            return `
                <div class="ai-msg-row ${cls}">
                    <div class="ai-bubble">${escapeHtml(m.text || '')}</div>
                    ${tagsHtml}
                    ${modelMeta}
                </div>
            `;
        }).join('');
        aiChatMessages.scrollTop = aiChatMessages.scrollHeight;
    }

    btnAiSettings.addEventListener('click', () => {
        populateAiConfigForm();
        aiConfigPanel.classList.toggle('hidden');
        aiHistoryPanel.classList.add('hidden');
    });

    btnAiHistory.addEventListener('click', () => {
        aiHistoryPanel.classList.toggle('hidden');
        aiConfigPanel.classList.add('hidden');
    });

    btnAiNewChat.addEventListener('click', () => {
        aiChatbot.createNewChat();
        aiHistoryPanel.classList.add('hidden');
        aiChatInput.focus();
    });

    btnAiClearHistory.addEventListener('click', () => {
        aiChatbot.clearAllChats();
        aiHistoryPanel.classList.add('hidden');
        showAIStatus('Cleared saved chat history', 'success');
    });

    if (btnAiDismissMigration) {
        btnAiDismissMigration.addEventListener('click', () => {
            aiChatbot.dismissMigrationNotice();
        });
    }

    aiProviderSelect.addEventListener('change', () => {
        const pid = aiProviderSelect.value;
        aiCustomUrlWrap.classList.toggle('hidden', pid !== 'custom');
        aiChatbot.availableModels = [];
        rebuildAiModelSelect(pid, '');
    });

    btnAiToggleKey.addEventListener('click', () => {
        const isPwd = aiApiKeyInput.type === 'password';
        aiApiKeyInput.type = isPwd ? 'text' : 'password';
        btnAiToggleKey.textContent = isPwd ? 'Hide' : 'Show';
    });

    btnAiSaveConfig.addEventListener('click', () => {
        const draft = readAiFormConfig();
        if (!draft.apiKey) {
            showAIStatus('Paste your provider API key first.', 'error');
            return;
        }
        if (draft.providerId === 'custom' && !draft.baseUrl) {
            showAIStatus('Enter a valid OpenAI-compatible base URL.', 'error');
            return;
        }
        aiChatbot.saveVaultConfig(draft);
        aiConfigPanel.classList.add('hidden');
        showAIStatus(`Saved ${findWebAiProvider(draft.providerId).label} configuration locally!`, 'success');
        renderAiChatState();
    });

    btnAiClearKey.addEventListener('click', () => {
        aiApiKeyInput.value = '';
        aiChatbot.clearApiKey();
        showAIStatus('API key removed from browser storage.', 'success');
        renderAiChatState();
    });

    btnAiFetchModels.addEventListener('click', async () => {
        const draft = readAiFormConfig();
        if (!draft.apiKey) {
            showAIStatus('Paste your API key before fetching models.', 'error');
            return;
        }
        btnAiFetchModels.textContent = 'Fetching...';
        try {
            const models = await aiChatbot.fetchAvailableModels(draft);
            rebuildAiModelSelect(draft.providerId, draft.autoSelectModel ? '' : draft.model);
            showAIStatus(`Discovered ${models.length} models from ${findWebAiProvider(draft.providerId).label}`, 'success');
        } catch (err) {
            showAIStatus(err.message || 'Could not fetch models; Auto-Model will pick automatically.', 'error');
        } finally {
            btnAiFetchModels.textContent = 'Fetch Models';
        }
    });

    async function handleAiSend(promptText) {
        const prompt = (promptText || '').trim();
        if (!prompt) return;
        const draft = readAiFormConfig();
        if (!draft.apiKey && !aiChatbot.isConfigReady) {
            populateAiConfigForm();
            aiConfigPanel.classList.remove('hidden');
            showAIStatus('Add your OpenRouter / Groq / Gemini / OpenCode API key first, then tap Send.', 'error');
            return;
        }
        await ensureAudioReady();
        aiChatInput.value = '';
        showAIStatus('Thinking & calibrating live 32-bit DSP...', 'loading');
        try {
            const res = await aiChatbot.sendMessage(prompt, draft.apiKey ? draft : null);
            selectedBandId = audioEngine.bands[0]?.id || null;
            syncAllUI();
            const lastMsg = aiChatbot.activeSession?.messages?.slice(-1)[0];
            const appliedCount = lastMsg?.appliedChanges?.length || res.badges?.length || 0;
            const actionsLabel = appliedCount > 0 ? ` • Applied ${appliedCount} DSP updates` : '';
            showAIStatus(`Done via ${res.usedModel}${actionsLabel}`, 'success');
        } catch (err) {
            showAIStatus(err.message || 'AI request failed', 'error');
        }
    }

    aiChatForm.addEventListener('submit', (e) => {
        e.preventDefault();
        handleAiSend(aiChatInput.value);
    });

    aiStarterChips.addEventListener('click', (e) => {
        const chip = e.target.closest('[data-prompt]');
        if (!chip) return;
        handleAiSend(chip.dataset.prompt);
    });

    function showAIStatus(message, type) {
        aiStatus.textContent = message;
        aiStatus.className = `ai-status ai-status-${type}`;
        aiStatus.classList.remove('hidden');
        if (type === 'success') {
            setTimeout(() => aiStatus.classList.add('hidden'), 4500);
        }
    }

    // ─── Built-In Presets, Cloud Presets & AutoEQ ────
    function renderBuiltinPresets() {
        builtinPresetsWrap.innerHTML = BUILTIN_PROFILES.map((p, idx) => `
            <button class="btn-ghost text-xs" data-builtin-idx="${idx}">${escapeHtml(p.name)}</button>
        `).join('');

        builtinPresetsWrap.querySelectorAll('[data-builtin-idx]').forEach((btn) => {
            btn.addEventListener('click', () => {
                const prof = BUILTIN_PROFILES[parseInt(btn.dataset.builtinIdx, 10)];
                if (!prof) return;
                audioEngine.applyPreset(prof.config);
                selectedBandId = audioEngine.bands[0]?.id || null;
                syncAllUI();
                showAIStatus(`Loaded "${prof.name}"`, 'success');
            });
        });
    }

    btnSaveLocalPreset.addEventListener('click', () => {
        const name = localPresetTitle.value.trim();
        if (!name) {
            localPresetTitle.classList.add('input-error');
            setTimeout(() => localPresetTitle.classList.remove('input-error'), 1000);
            return;
        }
        const saved = saveLocalPreset(name);
        localPresetTitle.value = '';
        showAIStatus(`Saved "${saved}" offline in browser storage!`, 'success');
    });

    btnSavePreset.addEventListener('click', async () => {
        if (!currentUser) {
            showAuthModal();
            return;
        }
        const title = presetTitle.value.trim();
        if (!title) {
            presetTitle.classList.add('input-error');
            setTimeout(() => presetTitle.classList.remove('input-error'), 1200);
            return;
        }

        try {
            const payload = audioEngine.exportPresetData();
            const result = await API.savePreset(title, payload);
            if (result.ok) {
                presetTitle.value = '';
                loadUserPresets();
                showAIStatus('Full DSP preset saved to cloud!', 'success');
            } else {
                showAIStatus(result.data.error || 'Failed to save preset', 'error');
            }
        } catch {
            showAIStatus('Network error while saving preset', 'error');
        }
    });

    async function loadUserPresets() {
        if (!currentUser) {
            presetsList.innerHTML = '<p class="text-zinc-500 text-sm text-center py-4">Sign in to save and sync your custom DSP presets</p>';
            return;
        }
        try {
            const result = await API.loadPresets();
            if (result.ok && result.data.presets) {
                renderPresets(result.data.presets);
            }
        } catch {
            presetsList.innerHTML = '<p class="text-red-400 text-sm text-center py-4">Failed to load presets</p>';
        }
    }

    function renderPresets(presets) {
        if (!presets.length) {
            presetsList.innerHTML = '<p class="text-zinc-500 text-sm text-center py-4">No cloud presets saved yet</p>';
            return;
        }
        presetsList.innerHTML = presets.map((p) => `
            <div class="preset-item" data-id="${p.id}">
                <div class="min-w-0 pr-2">
                    <div class="text-xs font-medium text-zinc-200 truncate">${escapeHtml(p.title)}</div>
                    <div class="text-[11px] text-zinc-500">${new Date(p.created_at).toLocaleDateString()}</div>
                </div>
                <div class="preset-actions shrink-0">
                    <button class="btn-preset-load" data-id="${p.id}" title="Load preset">
                        <svg xmlns="http://www.w3.org/2000/svg" width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 5v14M5 12l7 7 7-7"/></svg>
                    </button>
                    <button class="btn-preset-delete" data-id="${p.id}" title="Delete preset">
                        <svg xmlns="http://www.w3.org/2000/svg" width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M3 6h18M8 6V4a2 2 0 012-2h4a2 2 0 012 2v2m3 0v14a2 2 0 01-2 2H7a2 2 0 01-2-2V6h14"/></svg>
                    </button>
                </div>
            </div>
        `).join('');

        presetsList.querySelectorAll('.btn-preset-load').forEach((btn) => {
            btn.addEventListener('click', () => {
                const preset = presets.find((p) => p.id === parseInt(btn.dataset.id, 10));
                if (preset && preset.bands_config) {
                    audioEngine.applyPreset(preset.bands_config);
                    selectedBandId = audioEngine.bands[0]?.id || null;
                    syncAllUI();
                    showAIStatus(`Loaded "${preset.title}"`, 'success');
                }
            });
        });

        presetsList.querySelectorAll('.btn-preset-delete').forEach((btn) => {
            btn.addEventListener('click', async () => {
                if (!confirm('Delete this preset?')) return;
                try {
                    const result = await API.deletePreset(btn.dataset.id);
                    if (result.ok) loadUserPresets();
                } catch {
                    showAIStatus('Failed to delete preset', 'error');
                }
            });
        });
    }

    // ─── AutoEQ / JSON Import & Export ───────────────
    function downloadTextFile(filename, content, mimeType) {
        const blob = new Blob([content], { type: mimeType });
        const url = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url;
        a.download = filename;
        document.body.appendChild(a);
        a.click();
        a.remove();
        URL.revokeObjectURL(url);
    }

    btnExportAPO.addEventListener('click', () => {
        downloadTextFile('soundforge-autoeq.txt', audioEngine.exportEqualizerAPO(), 'text/plain');
    });

    btnExportJSON.addEventListener('click', () => {
        downloadTextFile('soundforge-dsp.json', JSON.stringify(audioEngine.exportPresetData(), null, 2), 'application/json');
    });

    btnExportBackup.addEventListener('click', () => {
        const backupJson = audioEngine.exportFullStudioBackup(loadLocalPresets(), themeMode);
        downloadTextFile('soundforge-studio-backup.soundforge.json', backupJson, 'application/json');
        showAIStatus('Exported full studio backup (.soundforge.json, API keys excluded)', 'success');
    });

    btnImportBackup.addEventListener('click', () => backupFileInput.click());
    backupFileInput.addEventListener('change', async (e) => {
        const file = e.target.files?.[0];
        backupFileInput.value = '';
        if (!file) return;
        try {
            const parsed = JSON.parse(await file.text());
            if (parsed.activeConfig || parsed.bands) {
                audioEngine.applyPreset(parsed.activeConfig || parsed);
            } else {
                audioEngine.recordUndoImmediate();
            }
            const importedPresets = Array.isArray(parsed.savedPresets)
                ? parsed.savedPresets
                : (Array.isArray(parsed.localPresets) ? parsed.localPresets : []);
            if (importedPresets.length > 0) {
                const existing = loadLocalPresets();
                const map = new Map(existing.map((p) => [p.name.toLowerCase(), p]));
                importedPresets.forEach((p) => {
                    if (p?.name && p?.config) {
                        map.set(p.name.toLowerCase(), p);
                    }
                });
                persistLocalPresets(Array.from(map.values()).slice(0, 40));
                renderLocalPresets();
            }
            const nextTheme = parsed.themeMode || parsed.theme;
            if (nextTheme && THEME_ORDER.includes(nextTheme)) {
                applyTheme(nextTheme);
            }
            selectedBandId = audioEngine.bands[0]?.id || null;
            syncAllUI();
            showAIStatus('Restored SoundForge studio backup!', 'success');
        } catch (err) {
            showAIStatus(err.message || 'Invalid studio backup file.', 'error');
        }
    });

    // ─── Offline AutoEQ Headphone Finder Modal ────────
    function renderAutoEqResults(query) {
        const hits = typeof searchAutoEqCatalog === 'function' ? searchAutoEqCatalog(query) : [];
        if (!hits.length) {
            autoeqResultsList.innerHTML = '<p class="text-xs text-zinc-500 text-center py-4">No matching models in built-in catalog. You can also paste any AutoEQ .txt file via Import!</p>';
            return;
        }
        autoeqResultsList.innerHTML = hits.map((item, idx) => `
            <div class="p-3 rounded-xl bg-[#0a0a0f]/75 border border-white/10 flex flex-wrap items-center justify-between gap-2">
                <div class="min-w-0">
                    <div class="text-xs font-semibold text-zinc-200">${escapeHtml(item.displayName)}</div>
                    <div class="text-[11px] text-zinc-400">${escapeHtml(item.category)} • Target: ${escapeHtml(item.target)} • ${item.bands.length} filters • Preamp ${item.preamp.toFixed(1)} dB</div>
                </div>
                <div class="flex items-center gap-1.5 shrink-0">
                    <button class="btn-ghost !py-1 !px-2.5 text-[11px] active" data-aeq-post="${idx}" title="Stack onto non-destructive PostEQ layer">Stack PostEQ</button>
                    <button class="btn-primary !py-1 !px-2.5 text-[11px]" data-aeq-main="${idx}" title="Replace main EQ with this target">Load Main EQ</button>
                </div>
            </div>
        `).join('');

        autoeqResultsList.querySelectorAll('[data-aeq-post]').forEach((btn) => {
            btn.addEventListener('click', () => {
                const item = hits[parseInt(btn.dataset.aeqPost, 10)];
                if (!item) return;
                audioEngine.applyToCorrectionLayer(item.displayName, item.toDspConfig());
                syncAllUI();
                autoeqModal.classList.add('hidden');
                showAIStatus(`Stacked "${item.displayName}" into PostEQ correction layer!`, 'success');
            });
        });

        autoeqResultsList.querySelectorAll('[data-aeq-main]').forEach((btn) => {
            btn.addEventListener('click', () => {
                const item = hits[parseInt(btn.dataset.aeqMain, 10)];
                if (!item) return;
                audioEngine.applyPreset(item.toDspConfig());
                selectedBandId = audioEngine.bands[0]?.id || null;
                syncAllUI();
                autoeqModal.classList.add('hidden');
                showAIStatus(`Loaded "${item.displayName}" (${item.bands.length} bands) into Main EQ!`, 'success');
            });
        });
    }

    btnOpenAutoeq.addEventListener('click', () => {
        autoeqSearchInput.value = '';
        renderAutoEqResults('');
        autoeqModal.classList.remove('hidden');
        setTimeout(() => autoeqSearchInput.focus(), 60);
    });
    btnCloseAutoeq.addEventListener('click', () => autoeqModal.classList.add('hidden'));
    autoeqModal.addEventListener('click', (e) => {
        if (e.target === autoeqModal) autoeqModal.classList.add('hidden');
    });
    autoeqSearchInput.addEventListener('input', () => renderAutoEqResults(autoeqSearchInput.value));

    // ─── Guided L/R Ear Calibration Wizard Modal ─────
    function renderAudiogramRows() {
        const arr = calibEar === 'L' ? calibLeftDb : calibRightDb;
        agEarL.classList.toggle('active', calibEar === 'L');
        agEarR.classList.toggle('active', calibEar === 'R');
        agSlidersWrap.innerHTML = calibFreqs.map((hz, idx) => {
            const val = arr[idx];
            const isPlayingThis = activeCalibFreq === hz;
            return `
                <div class="p-2.5 rounded-xl bg-[#0a0a0f]/75 border border-white/10 space-y-1.5">
                    <div class="flex items-center justify-between gap-2">
                        <div class="flex items-center gap-2">
                            <span class="font-mono-num text-xs font-semibold text-cyan-300">${hz >= 1000 ? `${hz / 1000} kHz` : `${hz} Hz`}</span>
                            <button class="btn-ghost !py-0.5 !px-2 text-[11px] ${isPlayingThis ? 'active' : ''}" data-ag-play="${hz}">${isPlayingThis ? 'Playing...' : 'Play Tone'}</button>
                        </div>
                        <span class="font-mono-num text-xs text-zinc-200" data-ag-val="${idx}">${val >= 0 ? '+' : ''}${val.toFixed(1)} dB</span>
                    </div>
                    <input type="range" class="studio-range" data-ag-slider="${idx}" min="-6" max="15" step="0.5" value="${val}">
                </div>
            `;
        }).join('');

        agSlidersWrap.querySelectorAll('[data-ag-play]').forEach((btn) => {
            btn.addEventListener('click', async () => {
                const hz = parseInt(btn.dataset.agPlay, 10);
                await ensureAudioReady();
                activeCalibFreq = hz;
                await audioEngine.startTestSignal('sine', hz, -22, calibEar);
                visualizer.setPlaying(true);
                renderAudiogramRows();
            });
        });

        agSlidersWrap.querySelectorAll('[data-ag-slider]').forEach((slider) => {
            slider.addEventListener('input', () => {
                const idx = parseInt(slider.dataset.agSlider, 10);
                const db = parseFloat(slider.value);
                if (calibEar === 'L') calibLeftDb[idx] = db;
                else calibRightDb[idx] = db;
                const valEl = agSlidersWrap.querySelector(`[data-ag-val="${idx}"]`);
                if (valEl) valEl.textContent = `${db >= 0 ? '+' : ''}${db.toFixed(1)} dB`;
            });
        });
    }

    function closeAudiogramModal() {
        if (activeCalibFreq > 0) {
            audioEngine.stopTestSignal();
            activeCalibFreq = 0;
            visualizer.setPlaying(isPlaying || isMicActive);
        }
        audiogramModal.classList.add('hidden');
    }

    btnOpenAudiogram.addEventListener('click', () => {
        renderAudiogramRows();
        audiogramModal.classList.remove('hidden');
    });
    btnCloseAudiogram.addEventListener('click', closeAudiogramModal);
    audiogramModal.addEventListener('click', (e) => {
        if (e.target === audiogramModal) closeAudiogramModal();
    });
    agEarL.addEventListener('click', () => {
        calibEar = 'L';
        if (activeCalibFreq > 0) audioEngine.startTestSignal('sine', activeCalibFreq, -22, 'L');
        renderAudiogramRows();
    });
    agEarR.addEventListener('click', () => {
        calibEar = 'R';
        if (activeCalibFreq > 0) audioEngine.startTestSignal('sine', activeCalibFreq, -22, 'R');
        renderAudiogramRows();
    });
    agToneStop.addEventListener('click', () => {
        audioEngine.stopTestSignal();
        activeCalibFreq = 0;
        visualizer.setPlaying(isPlaying || isMicActive);
        renderAudiogramRows();
    });
    btnAgReset.addEventListener('click', () => {
        calibLeftDb = calibFreqs.map(() => 0);
        calibRightDb = calibFreqs.map(() => 0);
        renderAudiogramRows();
    });
    btnAgApply.addEventListener('click', () => {
        audioEngine.applyAudiogramCalibration(calibLeftDb, calibRightDb);
        selectedBandId = audioEngine.bands[0]?.id || null;
        closeAudiogramModal();
        syncAllUI();
        audiogramStatusPill.textContent = 'L/R Audiogram Compensation Active in EQ & Balance';
        showAIStatus('Applied L/R Ear Calibration curve + stereo offset!', 'success');
    });

    btnOpenImport.addEventListener('click', () => {
        importError.classList.add('hidden');
        importModal.classList.remove('hidden');
    });

    btnCloseImport.addEventListener('click', () => importModal.classList.add('hidden'));
    importModal.addEventListener('click', (e) => {
        if (e.target === importModal) importModal.classList.add('hidden');
    });

    importFileInput.addEventListener('change', async (e) => {
        const file = e.target.files[0];
        if (!file) return;
        importTextarea.value = await file.text();
    });

    btnApplyImport.addEventListener('click', () => {
        const raw = importTextarea.value.trim();
        importError.classList.add('hidden');
        if (!raw) {
            importError.textContent = 'Paste EqualizerAPO .txt or JSON content first.';
            importError.classList.remove('hidden');
            return;
        }
        try {
            let parsed;
            if (raw.startsWith('{')) {
                parsed = JSON.parse(raw);
            } else {
                parsed = AudioEngine.parseEqualizerAPO(raw);
            }
            audioEngine.applyPreset(parsed);
            selectedBandId = audioEngine.bands[0]?.id || null;
            syncAllUI();
            importModal.classList.add('hidden');
            showAIStatus(`Imported ${audioEngine.bands.length} parametric bands!`, 'success');
        } catch (err) {
            importError.textContent = err.message || 'Could not parse imported profile.';
            importError.classList.remove('hidden');
        }
    });

    // ─── Auth Flow ───────────────────────────────────
    function showAuthModal() {
        authModal.classList.remove('hidden');
    }

    function hideAuthModal() {
        authModal.classList.add('hidden');
        authError.classList.add('hidden');
        authForm.reset();
    }

    authModal.addEventListener('click', (e) => {
        if (e.target === authModal) hideAuthModal();
    });

    btnShowAuth.addEventListener('click', showAuthModal);

    authToggleLink.addEventListener('click', (e) => {
        e.preventDefault();
        isLoginMode = !isLoginMode;
        authTitle.textContent = isLoginMode ? 'Welcome Back' : 'Create Account';
        authSubmit.textContent = isLoginMode ? 'Sign In' : 'Sign Up';
        authToggleLink.textContent = isLoginMode ? 'Sign up' : 'Sign in';
        authToggleLink.previousSibling.textContent = isLoginMode
            ? "Don't have an account? "
            : 'Already have an account? ';
        authError.classList.add('hidden');
    });

    authForm.addEventListener('submit', async (e) => {
        e.preventDefault();
        const username = authUsername.value.trim();
        const password = authPassword.value;
        if (!username || !password) return;

        authSubmit.disabled = true;
        authError.classList.add('hidden');

        try {
            const result = isLoginMode
                ? await API.login(username, password)
                : await API.register(username, password);
            if (result.ok) {
                currentUser = result.data.user;
                updateAuthUI();
                hideAuthModal();
                loadUserPresets();
            } else {
                authError.textContent = result.data.error || 'Authentication failed';
                authError.classList.remove('hidden');
            }
        } catch {
            authError.textContent = 'Network error. Please try again.';
            authError.classList.remove('hidden');
        } finally {
            authSubmit.disabled = false;
        }
    });

    btnLogout.addEventListener('click', async () => {
        await API.logout();
        currentUser = null;
        updateAuthUI();
        loadUserPresets();
    });

    function updateAuthUI() {
        if (currentUser) {
            btnShowAuth.classList.add('hidden');
            userDisplay.classList.remove('hidden');
            userNameDisplay.textContent = currentUser.username;
            authRequired.forEach((el) => el.classList.remove('opacity-50', 'pointer-events-none'));
        } else {
            btnShowAuth.classList.remove('hidden');
            userDisplay.classList.add('hidden');
            authRequired.forEach((el) => el.classList.add('opacity-50', 'pointer-events-none'));
        }
    }

    async function checkSession() {
        try {
            const res = await API.checkSession();
            if (res.ok && res.data.authenticated) {
                currentUser = res.data.user;
                updateAuthUI();
                loadUserPresets();
                return;
            }
        } catch { }
        updateAuthUI();
    }

    // ─── PWA Registration & Install Prompt ───────────
    if ('serviceWorker' in navigator) {
        navigator.serviceWorker.register('./sw.js').catch(() => { });
    }

    window.addEventListener('beforeinstallprompt', (e) => {
        e.preventDefault();
        deferredInstallPrompt = e;
        btnInstallPWA.classList.remove('hidden');
    });

    btnInstallPWA.addEventListener('click', async () => {
        if (!deferredInstallPrompt) return;
        deferredInstallPrompt.prompt();
        await deferredInstallPrompt.userChoice;
        deferredInstallPrompt = null;
        btnInstallPWA.classList.add('hidden');
    });

    // ─── Initialize App ──────────────────────────────
    applyTheme(themeMode);
    renderBuiltinPresets();
    renderLocalPresets();
    populateAiConfigForm();
    renderAiChatState();
    syncAllUI();
    checkSession();
    visualizer.start();
    requestAnimationFrame(meterTick);
});
