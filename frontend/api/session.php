<?php
// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
/**
 * SoundForge AI — Session Check
 * GET /api/session.php
 */

require_once __DIR__ . '/db_connect.php';

header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    jsonResponse(405, ['error' => 'Method not allowed']);
}

if (isset($_SESSION['user_id'])) {
    jsonResponse(200, [
        'authenticated' => true,
        'user' => [
            'id'       => (int) $_SESSION['user_id'],
            'username' => $_SESSION['username']
        ]
    ]);
} else {
    jsonResponse(200, ['authenticated' => false]);
}
