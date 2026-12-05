#!/usr/bin/env bash
# Lock down docroot file permissions and hide DB credentials.
# Reversible, low risk. Usage: sudo bash 01-app-perms.sh
set -euo pipefail
DOCROOT=/var/www/html

echo "[*] Setting ownership root:www-data on docroot"
chown -R root:www-data "$DOCROOT"

echo "[*] Dirs 750, files 640 (Apache can read/execute, others cannot)"
find "$DOCROOT" -type d -exec chmod 750 {} \;
find "$DOCROOT" -type f -exec chmod 640 {} \;

echo "[*] db.php holds DB creds — ensure it's 640 root:www-data"
[ -f "$DOCROOT/db.php" ] && chmod 640 "$DOCROOT/db.php" && chown root:www-data "$DOCROOT/db.php"

echo "[*] Docroot should not be world-writable:"
find "$DOCROOT" -perm -0002 -ls || echo "    none (good)"

echo "[*] Current docroot listing:"
ls -la "$DOCROOT"
echo "[+] Done. Verify the app still serves:  curl -s http://localhost/register.php?user=permtest\&pass=pw"
# ponytail: 640 is enough here; go stricter (per-file acl) only if a finding demands it
