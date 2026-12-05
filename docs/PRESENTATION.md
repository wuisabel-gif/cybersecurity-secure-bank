# CCTF Blue Team — Presentation Script (Team 6, uscbank6)

~2 minutes. Speak it, don't read it word-for-word.

---

## Opening
"Our job on blue was to keep a banking web app running correctly for legitimate
users while defending it from the other team's attacks. Here's what we did, start
to finish."

## 1. We started from a broken sample
"The server came with a sample PHP bank app, and it was full of holes: SQL
injection everywhere, passwords stored in plaintext, a login cookie that was just
the username so anyone could forge it, and it even rejected weak passwords — which
would have cost us points, since the rules say accept every password."

## 2. We reimplemented it securely (Milestones 1 & 2)
"So we rebuilt it from scratch. Our version uses prepared statements, which makes
SQL injection impossible; it hashes every password; and it uses real PHP sessions,
so the login cookie is a random server-validated token instead of a forgeable
name. That passed both milestones — register, login with a cookie, and the
deposit, withdraw, balance, and close operations all working correctly."

## 3. We hunted and closed a backdoor
"Then we wrote an audit script that scans for webshells, open ports, rogue
accounts, and bad sudo rules. It found one: a `test` account with passwordless
root. We removed it and locked the account, and we re-ran the audit during the
competition to catch any new ones."

## 4. We hardened the system
"We disabled the PHP functions webshells rely on, hid the server version banner,
turned off directory listing, and locked file permissions so the database
password isn't readable."

## 5. We defended against a live attack
"Our red teammates showed us a cookie-sniffing attack — because traffic is
plaintext HTTP, you can sniff a logged-in user's session cookie and replay it to
drain their account. We realized our own server had the same weakness, so we
bound each session to the IP that logged in. A stolen cookie replayed from a
different address now gets rejected. That's a case where seeing the red side
directly improved our blue defense."

## 6. We monitored and automated
"We set up a log monitor that flags attacks which leave a signature in the
request — like SQL injection. We're honest that a session-replay attack looks
like normal traffic, so the monitor wouldn't catch that one — which is exactly
why the IP-binding defense mattered. We also automated a self-heal job that
removes any new backdoor automatically, and we documented everything in GitHub so
we could redeploy in two minutes if the node reset."

## Closing — the key lesson
"The big lesson was: defend the application, not the network. The scoring clients
and the attackers share the same IP space, so blocking IPs would have cost us
points. Every defense we built works on the content and behavior of each request,
not on where it came from."

---

## 20-second version (if time is short)
"On blue we rebuilt the buggy sample bank app securely — prepared statements,
hashed passwords, real session cookies — which passed both milestones. We found
and removed a planted root backdoor, hardened PHP and Apache, and after seeing our
red team's cookie-sniffing attack we added IP-bound sessions so a stolen cookie
can't be replayed. Everything's automated and documented in our repo. The key
lesson: defend the app, not the network, because legit and attack traffic share
the same IPs."

## Honesty reminders (for Q&A)
- Credit teammates for parts they did; the grade is individual and signed.
- We used AI assistance, but we understand every change and can explain why each
  defense stops which attack.
- The monitor catches signature-based attacks (SQLi); it does not catch
  session-replay — IP-binding covers that gap.
