<?php
// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
/**
 * SoundForge AI — Save Preset
 * POST /api/save_preset.php
 * Body: { "title": "string", "bands_config": <V2 DSP Config Object | Legacy V1 10-band Map> }
 *
 * Studio Range: ±24.0 dB per band, ±24.0 dB Preamp, up to 20 parametric bands + Compressor/Stereo/Enhancer state.
 */

require_once __DIR__ . '/db_connect.php';

header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    jsonResponse(405, ['error' => 'Method not allowed']);
}

$userId = requireAuth();

$input = json_decode(file_get_contents('php://input'), true);

if (!$input || empty($input['title']) || !isset($input['bands_config']) || !is_array($input['bands_config'])) {
    jsonResponse(400, ['error' => 'Title and bands_config are required']);
}

$title = trim((string) $input['title']);
$rawConfig = $input['bands_config'];

if ($title === '' || mb_strlen($title) > 100) {
    jsonResponse(400, ['error' => 'Title must be between 1 and 100 characters']);
}

const MIN_STUDIO_DB = -24.0;
const MAX_STUDIO_DB = 24.0;
const MIN_FREQ_HZ = 20.0;
const MAX_FREQ_HZ = 20000.0;
const MIN_Q_FACTOR = 0.1;
const MAX_Q_FACTOR = 18.0;
const MAX_PARAMETRIC_BANDS = 20;

$allowedFilterTypes = ['peaking', 'lowshelf', 'highshelf', 'highpass', 'lowpass', 'bandpass', 'notch', 'allpass'];
$allowedReverbSizes = ['booth', 'studio', 'hall'];

function validateFiniteFloat($val, float $min, float $max, string $fieldName): float {
    if (!is_numeric($val)) {
        jsonResponse(400, ['error' => "Invalid numeric value for $fieldName"]);
    }
    $num = (float) $val;
    if (!is_finite($num) || $num < $min || $num > $max) {
        jsonResponse(400, [
            'error' => "$fieldName out of range ($min to $max): received $num"
        ]);
    }
    return round($num, 4);
}

$sanitizedConfig = [];

