#!/usr/bin/env bash
# Harden PHP: disable dangerous functions, hide version, block remote includes.
# This neutralizes most PHP webshells even if one gets planted.
# Usage: sudo bash 02-php-hardening.sh   (PHP 7.4 / Apache on Debian)
set -euo pipefail

# find the Apache PHP conf.d dir (7.4 default; fall back to a glob)
CONFD=/etc/php/7.4/apache2/conf.d
[ -d "$CONFD" ] || CONFD=$(dirname "$(find /etc/php -path '*apache2/conf.d' -type d | head -1)")/conf.d
INI="$CONFD/99-ctf-hardening.ini"

echo "[*] Writing $INI"
cat > "$INI" <<'EOF'
; CTF blue-team PHP hardening
expose_php = Off
display_errors = Off
log_errors = On
allow_url_fopen = Off
allow_url_include = Off
; disable functions commonly used by webshells / RCE.
; NOTE: our app (register/login/manage/logout) does NOT use any of these.
disable_functions = exec,passthru,shell_exec,system,proc_open,popen,curl_exec,curl_multi_exec,parse_ini_file,show_source,pcntl_exec,eval
; keep sessions httponly
session.cookie_httponly = On
session.use_strict_mode = On
EOF

echo "[*] Reloading Apache"
systemctl reload apache2 || systemctl restart apache2

echo "[+] Done. Verify app still works, then confirm hardening is live:"
echo "    curl -s 'http://localhost/login.php?user=x&pass=y'   # should return error=bad_credentials, not a 500"
echo "    php -i | grep -E 'expose_php|disable_functions|allow_url_include'"
# ponytail: if the app ever legitimately needs one of these funcs, remove just that one from the list
