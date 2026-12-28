// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
/**
 * ╔══════════════════════════════════════════════════════════════════════╗
 * ║  CENTRALIZED DEVELOPER SUPPORT CONFIGURATION (WEB)                  ║
 * ║  Update the 3 constants below to change your payment details.       ║
 * ║  Android counterpart: mobile-app/lib/support_developer.dart         ║
 * ║                                                                     ║
 * ║  No payment gateways, APIs, webhooks, SDKs, or custom backends are  ║
 * ║  used. All payments are handled externally by the user's UPI app    ║
 * ║  or Buy Me a Coffee.                                                ║
 * ╚══════════════════════════════════════════════════════════════════════╝
 */

const SUPPORT_UPI_ID = '8584893458-2@ibl';
const SUPPORT_DISPLAY_NAME = 'MD TAUSIF ALI ANSARI';
const BUY_ME_A_COFFEE_URL = 'https://buymeacoffee.com/mdtausif';

const SUPPORT_UPI_NOTE = 'Support SoundForge EQ';

const SUPPORT_CONFIG = Object.freeze({
    upiId: SUPPORT_UPI_ID,
    displayName: SUPPORT_DISPLAY_NAME,
    buyMeACoffeeUrl: BUY_ME_A_COFFEE_URL,
    note: SUPPORT_UPI_NOTE,
});

const SUPPORT_UPI_ID_RE = /^[a-zA-Z0-9._-]{2,256}@[a-zA-Z][a-zA-Z0-9.-]{1,63}$/;
const SUPPORT_BMC_SLUG_RE = /^[a-zA-Z0-9_.-]{1,80}$/;
const SUPPORT_ALLOWED_BMC_HOSTS = new Set(['buymeacoffee.com', 'www.buymeacoffee.com']);

const SUPPORT_PLACEHOLDER_TOKENS = [
    'placeholder',
    'yourname',
    'your_name',
    'your-name',
    'yourhandle',
    'your_handle',
    'your-handle',
    'yourusername',
    'your_username',
    'your-username',
    'your_upi',
    'your-upi',
    'yourupi',
    'upi_id',
    'example',
    'changeme',
    'replace_me',
    'replace-me',
    'todo',
];

const SUPPORT_EXACT_PLACEHOLDERS = new Set([
    'yourname@bank',
    'name@upi',
    'test@upi',
    'example@upi',
    'user@bank',
    'user@upi',
    'your name',
    'display name',
    'your display name',
    'handle',
    'username',
    'yourhandle',
    'yourusername',
    'your-username',
]);

function isPlaceholderSupportValue(raw) {
    const normalized = String(raw ?? '').trim().toLowerCase();
    if (!normalized) return true;
    if (SUPPORT_EXACT_PLACEHOLDERS.has(normalized)) return true;
    return SUPPORT_PLACEHOLDER_TOKENS.some((token) => normalized.includes(token));
}

function isValidSupportUpiId(raw) {
    const trimmed = String(raw ?? '').trim();
    if (!trimmed || trimmed.length > 320) return false;
    if (isPlaceholderSupportValue(trimmed)) return false;
    return SUPPORT_UPI_ID_RE.test(trimmed);
}

function sanitizeSupportDisplayName(raw) {
    return String(raw ?? '')
        .replace(/[\x00-\x1F\x7F]/g, '')
        .trim()
        .slice(0, 50);
}

function isValidSupportBmcUrl(raw) {
    const trimmed = String(raw ?? '').trim();
    if (!trimmed) return false;
    try {
        const u = new URL(trimmed);
        if (u.protocol.toLowerCase() !== 'https:') return false;
        if (u.port || u.username || u.password || u.search || u.hash) return false;
        if (!SUPPORT_ALLOWED_BMC_HOSTS.has(u.hostname.toLowerCase())) return false;
        const segments = u.pathname.split('/').filter(Boolean);
        if (segments.length !== 1) return false;
        if (isPlaceholderSupportValue(segments[0])) return false;
        return SUPPORT_BMC_SLUG_RE.test(segments[0]);
    } catch {
        return false;
    }
}

/**
 * Builds a static, amount-free UPI payment URI so users enter any amount they wish
 * inside their UPI app. Keeps literal `@` in `pa` and uses `%20` for spaces.
 */
function buildStaticSupportUpiUri(cfg = SUPPORT_CONFIG) {
    const upiId = String(cfg?.upiId ?? '').trim();
    const displayName = sanitizeSupportDisplayName(cfg?.displayName);
    const note = sanitizeSupportDisplayName(cfg?.note || SUPPORT_UPI_NOTE) || SUPPORT_UPI_NOTE;
    if (!isValidSupportUpiId(upiId) || isPlaceholderSupportValue(displayName)) {
        return null;
    }
    return [
        `pa=${upiId}`,
        `pn=${encodeURIComponent(displayName)}`,
        'cu=INR',
        `tn=${encodeURIComponent(note)}`,
    ].reduce((acc, part, idx) => `${acc}${idx === 0 ? '?' : '&'}${part}`, 'upi://pay');
}

function getSupportConfigState(cfg = SUPPORT_CONFIG) {
    const upiId = String(cfg?.upiId ?? '').trim();
    const displayName = sanitizeSupportDisplayName(cfg?.displayName);
    const bmcUrl = String(cfg?.buyMeACoffeeUrl ?? '').trim();
    const upiConfigured = isValidSupportUpiId(upiId) && !isPlaceholderSupportValue(displayName);
    const bmcConfigured = isValidSupportBmcUrl(bmcUrl);
    return {
        upiId,
        displayName,
        bmcUrl: bmcConfigured ? bmcUrl : '',
        upiConfigured,
        bmcConfigured,
        upiUri: upiConfigured ? buildStaticSupportUpiUri(cfg) : null,
    };
}

if (typeof window !== 'undefined') {
    window.SUPPORT_CONFIG = SUPPORT_CONFIG;
    window.isPlaceholderSupportValue = isPlaceholderSupportValue;
    window.isValidSupportUpiId = isValidSupportUpiId;
    window.isValidSupportBmcUrl = isValidSupportBmcUrl;
    window.buildStaticSupportUpiUri = buildStaticSupportUpiUri;
    window.getSupportConfigState = getSupportConfigState;
}
