<?php
// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
/**
 * SoundForge AI — Load Presets
 * GET /api/load_presets.php
 */

require_once __DIR__ . '/db_connect.php';

header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    jsonResponse(405, ['error' => 'Method not allowed']);
}

$userId = requireAuth();

try {
    $db = getDB();

    $stmt = $db->prepare(
        'SELECT id, title, bands_config, created_at FROM presets WHERE user_id = :user_id ORDER BY created_at DESC'
    );
    $stmt->execute([':user_id' => $userId]);
    $presets = $stmt->fetchAll();

    // Decode JSON bands_config for each preset
    foreach ($presets as &$preset) {
        $preset['id'] = (int) $preset['id'];
        $preset['bands_config'] = json_decode($preset['bands_config'], true);
    }

    jsonResponse(200, ['presets' => $presets]);

} catch (PDOException $e) {
    jsonResponse(500, ['error' => 'Server error while loading presets']);
}
