# Closing Backdoors — How to Read `00-audit.sh` Output

Closing backdoors is situational, so this is a guide, not a blind script. Match
each audit section to the action. **Verify a service is unneeded before killing
it** (the assignment lets you see the baseline services before you install
anything — compare against that). Never disable SSH, Apache, MySQL, or SPHERE infra.

## Section 2 — suspicious PHP (webshells)
A file in `/var/www/html` that is NOT one of our five app files
(`register/login/manage/logout/db.php`) and contains `eval`, `base64_decode`,
`system`, `shell_exec`, or `$_GET[...]` passed to a command = **webshell**.
```bash
sudo cat /var/www/html/SUSPECT.php   # inspect first
sudo rm  /var/www/html/SUSPECT.php   # then remove
```
Even if you miss one, `02-php-hardening.sh` disables the functions it needs.

## Section 3 — unexpected listening ports
Anything listening that isn't Apache (80/443), MySQL (3306 localhost), or SSH
(22) is suspect — e.g. a `nc`/`ncat` bind shell or a python/perl listener.
```bash
sudo ss -tlnp            # find PID/program
sudo kill <PID>          # stop it
# a service: sudo systemctl disable --now <service>
```

## Section 5 — cron / timers (persistence)
A cron entry that re-opens a shell, curls a payload, or runs from `/tmp`:
```bash
sudo crontab -u root -e        # remove the bad line
sudo rm /etc/cron.d/SUSPECT    # or delete the planted file
```

## Section 6 — SSH authorized_keys
Any key your team didn't add (esp. root's) = backdoor. Remove the unknown line
in `~/.ssh/authorized_keys`. Optionally set `PasswordAuthentication no` in
`/etc/ssh/sshd_config` — but keep the key access you rely on or you lock yourself out.

## Section 7 — rogue accounts / sudo
- UID 0 account other than `root` = backdoor root → `sudo passwd -l BADUSER`
- Unexpected NOPASSWD entries in `/etc/sudoers.d/` → remove

## Section 9 — SUID/SGID
Unusual SUID binary (SUID `bash`/`python`, or anything in `/tmp`) = priv-esc backdoor:
```bash
sudo chmod u-s /path/to/suspect
```

## After closing ANYTHING
1. Re-run `sudo bash 00-audit.sh` — confirm the finding is gone.
2. Re-verify the app: `curl -s http://localhost/register.php?user=chk\&pass=pw`.
3. Confirm you can still SSH from a SECOND terminal before you log out.
