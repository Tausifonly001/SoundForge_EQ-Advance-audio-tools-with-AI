// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
const CACHE_NAME = 'soundforge-eq-v4';
const SHELL_ASSETS = [
    './index.html',
    './manifest.json',
    './assets/css/style.css',
    './assets/js/supportConfig.js',
    './assets/js/qrGenerator.js',
    './assets/js/autoeqCatalog.js',
    './assets/js/audioEngine.js',
    './assets/js/visualizer.js',
    './assets/js/api.js',
    './assets/js/aiChatbot.js',
    './assets/js/app.js',
    './assets/img/icon.svg',
];

self.addEventListener('install', (event) => {
    event.waitUntil(
        caches.open(CACHE_NAME).then((cache) => cache.addAll(SHELL_ASSETS)).catch(() => {})
    );
    self.skipWaiting();
});

self.addEventListener('activate', (event) => {
    event.waitUntil(
        caches.keys().then((keys) =>
            Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k)))
        )
    );
    self.clients.claim();
});

self.addEventListener('fetch', (event) => {
    const req = event.request;
    if (req.method !== 'GET') return;

    const url = new URL(req.url);
    // Bypass PHP API endpoints and external AI/audio origins
    if (url.pathname.includes('/api/') || url.origin !== self.location.origin) {
        return;
    }

    event.respondWith(
        fetch(req)
            .then((networkRes) => {
                if (networkRes && networkRes.ok) {
                    const copy = networkRes.clone();
                    caches.open(CACHE_NAME).then((cache) => cache.put(req, copy)).catch(() => {});
                }
                return networkRes;
            })
            .catch(() => caches.match(req))
    );
});

