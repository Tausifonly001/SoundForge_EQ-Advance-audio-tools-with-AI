<?php
// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
/**
 * SoundForge AI — User Registration
 * POST /api/register.php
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

// Validate username length
if (strlen($username) < 3 || strlen($username) > 50) {
    jsonResponse(400, ['error' => 'Username must be between 3 and 50 characters']);
}

// Validate password strength
if (strlen($password) < 6) {
    jsonResponse(400, ['error' => 'Password must be at least 6 characters']);
}

try {
    $db = getDB();

    // Check for duplicate username
    $stmt = $db->prepare('SELECT id FROM users WHERE username = :username');
    $stmt->execute([':username' => $username]);

    if ($stmt->fetch()) {
        jsonResponse(409, ['error' => 'Username already taken']);
    }

    // Hash password and insert
    $hash = password_hash($password, PASSWORD_DEFAULT);
    $stmt = $db->prepare('INSERT INTO users (username, password_hash) VALUES (:username, :hash)');
    $stmt->execute([':username' => $username, ':hash' => $hash]);

    $userId = (int) $db->lastInsertId();

    // Auto-login after registration
    $_SESSION['user_id'] = $userId;
    $_SESSION['username'] = $username;

    jsonResponse(201, [
        'message' => 'Registration successful',
        'user'    => ['id' => $userId, 'username' => $username]
    ]);

} catch (PDOException $e) {
    jsonResponse(500, ['error' => 'Server error during registration']);
}
