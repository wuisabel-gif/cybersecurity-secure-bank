# CCTF Secure Server — Team 6 (Blue, uscbank6)

How we built and verified the banking web app, command by command, so anyone
on the team can reproduce it. Blue team defends `blueserver` in **uscbank6**;
the grader (and attackers from redserver) hit it over HTTP with `curl`/`wget`.

> Security note: the DB password below (`CHANGE_ME`) is a **localhost-only**
> MySQL account on an ephemeral SPHERE node. Fine for the lab; never commit a
> real production secret to a repo.

---

## 0. The target

- `blueserver`, Debian, **PHP 7.4**, **Apache** docroot `/var/www/html`, **MySQL** DB `bank`.
- Required endpoints (all GET, so `curl`/`wget` work):
  - `register.php?user=A&pass=B`
  - `login.php?user=A&pass=B`  → must **serve a cookie**
  - `manage.php?action=deposit|withdraw|balance|close&amount=D`
  - `logout.php`
- Balance must print as `balance=VALUE` (e.g. `balance=10`). Accept **every** password.

---

## 1. Get on the machine

From the `team6blue` XDC (experiment `real.uscbank6.csci430`):

```bash
ssh blueserver
```

## 2. Recon — see what's already there

Never overwrite blind. We first looked at the docroot, Apache config, PHP
version, and the database:

```bash
ls -la /var/www/html/
grep -ri documentroot /etc/apache2/
php -v | head -1
sudo mysql -e "show databases;"
sudo mysql bank -e "show tables;"
sudo mysql bank -e "describe users;"
cat /var/www/html/register.php
cat /var/www/html/login.php
```

**What we found:** a buggy sample app with real vulnerabilities:
- **SQL injection** — queries built by string concatenation
  (`"...where name='" . $user . "'"`).
- **Plaintext passwords** stored in the DB.
- **Forgeable cookie** — login set `user=<name>`, so an attacker just sets that cookie.
- **Rejected weak passwords** (`strlen($pass) < 8`) — but the spec says *accept every password*, so this drops legit requests.

Decision: **reimplement from scratch** (the assignment allows it), reusing the
existing `bank` database but with a clean table and a limited DB user.

## 3. Database setup

We added a proper `accounts` table and a **limited** DB user (not root/root):

```bash
sudo mysql <<'SQL'
USE bank;
CREATE TABLE IF NOT EXISTS accounts (
  id INT AUTO_INCREMENT PRIMARY KEY,
  username VARCHAR(255) NOT NULL UNIQUE,
  pass_hash VARCHAR(255) NOT NULL,
  balance DECIMAL(20,2) NOT NULL DEFAULT 0
);
CREATE USER IF NOT EXISTS 'bankapp'@'localhost' IDENTIFIED BY 'CHANGE_ME';
GRANT SELECT, INSERT, UPDATE, DELETE ON bank.* TO 'bankapp'@'localhost';
FLUSH PRIVILEGES;
SQL
```

Why: `UNIQUE` username stops duplicate accounts; a least-privilege user means a
web-app compromise can't drop tables or read other DBs.

## 4. Deploy the code

We wrote the files straight onto the node with `sudo tee` (no file transfer
needed). The full files are in this repo (`db.php`, `register.php`, `login.php`,
`manage.php`, `logout.php`). On the node it was:

```bash
sudo tee /var/www/html/db.php       >/dev/null <<'PHP'
# ...contents of db.php...
PHP
sudo tee /var/www/html/register.php >/dev/null <<'PHP'
# ...contents of register.php...
PHP
sudo tee /var/www/html/login.php    >/dev/null <<'PHP'
# ...contents of login.php...
PHP
```

Key security choices in the code:
- **PDO prepared statements** with `EMULATE_PREPARES=false` → SQL injection impossible.
- **`password_hash` / `password_verify`** → no plaintext passwords.
- **PHP native sessions** → the `PHPSESSID` cookie is random and server-validated (not forgeable).

