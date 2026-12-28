/**
 * SoundForge EQ — Offline AutoEQ Headphone & IEM Catalog
 * Copyright © 2026 Tausifonly001. All Rights Reserved.
 */

const OFFLINE_AUTOEQ_CATALOG = [
    {
        brand: 'Sony',
        model: 'WH-1000XM5',
        category: 'Over-Ear',
        target: 'Harman 2018 Over-Ear',
        preamp: -5.8,
        bands: [
            { f: 105, g: -4.2, q: 0.71, t: 'lowshelf' },
            { f: 220, g: -2.4, q: 1.3 },
            { f: 650, g: 1.8, q: 1.4 },
            { f: 1850, g: 3.1, q: 1.8 },
            { f: 3800, g: 5.2, q: 2.1 },
            { f: 6400, g: -2.9, q: 3.2 },
            { f: 10000, g: 4.1, q: 1.6, t: 'highshelf' },
        ],
    },
    {
        brand: 'Sony',
        model: 'WH-1000XM4',
        category: 'Over-Ear',
        target: 'Harman 2018 Over-Ear',
        preamp: -6.2,
        bands: [
            { f: 95, g: -5.4, q: 0.72, t: 'lowshelf' },
            { f: 210, g: -3.1, q: 1.2 },
            { f: 1200, g: 1.5, q: 1.5 },
            { f: 2700, g: 3.8, q: 1.9 },
            { f: 5200, g: -2.2, q: 2.5 },
            { f: 8500, g: 3.6, q: 1.4 },
        ],
    },
    {
        brand: 'Sony',
        model: 'WF-1000XM5',
        category: 'TWS',
        target: 'Harman 2019v2 In-Ear',
        preamp: -5.1,
        bands: [
            { f: 85, g: -2.0, q: 0.8 },
            { f: 260, g: -1.8, q: 1.4 },
            { f: 1500, g: 2.4, q: 1.6 },
            { f: 3100, g: 4.8, q: 1.8 },
            { f: 6800, g: 3.2, q: 1.9 },
            { f: 10500, g: 2.0, q: 0.9, t: 'highshelf' },
        ],
    },
    {
        brand: 'Apple',
        model: 'AirPods Pro 2 (USB-C)',
        category: 'TWS',
        target: 'Harman 2019v2 In-Ear',
        preamp: -3.2,
        bands: [
            { f: 60, g: 1.4, q: 0.9 },
            { f: 240, g: -1.6, q: 1.5 },
            { f: 1100, g: 1.2, q: 1.8 },
            { f: 3200, g: 2.6, q: 2.0 },
            { f: 6500, g: -1.8, q: 2.8 },
            { f: 11500, g: 2.2, q: 1.2 },
        ],
    },
    {
        brand: 'Samsung',
        model: 'Galaxy Buds2 Pro',
        category: 'TWS',
        target: 'Harman 2019v2 In-Ear',
        preamp: -4.4,
        bands: [
            { f: 90, g: -1.5, q: 0.85 },
            { f: 310, g: -1.2, q: 1.5 },
            { f: 1800, g: 1.4, q: 1.7 },
            { f: 4500, g: -3.2, q: 2.6 },
            { f: 7800, g: -4.1, q: 2.9 },
            { f: 12000, g: 1.8, q: 1.1 },
        ],
    },
    {
        brand: 'Samsung',
        model: 'Galaxy Buds FE',
        category: 'TWS',
        target: 'Harman 2019v2 In-Ear',
        preamp: -4.8,
        bands: [
            { f: 80, g: -2.2, q: 0.8 },
            { f: 240, g: -1.8, q: 1.4 },
            { f: 2200, g: 2.8, q: 1.7 },
            { f: 5800, g: -2.4, q: 2.4 },
            { f: 9500, g: 3.1, q: 1.4 },
        ],
    },
    {
        brand: 'OnePlus',
        model: 'Buds Pro 2 / Buds 3',
        category: 'TWS',
        target: 'Harman 2019v2 In-Ear',
        preamp: -5.5,
        bands: [
            { f: 75, g: -3.6, q: 0.85 },
            { f: 210, g: -2.4, q: 1.3 },
            { f: 1400, g: 2.1, q: 1.6 },
            { f: 3100, g: 3.4, q: 1.9 },
            { f: 6800, g: -3.1, q: 2.7 },
            { f: 11000, g: 2.4, q: 1.3 },
        ],
    },
    {
        brand: 'Moondrop',
        model: 'Chu II',
        category: 'IEM',
        target: 'Harman 2019v2 In-Ear',
        preamp: -3.0,
        bands: [
            { f: 65, g: 1.2, q: 0.9 },
            { f: 280, g: -1.0, q: 1.6 },
            { f: 1600, g: 1.6, q: 1.9 },
            { f: 4800, g: -2.1, q: 2.4 },
            { f: 8500, g: 1.8, q: 1.6 },
        ],
    },
    {
        brand: 'Moondrop',
        model: 'Blessing 3',
        category: 'IEM',
        target: 'Harman 2019v2 In-Ear',
        preamp: -4.0,
        bands: [
            { f: 85, g: 3.4, q: 0.72, t: 'lowshelf' },
            { f: 300, g: -0.9, q: 1.4 },
            { f: 2600, g: -1.6, q: 1.9 },
            { f: 6200, g: -2.3, q: 2.8 },
            { f: 10500, g: 2.1, q: 1.2 },
        ],
    },
    {
        brand: 'Truthear',
        model: 'Hexa / Zero Red',
        category: 'IEM',
        target: 'Harman Neutral',
        preamp: -3.4,
        bands: [
            { f: 90, g: 2.8, q: 0.72, t: 'lowshelf' },
            { f: 260, g: -1.1, q: 1.5 },
            { f: 1900, g: 1.4, q: 1.8 },
            { f: 6000, g: -1.8, q: 2.6 },
            { f: 11500, g: 1.9, q: 1.4 },
        ],
    },
    {
        brand: 'KZ',
        model: 'ZS10 Pro / Castor',
        category: 'IEM',
        target: 'Harman 2019v2 In-Ear',
        preamp: -5.6,
        bands: [
            { f: 85, g: -2.6, q: 0.85 },
            { f: 220, g: -1.9, q: 1.3 },
            { f: 1200, g: 2.8, q: 1.6 },
            { f: 5200, g: -4.4, q: 2.9 },
            { f: 8400, g: -3.8, q: 2.7 },
        ],
    },
    {
        brand: 'Sennheiser',
        model: 'HD 600 / HD 650',
        category: 'Over-Ear',
        target: 'Harman 2018 Over-Ear',
        preamp: -6.4,
        bands: [
            { f: 95, g: 5.8, q: 0.7, t: 'lowshelf' },
            { f: 240, g: -1.4, q: 1.3 },
            { f: 1600, g: 0.8, q: 1.8 },
            { f: 3400, g: -2.2, q: 2.4 },
            { f: 6200, g: 2.1, q: 1.9 },
            { f: 10500, g: 2.8, q: 1.2 },
        ],
    },
    {
        brand: 'Audio-Technica',
        model: 'ATH-M50x',
        category: 'Over-Ear',
        target: 'Harman 2018 Over-Ear',
        preamp: -4.5,
        bands: [
            { f: 65, g: -2.4, q: 0.9 },
            { f: 180, g: -3.0, q: 1.2 },
            { f: 950, g: 2.2, q: 1.5 },
            { f: 3900, g: 3.1, q: 1.9 },
            { f: 5400, g: -2.6, q: 2.6 },
            { f: 9600, g: -3.2, q: 2.5 },
        ],
    },
    {
        brand: 'Beyerdynamic',
        model: 'DT 770 / DT 990 Pro',
        category: 'Over-Ear',
        target: 'Harman 2018 Over-Ear',
        preamp: -6.0,
        bands: [
            { f: 95, g: 4.5, q: 0.72, t: 'lowshelf' },
            { f: 220, g: -2.1, q: 1.3 },
            { f: 1800, g: 1.8, q: 1.7 },
            { f: 5900, g: -4.5, q: 2.8 },
            { f: 8500, g: -6.2, q: 3.4 },
        ],
    },
    {
        brand: 'Koss',
        model: 'Porta Pro / KSC75',
        category: 'Over-Ear',
        target: 'Harman 2018 Over-Ear',
        preamp: -5.4,
        bands: [
            { f: 45, g: 4.2, q: 0.75, t: 'lowshelf' },
            { f: 240, g: -3.8, q: 1.1 },
            { f: 1500, g: 1.4, q: 1.6 },
            { f: 3400, g: 3.6, q: 1.9 },
            { f: 9500, g: 3.9, q: 1.4 },
        ],
    },
];

