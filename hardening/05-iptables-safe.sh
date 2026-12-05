#!/usr/bin/env bash
# OPTIONAL, HIGH RISK. Conservative firewall for blueserver.
#
# Design principles so you CANNOT lock yourself out:
#   * Default policies stay ACCEPT (we never set DROP as the default).
#   * SSH (22), loopback, and established connections are explicitly allowed FIRST.
#   * We only ADD targeted rate-limits on NEW HTTP connections.
#   * A WATCHDOG flushes all rules after N seconds unless you cancel it, so if a
#     rule wedges you, just wait and access returns.
#
# Usage:
#   sudo bash 05-iptables-safe.sh --apply      apply with a 300s auto-flush watchdog
#   sudo bash 05-iptables-safe.sh --commit     cancel the watchdog (keep rules) once verified
#   sudo bash 05-iptables-safe.sh --flush      remove all rules now (panic button)
set -euo pipefail
WD=/tmp/.iptables_watchdog
GRACE="${GRACE:-300}"

flush(){ iptables -F; iptables -P INPUT ACCEPT; iptables -P FORWARD ACCEPT; iptables -P OUTPUT ACCEPT; echo "[*] flushed, policies ACCEPT"; }

case "${1:-}" in
  --flush) flush; rm -f "$WD"; exit 0 ;;
  --commit)
     if [ -f "$WD" ]; then kill "$(cat "$WD")" 2>/dev/null || true; rm -f "$WD"; echo "[+] watchdog cancelled, rules kept"; else echo "no watchdog running"; fi
     exit 0 ;;
  --apply) : ;;
  *) echo "usage: $0 --apply | --commit | --flush"; exit 1 ;;
esac

echo "[!] Applying firewall with a ${GRACE}s auto-flush watchdog."
echo "[!] If you can still SSH/curl after, run:  sudo bash $0 --commit"
echo "[!] If you get locked out, DO NOTHING — it auto-clears in ${GRACE}s."

# start watchdog FIRST
( sleep "$GRACE"; iptables -F; iptables -P INPUT ACCEPT; logger "iptables watchdog auto-flushed"; rm -f "$WD" ) &
echo $! > "$WD"

# ---- allow-first (order matters) ----
iptables -F
iptables -A INPUT -i lo -j ACCEPT                                   # loopback
iptables -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -A INPUT -p tcp --dport 22 -j ACCEPT                       # SSH — keep access
iptables -A INPUT -p icmp -j ACCEPT                                 # ping (SPHERE health)

# ---- HTTP: allow, but cap NEW conns per source to blunt floods (DDoS is out of
#      scope anyway; this is light insurance and will NOT drop normal scoring) ----
iptables -A INPUT -p tcp --dport 80 -m conntrack --ctstate NEW \
         -m hashlimit --hashlimit-above 50/sec --hashlimit-burst 100 \
         --hashlimit-mode srcip --hashlimit-name http_flood -j DROP
iptables -A INPUT -p tcp --dport 80 -j ACCEPT

# NOTE: default INPUT policy stays ACCEPT on purpose — nothing else is dropped,
# so legitimate scoring traffic (and any port we forgot) is never blocked.

echo "[*] Rules applied:"; iptables -L INPUT -n --line-numbers
echo "[!] VERIFY NOW from another shell / the redserver, then:  sudo bash $0 --commit"
# ponytail: real defense is app-level; this file is a safety-railed scaffold, not the main control.
