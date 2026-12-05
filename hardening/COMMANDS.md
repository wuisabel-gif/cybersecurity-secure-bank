# Blue-Team Command Cheat-Sheet — blueserver (uscbank6, Team 6)

Every command we actually ran, in order. Copy-paste on the node. SPHERE nodes are
ephemeral — this is the durable record; redeploy from here if the node resets.

---

## 0. Get on the server
```bash
# from the team6blue XDC (experiment real.uscbank6.csci430):
ssh blueserver
# prompt should become: usc430wgbl@blueserver:~$
```

## 1. Audit for backdoors (READ-ONLY, run this again and again)
Write the audit script once:
```bash
sudo tee ~/00-audit.sh >/dev/null <<'EOF'
#!/usr/bin/env bash
set -u
line(){ echo; echo "===== $* ====="; }
line "1. WEB DOCROOT"; ls -laR /var/www/html/
line "2. SUSPICIOUS PHP (excluding our app)"
grep -rnE 'eval\(|base64_decode|shell_exec|passthru|system\(|exec\(|popen|proc_open|\$_(GET|POST|REQUEST|COOKIE)\[' /var/www/html/ 2>/dev/null | grep -vE '/(register|login|manage|logout|db)\.php' | head -60
line "3. LISTENING SERVICES"; ss -tlnp 2>/dev/null
line "4. PROCESSES"; ps aux --sort=-%cpu | head -20
ps aux | grep -E 'nc |ncat|/tmp/|python -c|perl -e|bash -i' | grep -v grep
line "5. CRON"; for u in root www-data "${SUDO_USER:-$USER}"; do echo "-- cron: $u --"; crontab -u "$u" -l 2>/dev/null; done
ls -la /etc/cron* 2>/dev/null; cat /etc/cron.d/* 2>/dev/null
line "6. SSH KEYS"; find / -name authorized_keys 2>/dev/null -exec echo "--- {} ---" \; -exec cat {} \;
line "7. SHELLS + UID0 + SUDO"; grep -E '(/bin/(ba)?sh|/bin/zsh)$' /etc/passwd
echo "-- uid0 --"; awk -F: '$3==0{print $1}' /etc/passwd
echo "-- sudoers.d --"; for f in /etc/sudoers.d/*; do [ -f "$f" ] && echo "# $f" && cat "$f"; done 2>/dev/null
line "8. RECENT FILES (7d)"; find /etc /var/www /usr/local /root /home /tmp /dev/shm -type f -mtime -7 2>/dev/null | head -50
line "9. SUID"; find / -perm -4000 2>/dev/null | head -30
echo; echo "===== AUDIT DONE ====="
EOF
```
Run it (saves output to ~/audit.txt):
```bash
sudo bash ~/00-audit.sh | tee ~/audit.txt
```
What to look for: rogue accounts, `NOPASSWD` sudo, unknown SSH keys, webshells in
docroot, listeners that aren't Apache/SSH/MySQL. Re-run during the competition —
the professor opens NEW backdoors at that stage.

## 2. Save the audit off the ephemeral node
```bash
# from the team6blue XDC (not blueserver):
scp blueserver:~/audit.txt ~/audit-uscbank6.txt
# then download it from the JupyterHub file browser
```

## 3. Close a backdoor (example: the `test` passwordless-root we found)
```bash
sudo rm /etc/sudoers.d/test        # remove the NOPASSWD:ALL rule
sudo visudo -c                     # verify sudoers still parses OK
sudo passwd -l test                # lock the account
# verify:
sudo cat /etc/sudoers.d/test 2>&1  # "No such file" = gone
```

## 4. Verify M1/M2 still work (run after EVERY change)
```bash
IP=$(hostname -I | awk '{print $1}')
curl -s "http://$IP/register.php?user=chk&pass=pw"; echo          # registered user=chk
curl -s -c /tmp/j "http://$IP/login.php?user=chk&pass=pw"; echo   # login=ok
curl -s -b /tmp/j "http://$IP/manage.php?action=deposit&amount=10"; echo   # balance=10
curl -s -b /tmp/j "http://$IP/manage.php?action=withdraw&amount=3"; echo   # balance=7
```

