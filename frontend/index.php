<?php session_start(); ?>
<!-- SoundForge EQ — Studio DSP & AI Web Studio -->
<!-- Copyright © 2026 Tausifonly001 — All Rights Reserved. -->
<!DOCTYPE html>
<html lang="en" class="dark" data-theme="cyanSlate">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover">
    <meta name="theme-color" content="#0b0f17">
    <meta name="mobile-web-app-capable" content="yes">
    <meta name="apple-mobile-web-app-capable" content="yes">
    <meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
    <meta name="author" content="Tausifonly001">
    <meta name="copyright" content="Copyright © 2026 Tausifonly001. All Rights Reserved.">
    <meta name="description" content="SoundForge EQ — 32-bit Web Audio 31-band parametric EQ, PostEQ headphone stack, 3-band multiband compressor, and BYOK AI Sound Tuner Studio.">
    <title>SoundForge EQ — 32-Bit Studio DSP &amp; AI</title>

    <!-- PWA Manifest & Icons -->
    <link rel="manifest" href="manifest.json">
    <link rel="icon" type="image/svg+xml" href="assets/img/icon.svg">
    <link rel="apple-touch-icon" href="assets/img/icon.svg">

    <!-- Tailwind CSS v4 CDN -->
    <script src="https://cdn.jsdelivr.net/npm/@tailwindcss/browser@4"></script>
    <style type="text/tailwindcss">
        @custom-variant dark (&:where(.dark, .dark *));
    </style>

    <!-- GSAP -->
    <script src="https://cdn.jsdelivr.net/npm/gsap@3.12/dist/gsap.min.js"></script>

    <!-- Custom Styles -->
    <link rel="stylesheet" href="assets/css/style.css">