function searchAutoEqCatalog(query = '') {
    const q = String(query || '').trim().toLowerCase();
    const compact = (str) => str.toLowerCase().replace(/[\s\-_/]+/g, '');
    const qCompact = compact(q);
    const list = !q
        ? OFFLINE_AUTOEQ_CATALOG
        : OFFLINE_AUTOEQ_CATALOG.filter((e) => {
            const hay = `${e.brand} ${e.model} ${e.category} ${e.target}`.toLowerCase();
            const hayCompact = compact(hay);
            if (qCompact && hayCompact.includes(qCompact)) return true;
            return q.split(/\s+/).every((part) => {
                const partCompact = compact(part);
                return hay.includes(part) || (partCompact && hayCompact.includes(partCompact));
            });
        });

    return list.map((e, idx) => ({
        ...e,
        displayName: `${e.brand} ${e.model}`,
        toDspConfig: () => ({
            version: 2,
            consoleMode: 'custom',
            preamp: e.preamp,
            limiterEnabled: true,
            bands: e.bands.map((b, i) => ({
                id: `aeq-${idx}-${i + 1}`,
                freq: b.f,
                gain: b.g,
                Q: b.q,
                type: b.t || 'peaking',
                enabled: true,
                solo: false,
            })),
        }),
    }));
}

window.OFFLINE_AUTOEQ_CATALOG = OFFLINE_AUTOEQ_CATALOG;
window.searchAutoEqCatalog = searchAutoEqCatalog;
