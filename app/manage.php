<?php
// manage.php?action=deposit|withdraw|balance|close&amount=D  (needs login cookie)
require __DIR__ . '/db.php';
start_session();

$uid = $_SESSION['uid'] ?? null;
if ($uid === null) { out('error=not_logged_in'); exit; }

// Session is bound to the IP that logged in: a sniffed/replayed cookie from
// another IP (cookie-theft attack) is rejected. Legit clients keep one IP.
if (($_SESSION['ip'] ?? '') !== ($_SERVER['REMOTE_ADDR'] ?? '')) {
    out('error=session_mismatch'); exit;
}

$action = $_GET['action'] ?? '';
$amount = $_GET['amount'] ?? null;

// "balance=10" not "balance=10.00"
function fmt($v): string {
    $s = rtrim(rtrim(number_format((float)$v, 2, '.', ''), '0'), '.');
    return $s === '' ? '0' : $s;
}
// money as string -> MySQL does exact DECIMAL math; blocks negatives/junk at the boundary
function valid_amount(?string $a): bool {
    return $a !== null && preg_match('/^\d+(\.\d{1,2})?$/', $a) === 1;
}
function current_balance(int $uid) {
    $s = db()->prepare('SELECT balance FROM accounts WHERE id = ?');
    $s->execute([$uid]);
    return $s->fetchColumn();
}

switch ($action) {
    case 'balance':
        out('balance=' . fmt(current_balance($uid)));
        break;

    case 'deposit':
        if (!valid_amount($amount)) { out('error=invalid_amount'); break; }
        $s = db()->prepare('UPDATE accounts SET balance = balance + ? WHERE id = ?');
        $s->execute([$amount, $uid]);
        out('balance=' . fmt(current_balance($uid)));
        break;

    case 'withdraw':
        if (!valid_amount($amount)) { out('error=invalid_amount'); break; }
        // conditional update = atomic funds check, no race
        $s = db()->prepare('UPDATE accounts SET balance = balance - ? WHERE id = ? AND balance >= ?');
        $s->execute([$amount, $uid, $amount]);
        if ($s->rowCount() === 0) {
            out('error=insufficient_funds balance=' . fmt(current_balance($uid)));
        } else {
            out('balance=' . fmt(current_balance($uid)));
        }
        break;

    case 'close':
        $s = db()->prepare('DELETE FROM accounts WHERE id = ?');
        $s->execute([$uid]);
        $_SESSION = [];
        session_destroy();
        out('account=closed');
        break;

    default:
        out('error=unknown_action');
}
