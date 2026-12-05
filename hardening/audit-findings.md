# Audit Findings — blueserver (uscbank6), 2026-10-21

Raw audit output is saved on the node at `~/audit.txt` (SPHERE-ephemeral — this
file is the durable summary).

## 🚨 Backdoor found: passwordless root via `test` account
`/etc/sudoers.d/test` contains:
```
Defaults:test !requiretty
test ALL=(ALL) NOPASSWD: ALL
```
A `test` user (uid 1000, /home/test, /bin/bash) can `sudo` to root with **no
password**. Privilege-escalation backdoor.

**Close:**
```bash
sudo rm /etc/sudoers.d/test
sudo visudo -c
sudo passwd -l test
```
Removes only `test`'s free root; root and all real logins are untouched.

## Reviewed and CLEAN (do not change)
- **Cron (§5):** stock Debian jobs only (apache2, apt-compat, dpkg, logrotate,
  e2scrub, php sessionclean). No persistence backdoor.
- **SSH keys (§6):** every authorized key belonged to a classmate, the course
  staff, or the testbed provisioning accounts — all expected on a shared lab
  image. Each key only admits its owner, and removing the staff key would lock
  out the grader, so these were left untouched. (Using others' accounts to hop
  in is out of scope per the assignment anyway.)
- **UID 0 (§7):** only `root`. No rogue superuser.
- **SUID (§9):** all standard Debian binaries. Nothing planted.
- **Recent files (§8):** our 5 app files + a teammate's bash_history. Expected.

## Sections 1–4 — REVIEWED, CLEAN
- **§1 docroot:** only the 5 app files + index.html; db.php already 640 root:www-data. No webshells.
- **§2 suspicious PHP:** empty — no backdoor markers in any PHP.
- **§3 listening ports:** Apache *:80, SSH :22, MariaDB 127.0.0.1:3306 (localhost-only,
  not network-exposed), systemd-resolve DNS. No bind shells or rogue listeners.
- **§4 processes:** kernel threads + init only. Nothing planted.

## Bottom line
Whole-box audit = ONE finding: the `test` passwordless-root backdoor (above).
Everything else is clean.

## Next steps after closing the backdoor
1. Re-run `sudo bash ~/00-audit.sh` — confirm `/etc/sudoers.d/test` is gone.
2. Run `01-app-perms.sh`, `02-php-hardening.sh`, `03-apache-hardening.sh`.
3. Verify M1/M2 still pass.
