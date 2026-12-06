<?php
// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
/**
 * SoundForge AI — Logout
 * POST /api/logout.php
 */

require_once __DIR__ . '/db_connect.php';

header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    jsonResponse(405, ['error' => 'Method not allowed']);
}

$_SESSION = [];
if (ini_get('session.use_cookies')) {
    $params = session_get_cookie_params();
    setcookie(session_name(), '', time() - 42000,
        $params['path'], $params['domain'],
        $params['secure'], $params['httponly']
    );
}
session_destroy();

jsonResponse(200, ['message' => 'Logged out successfully']);
