<?php
// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
/**
 * SoundForge AI — Delete Preset
 * DELETE /api/delete_preset.php?id=<preset_id>
 */

require_once __DIR__ . '/db_connect.php';

header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'DELETE') {
    jsonResponse(405, ['error' => 'Method not allowed']);
}

$userId = requireAuth();

$presetId = isset($_GET['id']) ? (int) $_GET['id'] : 0;

if ($presetId <= 0) {
    jsonResponse(400, ['error' => 'Valid preset ID is required']);
}

try {
    $db = getDB();

    // Only delete if the preset belongs to the authenticated user
    $stmt = $db->prepare('DELETE FROM presets WHERE id = :id AND user_id = :user_id');
    $stmt->execute([':id' => $presetId, ':user_id' => $userId]);

    if ($stmt->rowCount() === 0) {
        jsonResponse(404, ['error' => 'Preset not found or access denied']);
    }

    jsonResponse(200, ['message' => 'Preset deleted']);

} catch (PDOException $e) {
    jsonResponse(500, ['error' => 'Server error while deleting preset']);
}
