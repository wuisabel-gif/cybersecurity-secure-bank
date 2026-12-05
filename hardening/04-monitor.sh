#!/usr/bin/env bash
# Attack-traffic monitor: flags requests by CONTENT/BEHAVIOR, never by IP.
# (Per CTF rules you cannot IP-ban — scoring clients share the attackers' network.)
#   bash 04-monitor.sh --scan        one-shot scan of the current access log
#   bash 04-monitor.sh --live        follow the log and flag in real time
# Read-only: it alerts, it does not block.
set -u
LOG="${ACCESS_LOG:-/var/log/apache2/access.log}"
[ -f "$LOG" ] || { echo "access log not found at $LOG (set ACCESS_LOG=...)"; exit 1; }

# attack signatures seen in the URL/query (case-insensitive)
SIG='union(\s|\+|%20)+select|select.+from|or\s+1=1|or\s+.1.=.1|sleep\(|benchmark\(|information_schema|--|%27|'\''|/etc/passwd|\.\./|<script|onerror=|%3Cscript|concat\(|load_file|into\s+outfile|xp_cmdshell|base64_decode|wget\s|curl\s|;\s*(cat|ls|id|whoami)'

flag(){ # read a log line on stdin, print it with a reason if it matches
  awk -v sig="$SIG" 'BEGIN{IGNORECASE=1}
    { if ($0 ~ sig) { print "[ATTACK] " $0 } }'
}

case "${1:---scan}" in
  --scan)
    echo "[*] Scanning $LOG for attack patterns (content-based)..."
    flag < "$LOG"
    echo "---"
    echo "[*] Top sources by request volume (FYI only — do NOT auto-ban):"
    awk '{print $1}' "$LOG" | sort | uniq -c | sort -rn | head -10
    echo "[*] Repeated failed logins (brute-force signal):"
    grep -E 'login\.php' "$LOG" | awk '{print $1}' | sort | uniq -c | sort -rn | head -10
    ;;
  --live)
    echo "[*] Following $LOG — Ctrl-C to stop"
    tail -n0 -F "$LOG" | flag
    ;;
  *) echo "usage: $0 --scan | --live"; exit 1 ;;
esac
# ponytail: signature list is a starting point; add patterns you see in real attacks.
# This DETECTS; blocking by content (if ever needed) belongs in app code, not here.
