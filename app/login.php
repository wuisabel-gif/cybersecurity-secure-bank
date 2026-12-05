<?php
// login.php?user=A&pass=B  -> validate, serve session cookie
require __DIR__ . '/db.php';
start_session();

$user = $_GET['user'] ?? '';
$pass = $_GET['pass'] ?? '';

$stmt = db()->prepare('SELECT id, pass_hash FROM accounts WHERE username = ?');
$stmt->execute([$user]);
$row = $stmt->fetch();

if ($row && password_verify($pass, $row['pass_hash'])) {
    session_regenerate_id(true); // fresh cookie, no fixation
    $_SESSION['uid']  = (int)$row['id'];
    $_SESSION['user'] = $user;
    $_SESSION['ip']   = $_SERVER['REMOTE_ADDR'] ?? ''; // bind session to this IP
    out('login=ok user=' . $user);
} else {
    out('error=bad_credentials');
}
