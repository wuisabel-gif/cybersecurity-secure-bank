# Defense: session bound to client IP (anti cookie-sniffing)

## The threat
Traffic is plaintext HTTP, so an attacker on the red network can **sniff session
cookies** off the wire (tcpdump) and **replay** them to hijack a logged-in user
and drain their account. The red team has a working script that does exactly this
(sniff `Cookie:` → replay to `manage.php?action=withdraw`). Team 1 can run the
same attack against us.

## The fix (in the app, no HTTPS needed)
Bind each session to the IP address that logged in. A stolen cookie replayed from
the attacker's IP won't match → rejected. Legit clients keep one IP for the whole
session, so they're unaffected.

`login.php` — record the IP on successful login:
```php
$_SESSION['ip'] = $_SERVER['REMOTE_ADDR'] ?? '';
```
`manage.php` — reject a mismatched IP right after the login check:
```php
if (($_SESSION['ip'] ?? '') !== ($_SERVER['REMOTE_ADDR'] ?? '')) {
    out('error=session_mismatch'); exit;
}
```

## Why it's safe for scoring
The scoring client does login → manage in one session from one IP, so it always
passes. Only a cookie used from a *different* IP (i.e. a thief) is blocked.

## Residual risk / note
- An attacker who both sniffs AND spoofs the victim's source IP could still
  bypass this. Full fix for sniffing is **HTTPS** (encrypts the cookie so it
  can't be read off the wire) — but that needs coordinating with the professor
  so her client uses `https://`. IP-binding needs no coordination and stops the
  current red script, so it ships now.

Deployed and verified on blueserver (uscbank6). Committed:
`Bind session to client IP: defeats cookie-sniffing/replay attack`.
