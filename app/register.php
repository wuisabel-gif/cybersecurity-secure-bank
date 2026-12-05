<?php
// register.php?user=A&pass=B  -> create account
require __DIR__ . '/db.php';

$user = $_GET['user'] ?? '';
$pass = $_GET['pass'] ?? '';

// Username must be non-empty and fit the column; password: accept anything non-empty.
if ($user === '' || strlen($user) > 255 || $pass === '') {
    out('error=invalid_params');
    exit;
}

try {
    $stmt = db()->prepare('INSERT INTO accounts (username, pass_hash, balance) VALUES (?, ?, 0)');
    $stmt->execute([$user, password_hash($pass, PASSWORD_DEFAULT)]);
    out('registered user=' . $user);
} catch (PDOException $e) {
    // 23000 = duplicate username
    out($e->getCode() === '23000' ? 'error=user_exists' : 'error=server');
}