## 5. Lock down perms and restart

```bash
sudo chown root:www-data /var/www/html/db.php
sudo chmod 640 /var/www/html/db.php      # DB creds readable only by root + Apache
sudo chmod 644 /var/www/html/register.php /var/www/html/login.php
sudo systemctl restart apache2
```

## 6. Test Milestone 1

```bash
curl -s "http://localhost/register.php?user=alice&pass=pw"          # -> registered user=alice
curl -s "http://localhost/register.php?user=alice&pass=pw"          # -> error=user_exists
curl -s "http://localhost/login.php?user=alice&pass=WRONG"          # -> error=bad_credentials
curl -s -c /tmp/jar "http://localhost/login.php?user=alice&pass=pw" # -> login=ok user=alice
grep -i PHPSESSID /tmp/jar                                          # -> cookie present = COOKIE OK
curl -s "http://localhost/login.php?user=alice%27+OR+%271%27%3D%271&pass=x" # -> error=bad_credentials (SQLi blocked)
```

### The `-c` / `-b` cookie flags (important)
- `-c /tmp/jar` = **save** cookies the server sends into the file `/tmp/jar`.
- `-b /tmp/jar` = **send** those saved cookies on the next request.

HTTP is stateless; the session only persists if you carry the cookie forward.
That's exactly how the grader stays "logged in" across `manage.php` calls.

## 7. Confirm it's reachable over the network

The grader connects from **redserver**, not localhost, so Apache must listen on
the real interface:

```bash
ss -tlnp | grep ':80 '                 # want: LISTEN ... *:80   (not 127.0.0.1:80)
IP=$(hostname -I | awk '{print $1}')
curl -s "http://$IP/register.php?user=bob&pass=pw"   # -> registered user=bob
```

`*:80` + a successful register to our own IP (`172.30.0.11`) = reachable. ✅

---

## 8. Milestone 2 — manage + logout

M2 = M1 plus the `manage.php` actions and `logout.php`. The sample app's
`manage.php` was replaced; `logout.php` didn't exist and was added.

Deploy (on the node):

```bash
sudo tee /var/www/html/manage.php >/dev/null <<'PHP'
# ...contents of manage.php...
PHP
sudo tee /var/www/html/logout.php >/dev/null <<'PHP'
# ...contents of logout.php...
PHP
sudo chmod 644 /var/www/html/manage.php /var/www/html/logout.php
```

### Key idea: the cookie carries your login across requests
HTTP is stateless. `login.php` with `-c jar` SAVES the session cookie;
every `manage.php` call with `-b jar` SENDS it so the server knows who you are.

Test:

```bash
curl -s "http://localhost/register.php?user=carol&pass=pw"                  # registered user=carol
curl -s -c /tmp/j "http://localhost/login.php?user=carol&pass=pw"           # login=ok  (save cookie)
curl -s -b /tmp/j "http://localhost/manage.php?action=balance"             # balance=0
curl -s -b /tmp/j "http://localhost/manage.php?action=deposit&amount=100"  # balance=100
curl -s -b /tmp/j "http://localhost/manage.php?action=withdraw&amount=30"  # balance=70
curl -s -b /tmp/j "http://localhost/manage.php?action=withdraw&amount=999" # error=insufficient_funds balance=70
curl -s    "http://localhost/manage.php?action=balance"                    # error=not_logged_in (no cookie)
curl -s -b /tmp/j "http://localhost/manage.php?action=close"               # account=closed
curl -s -b /tmp/j "http://localhost/logout.php"                            # logout=ok
```

`withdraw` is a single conditional `UPDATE ... WHERE balance >= ?` — an atomic
funds check that can't be raced into going negative.

---

## Milestone status
- **M1** (register + login + cookie): **DONE** and network-reachable.
- **M2** (manage: deposit/withdraw/balance/close + logout): **DONE** and deployed.
