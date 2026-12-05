#!/usr/bin/env bash
# Harden Apache: no directory listing, hide version banner, safe options.
# Usage: sudo bash 03-apache-hardening.sh
set -euo pipefail

SEC=/etc/apache2/conf-available/ctf-hardening.conf
echo "[*] Writing $SEC"
cat > "$SEC" <<'EOF'
# CTF blue-team Apache hardening
ServerTokens Prod
ServerSignature Off
TraceEnable Off

<Directory /var/www/html>
    Options -Indexes -Includes -ExecCGI
    AllowOverride None
    Require all granted
</Directory>

# don't serve dotfiles / backups / sources
<FilesMatch "(^\.|\.(bak|old|orig|save|swp|inc|sql)$)">
    Require all denied
</FilesMatch>
EOF

echo "[*] Disabling directory autoindex module"
a2dismod -f autoindex >/dev/null 2>&1 || true

echo "[*] Enabling hardening conf"
a2enconf ctf-hardening >/dev/null

echo "[*] Testing config before reload"
apache2ctl configtest

echo "[*] Reloading Apache"
systemctl reload apache2 || systemctl restart apache2

echo "[+] Done. Checks:"
echo "    curl -sI http://localhost/            # Server header should not show version/OS"
echo "    curl -s  http://localhost/            # no directory listing if index missing"
