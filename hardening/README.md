# Blue-Team Hardening Toolkit — blueserver (uscbank6, Team 6)

Everything the blue team needs to secure the server for CTF1. Run the scripts
**in order**. They are defensive, mostly reversible, and designed NOT to cut off
your own access or the professor's milestone checks.

## Golden rules
1. **Never** break SSH (port 22) or a service SPHERE needs — you'll lock yourself
   out and need the experiment rebuilt.
2. **Never** blanket-block IPs. The scoring program's legitimate clients use the
   same red network as attackers; dropping an IP = handing the attacker points.
   Defend by **request content/behavior**, not source IP.
3. Accept **every** password (spec requirement). Don't add password policies.
4. Do iptables **last**, and only with the safety watchdog in `05-iptables-safe.sh`.

## Run order
| Step | Script | Risk | What it does |
|------|--------|------|--------------|
| 1 | `00-audit.sh` | none (read-only) | Survey for backdoors, rogue services, cron, keys |
| — | `close-backdoors-guide.md` | — | How to interpret the audit and close findings safely |
| 2 | `01-app-perms.sh` | low | Lock docroot file permissions; hide DB creds |
| 3 | `02-php-hardening.sh` | low | Disable dangerous PHP funcs, hide version, no remote include |
| 4 | `03-apache-hardening.sh` | low | No directory listing, hide banner, safe options |
| 5 | `04-monitor.sh` | none | Flag attack traffic in access logs by content |
| 6 | `05-iptables-safe.sh` | HIGH | Optional. Conservative limits with auto-flush watchdog |

```bash
# typical session on blueserver:
cd ~/hardening            # (copy this folder onto the node first)
sudo bash 00-audit.sh | tee audit.txt   # read, then close findings per the guide
sudo bash 01-app-perms.sh
sudo bash 02-php-hardening.sh
sudo bash 03-apache-hardening.sh
bash   04-monitor.sh --scan              # or --live to watch
# only when everything else is done and you understand it:
sudo bash 05-iptables-safe.sh --apply
```

## Getting this onto the node
SPHERE nodes are ephemeral. Clone or copy this repo's `hardening/` folder onto
blueserver (via your shared drive or by pasting the files). The repo is the
source of truth; redeploy from here if the node resets.

## Team split (10 people)
- **2–3:** Phase 2–3 — backdoors + app/php/apache hardening
- **2–3:** Phase 4 — monitoring, tune attack signatures
- **1:** Phase 5 — iptables (careful)
- **2–3:** Red side — attack tooling vs uscbank5 (see red/ later)
- **1:** keep M1/M2 healthy, re-verify after every change
