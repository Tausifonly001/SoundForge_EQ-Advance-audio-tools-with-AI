<?php
// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
/**
 * SoundForge AI — User Login
 * POST /api/login.php
 * Body: { "username": "string", "password": "string" }
 */

require_once __DIR__ . '/db_connect.php';

header('Content-Type: application/json');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    jsonResponse(405, ['error' => 'Method not allowed']);
}

$input = json_decode(file_get_contents('php://input'), true);

if (!$input || empty($input['username']) || empty($input['password'])) {
    jsonResponse(400, ['error' => 'Username and password are required']);
}

$username = trim($input['username']);
$password = $input['password'];

try {
    $db = getDB();

    $stmt = $db->prepare('SELECT id, username, password_hash FROM users WHERE username = :username');
    $stmt->execute([':username' => $username]);
    $user = $stmt->fetch();

    if (!$user || !password_verify($password, $user['password_hash'])) {
        jsonResponse(401, ['error' => 'Invalid username or password']);
    }

    // Set session
    $_SESSION['user_id'] = (int) $user['id'];
    $_SESSION['username'] = $user['username'];

    jsonResponse(200, [
        'message' => 'Login successful',
        'user'    => ['id' => (int) $user['id'], 'username' => $user['username']]
    ]);

} catch (PDOException $e) {
    jsonResponse(500, ['error' => 'Server error during login']);
}