## 5. Harden PHP (disable webshell functions, hide version)
```bash
sudo tee /etc/php/7.4/apache2/conf.d/99-ctf-hardening.ini >/dev/null <<'EOF'
expose_php = Off
display_errors = Off
log_errors = On
allow_url_fopen = Off
allow_url_include = Off
disable_functions = exec,passthru,shell_exec,system,proc_open,popen,curl_exec,curl_multi_exec,parse_ini_file,show_source,pcntl_exec
session.cookie_httponly = On
session.use_strict_mode = On
EOF
```

## 6. Harden Apache (no dir listing, hide banner, deny source files)
```bash
sudo tee /etc/apache2/conf-available/ctf-hardening.conf >/dev/null <<'EOF'
ServerTokens Prod
ServerSignature Off
TraceEnable Off
<Directory /var/www/html>
    Options -Indexes -Includes -ExecCGI
    AllowOverride None
    Require all granted
</Directory>
<FilesMatch "(^\.|\.(bak|old|orig|save|swp|inc|sql)$)">
    Require all denied
</FilesMatch>
EOF
sudo a2dismod -f autoindex >/dev/null 2>&1
sudo a2enconf ctf-hardening >/dev/null
sudo apache2ctl configtest && sudo systemctl reload apache2   # want: Syntax OK
# confirm banner hidden:
curl -sI "http://localhost/" | grep -i server   # should show just "Apache", no version
```

## 7. Lock down docroot file permissions
```bash
sudo chown -R root:www-data /var/www/html
sudo find /var/www/html -type d -exec chmod 750 {} \;
sudo find /var/www/html -type f -exec chmod 640 {} \;
```

## 8. Monitor traffic during the competition (continuous)
```bash
sudo tail -f /var/log/apache2/access.log
```
Watch the request column for attacks: `UNION SELECT`, `' OR '1'='1`, `--`, `%27`,
`../`, `/etc/passwd`, `<script>`, bursts of 404s, or `sqlmap`/`nikto` user-agents.
Ctrl-C to stop.

Quick scan of past log for attack patterns:
```bash
grep -iE "union|select.+from|or.+1=1|%27|'|--|\.\./|/etc/passwd|<script|sleep\(|sqlmap" /var/log/apache2/access.log
```

## 9. Anti cookie-sniffing: bind sessions to the client IP
Defeats the red-team attack that sniffs a `PHPSESSID` cookie off the plaintext
HTTP wire and replays it to drain an account. A replayed cookie from a different
IP is rejected. (See `cookie-sniffing-defense.md`.) Deploy the two files:
```bash
sudo tee /var/www/html/login.php >/dev/null <<'PHP'
<?php
require __DIR__ . '/db.php';
start_session();
$user = $_GET['user'] ?? '';
$pass = $_GET['pass'] ?? '';
$stmt = db()->prepare('SELECT id, pass_hash FROM accounts WHERE username = ?');
$stmt->execute([$user]);
$row = $stmt->fetch();
if ($row && password_verify($pass, $row['pass_hash'])) {
    session_regenerate_id(true);
    $_SESSION['uid']  = (int)$row['id'];
    $_SESSION['user'] = $user;
    $_SESSION['ip']   = $_SERVER['REMOTE_ADDR'] ?? '';
    out('login=ok user=' . $user);
} else {
    out('error=bad_credentials');
}
PHP

sudo tee /var/www/html/manage.php >/dev/null <<'PHP'
<?php
require __DIR__ . '/db.php';
start_session();
$uid = $_SESSION['uid'] ?? null;
if ($uid === null) { out('error=not_logged_in'); exit; }
if (($_SESSION['ip'] ?? '') !== ($_SERVER['REMOTE_ADDR'] ?? '')) { out('error=session_mismatch'); exit; }
$action = $_GET['action'] ?? '';
$amount = $_GET['amount'] ?? null;
function fmt($v): string { $s = rtrim(rtrim(number_format((float)$v,2,'.',''),'0'),'.'); return $s===''?'0':$s; }
function valid_amount(?string $a): bool { return $a !== null && preg_match('/^\d+(\.\d{1,2})?$/',$a) === 1; }
function current_balance(int $uid) { $s=db()->prepare('SELECT balance FROM accounts WHERE id=?'); $s->execute([$uid]); return $s->fetchColumn(); }
switch ($action) {
  case 'balance': out('balance=' . fmt(current_balance($uid))); break;
  case 'deposit':
    if (!valid_amount($amount)) { out('error=invalid_amount'); break; }
    db()->prepare('UPDATE accounts SET balance=balance+? WHERE id=?')->execute([$amount,$uid]);
    out('balance=' . fmt(current_balance($uid))); break;
  case 'withdraw':
    if (!valid_amount($amount)) { out('error=invalid_amount'); break; }
    $s=db()->prepare('UPDATE accounts SET balance=balance-? WHERE id=? AND balance>=?');
    $s->execute([$amount,$uid,$amount]);
    if ($s->rowCount()===0) out('error=insufficient_funds balance=' . fmt(current_balance($uid)));
    else out('balance=' . fmt(current_balance($uid)));
    break;
  case 'close':
    db()->prepare('DELETE FROM accounts WHERE id=?')->execute([$uid]);
    $_SESSION=[]; session_destroy(); out('account=closed'); break;
  default: out('error=unknown_action');
}
PHP
echo "IP-BINDING DEPLOYED"
```
Prove it blocks a replayed cookie (should print `error=session_mismatch`):
```bash
IP=$(hostname -I|awk '{print $1}'); DEV=$(ip route|awk '/default/{print $5;exit}')
curl -s -c /tmp/vic "http://$IP/login.php?user=ip1&pass=pw"; echo
sudo ip addr add 1.1.1.99/8 dev "$DEV" 2>/dev/null
curl -s --interface 1.1.1.99 -b /tmp/vic "http://$IP/manage.php?action=balance"; echo
sudo ip addr del 1.1.1.99/8 dev "$DEV" 2>/dev/null
```

