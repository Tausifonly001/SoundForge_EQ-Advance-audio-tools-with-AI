<?php
// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
/**
 * SoundForge AI — Database Connection
 * PDO connection with secure defaults.
 */

session_start();

define('DB_HOST', 'localhost');
define('DB_NAME', 'soundforge');
define('DB_USER', 'root');
define('DB_PASS', '');

function getDB(): PDO {
    static $pdo = null;
    if ($pdo === null) {
        $dsn = 'mysql:host=' . DB_HOST . ';dbname=' . DB_NAME . ';charset=utf8mb4';
        $pdo = new PDO($dsn, DB_USER, DB_PASS, [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
        ]);
    }
    return $pdo;
}

/**
 * Send a JSON response with the given status code and data.
 */
function jsonResponse(int $status, array $data): void {
    http_response_code($status);
    header('Content-Type: application/json');
    echo json_encode($data);
    exit;
}

/**
 * Require an active user session or return 401.
 */
function requireAuth(): int {
    if (!isset($_SESSION['user_id'])) {
        jsonResponse(401, ['error' => 'Authentication required']);
    }
    return (int) $_SESSION['user_id'];
}