if (isset($rawConfig['bands']) && is_array($rawConfig['bands'])) {
    // ─── V2 Full Parametric + DSP Config ────────────────────
    if (count($rawConfig['bands']) > MAX_PARAMETRIC_BANDS) {
        jsonResponse(400, ['error' => 'Maximum of ' . MAX_PARAMETRIC_BANDS . ' EQ bands allowed']);
    }

    $preamp = isset($rawConfig['preamp'])
        ? validateFiniteFloat($rawConfig['preamp'], MIN_STUDIO_DB, MAX_STUDIO_DB, 'preamp')
        : 0.0;

    $outputGain = isset($rawConfig['outputGain'])
        ? validateFiniteFloat($rawConfig['outputGain'], 0.0, 2.0, 'outputGain')
        : 1.0;

    $limiterEnabled = isset($rawConfig['limiterEnabled']) ? (bool) $rawConfig['limiterEnabled'] : true;

    $sanitizedBands = [];
    foreach ($rawConfig['bands'] as $idx => $band) {
        if (!is_array($band)) {
            jsonResponse(400, ['error' => "Invalid band object at index $idx"]);
        }

        $type = isset($band['type']) ? (string) $band['type'] : 'peaking';
        if (!in_array($type, $allowedFilterTypes, true)) {
            jsonResponse(400, ['error' => "Invalid filter type at band $idx"]);
        }

        $freq = validateFiniteFloat($band['freq'] ?? null, MIN_FREQ_HZ, MAX_FREQ_HZ, "band[$idx].freq");
        $gain = validateFiniteFloat($band['gain'] ?? 0, MIN_STUDIO_DB, MAX_STUDIO_DB, "band[$idx].gain");
        $q = validateFiniteFloat($band['Q'] ?? 1.0, MIN_Q_FACTOR, MAX_Q_FACTOR, "band[$idx].Q");
        $enabled = isset($band['enabled']) ? (bool) $band['enabled'] : true;
        $bandId = isset($band['id']) ? preg_replace('/[^a-zA-Z0-9_-]/', '', (string) $band['id']) : ('b-' . ($idx + 1));
        if ($bandId === '') {
            $bandId = 'b-' . ($idx + 1);
        }

        $sanitizedBands[] = [
            'id'      => substr($bandId, 0, 32),
            'freq'    => $freq,
            'gain'    => $gain,
            'Q'       => $q,
            'type'    => $type,
            'enabled' => $enabled,
        ];
    }

    $sanitizedConfig = [
        'version'        => 2,
        'preamp'         => $preamp,
        'outputGain'     => $outputGain,
        'limiterEnabled' => $limiterEnabled,
        'bands'          => $sanitizedBands,
    ];

    if (isset($rawConfig['compressor']) && is_array($rawConfig['compressor'])) {
        $c = $rawConfig['compressor'];
        $sanitizedConfig['compressor'] = [
            'enabled'   => (bool) ($c['enabled'] ?? false),
            'threshold' => validateFiniteFloat($c['threshold'] ?? -18, -60, 0, 'compressor.threshold'),
            'knee'      => validateFiniteFloat($c['knee'] ?? 12, 0, 40, 'compressor.knee'),
            'ratio'     => validateFiniteFloat($c['ratio'] ?? 3.5, 1, 20, 'compressor.ratio'),
            'attack'    => validateFiniteFloat($c['attack'] ?? 0.01, 0.001, 0.5, 'compressor.attack'),
            'release'   => validateFiniteFloat($c['release'] ?? 0.25, 0.02, 1.0, 'compressor.release'),
            'makeup'    => validateFiniteFloat($c['makeup'] ?? 0, -12, 24, 'compressor.makeup'),
        ];
    }

    if (isset($rawConfig['stereo']) && is_array($rawConfig['stereo'])) {
        $s = $rawConfig['stereo'];
        $sanitizedConfig['stereo'] = [
            'width'     => validateFiniteFloat($s['width'] ?? 1.0, 0, 2.0, 'stereo.width'),
            'balance'   => validateFiniteFloat($s['balance'] ?? 0.0, -1.0, 1.0, 'stereo.balance'),
            'crossfeed' => validateFiniteFloat($s['crossfeed'] ?? 0.0, 0.0, 1.0, 'stereo.crossfeed'),
            'mono'      => (bool) ($s['mono'] ?? false),
            'swapLR'    => (bool) ($s['swapLR'] ?? false),
        ];
    }

    if (isset($rawConfig['enhancer']) && is_array($rawConfig['enhancer'])) {
        $e = $rawConfig['enhancer'];
        $reverbSize = isset($e['reverbSize']) && in_array($e['reverbSize'], $allowedReverbSizes, true)
            ? $e['reverbSize']
            : 'studio';
        $sanitizedConfig['enhancer'] = [
            'warmth'        => validateFiniteFloat($e['warmth'] ?? 0.0, 0.0, 1.0, 'enhancer.warmth'),
            'bassBoost'     => validateFiniteFloat($e['bassBoost'] ?? 0.0, 0.0, 12.0, 'enhancer.bassBoost'),
            'trebleAir'     => validateFiniteFloat($e['trebleAir'] ?? 0.0, 0.0, 12.0, 'enhancer.trebleAir'),
            'reverbEnabled' => (bool) ($e['reverbEnabled'] ?? false),
            'reverbMix'     => validateFiniteFloat($e['reverbMix'] ?? 0.15, 0.0, 1.0, 'enhancer.reverbMix'),
            'reverbSize'    => $reverbSize,
        ];
    }
} else {
    // ─── Legacy V1 10-band Map (with unlocked ±24 dB range) ──
    $requiredBands = ['32Hz', '64Hz', '125Hz', '250Hz', '500Hz', '1kHz', '2kHz', '4kHz', '8kHz', '16kHz'];

    foreach ($requiredBands as $band) {
        if (!isset($rawConfig[$band])) {
            jsonResponse(400, ['error' => "Missing frequency band: $band"]);
        }
    }

    foreach ($rawConfig as $band => $gain) {
        if (!in_array($band, $requiredBands, true)) {
            jsonResponse(400, ['error' => "Unknown frequency band: $band"]);
        }
        $sanitizedConfig[$band] = validateFiniteFloat($gain, MIN_STUDIO_DB, MAX_STUDIO_DB, $band);
    }
}

try {
    $db = getDB();

    $stmt = $db->prepare(
        'INSERT INTO presets (user_id, title, bands_config) VALUES (:user_id, :title, :bands_config)'
    );
    $stmt->execute([
        ':user_id'      => $userId,
        ':title'        => $title,
        ':bands_config' => json_encode($sanitizedConfig),
    ]);

    $presetId = (int) $db->lastInsertId();

    jsonResponse(201, [
        'message' => 'Preset saved',
        'preset'  => [
            'id'           => $presetId,
            'title'        => $title,
            'bands_config' => $sanitizedConfig,
        ]
    ]);

} catch (PDOException $e) {
    jsonResponse(500, ['error' => 'Server error while saving preset']);
}