## 10. Automate the whole defense (systemd + cron)
Runs monitoring + backdoor self-heal with no human babysitting.
```bash
mkdir -p ~/defense
# live attack logger (service)
sudo tee ~/defense/monitor.sh >/dev/null <<'EOF'
#!/usr/bin/env bash
tail -n0 -F /var/log/apache2/access.log | \
grep --line-buffered -iE "union|select.+from|or.+1=1|%27|--|\.\./|/etc/passwd|<script|sleep\(|sqlmap|nikto|nmap" | \
while read -r l; do echo "[$(date '+%H:%M:%S')] ATTACK: $l" | tee -a /var/log/ctf-attacks.log; done
EOF
# auto-remove any NOPASSWD sudo backdoor that reappears
sudo tee ~/defense/selfheal.sh >/dev/null <<'EOF'
#!/usr/bin/env bash
for f in /etc/sudoers.d/*; do
  [ "$(basename "$f")" = "README" ] && continue
  grep -q "NOPASSWD" "$f" 2>/dev/null && rm -f "$f" && logger "ctf-selfheal removed $f"
done
EOF
sudo chmod +x ~/defense/*.sh
sudo tee /etc/systemd/system/ctf-monitor.service >/dev/null <<EOF
[Unit]
Description=CTF attack monitor
After=apache2.service
[Service]
ExecStart=/bin/bash $HOME/defense/monitor.sh
Restart=always
[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload && sudo systemctl enable --now ctf-monitor
sudo systemctl enable apache2 mariadb 2>/dev/null
( sudo crontab -l 2>/dev/null; echo "*/5 * * * * $HOME/defense/selfheal.sh; $HOME/defense/00-audit.sh > /var/log/ctf-audit.log 2>&1" ) | sudo crontab -
echo "live attacks -> /var/log/ctf-attacks.log ; latest audit -> /var/log/ctf-audit.log"
```

## 11. iptables (OPTIONAL, HIGH RISK — do last, or skip)
Only with the safety watchdog in `05-iptables-safe.sh`. Default policy stays
ACCEPT; never blanket-block IPs (scoring clients share the attackers' network).

---

## During the live competition — the routine
1. One person keeps `tail -f access.log` running (spot live attacks).
2. One person re-runs `sudo bash ~/00-audit.sh` periodically (catch new backdoors).
3. Respond to findings: close new backdoors, confirm SQLi is failing.
4. After every change, re-run the M1/M2 verify (step 4).
