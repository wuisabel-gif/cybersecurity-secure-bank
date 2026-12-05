<?php
// Shared DB + session + output helpers. Keep credentials here only.
const DB_DSN  = 'mysql:host=localhost;dbname=bank;charset=utf8mb4';
const DB_USER = 'bankapp';
const DB_PASS = 'CHANGE_ME'; // match schema.sql

function db(): PDO {
    static $pdo = null;
    if ($pdo === null) {
        $pdo = new PDO(DB_DSN, DB_USER, DB_PASS, [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_EMULATE_PREPARES   => false, // real prepared stmts -> no SQLi
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        ]);
    }
    return $pdo;
}

function start_session(): void {
    session_set_cookie_params(['httponly' => true, 'samesite' => 'Lax']);
    session_start();
}

// Money as string -> MySQL does exact DECIMAL math. Blocks negatives/junk at the boundary.
function valid_amount(?string $a): bool {
    return $a !== null && preg_match('/^\d+(\.\d{1,2})?$/', $a) === 1;
}

// "balance=10" not "balance=10.00"
function fmt($v): string {
    $s = rtrim(rtrim(number_format((float)$v, 2, '.', ''), '0'), '.');
    return $s === '' ? '0' : $s;
}

function out(string $msg): void {
    header('Content-Type: text/plain');
    echo $msg . "\n";
}