</head>
<body class="antialiased" style="background-color: var(--bg-primary); color: var(--text-primary);">

    <!-- ═══ HEADER & ENGINE STATUS BAR ═════════════════ -->
    <header class="logo-section relative z-20">
        <nav class="max-w-7xl mx-auto px-4 sm:px-6 py-4 flex flex-wrap items-center justify-between gap-3">
            <!-- Brand -->
            <div class="flex items-center gap-3">
                <div class="logo-icon w-10 h-10 rounded-xl bg-gradient-to-br from-cyan-400 via-sky-500 to-indigo-600 flex items-center justify-center shrink-0">
                    <svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="white" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">
                        <path d="M2 12h3l3-7 4 14 3-9 2 4h5"/>
                    </svg>
                </div>
                <div>
                    <div class="flex items-center gap-2">
                        <h1 class="logo-text text-lg sm:text-xl font-bold tracking-tight">SoundForge EQ</h1>
                        <span id="header-sr-pill" class="header-sr-badge text-[10px] font-mono-num px-2 py-0.5 rounded-full bg-cyan-500/15 text-cyan-300 border border-cyan-500/30">32-BIT • 48 kHz</span>
                    </div>
                    <p class="text-[0.65rem] text-zinc-500 tracking-wider uppercase">Independent Studio • &copy; 2026 Tausifonly001</p>
                </div>
            </div>

            <!-- Master Engine Controls + Theme + AI Chat + Copyright -->
            <div class="flex flex-wrap items-center gap-1.5 sm:gap-2">
                <!-- Undo / Redo -->
                <div class="flex items-center bg-[#0a0a0f]/75 border border-white/10 rounded-lg p-0.5">
                    <button id="btn-undo" class="px-2 py-1 text-xs font-mono-num rounded-md text-zinc-400 hover:text-white disabled:opacity-35 transition" title="Undo last DSP tweak" disabled>&#8630; Undo</button>
                    <button id="btn-redo" class="px-2 py-1 text-xs font-mono-num rounded-md text-zinc-400 hover:text-white disabled:opacity-35 transition" title="Redo DSP tweak" disabled>Redo &#8631;</button>
                </div>

                <!-- Master Bypass -->
                <button id="btn-master-bypass" class="btn-ghost text-xs" title="Bypass all SoundForge DSP for instant dry/wet comparison">
                    <span class="w-2 h-2 rounded-full bg-emerald-400" id="bypass-dot"></span>
                    <span id="bypass-label">DSP Active</span>
                </button>

                <!-- A / B Snapshot Switch -->
                <div class="flex items-center bg-[#0a0a0f]/75 border border-white/10 rounded-lg p-0.5">
                    <button id="btn-slot-a" class="px-2.5 py-1 text-xs font-mono-num rounded-md bg-indigo-500/25 text-white transition" title="Active A slot (double-click to overwrite snapshot)">A</button>
                    <button id="btn-slot-b" class="px-2.5 py-1 text-xs font-mono-num rounded-md text-zinc-400 hover:text-white transition" title="Switch to B snapshot (double-click to store current into B)">B</button>
                </div>

                <!-- Theme Cycle -->
                <button id="btn-theme-cycle" class="btn-ghost text-xs" title="Switch Studio Theme (Cyan-Slate / AMOLED / Daylight)">
                    <span id="theme-label">Cyan-Slate</span>
                </button>

                <!-- AI Chatbot Jump -->
                <button id="btn-jump-ai" class="btn-ghost text-xs active" title="Jump to AI Sound Tuner Chatbot">
                    AI Tuner
                </button>

                <!-- Keyboard Shortcuts -->
                <button id="btn-open-shortcuts" class="btn-ghost text-xs font-mono-num" title="Keyboard shortcuts (?)">
                    ?
                </button>

                <!-- Support the Developer (Optional) -->
                <button id="btn-open-support" class="btn-ghost text-xs" title="Voluntary Support the Developer (Optional)">
                    Support
                </button>

                <!-- About & Copyright -->
                <button id="btn-open-about" class="btn-ghost text-xs" title="Copyright & Studio Info">
                    &copy; Info
                </button>

                <!-- PWA Install -->
                <button id="btn-install-pwa" class="btn-ghost text-xs hidden">
                    Install App
                </button>

                <!-- Auth (Optional PHP Cloud Sync) -->
                <button id="btn-show-auth" class="btn-ghost text-xs" title="Optional PHP/MySQL Cloud Sync">
                    Cloud Sync
                </button>
                <div id="user-display" class="hidden flex items-center gap-2">
                    <div class="flex items-center gap-2 px-2.5 py-1 rounded-lg bg-[#1a1a2e] border border-white/10">
                        <span id="user-name" class="text-xs font-medium text-zinc-200"></span>
                    </div>
                    <button id="btn-logout" class="btn-ghost text-xs">Logout</button>
                </div>
            </div>
        </nav>
        <div class="h-px bg-gradient-to-r from-transparent via-cyan-500/35 to-transparent"></div>
        <!-- Live Interactive Mastering Signal Chain Strip -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 pt-2.5 pb-1">
            <div id="signal-chain-strip" class="signal-chain-strip" aria-label="DSP signal flow">
                <button type="button" class="chain-node" data-chain-stage="src" data-jump-target="source-tabs" title="Active Audio Source"><span class="chain-led active"></span><span>SRC</span></button>
                <span class="chain-arrow">&rsaquo;</span>
                <button type="button" class="chain-node" data-chain-stage="preamp" data-jump-target="preamp-slider" title="Preamp Headroom"><span class="chain-led active"></span><span>PRE</span></button>
                <span class="chain-arrow">&rsaquo;</span>
                <button type="button" class="chain-node" data-chain-stage="eq" data-jump-tab="eq" title="Stage 1 Parametric PreEQ"><span class="chain-led active"></span><span>PreEQ</span></button>
                <span class="chain-arrow">&rsaquo;</span>
                <button type="button" class="chain-node" data-chain-stage="posteq" data-jump-tab="eq" title="Stage 2 Headphone PostEQ"><span class="chain-led"></span><span>PostEQ</span></button>
                <span class="chain-arrow">&rsaquo;</span>
                <button type="button" class="chain-node" data-chain-stage="tone" data-jump-tab="spatial" title="Sub-Rumble, Bass Shelf, Air &amp; Warmth"><span class="chain-led"></span><span>TONE</span></button>
                <span class="chain-arrow">&rsaquo;</span>
                <button type="button" class="chain-node" data-chain-stage="comp" data-jump-tab="dynamics" title="Master Dynamics Compressor"><span class="chain-led"></span><span>COMP</span></button>
                <span class="chain-arrow">&rsaquo;</span>
                <button type="button" class="chain-node" data-chain-stage="mbc" data-jump-tab="dynamics" title="3-Band Multiband Compressor"><span class="chain-led"></span><span>MBC</span></button>
                <span class="chain-arrow">&rsaquo;</span>
                <button type="button" class="chain-node" data-chain-stage="stereo" data-jump-tab="spatial" title="Mid-Side Stereo &amp; Crossfeed"><span class="chain-led"></span><span>M/S</span></button>
                <span class="chain-arrow">&rsaquo;</span>
                <button type="button" class="chain-node" data-chain-stage="reverb" data-jump-tab="spatial" title="Spatial IR Ambience"><span class="chain-led"></span><span>REV</span></button>
                <span class="chain-arrow">&rsaquo;</span>
                <button type="button" class="chain-node" data-chain-stage="limiter" data-jump-tab="dynamics" title="Brickwall Safety Limiter"><span class="chain-led active"></span><span>LIM</span></button>
                <span class="chain-arrow">&rsaquo;</span>
                <button type="button" class="chain-node" data-chain-stage="out" data-jump-target="output-slider" title="Master Output Gain"><span class="chain-led active"></span><span>OUT</span></button>
            </div>
        </div>
    </header>

    <!-- ═══ MAIN WORKSPACE ═════════════════════════════ -->
    <main class="max-w-7xl mx-auto px-4 sm:px-6 py-5 space-y-5">

        <!-- ─── TOP ROW: AUDIO SOURCE + MASTER METERS ── -->
        <div class="grid grid-cols-1 lg:grid-cols-12 gap-5">

            <!-- Audio Source & Transport -->
            <section class="player-section glass-card p-5 lg:col-span-8 space-y-4">
                <div class="flex flex-wrap items-center justify-between gap-3">
                    <div class="section-title">Independent Audio Source</div>
                    <div class="studio-tabs" id="source-tabs">
                        <button class="studio-tab active" data-source-tab="file">Files &amp; Queue</button>
                        <button class="studio-tab" data-source-tab="stream">Stream URL</button>
                        <button class="studio-tab" data-source-tab="mic">Live Mic / Line-In</button>
                        <button class="studio-tab" data-source-tab="test">Test Lab</button>
                    </div>
                </div>

                <!-- Source Pane: Files -->
                <div id="source-pane-file" class="space-y-3">
                    <div id="file-drop-zone" class="drop-zone">
                        <div class="flex flex-col sm:flex-row items-center justify-center gap-2 pointer-events-none">
                            <svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" class="text-indigo-400">
                                <path d="M21 15v4a2 2 0 01-2 2H5a2 2 0 01-2-2v-4"/><polyline points="17 8 12 3 7 8"/><line x1="12" y1="3" x2="12" y2="15"/>
                            </svg>
                            <p class="text-xs sm:text-sm text-zinc-300">Drop audio files or <span class="text-purple-400 font-medium">tap to browse</span> (MP3, WAV, FLAC, OGG, M4A)</p>
                        </div>
                        <input type="file" id="file-input" accept="audio/*" multiple class="hidden">
                    </div>

                    <div id="track-queue-wrap" class="hidden max-h-28 overflow-y-auto space-y-1 pr-1"></div>
                </div>

                <!-- Source Pane: Stream URL -->
                <div id="source-pane-stream" class="hidden space-y-2">
                    <div class="flex flex-col sm:flex-row gap-2">
                        <input type="url" id="stream-url-input" class="ai-input flex-1" placeholder="https://example.com/audio.mp3 (CORS-enabled audio stream)">
                        <button id="btn-load-stream" class="btn-primary text-xs whitespace-nowrap">Load Stream</button>
                    </div>
                    <p id="stream-status" class="text-xs text-zinc-500">Remote URLs require server CORS headers for 32-bit Web Audio DSP inspection.</p>
                </div>

                <!-- Source Pane: Live Mic / Line-In -->
                <div id="source-pane-mic" class="hidden space-y-3">
                    <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
                        <div>
                            <label class="block text-xs text-zinc-400 mb-1">Input Device</label>
                            <select id="mic-device-select" class="ai-input text-xs">
                                <option value="">Default Audio Input</option>
                            </select>
                        </div>
                        <div>
                            <div class="flex justify-between text-xs mb-1">
                                <span class="text-zinc-400">Input Gain</span>
                                <span id="mic-gain-val" class="font-mono-num text-purple-300">100%</span>
                            </div>
                            <input type="range" id="mic-gain-slider" class="studio-range" min="0" max="250" value="100">
                        </div>
                    </div>
                    <div class="flex flex-wrap items-center justify-between gap-3 pt-1">
                        <label class="flex items-center gap-2 text-xs text-zinc-300 cursor-pointer">
                            <span class="toggle-switch">
                                <input type="checkbox" id="mic-raw-mode" checked>
                                <span class="toggle-track"></span>
                            </span>
                            <span>Bypass OS Voice Processing (AGC / NR / Echo OFF)</span>
                        </label>
                        <button id="btn-toggle-mic" class="btn-primary text-xs">Start Live Input</button>
                    </div>
                    <p id="mic-status" class="text-[11px] text-amber-300/80">Tip: Use headphones before enabling live monitoring to prevent acoustic feedback.</p>
                </div>

                <!-- Source Pane: Test Lab -->
                <div id="source-pane-test" class="hidden space-y-3">
                    <div class="flex flex-wrap items-center gap-2">
                        <button class="btn-ghost text-xs test-signal-btn" data-test="pink">Pink Noise</button>
                        <button class="btn-ghost text-xs test-signal-btn" data-test="white">White Noise</button>
                        <button class="btn-ghost text-xs test-signal-btn" data-test="sine">Sine Tone</button>
                        <button class="btn-ghost text-xs test-signal-btn" data-test="sweep">20Hz–20kHz Sweep</button>
                        <button id="btn-stop-test" class="btn-ghost text-xs danger-hover">Stop Test</button>
                    </div>
                    <div class="flex items-center gap-3">
                        <span class="text-xs text-zinc-400 whitespace-nowrap">Sine Freq</span>
                        <input type="range" id="test-freq-slider" class="studio-range" min="0" max="1000" value="566">
                        <span id="test-freq-val" class="font-mono-num text-xs text-purple-300 w-16 text-right">1000 Hz</span>
                    </div>
                </div>

                <!-- Hidden HTML Audio Element -->
                <audio id="audio-player" preload="auto" crossorigin="anonymous"></audio>

                <!-- Transport & Scrubbing Bar -->
                <div class="pt-2 border-t border-white/5 space-y-3">
                    <div class="flex items-center justify-between gap-2 text-xs">
                        <span id="file-name" class="text-purple-300 font-medium truncate">No track loaded — drag audio or test with Pink Noise</span>
                        <span id="time-display" class="font-mono-num text-zinc-400 shrink-0">00:00 / 00:00</span>
                    </div>

                    <input type="range" id="seek-slider" class="studio-range" min="0" max="1000" value="0" disabled>

                    <div class="flex flex-wrap items-center justify-between gap-3">
                        <div class="flex items-center gap-2">
                            <button id="btn-prev" class="btn-transport" title="Previous Track">
                                <svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 24 24" fill="currentColor"><path d="M6 6h2v12H6zm3.5 6l8.5 6V6z"/></svg>
                            </button>
                            <button id="btn-stop" class="btn-transport" title="Stop">
                                <svg xmlns="http://www.w3.org/2000/svg" width="15" height="15" viewBox="0 0 24 24" fill="currentColor"><rect x="6" y="6" width="12" height="12" rx="2"/></svg>
                            </button>
                            <button id="btn-play" class="btn-transport play-btn" title="Play / Pause">
                                <span class="play-icon">
                                    <svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24" fill="white"><polygon points="6 3 20 12 6 21 6 3"/></svg>
                                </span>
                                <span class="pause-icon hidden">
                                    <svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24" fill="white"><rect x="6" y="4" width="4" height="16" rx="1"/><rect x="14" y="4" width="4" height="16" rx="1"/></svg>
                                </span>
                            </button>
                            <button id="btn-next" class="btn-transport" title="Next Track">
                                <svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 24 24" fill="currentColor"><path d="M6 18l8.5-6L6 6v12zM16 6v12h2V6h-2z"/></svg>
                            </button>
                            <button id="btn-loop" class="btn-ghost text-xs ml-1" title="Loop current track">Loop</button>
                        </div>

                        <!-- Independent Playback Speed / Pitch -->
                        <div class="flex items-center gap-3 bg-[#0a0a0f]/70 border border-white/10 rounded-xl px-3 py-1.5">
                            <div class="flex items-center gap-2">
                                <span class="text-[11px] text-zinc-400">Speed</span>
                                <input type="range" id="speed-slider" class="studio-range !w-20" min="0.5" max="2.0" step="0.05" value="1.0">
                                <span id="speed-val" class="font-mono-num text-xs text-indigo-300 w-9">1.00x</span>
                            </div>
                            <label class="flex items-center gap-1.5 text-[11px] text-zinc-400 cursor-pointer" title="Lock pitch when changing speed, or uncheck for analog tape varispeed">
                                <input type="checkbox" id="preserve-pitch-toggle" checked class="accent-indigo-500">
                                <span>Lock Pitch</span>
                            </label>
                        </div>
                    </div>
                </div>
            </section>

            <!-- Master Gain Staging & Real-Time dBFS Meters -->
            <section class="glass-card p-5 lg:col-span-4 flex flex-col justify-between space-y-4">
                <div class="flex items-center justify-between">
                    <div class="section-title">Master &amp; Gain Staging</div>
                    <button id="btn-reset-all-dsp" class="btn-ghost text-[11px] danger-hover">Reset All</button>
                </div>

                <!-- Preamp -->
                <div class="space-y-1.5">
                    <div class="flex justify-between text-xs">
                        <span class="text-zinc-300 font-medium">Preamp Headroom</span>
                        <span id="preamp-val" class="font-mono-num text-purple-300">0.0 dB</span>
                    </div>
                    <input type="range" id="preamp-slider" class="studio-range" min="-24" max="24" step="0.1" value="0">
                    <div class="flex justify-between text-[10px] text-zinc-500 font-mono-num">
                        <span>-24 dB</span><span>0 dB</span><span>+24 dB</span>
                    </div>
                </div>

                <!-- Master Output Gain -->
                <div class="space-y-1.5">
                    <div class="flex justify-between text-xs">
                        <span class="text-zinc-300 font-medium">Master Output Boost</span>
                        <span id="output-val" class="font-mono-num text-indigo-300">100% (0.0 dB)</span>
                    </div>
                    <input type="range" id="output-slider" class="studio-range" min="0" max="200" step="1" value="100">
                    <div class="flex justify-between text-[10px] text-zinc-500 font-mono-num">
                        <span>0%</span><span>100%</span><span>200% (+6dB)</span>
                    </div>
                </div>

                <!-- Live Peak / RMS dBFS Meters & Phase Correlation -->
                <div class="p-3 rounded-xl studio-inset space-y-2.5">
                    <div class="flex items-center justify-between text-[11px]">
                        <span class="font-medium" style="color: var(--text-primary);">Output Meters (dBFS)</span>
                        <span class="text-[10px]" style="color: var(--text-dim);">Peak / RMS • Click LED to clear</span>
                    </div>
                    <div class="flex items-center gap-2">
                        <span class="font-mono-num text-[11px] w-3" style="color: var(--text-muted);">L</span>
                        <div class="meter-track flex-1">
                            <div id="meter-l" class="meter-fill"></div>
                            <div id="meter-rms-l" class="meter-rms-fill"></div>
                            <div id="meter-hold-l" class="meter-peak-hold"></div>
                        </div>
                        <span id="meter-l-db" class="font-mono-num text-[11px] w-11 text-right" style="color: var(--text-muted);">-∞</span>
                        <button id="clip-led-l" class="clip-led" title="Left Clip Hold — click to clear"></button>
                    </div>
                    <div class="flex items-center gap-2">
                        <span class="font-mono-num text-[11px] w-3" style="color: var(--text-muted);">R</span>
                        <div class="meter-track flex-1">
                            <div id="meter-r" class="meter-fill"></div>
                            <div id="meter-rms-r" class="meter-rms-fill"></div>
                            <div id="meter-hold-r" class="meter-peak-hold"></div>
                        </div>
                        <span id="meter-r-db" class="font-mono-num text-[11px] w-11 text-right" style="color: var(--text-muted);">-∞</span>
                        <button id="clip-led-r" class="clip-led" title="Right Clip Hold — click to clear"></button>
                    </div>
                    <div class="meter-scale pl-5 pr-16">
                        <span>-60</span><span>-48</span><span>-36</span><span>-24</span><span>-12</span><span>0</span>
                    </div>
                    <div class="flex items-center gap-2 pt-1.5 border-t border-white/5">
                        <span class="text-[10px] font-mono-num uppercase tracking-wider w-10" style="color: var(--text-dim);">Phase</span>
                        <div class="corr-track flex-1">
                            <div class="corr-center"></div>
                            <div id="corr-marker" class="corr-marker"></div>
                        </div>
                        <span id="corr-val" class="font-mono-num text-[10px] w-11 text-right" style="color: var(--text-muted);">0.00</span>
                    </div>
                    <div class="flex items-center justify-between gap-2 text-[11px] pt-1.5 border-t border-white/5">
                        <span style="color: var(--text-muted);">Limiter (-0.5 dBFS)</span>
                        <div class="gr-track flex-1 max-w-20" title="Limiter gain reduction">
                            <div id="limiter-gr-fill" class="gr-fill"></div>
                        </div>
                        <label class="flex items-center gap-2 cursor-pointer">
                        <span class="font-mono-num text-[10px] text-zinc-500 whitespace-nowrap" id="limiter-gr-text">0.0 dB GR</span>
                            <span class="toggle-switch">
                                <input type="checkbox" id="limiter-toggle" checked>
                                <span class="toggle-track"></span>
                            </span>
                        </label>
                    </div>
                </div>
            </section>
        </div>

        <!-- ─── INTERACTIVE PARAMETRIC CURVE & SPECTRUM ── -->
        <section class="visualizer-section glass-card p-3 sm:p-4 space-y-2.5">
            <div class="flex flex-wrap items-center justify-between gap-2 px-1">
                <div class="flex flex-wrap items-center gap-3">
                    <div class="section-title">Real-Time Response &amp; Analyzer</div>
                    <div class="viz-legend items-center gap-2.5">
                        <span class="viz-legend-item"><span class="viz-legend-dot dot-pre"></span>Pre</span>
                        <span class="viz-legend-item"><span class="viz-legend-dot dot-post"></span>Post</span>
                        <span class="viz-legend-item"><span class="viz-legend-dot dot-eq"></span>PreEQ</span>
                        <span class="viz-legend-item"><span class="viz-legend-dot dot-posteq"></span>PostEQ</span>
                        <span class="viz-legend-item"><span class="viz-legend-dot dot-tone"></span>Tone</span>
                    </div>
                </div>
                <div class="flex flex-wrap items-center gap-2">
                    <div id="viz-extra-controls" class="flex items-center gap-1">
                        <button type="button" id="btn-viz-pre" class="viz-chip active" title="Toggle Pre-DSP input ghost FFT trace">PRE</button>
                        <button type="button" id="btn-viz-hold" class="viz-chip active" title="Toggle falling Peak-Hold spectrum trace">HOLD</button>
                        <select id="viz-db-scale" class="viz-scale-select" title="Vertical dB display range">
                            <option value="12">±12 dB</option>
                            <option value="18">±18 dB</option>
                            <option value="24" selected>±24 dB</option>
                        </select>
                    </div>
                    <div class="studio-tabs" id="viz-mode-tabs">
                        <button class="studio-tab active" data-viz-mode="curve">EQ + FFT</button>
                        <button class="studio-tab" data-viz-mode="bars">Bars</button>
                        <button class="studio-tab" data-viz-mode="scope">Scope</button>
                        <button class="studio-tab" data-viz-mode="vector">Vectorscope</button>
                    </div>
                </div>
            </div>
            <div class="visualizer-wrap">
                <canvas id="visualizer-canvas"></canvas>
            </div>
            <div class="flex flex-wrap items-center justify-between gap-2 px-1 text-[10px] font-mono-num" style="color: var(--text-dim);">
                <span id="viz-hint-text">Drag nodes for Freq/Gain • Scroll wheel for Q • Double-click canvas to add band</span>
                <span>Press <kbd class="kbd-key">?</kbd> for studio shortcuts</span>
            </div>
        </section>

        <!-- ─── MULTI-MODULE DSP CONSOLE ───────────────── -->
        <section class="eq-section glass-card p-5 space-y-4">
            <div class="flex flex-wrap items-center justify-between gap-3">
                <div class="studio-tabs" id="dsp-rack-tabs">
                    <button class="studio-tab active" data-dsp-tab="eq">Parametric EQ</button>
                    <button class="studio-tab" data-dsp-tab="dynamics">Dynamics &amp; Limiter</button>
                    <button class="studio-tab" data-dsp-tab="spatial">Stereo, Spatial &amp; Tone</button>
                </div>

                <div class="flex flex-wrap items-center gap-2" id="eq-toolbar">
                    <div class="studio-tabs" id="console-mode-tabs">
                        <button class="studio-tab" data-console-mode="band7">7-Band</button>
                        <button class="studio-tab active" data-console-mode="band10">10-Band</button>
                        <button class="studio-tab" data-console-mode="band12">12-Band</button>
                        <button class="studio-tab" data-console-mode="band31">31-Band ISO</button>
                        <button class="studio-tab" data-console-mode="custom">Custom</button>
                    </div>
                    <button id="btn-eq-view-mode" class="btn-ghost text-xs">Show Vertical Faders</button>
                    <button id="btn-add-band" class="btn-ghost text-xs">+ Add Band</button>
                    <button id="btn-auto-preamp" class="btn-ghost text-xs" title="Auto-compensate preamp for maximum EQ peak">Auto Preamp</button>
                    <span id="eq-peak-pill" class="text-[11px] font-mono-num px-2 py-1 rounded-lg bg-cyan-500/10 text-cyan-300 border border-cyan-500/25">Peak +0.0 dB</span>
                    <button id="btn-reset-eq" class="btn-ghost text-xs">Reset Flat</button>
                </div>
            </div>

            <!-- TAB 1: PARAMETRIC EQ -->
            <div id="dsp-pane-eq" class="space-y-4">
                <!-- Dual-Stage PostEQ Correction Layer Pill -->
                <div id="posteq-banner" class="hidden flex flex-wrap items-center justify-between gap-2 p-2.5 rounded-xl bg-emerald-500/10 border border-emerald-500/30">
                    <div class="flex items-center gap-2">
                        <span class="posteq-pill" id="posteq-label">PostEQ Active</span>
                        <span class="text-xs text-zinc-400">Dual-stage headphone target stack runs after your main EQ.</span>
                    </div>
                    <div class="flex items-center gap-2">
                        <button id="btn-toggle-posteq" class="btn-ghost text-xs active">Enabled</button>
                        <button id="btn-clear-posteq" class="btn-ghost text-xs danger-hover">Clear PostEQ</button>
                    </div>
                </div>

                <!-- Band Selector Pills -->
                <div id="band-pills" class="flex flex-wrap gap-1.5"></div>

                <!-- Selected Band Precision Editor -->
                <div id="band-inspector" class="p-4 rounded-xl bg-[#0a0a0f]/75 border border-white/10 space-y-4">
                    <div class="flex flex-wrap items-center justify-between gap-2">
                        <div class="flex items-center gap-2">
                            <span id="inspector-band-badge" class="font-mono-num text-xs font-semibold px-2.5 py-1 rounded-md bg-indigo-500/20 text-indigo-300 border border-indigo-500/30">Band 1</span>
                            <select id="band-type-select" class="ai-input !w-auto !py-1.5 text-xs">
                                <option value="peaking">Peaking (Bell)</option>
                                <option value="lowshelf">Low Shelf</option>
                                <option value="highshelf">High Shelf</option>
                                <option value="highpass">High Pass (HPF)</option>
                                <option value="lowpass">Low Pass (LPF)</option>
                                <option value="bandpass">Band Pass</option>
                                <option value="notch">Notch Cut</option>
                                <option value="allpass">All Pass</option>
                            </select>
                        </div>

                        <div class="flex items-center gap-2">
                            <button id="btn-band-enable" class="btn-ghost text-xs active">Enabled</button>
                            <button id="btn-band-solo" class="btn-ghost text-xs">Solo Band</button>
                            <button id="btn-band-delete" class="btn-ghost text-xs danger-hover">Delete</button>
                        </div>
                    </div>

                    <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
                        <!-- Frequency -->
                        <div class="space-y-1.5">
                            <div class="flex items-center justify-between text-xs">
                                <span class="text-zinc-400">Frequency (20–20k Hz)</span>
                                <div class="flex items-center gap-1">
                                    <input type="number" id="band-freq-num" class="ai-input !w-20 !py-1 !px-2 text-xs font-mono-num text-right" min="20" max="20000" step="1">
                                    <span class="text-[11px] text-zinc-500">Hz</span>
                                </div>
                            </div>
                            <input type="range" id="band-freq-slider" class="studio-range" min="0" max="1000" value="500">
                        </div>

                        <!-- Gain -->
                        <div class="space-y-1.5">
                            <div class="flex items-center justify-between text-xs">
                                <span class="text-zinc-400">Gain (-24 to +24 dB)</span>
                                <div class="flex items-center gap-1">
                                    <input type="number" id="band-gain-num" class="ai-input !w-20 !py-1 !px-2 text-xs font-mono-num text-right" min="-24" max="24" step="0.1">
                                    <span class="text-[11px] text-zinc-500">dB</span>
                                </div>
                            </div>
                            <input type="range" id="band-gain-slider" class="studio-range" min="-24" max="24" step="0.1" value="0">
                        </div>

                        <!-- Q Factor -->
                        <div class="space-y-1.5">
                            <div class="flex items-center justify-between text-xs">
                                <span class="text-zinc-400">Q / Bandwidth (0.1–18)</span>
                                <div class="flex items-center gap-1">
                                    <input type="number" id="band-q-num" class="ai-input !w-20 !py-1 !px-2 text-xs font-mono-num text-right" min="0.1" max="18" step="0.01">
                                    <span class="text-[11px] text-zinc-500">Q</span>
                                </div>
                            </div>
                            <input type="range" id="band-q-slider" class="studio-range" min="0" max="1000" value="444">
                        </div>
                    </div>
                </div>

                <!-- Optional Vertical Graphic Faders Bank -->
                <div id="vertical-faders-wrap" class="hidden pt-2">
                    <div id="eq-sliders" class="flex items-start justify-start sm:justify-between gap-2 overflow-x-auto pb-2"></div>
                </div>
            </div>

            <!-- TAB 2: DYNAMICS & PROTECTION -->
            <div id="dsp-pane-dynamics" class="hidden grid grid-cols-1 lg:grid-cols-2 gap-5">
                <!-- Studio Compressor -->
                <div class="p-4 rounded-xl bg-[#0a0a0f]/75 border border-white/10 space-y-4">
                    <div class="flex items-center justify-between">
                        <div>
                            <h3 class="text-sm font-semibold text-zinc-100">Master Dynamics Compressor</h3>
                            <p class="text-xs text-zinc-500">Shape transient punch or tame dynamic peaks</p>
                        </div>
                        <div class="flex items-center gap-2.5 shrink-0">
                            <div class="gr-track comp-gr-track w-16" title="Compressor gain reduction">
                                <div id="comp-gr-fill" class="gr-fill"></div>
                            </div>
                            <span id="comp-gr-text" class="font-mono-num text-xs text-cyan-300 whitespace-nowrap min-w-[4.5rem] text-right">0.0 dB GR</span>
                            <label class="toggle-switch">
                                <input type="checkbox" id="comp-enabled">
                                <span class="toggle-track"></span>
                            </label>
                        </div>
                    </div>

                    <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Threshold</span><span id="comp-threshold-val" class="font-mono-num text-zinc-200">-18.0 dB</span></div>
                            <input type="range" id="comp-threshold" class="studio-range" min="-60" max="0" step="0.5" value="-18">
                        </div>
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Ratio</span><span id="comp-ratio-val" class="font-mono-num text-zinc-200">3.5:1</span></div>
                            <input type="range" id="comp-ratio" class="studio-range" min="1" max="20" step="0.5" value="3.5">
                        </div>
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Knee</span><span id="comp-knee-val" class="font-mono-num text-zinc-200">12 dB</span></div>
                            <input type="range" id="comp-knee" class="studio-range" min="0" max="40" step="1" value="12">
                        </div>
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Makeup Gain</span><span id="comp-makeup-val" class="font-mono-num text-zinc-200">0.0 dB</span></div>
                            <input type="range" id="comp-makeup" class="studio-range" min="-12" max="24" step="0.5" value="0">
                        </div>
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Attack</span><span id="comp-attack-val" class="font-mono-num text-zinc-200">10 ms</span></div>
                            <input type="range" id="comp-attack" class="studio-range" min="1" max="500" step="1" value="10">
                        </div>
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Release</span><span id="comp-release-val" class="font-mono-num text-zinc-200">250 ms</span></div>
                            <input type="range" id="comp-release" class="studio-range" min="20" max="1000" step="10" value="250">
                        </div>
                    </div>
                </div>

                <!-- Safety Limiter Info & Headroom Freedom -->
                <div class="p-4 rounded-xl bg-[#0a0a0f]/75 border border-white/10 space-y-4 flex flex-col justify-between">
                    <div class="space-y-2">
                        <div class="flex items-center justify-between">
                            <h3 class="text-sm font-semibold text-zinc-100">Brickwall Safety Limiter (-0.5 dBFS)</h3>
                            <span id="limiter-status-pill" class="text-[11px] font-mono-num px-2 py-0.5 rounded bg-emerald-500/15 text-emerald-300 border border-emerald-500/30">PROTECTED</span>
                        </div>
                        <p class="text-xs text-zinc-400 leading-relaxed">
                            Unlike phone operating systems that silently compress and limit your audio behind the scenes, SoundForge lets you decide. Keep the Safety Limiter ON to catch digital overs during heavy +24 dB boosts, or toggle it OFF in the Master panel for completely raw, un-limited signal processing.
                        </p>
                    </div>
                    <div class="p-3 rounded-lg bg-indigo-500/10 border border-indigo-500/20 text-xs text-indigo-200">
                        32-Bit Floating-Point Internal Headroom: EQ, PostEQ, Multiband Dynamics, and Preamp stages process at full floating-point precision before reaching your DAC.
                    </div>
                </div>

                <!-- 3-Band Multiband Compressor + Adjustable Crossovers -->
                <div class="lg:col-span-2 p-4 rounded-xl bg-[#0a0a0f]/75 border border-white/10 space-y-4">
                    <div class="flex flex-wrap items-center justify-between gap-3">
                        <div>
                            <h3 class="text-sm font-semibold text-zinc-100">3-Band Multiband Compressor (MBC)</h3>
                            <p class="text-xs text-zinc-500">Split signal via Linkwitz-style 24dB/oct crossovers to control sub-bass, vocals, and air independently</p>
                        </div>
                        <label class="toggle-switch">
                            <input type="checkbox" id="mbc-enabled">
                            <span class="toggle-track"></span>
                        </label>
                    </div>

                    <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 pt-1">
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Low &harr; Mid Crossover</span><span id="mbc-xover-low-val" class="font-mono-num text-cyan-300">220 Hz</span></div>
                            <input type="range" id="mbc-xover-low" class="studio-range" min="60" max="500" step="5" value="220">
                        </div>
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Mid &harr; High Crossover</span><span id="mbc-xover-high-val" class="font-mono-num text-cyan-300">2600 Hz</span></div>
                            <input type="range" id="mbc-xover-high" class="studio-range" min="800" max="6000" step="50" value="2600">
                        </div>
                    </div>

                    <div class="grid grid-cols-1 md:grid-cols-3 gap-3">
                        <div class="mbc-band-card space-y-2.5">
                            <div class="flex items-center justify-between">
                                <span class="text-xs font-semibold text-cyan-300">Sub &amp; Bass</span>
                                <label class="toggle-switch"><input type="checkbox" id="mbc-b0-enabled" checked><span class="toggle-track"></span></label>
                            </div>
                            <div>
                                <div class="flex justify-between text-[11px] mb-1"><span class="text-zinc-400">Threshold</span><span id="mbc-b0-threshold-val" class="font-mono-num">-18.0 dB</span></div>
                                <input type="range" id="mbc-b0-threshold" class="studio-range" min="-48" max="0" step="0.5" value="-18">
                            </div>
                            <div>
                                <div class="flex justify-between text-[11px] mb-1"><span class="text-zinc-400">Ratio</span><span id="mbc-b0-ratio-val" class="font-mono-num">2.5:1</span></div>
                                <input type="range" id="mbc-b0-ratio" class="studio-range" min="1" max="12" step="0.5" value="2.5">
                            </div>
                            <div>
                                <div class="flex justify-between text-[11px] mb-1"><span class="text-zinc-400">Post Gain</span><span id="mbc-b0-makeup-val" class="font-mono-num">+0.0 dB</span></div>
                                <input type="range" id="mbc-b0-makeup" class="studio-range" min="-12" max="12" step="0.5" value="0">
                            </div>
                        </div>

                        <div class="mbc-band-card space-y-2.5">
                            <div class="flex items-center justify-between">
                                <span class="text-xs font-semibold text-sky-300">Mids &amp; Vocals</span>
                                <label class="toggle-switch"><input type="checkbox" id="mbc-b1-enabled" checked><span class="toggle-track"></span></label>
                            </div>
                            <div>
                                <div class="flex justify-between text-[11px] mb-1"><span class="text-zinc-400">Threshold</span><span id="mbc-b1-threshold-val" class="font-mono-num">-20.0 dB</span></div>
                                <input type="range" id="mbc-b1-threshold" class="studio-range" min="-48" max="0" step="0.5" value="-20">
                            </div>
                            <div>
                                <div class="flex justify-between text-[11px] mb-1"><span class="text-zinc-400">Ratio</span><span id="mbc-b1-ratio-val" class="font-mono-num">2.0:1</span></div>
                                <input type="range" id="mbc-b1-ratio" class="studio-range" min="1" max="12" step="0.5" value="2">
                            </div>
                            <div>
                                <div class="flex justify-between text-[11px] mb-1"><span class="text-zinc-400">Post Gain</span><span id="mbc-b1-makeup-val" class="font-mono-num">+0.0 dB</span></div>
                                <input type="range" id="mbc-b1-makeup" class="studio-range" min="-12" max="12" step="0.5" value="0">
                            </div>
                        </div>

                        <div class="mbc-band-card space-y-2.5">
                            <div class="flex items-center justify-between">
                                <span class="text-xs font-semibold text-indigo-300">Highs &amp; Air</span>
                                <label class="toggle-switch"><input type="checkbox" id="mbc-b2-enabled" checked><span class="toggle-track"></span></label>
                            </div>
                            <div>
                                <div class="flex justify-between text-[11px] mb-1"><span class="text-zinc-400">Threshold</span><span id="mbc-b2-threshold-val" class="font-mono-num">-22.0 dB</span></div>
                                <input type="range" id="mbc-b2-threshold" class="studio-range" min="-48" max="0" step="0.5" value="-22">
                            </div>
                            <div>
                                <div class="flex justify-between text-[11px] mb-1"><span class="text-zinc-400">Ratio</span><span id="mbc-b2-ratio-val" class="font-mono-num">2.2:1</span></div>
                                <input type="range" id="mbc-b2-ratio" class="studio-range" min="1" max="12" step="0.5" value="2.2">
                            </div>
                            <div>
                                <div class="flex justify-between text-[11px] mb-1"><span class="text-zinc-400">Post Gain</span><span id="mbc-b2-makeup-val" class="font-mono-num">+0.0 dB</span></div>
                                <input type="range" id="mbc-b2-makeup" class="studio-range" min="-12" max="12" step="0.5" value="0">
                            </div>
                        </div>
                    </div>
                </div>
            </div>

            <!-- TAB 3: STEREO, SPATIAL & TONE SHAPER -->
            <div id="dsp-pane-spatial" class="hidden grid grid-cols-1 lg:grid-cols-2 gap-5">
                <!-- Stereo Imaging, Crossfeed & Ear Calibration -->
                <div class="p-4 rounded-xl bg-[#0a0a0f]/75 border border-white/10 space-y-4">
                    <div class="flex flex-wrap items-center justify-between gap-2">
                        <h3 class="text-sm font-semibold text-zinc-100">Stereo Field &amp; L/R Ear Calibration</h3>
                        <div class="flex items-center gap-2">
                            <button id="btn-stereo-mono" class="btn-ghost text-xs">Mono Sum</button>
                            <button id="btn-stereo-swap" class="btn-ghost text-xs">Swap L/R</button>
                        </div>
                    </div>

                    <div class="space-y-3">
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Mid-Side Stereo Width</span><span id="stereo-width-val" class="font-mono-num text-cyan-300">100%</span></div>
                            <input type="range" id="stereo-width" class="studio-range" min="0" max="200" step="1" value="100">
                        </div>
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">L / R Balance</span><span id="stereo-balance-val" class="font-mono-num text-cyan-300">Center</span></div>
                            <input type="range" id="stereo-balance" class="studio-range" min="-100" max="100" step="1" value="0">
                        </div>
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Headphone Bauer Crossfeed</span><span id="stereo-crossfeed-val" class="font-mono-num text-cyan-300">0%</span></div>
                            <input type="range" id="stereo-crossfeed" class="studio-range" min="0" max="100" step="1" value="0">
                        </div>
                        <div class="pt-2 border-t border-white/5 flex flex-wrap items-center justify-between gap-2">
                            <div>
                                <div class="text-xs font-semibold text-zinc-200">L/R Hearing Calibration Wizard</div>
                                <div id="audiogram-status-pill" class="text-[11px] text-zinc-500">Test 250 Hz – 12.5 kHz per ear for independent L/R EQ balance</div>
                            </div>
                            <button id="btn-open-audiogram" class="btn-ghost text-xs active">Launch Wizard</button>
                        </div>
                    </div>
                </div>

                <!-- Tone Shaper, Sub-Rumble Guard & Spatial Reverb -->
                <div class="p-4 rounded-xl bg-[#0a0a0f]/75 border border-white/10 space-y-4">
                    <h3 class="text-sm font-semibold text-zinc-100">Tone Enhancer, Bass Tuner &amp; Spatial Room</h3>
                    <div class="space-y-3">
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Sub-Bass Boost / Cut Shelf</span><span id="enhancer-bass-val" class="font-mono-num text-cyan-300">0.0 dB</span></div>
                            <input type="range" id="enhancer-bass" class="studio-range" min="-24" max="24" step="0.2" value="0">
                        </div>
                        <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
                            <div>
                                <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Bass Cutoff</span><span id="enhancer-bass-cutoff-val" class="font-mono-num text-indigo-300">85 Hz</span></div>
                                <input type="range" id="enhancer-bass-cutoff" class="studio-range" min="45" max="220" step="5" value="85">
                            </div>
                            <div>
                                <div class="flex items-center justify-between text-xs mb-1">
                                    <label class="flex items-center gap-1.5 cursor-pointer text-zinc-400">
                                        <input type="checkbox" id="sub-rumble-toggle" class="accent-cyan-400">
                                        <span>Sub-Rumble HPF</span>
                                    </label>
                                    <span id="sub-rumble-val" class="font-mono-num text-indigo-300">28 Hz</span>
                                </div>
                                <input type="range" id="sub-rumble-hz" class="studio-range" min="18" max="65" step="1" value="28">
                            </div>
                        </div>
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Treble Air Exciter (9.5 kHz Shelf)</span><span id="enhancer-air-val" class="font-mono-num text-indigo-300">0.0 dB</span></div>
                            <input type="range" id="enhancer-air" class="studio-range" min="0" max="12" step="0.2" value="0">
                        </div>
                        <div>
                            <div class="flex justify-between text-xs mb-1"><span class="text-zinc-400">Analog Tube Warmth (4x Oversampled)</span><span id="enhancer-warmth-val" class="font-mono-num text-sky-300">0%</span></div>
                            <input type="range" id="enhancer-warmth" class="studio-range" min="0" max="100" step="1" value="0">
                        </div>

                        <div class="pt-2 border-t border-white/5 flex flex-wrap items-center justify-between gap-2">
                            <label class="flex items-center gap-2 text-xs text-zinc-300 cursor-pointer">
                                <span class="toggle-switch">
                                    <input type="checkbox" id="reverb-enabled">
                                    <span class="toggle-track"></span>
                                </span>
                                <span>Spatial Ambience</span>
                            </label>
                            <select id="reverb-size" class="ai-input !w-auto !py-1 text-xs">
                                <option value="booth">Booth (0.45s)</option>
                                <option value="studio" selected>Studio (1.1s)</option>
                                <option value="hall">Concert Hall (2.4s)</option>
                            </select>
                            <div class="flex items-center gap-2 w-full sm:w-44">
                                <input type="range" id="reverb-mix" class="studio-range" min="0" max="100" step="1" value="15">
                                <span id="reverb-mix-val" class="font-mono-num text-xs text-zinc-400 w-9 text-right">15%</span>
                            </div>
                        </div>
                    </div>
                </div>
            </div>
        </section>

        <!-- ─── AI ARCHITECT + PRESETS & AUTOEQ ───────── -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-5">

            <!-- AI Sound Tuner Chatbot Studio (BYOK + Multi-Thread Memory) -->
            <section id="ai-chatbot-section" class="ai-section glass-card p-5 space-y-3">
                <div class="flex flex-wrap items-center justify-between gap-2">
                    <div class="flex items-center gap-2">
                        <div class="section-title">AI Sound Tuner Chatbot (BYOK)</div>
                        <span id="ai-provider-pill" class="text-[10px] font-mono-num px-2 py-0.5 rounded-full bg-amber-500/15 text-amber-300 border border-amber-500/30 whitespace-nowrap shrink-0">Add API Key</span>
                    </div>
                    <div class="flex flex-wrap items-center gap-1.5">
                        <button id="btn-ai-history" class="btn-ghost text-xs" title="Browse saved multi-turn chat sessions">History (<span id="ai-history-count">0</span>)</button>
                        <button id="btn-ai-new-chat" class="btn-ghost text-xs" title="Start fresh chat thread">+ New Chat</button>
                        <button id="btn-ai-settings" class="btn-ghost text-xs active" title="Configure Provider & API Key">Provider &amp; Key</button>
                    </div>
                </div>

                <!-- BYOK Provider & Auto-Model Setup Panel -->
                <div id="ai-config-panel" class="hidden p-3.5 rounded-xl bg-[#0a0a0f]/75 border border-white/10 space-y-3">
                    <div class="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                        <div>
                            <label class="block text-[11px] text-zinc-400 mb-1">Provider (Auto-Model Ready)</label>
                            <select id="ai-provider-select" class="ai-input text-xs">
                                <option value="openrouter">OpenRouter (Free &amp; Pro Models)</option>
                                <option value="groq">Groq (Ultra-Fast)</option>
                                <option value="gemini">Google Gemini (OpenAI Endpoint)</option>
                                <option value="opencode">OpenCode / Zen</option>
                                <option value="custom">Custom OpenAI-Compatible URL</option>
                            </select>
                        </div>
                        <div>
                            <div class="flex items-center justify-between mb-1">
                                <label class="text-[11px] text-zinc-400">Model Selection</label>
                                <button id="btn-ai-fetch-models" class="text-[11px] text-cyan-400 hover:underline">Fetch Models</button>
                            </div>
                            <select id="ai-model-select" class="ai-input text-xs">
                                <option value="">Auto (Recommended Free &amp; Fallback)</option>
                            </select>
                        </div>
                    </div>

                    <div id="ai-custom-url-wrap" class="hidden grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                        <div>
                            <label class="block text-[11px] text-zinc-400 mb-1">Base URL (OpenAI v1/chat/completions)</label>
                            <input type="url" id="ai-custom-url" class="ai-input text-xs" placeholder="https://api.example.com/v1/chat/completions">
                        </div>
                        <div>
                            <label class="block text-[11px] text-zinc-400 mb-1">Custom Model Slug (optional)</label>
                            <input type="text" id="ai-custom-model" class="ai-input text-xs" placeholder="Leave blank for Auto">
                        </div>
                    </div>

                    <div>
                        <label class="block text-[11px] text-zinc-400 mb-1">API Key (Stored privately in your browser only — never sent to our servers)</label>
                        <div class="flex gap-2">
                            <input type="password" id="ai-api-key" class="ai-input flex-1 text-xs font-mono-num" placeholder="Paste provider API key (sk-..., gsk_..., AIza...)" autocomplete="off">
                            <button type="button" id="btn-ai-toggle-key" class="btn-ghost text-xs">Show</button>
                        </div>
                    </div>

                    <div class="flex flex-wrap items-center justify-between gap-2 pt-1">
                        <span class="text-[11px] text-zinc-500">Pick provider + paste key; models auto-fallback if rate-limited.</span>
                        <div class="flex items-center gap-2">
                            <button type="button" id="btn-ai-clear-key" class="btn-ghost text-xs danger-hover">Clear Key</button>
                            <button type="button" id="btn-ai-save-config" class="btn-primary !py-1.5 !px-3.5 text-xs">Save &amp; Use</button>
                        </div>
                    </div>
                </div>

                <!-- Saved Chat History Panel -->
                <div id="ai-history-panel" class="hidden p-3 rounded-xl bg-[#0a0a0f]/75 border border-white/10 space-y-2">
                    <div class="flex items-center justify-between">
                        <span class="text-xs font-semibold text-zinc-200">Saved Conversations</span>
                        <button id="btn-ai-clear-history" class="btn-ghost text-[11px] danger-hover">Clear History</button>
                    </div>
                    <div id="ai-history-list" class="max-h-40 overflow-y-auto space-y-1.5"></div>
                </div>

                <!-- Model Migration Notice -->
                <div id="ai-migration-notice" class="ai-status ai-status-loading hidden flex items-center justify-between gap-2">
                    <span id="ai-migration-notice-text"></span>
                    <button type="button" id="btn-ai-dismiss-migration" class="btn-ghost !py-0.5 !px-2 text-[10px] whitespace-nowrap">Dismiss</button>
                </div>

                <!-- Multi-Turn Chat Messages Thread -->
                <div id="ai-chat-messages" class="ai-chat-thread"></div>

                <!-- Hinglish / English Quick Prompts -->
                <div id="ai-starter-chips" class="flex flex-wrap gap-1.5">
                    <button class="ai-starter-chip" data-prompt="Mujhe deep punchy bass chahiye lekin vocals bilkul crisp aur clear rahe">Deep bass + crisp vocals</button>
                    <button class="ai-starter-chip" data-prompt="Mera IEM 6kHz par sharp sibilance de raha hai, warm musical sound chahiye">Tame sharp 6kHz</button>
                    <button class="ai-starter-chip" data-prompt="31-band Harman neutral curve lagao aur AMOLED theme on karo">31-Band Harman + AMOLED</button>
                    <button class="ai-starter-chip" data-prompt="Thoda aur sub-bass aur soundstage wide karo pichli tuning se">Modify: +Bass &amp; Width</button>
                </div>

                <div id="ai-status" class="ai-status hidden"></div>

                <!-- Chat Composer -->
                <form id="ai-chat-form" class="flex gap-2">
                    <input type="text" id="ai-chat-input" class="ai-input flex-1 text-xs sm:text-sm" placeholder="Describe sound in Hinglish or English (e.g. &quot;bass thoda aur punchy karo&quot;)..." autocomplete="off">
                    <button type="button" id="btn-ai-undo-last" class="btn-ghost text-xs whitespace-nowrap disabled:opacity-40" title="Undo last AI/DSP change" disabled>Undo</button>
                    <button type="submit" id="btn-ai-send" class="btn-primary !py-2 !px-4 text-xs sm:text-sm whitespace-nowrap">Send</button>
                </form>
                <p id="ai-audio-privacy-note" class="text-[10px] text-zinc-500 leading-snug">
                    When audio is playing, SoundForge samples ~10s locally and sends only summary measurements (9 frequency-region levels, peak, RMS, crest factor for input &amp; output) to your chosen AI provider. Raw audio is never uploaded.
                </p>
            </section>

            <!-- Presets, Offline AutoEQ, Backup & Optional Cloud Sync -->
            <section class="presets-section glass-card p-5 space-y-4">
                <div class="flex flex-wrap items-center justify-between gap-2">
                    <div class="section-title">Presets, AutoEQ &amp; Backup</div>
                    <div class="flex flex-wrap items-center gap-1.5">
                        <button id="btn-open-autoeq" class="btn-ghost text-xs active">AutoEQ Finder</button>
                        <button id="btn-open-import" class="btn-ghost text-xs">Import .txt/.json</button>
                        <button id="btn-export-backup" class="btn-ghost text-xs" title="Export full studio backup (.soundforge.json)">Backup</button>
                        <button id="btn-import-backup" class="btn-ghost text-xs" title="Restore studio backup JSON">Restore</button>
                        <input type="file" id="backup-file-input" accept=".json,.soundforge.json" class="hidden">
                        <button id="btn-export-apo" class="btn-ghost text-xs">APO .txt</button>
                        <button id="btn-export-json" class="btn-ghost text-xs">JSON</button>
                    </div>
                </div>

                <!-- Built-in Starter Curves -->
                <div>
                    <p class="text-[11px] text-zinc-500 mb-1.5">Built-In Studio Profiles</p>
                    <div id="builtin-presets" class="flex flex-wrap gap-1.5"></div>
                </div>

                <div class="h-px bg-white/5"></div>

                <!-- Offline Local Browser Presets (Zero Sign-In Needed) -->
                <div class="space-y-2">
                    <div class="flex gap-2">
                        <input type="text" id="local-preset-title" class="ai-input flex-1 text-xs" placeholder="Save preset locally (works offline)...">
                        <button id="btn-save-local-preset" class="btn-primary !py-1.5 !px-3.5 whitespace-nowrap text-xs">Save Local</button>
                    </div>
                    <div id="local-presets-list" class="max-h-36 overflow-y-auto space-y-1.5 pr-1"></div>
                </div>

                <div class="h-px bg-white/5"></div>

                <!-- Optional PHP/MySQL Cloud Save Form -->
                <div class="space-y-2">
                    <p class="text-[11px] text-zinc-500">Optional Cloud Sync (when hosted with PHP + MySQL)</p>
                    <div class="auth-required flex gap-2 opacity-50 pointer-events-none">
                        <input type="text" id="preset-title" class="ai-input flex-1 text-xs" placeholder="Save full EQ + DSP state to cloud...">
                        <button id="btn-save-preset" class="btn-ghost whitespace-nowrap text-xs">Save Cloud</button>
                    </div>
                    <div id="presets-list" class="max-h-32 overflow-y-auto space-y-1.5 pr-1">
                        <p class="text-zinc-500 text-xs text-center py-2">Sign in to Cloud Sync to store remote presets</p>
                    </div>
                </div>
            </section>
        </div>
    </main>

    <!-- ═══ OFFLINE AUTOEQ HEADPHONE FINDER MODAL ═══════ -->
    <div id="autoeq-modal" class="auth-overlay hidden">
        <div class="auth-card auth-card-lg space-y-4">
            <div class="flex items-center justify-between">
                <div>
                    <h2 class="text-lg font-bold text-zinc-100">Offline AutoEQ Headphone Finder</h2>
                    <p class="text-xs text-zinc-400">Harman &amp; Studio Neutral corrections — load Main EQ or stack non-destructively into Dual-Stage PostEQ</p>
                </div>
                <button id="btn-close-autoeq" class="btn-ghost text-xs">Close</button>
            </div>
            <input type="search" id="autoeq-search-input" class="ai-input text-xs" placeholder="Search Sony XM5, HD600, Sundara, AirPods Pro, Blessing, Chu...">
            <div id="autoeq-results-list" class="max-h-80 overflow-y-auto space-y-2 pr-1"></div>
        </div>
    </div>

    <!-- ═══ GUIDED L/R EAR CALIBRATION WIZARD MODAL ════ -->
    <div id="audiogram-modal" class="auth-overlay hidden">
        <div class="auth-card auth-card-lg space-y-4">
            <div class="flex items-center justify-between">
                <div>
                    <h2 class="text-lg font-bold text-zinc-100">L / R Ear Calibration Wizard</h2>
                    <p class="text-xs text-zinc-400">Play gentle test tones per ear &amp; mark barely-audible threshold shifts (+dB) for balanced hearing correction</p>
                </div>
                <button id="btn-close-audiogram" class="btn-ghost text-xs">Close</button>
            </div>

            <div class="flex flex-wrap items-center justify-between gap-2 p-2.5 rounded-xl bg-[#0a0a0f]/75 border border-white/10">
                <div class="flex items-center gap-2">
                    <button id="ag-ear-l" class="btn-ghost text-xs active">Left Ear (L)</button>
                    <button id="ag-ear-r" class="btn-ghost text-xs">Right Ear (R)</button>
                </div>
                <button id="ag-tone-stop" class="btn-ghost text-xs danger-hover">Stop Tone</button>
            </div>

            <div id="ag-sliders-wrap" class="space-y-2.5 max-h-72 overflow-y-auto pr-1"></div>

            <div class="flex items-center justify-between pt-2 border-t border-white/10">
                <button id="btn-ag-reset" class="btn-ghost text-xs">Reset Flat</button>
                <button id="btn-ag-apply" class="btn-primary text-xs">Apply L/R Ear Correction</button>
            </div>
        </div>
    </div>

    <!-- ═══ COPYRIGHT & STUDIO ABOUT MODAL ═════════════ -->
    <div id="about-modal" class="auth-overlay hidden">
        <div class="auth-card space-y-4">
            <div class="flex items-center justify-between">
                <h2 class="text-lg font-bold text-zinc-100">SoundForge EQ — Ownership &amp; License</h2>
                <button id="btn-close-about" class="btn-ghost text-xs">Close</button>
            </div>
            <div class="p-3.5 rounded-xl bg-cyan-500/10 border border-cyan-500/30 space-y-1">
                <div class="text-sm font-bold text-cyan-300">Copyright &copy; 2026 Tausifonly001</div>
                <div class="text-xs font-semibold text-zinc-200">All Rights Reserved — Proprietary Source-Visible Software</div>
            </div>
            <p class="text-xs text-zinc-400 leading-relaxed">
                This application (both Android Studio App and 32-Bit Web DSP Studio) is the original intellectual property of <strong class="text-zinc-200">Tausifonly001</strong>. Source code is published publicly for inspection and portfolio showcase only.
            </p>
            <p class="text-xs text-zinc-400 leading-relaxed">
                No permission is granted to copy, modify, redistribute, rebrand, publish to app stores, or use any portion commercially without explicit written permission from the copyright holder.
            </p>
            <div class="p-3 rounded-xl bg-[#0a0a0f]/75 border border-white/10 text-[11px] text-zinc-400 space-y-1 font-mono-num">
                <div>Engine: 32-Bit Float Web Audio Graph (up to 35 bands)</div>
                <div>AI Mode: Zero-Backend Direct BYOK OpenAI-Compatible Client</div>
                <div>Key Privacy: API keys stay strictly inside local browser storage</div>
            </div>
        </div>
    </div>

    <!-- ═══ KEYBOARD SHORTCUTS MODAL ══════════════════ -->
    <div id="shortcuts-modal" class="auth-overlay hidden" role="dialog" aria-modal="true" aria-labelledby="shortcuts-title">
        <div class="auth-card space-y-4">
            <div class="flex items-center justify-between">
                <h2 id="shortcuts-title" class="text-lg font-bold" style="color: var(--text-primary);">Studio Keyboard Shortcuts</h2>
                <button type="button" id="btn-close-shortcuts" class="btn-ghost text-xs">Close</button>
            </div>
            <div class="space-y-2 text-xs">
                <div class="shortcut-row"><span style="color: var(--text-muted);">Play / Pause transport</span><kbd class="kbd-key">Space</kbd></div>
                <div class="shortcut-row"><span style="color: var(--text-muted);">Toggle Master A/B Bypass</span><kbd class="kbd-key">B</kbd></div>
                <div class="shortcut-row"><span style="color: var(--text-muted);">Toggle Mono Sum check</span><kbd class="kbd-key">M</kbd></div>
                <div class="shortcut-row"><span style="color: var(--text-muted);">Undo last DSP change</span><span><kbd class="kbd-key">Ctrl</kbd> + <kbd class="kbd-key">Z</kbd></span></div>
                <div class="shortcut-row"><span style="color: var(--text-muted);">Redo DSP change</span><span><kbd class="kbd-key">Ctrl</kbd> + <kbd class="kbd-key">Shift</kbd> + <kbd class="kbd-key">Z</kbd></span></div>
                <div class="shortcut-row"><span style="color: var(--text-muted);">Reset any knob/slider to neutral</span><span class="font-mono-num" style="color: var(--text-muted);">Double-click</span></div>
                <div class="shortcut-row"><span style="color: var(--text-muted);">Adjust EQ band Q factor</span><span class="font-mono-num" style="color: var(--text-muted);">Scroll Wheel</span></div>
                <div class="shortcut-row"><span style="color: var(--text-muted);">Add new EQ band on analyzer</span><span class="font-mono-num" style="color: var(--text-muted);">Double-click</span></div>
                <div class="shortcut-row"><span style="color: var(--text-muted);">Open this shortcuts guide</span><kbd class="kbd-key">?</kbd></div>
                <div class="shortcut-row"><span style="color: var(--text-muted);">Close active modal</span><kbd class="kbd-key">Esc</kbd></div>
            </div>
        </div>
    </div>

    <!-- ═══ SUPPORT THE DEVELOPER MODAL (OPTIONAL) ═════ -->
    <div id="support-modal" class="auth-overlay hidden" role="dialog" aria-modal="true" aria-labelledby="support-modal-title">
        <div class="auth-card auth-card-lg space-y-4">
            <div class="flex items-start justify-between gap-3">
                <div class="space-y-1">
                    <h2 id="support-modal-title" class="text-lg font-bold" style="color: var(--text-primary);">Support the Developer</h2>
                    <p class="text-xs leading-relaxed" style="color: var(--text-muted);">
                        Enjoying SoundForge EQ? Your support helps me continue developing, maintaining, and improving the application. Every contribution, big or small, makes a difference.
                    </p>
                </div>
                <button type="button" id="btn-close-support" class="btn-ghost text-xs whitespace-nowrap">Close</button>
            </div>

            <div id="support-status" class="ai-status ai-status-loading hidden" role="status" aria-live="polite"></div>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
                <!-- Option A: Support from India (Direct UPI Static QR) -->
                <section class="support-option-card space-y-3" aria-labelledby="support-india-title">
                    <div>
                        <h3 id="support-india-title" class="text-sm font-bold" style="color: var(--text-primary);">Support from India</h3>
                        <p class="text-[10px] font-mono-num uppercase tracking-wider mt-0.5" style="color: var(--text-dim);">Direct UPI &bull; Static QR (Any Amount)</p>
                    </div>

                    <div id="support-upi-configured" class="space-y-3">
                        <div class="support-qr-wrap">
                            <div id="support-upi-qr" class="support-qr-box"></div>
                        </div>
                        <div class="text-center space-y-0.5">
                            <div id="support-display-name" class="text-xs font-bold" style="color: var(--text-primary);"></div>
                            <p class="text-[11px] leading-snug" style="color: var(--text-muted);">
                                Scan with Google Pay, PhonePe, Paytm, or BHIM and enter any contribution amount you wish.
                            </p>
                        </div>
                        <div class="support-copy-row">
                            <span id="support-upi-id" class="font-mono-num text-[11px] truncate" style="color: var(--text-primary);"></span>
                            <button type="button" id="btn-support-copy-upi" class="btn-ghost !py-1 !px-2.5 text-[11px] whitespace-nowrap">Copy UPI ID</button>
                        </div>
                        <a id="btn-support-open-upi" href="#" class="btn-primary w-full text-center text-xs block">Open UPI App</a>
                        <p class="text-[10px] leading-snug" style="color: var(--text-dim);">
                            No fixed amount is encoded. On desktop browsers, scan the QR code from your phone if &ldquo;Open UPI App&rdquo; does not launch an app.
                        </p>
                    </div>

                    <div id="support-upi-placeholder" class="hidden support-notice-warn space-y-2">
                        <p class="text-xs font-semibold">UPI payment details need configuration.</p>
                        <p class="text-[11px] leading-snug">
                            Update <code>SUPPORT_UPI_ID</code> and <code>SUPPORT_DISPLAY_NAME</code> in <code>frontend/assets/js/supportConfig.js</code> before displaying a QR code.
                        </p>
                        <button type="button" class="btn-ghost w-full text-xs opacity-50" disabled>Open UPI App (Needs Setup)</button>
                    </div>
                </section>

                <!-- Option B: Support from Around the World (Buy Me a Coffee) -->
                <section class="support-option-card space-y-3 flex flex-col" aria-labelledby="support-global-title">
                    <div>
                        <h3 id="support-global-title" class="text-sm font-bold" style="color: var(--text-primary);">Support from Around the World</h3>
                        <p class="text-[10px] font-mono-num uppercase tracking-wider mt-0.5" style="color: var(--text-dim);">Buy Me a Coffee &bull; External HTTPS Page</p>
                    </div>

                    <div id="support-bmc-configured" class="space-y-2.5 flex-1 flex flex-col">
                        <p class="text-xs leading-relaxed" style="color: var(--text-muted);">
                            You will be redirected to a secure external Buy Me a Coffee contribution page in your browser. No Indian UPI account, app login, or recurring subscription is required.
                        </p>
                        <div class="text-[11px] leading-relaxed p-2.5 rounded-lg" style="background: var(--bg-surface); border: 1px solid var(--border); color: var(--text-muted);">
                            Supports international cards &amp; global currencies handled directly by Buy Me a Coffee. Pick any one-time amount on their page.
                        </div>
                        <div class="support-copy-row">
                            <span id="support-bmc-url" class="font-mono-num text-[10.5px] truncate" style="color: var(--text-primary);"></span>
                            <button type="button" id="btn-support-copy-bmc" class="btn-ghost !py-1 !px-2 text-[11px] whitespace-nowrap shrink-0">Copy Link</button>
                        </div>
                        <div class="space-y-1.5 pt-1">
                            <a id="btn-support-bmc" href="#" target="_blank" rel="noopener noreferrer" class="btn-bmc w-full text-center text-xs block">
                                Open Buy Me a Coffee
                            </a>
                            <p class="text-[10px] leading-snug" style="color: var(--text-dim);">
                                SoundForge EQ never collects or stores card details.
                            </p>
                        </div>
                    </div>

                    <div id="support-bmc-placeholder" class="hidden support-notice-warn space-y-2">
                        <p class="text-xs font-semibold">International payment link needs configuration.</p>
                        <p class="text-[11px] leading-snug">
                            Update <code>BUY_ME_A_COFFEE_URL</code> in <code>frontend/assets/js/supportConfig.js</code> with your profile URL before enabling this button.
                        </p>
                        <button type="button" class="btn-ghost w-full text-xs opacity-50" disabled>Open Buy Me a Coffee (Needs Setup)</button>
                    </div>
                </section>
            </div>

            <div class="support-footer-note space-y-1.5">
                <p class="text-xs font-medium leading-relaxed" style="color: var(--text-primary);">
                    Supporting SoundForge EQ is completely optional. The application remains free, and every feature will continue to be available to everyone regardless of whether they contribute.
                </p>
                <p class="text-[10.5px] leading-relaxed" style="color: var(--text-muted);">
                    Voluntary contributions are personal developer tips, not tax-deductible charitable donations, and unlock no special benefits. Payments are handled externally by your UPI app or Buy Me a Coffee — SoundForge EQ never stores payment credentials and cannot verify payment completion.
                </p>
            </div>

            <div class="flex justify-end">
                <button type="button" id="btn-support-return" class="btn-ghost text-xs">Return to SoundForge EQ</button>
            </div>
        </div>
    </div>

    <!-- ═══ AUTOEQ / JSON IMPORT MODAL ═════════════════ -->
    <div id="import-modal" class="auth-overlay hidden">
        <div class="auth-card space-y-4">
            <div class="flex items-center justify-between">
                <h2 class="text-lg font-bold text-zinc-100">Import AutoEQ / JSON</h2>
                <button id="btn-close-import" class="btn-ghost text-xs">Close</button>
            </div>
            <p class="text-xs text-zinc-400">
                Paste EqualizerAPO / AutoEQ <code class="text-purple-300">.txt</code> filters or SoundForge JSON, or load a local file.
            </p>
            <input type="file" id="import-file-input" accept=".txt,.json" class="ai-input text-xs">
            <textarea id="import-textarea" rows="7" class="ai-input font-mono-num text-xs" placeholder="Preamp: -4.2 dB&#10;Filter 1: ON LSC Fc 105 Hz Gain 4.5 dB Q 0.70&#10;Filter 2: ON PK Fc 3200 Hz Gain -3.2 dB Q 2.40"></textarea>
            <div id="import-error" class="hidden text-xs text-red-400 bg-red-500/10 rounded-lg px-3 py-2"></div>
            <button id="btn-apply-import" class="btn-primary w-full">Apply Imported Profile</button>
        </div>
    </div>

    <!-- ═══ AUTH MODAL ═════════════════════════════════ -->
    <div id="auth-modal" class="auth-overlay hidden">
        <div class="auth-card">
            <div class="text-center mb-6">
                <h2 id="auth-title" class="text-xl font-bold text-zinc-100">Welcome Back</h2>
                <p class="text-sm text-zinc-500 mt-1">Sign in to save and sync your full DSP presets</p>
            </div>

            <form id="auth-form" class="space-y-4">
                <div>
                    <label class="block text-xs text-zinc-500 mb-1.5">Username</label>
                    <input type="text" id="auth-username" class="ai-input" placeholder="Enter username" required autocomplete="username">
                </div>
                <div>
                    <label class="block text-xs text-zinc-500 mb-1.5">Password</label>
                    <input type="password" id="auth-password" class="ai-input" placeholder="Enter password" required autocomplete="current-password">
                </div>

                <div id="auth-error" class="hidden text-sm text-red-400 bg-red-500/10 rounded-lg px-3 py-2"></div>

                <button type="submit" id="auth-submit" class="btn-primary w-full">Sign In</button>
            </form>

            <p id="auth-toggle" class="text-center text-sm text-zinc-500 mt-4">
                Don't have an account? <a href="#" id="auth-toggle-link" class="text-purple-400 hover:text-purple-300">Sign up</a>
            </p>
        </div>
    </div>

    <!-- ═══ FOOTER ═════════════════════════════════════ -->
    <footer class="max-w-7xl mx-auto px-4 sm:px-6 py-6 mt-4">
        <div class="h-px bg-gradient-to-r from-transparent via-cyan-500/25 to-transparent mb-5"></div>
        <div class="flex flex-wrap items-center justify-between gap-2 text-xs text-zinc-500">
            <p>
                Copyright &copy; 2026 <strong class="text-zinc-300">Tausifonly001</strong> — SoundForge EQ Studio. All Rights Reserved.
                <button id="btn-footer-about" class="ml-2 underline hover:text-cyan-300">License &amp; Info</button>
                <button id="btn-footer-support" class="ml-2 underline hover:text-cyan-300">Support Developer</button>
            </p>
            <p class="flex items-center gap-1.5">
                <span class="w-1.5 h-1.5 rounded-full bg-green-500 animate-pulse"></span>
                <span id="footer-engine-status">Web Audio DSP Ready</span>
            </p>
        </div>
    </footer>

    <!-- ═══ SCRIPTS ════════════════════════════════════ -->
    <script src="assets/js/supportConfig.js"></script>
    <script src="assets/js/qrGenerator.js"></script>
    <script src="assets/js/autoeqCatalog.js"></script>
    <script src="assets/js/audioEngine.js"></script>
    <script src="assets/js/visualizer.js"></script>
    <script src="assets/js/api.js"></script>
    <script src="assets/js/aiChatbot.js"></script>
    <script src="assets/js/app.js"></script>
</body>
</html>
