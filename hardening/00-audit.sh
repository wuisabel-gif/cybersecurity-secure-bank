#!/usr/bin/env bash
# Read-only backdoor / intrusion audit for blueserver. Changes NOTHING.
# Usage: sudo bash 00-audit.sh | tee audit.txt
set -u
line(){ echo; echo "===== $* ====="; }

line "1. WEB DOCROOT (webshells / unexpected .php)"
ls -laR /var/www/html/

line "2. SUSPICIOUS PHP (backdoor markers, excluding our own app)"
grep -rnE 'eval\(|base64_decode|shell_exec|passthru|system\(|exec\(|popen|proc_open|\$_(GET|POST|REQUEST|COOKIE)\[' /var/www/html/ 2>/dev/null \
  | grep -vE '/(register|login|manage|logout|db)\.php' | head -60

line "3. LISTENING TCP/UDP SERVICES (unexpected open ports)"
ss -tlnp 2>/dev/null || netstat -tlnp 2>/dev/null
echo "-- udp --"; ss -ulnp 2>/dev/null | head -20

line "4. RUNNING PROCESSES (top by cpu + anything odd)"
ps aux --sort=-%cpu | head -25
echo "-- listeners' parent procs --"; ps aux | grep -E 'nc |ncat|/tmp/|python -c|perl -e|bash -i' | grep -v grep

line "5. CRON / TIMERS (persistence)"
for u in root www-data "${SUDO_USER:-$USER}"; do echo "-- crontab: $u --"; crontab -u "$u" -l 2>/dev/null; done
echo "-- /etc/cron* --"; ls -la /etc/cron* 2>/dev/null
echo "-- cron.d contents --"; cat /etc/cron.d/* 2>/dev/null
echo "-- systemd timers --"; systemctl list-timers --all 2>/dev/null | head -20

line "6. SSH AUTHORIZED KEYS (backdoor access)"
find / -name authorized_keys 2>/dev/null -exec echo "--- {} ---" \; -exec cat {} \;
echo "-- sshd config highlights --"; grep -vE '^#|^$' /etc/ssh/sshd_config 2>/dev/null

line "7. ACCOUNTS WITH LOGIN SHELLS + SUDO RIGHTS"
grep -E '(/bin/(ba)?sh|/bin/zsh)$' /etc/passwd
echo "-- uid 0 accounts (should only be root) --"; awk -F: '$3==0{print $1}' /etc/passwd
echo "-- sudoers --"; cat /etc/sudoers 2>/dev/null | grep -vE '^#|^$'
echo "-- sudoers.d --"; for f in /etc/sudoers.d/*; do [ -f "$f" ] && echo "# $f" && cat "$f"; done 2>/dev/null

line "8. RECENTLY MODIFIED FILES (last 7 days)"
find /etc /var/www /usr/local /root /home /tmp /dev/shm -type f -mtime -7 2>/dev/null | head -60

line "9. SUID / SGID BINARIES (privilege backdoors; review unusual ones)"
find / -perm -4000 -o -perm -2000 2>/dev/null | head -40

line "10. WORLD-WRITABLE FILES IN WEB ROOT (upload backdoors)"
find /var/www -type f -perm -0002 2>/dev/null

echo; echo "===== AUDIT DONE — review sections 2,3,5,6,7,8 most closely ====="
