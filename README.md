# Secure Bank App & Hardening Toolkit

A blue-team project from **USC CSCI 430 (Computer & Network Security)**. The course
ran an in-class capture-the-flag where each team had to keep a small banking web app
running correctly for a scoring bot while defending it from other teams. The starter
app was deliberately insecure; this repo is our rebuilt, hardened version plus the
scripts we used to lock down the server.

> Educational / lab use only. No real secrets are stored here (the DB password is a
> placeholder). If you are a current CSCI 430 student, check your course's
> academic-integrity policy before reusing any of this.

## Repository layout

| Folder | What's in it |
|--------|--------------|
| [`app/`](app/) | The secure bank app: `register`, `login` (serves a session cookie), `manage` (deposit / withdraw / balance / close), `logout`, plus `schema.sql`, `db.php` and a `test.sh` smoke test. |
| [`hardening/`](hardening/) | Audit + hardening scripts and notes: PHP and Apache hardening, file permissions, a log monitor, a backdoor audit, and a cookie-sniffing defense writeup. |
| [`docs/`](docs/) | The writeup, the presentation script, and server-setup notes. |
| [`report/`](report/) | The CTF1 blue-team defense report (LaTeX + PDF) and the project website (`index.html`). |

## Security highlights

- **SQL injection closed** — every query uses PDO prepared statements with
  `ATTR_EMULATE_PREPARES` off, so input can never be parsed as SQL.
- **No plaintext passwords** — `password_hash()` / `password_verify()`.
- **Real sessions** — a random server-side cookie, not a forgeable `user=<name>`.
- **Session bound to client IP** — a sniffed cookie replayed from another address is
  rejected (`error=session_mismatch`).
- **No overdraw / no races** — withdraw is a single atomic conditional `UPDATE`.
- **Strict input** — amounts must match a positive decimal pattern.
- **Least privilege** — the app connects as a limited MySQL user; app files are
  `640 root:www-data`.

## Run it (lab)

1. Set a real DB password in `app/schema.sql` and `app/db.php` (both are placeholders).
2. Create the database and user:
   ```bash
   sudo mysql < app/schema.sql
   ```
3. Deploy `app/*.php` to your web root and run the smoke test:
   ```bash
   ./app/test.sh http://localhost
   ```

## Hardening

See [`hardening/`](hardening/) for the audit and hardening scripts and
[`hardening/COMMANDS.md`](hardening/COMMANDS.md) for the exact commands.

## Website

A one-page overview lives in `index.html` and can be served with GitHub Pages
(Settings → Pages → Branch `master`, folder `/ (root)`).

## License

MIT — see [`LICENSE`](LICENSE).
