# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

F1-I-DOJO — a single-page GPIO monitor/driver for the Raspberry Pi at I-Dojo station PIT 1, split out of the `/gpio` page of `D:\SCRIPT\IOT\F4-I-DOJO` (that repo has the full quiz/timer game; this one deliberately has none of it). Live input levels + edge log, drive outputs/pulses, pin labels, and a camera OK/NG inspection test.

- `backend/` — Express (CommonJS): `index.js` (DB, static build, `/gpio` signal endpoint, `/api/trigger`, mounts the GPIO router) + `gpio.js` (copied from F4, plus a trigger-only mode — `inspect.waitResult`; port bug fixes between the two by hand)
- `frontend/` — React 18 + Vite 6 + TypeScript + Tailwind v4, `react-router` v7; only `GpioPage.tsx`
- `deploy/` — `setup-pi.sh` (first-time Pi install) + `apache-pit_1_idojo.conf` (an Apache conf snippet, not a vhost)

`DEPLOYMENT.md` documents the production layout (port, base path, paths, PM2 name, env vars) — update it in the same change when any of those move.

## Commands

No test suite, no linter. `tsc` is clean — keep it that way.

```bash
cd backend && npm install && npm run dev      # nodemon, http://localhost:5000 (needs backend/.env, or DB_DRIVER=pglite)
cd frontend && npm install && npm run dev     # http://localhost:5173/I-DOJO/  (proxies /I-DOJO/api → :5000)
cd frontend && npm run build                  # → ../backend/build (emptied first)
cd frontend && npx tsc --noEmit -p .          # type-check (run from frontend/)
```

- `run-dev.bat` starts both; if `backend/.env` is missing it asks PGlite vs MariaDB (never overwrites an existing `.env`).
- Isolated backend test (don't trust `backend/.env`, don't print it): `DB_DRIVER=pglite PGLITE_DIR=<scratchpad>/pg PORT=5077 GPIO_MOCK=1 node index.js`, then curl `/api/health`, `/I-DOJO/api/gpio`.
- PGlite (`backend/db/pglite.js`) translates only the MariaDB SQL used here (`?` → `$n`, MariaDB types, `ON DUPLICATE KEY UPDATE` → `ON CONFLICT`); every table must be created in `initDB` before upserting. Never set `DB_DRIVER=pglite` on the Pi.

## Signal endpoint (same API as `D:\SCRIPT\IOT\F2_1-I-DOJO`)

`GET /gpio?status=high|low[&pulse=ms][&pin=n]` (alias `/api/signal`, so also `/I-DOJO/api/signal`). No `pulse` → hold the level (`setLevel`); with `pulse` → `pulse()` then restore the pin's startup state, responding immediately. A new signal cancels an unfinished pulse on that pin. No `pin` → `inspect.triggerPin` from `gpio_config`. The query is parsed loosely from `req.originalUrl` (split on `?` or `&`) because callers may write `?status=high?pulse=500` — don't switch to `req.query`. Apache proxies `/gpio` with `nocanon` to keep the raw query. GET with side effects is deliberate (callers are simple devices); no auth. The page's "ยิงสัญญาณสั่งขา" card (`SignalCard`, copied from F2_1) builds these URLs and test-fires them.

`POST /api/trigger` = the page's "สั่ง trigger" button (pulse with the saved trigger pin/level/width, responds after the pulse). Keep this API in step with F2_1 when either changes.

## Hard constraints

- Base path fixed at `/I-DOJO/` (`vite.config.ts` `base` + `build.outDir: '../backend/build'`, `routes.tsx` `basename`, Apache `Alias`). Frontend API URLs are built from `import.meta.env.BASE_URL` — never hardcode host/port.
- All backend routes under `/api/`, except the signal path `/gpio` at the root (outside `/I-DOJO/`) — keep the Apache `ProxyPass /gpio` line in step. Apache serves `backend/build` and proxies `/I-DOJO/api/` → `127.0.0.1:5000/api/`; Express also serves the build and strips `/I-DOJO` itself so port 5000 works standalone.
- Bundle all fonts/assets (`@fontsource/*`) — station Pis are assumed offline.

## GPIO (`backend/gpio.js`, mounted at `/api/gpio`)

Spawns `raspi-gpio` per read/write (no native module; the PM2 user must be in group `gpio`), never claims pins, snapshots every pin at startup and restores touched pins on release / pulse end / SIGINT/SIGTERM. Polls every 100 ms only while someone requested status in the last 10 s, ~10 ms during an inspection (OK/NG must stay active ≥ 20 ms). No `raspi-gpio` or `GPIO_MOCK=1` → `MockGpio` **silently** — on a Bookworm+ OS (`pinctrl`, no `raspi-gpio`) the page would show mock pins; verify `"driver":"raspi-gpio"` after deploy. Config (labels + inspection pins/levels/timeouts) is the single-row table `gpio_config`, sanitised by `normalizeConfig`. No auth.

The F1 station has **no camera feeding OK/NG back**, so `inspect.waitResult` defaults to `false`: `POST /api/gpio/inspect` just pulses the trigger pin and returns result `SENT` (the page shows a "สั่ง trigger" card). `waitResult: true` restores the F4 behaviour (wait for the first of OK/NG → `OK`/`NG`/`TIMEOUT`/`BOTH`/`STUCK`).

## Production Pi (installed 2026-12-08)

- `ssh pi@192.168.0.255` (key auth, passwordless sudo). Pi 4 Model B, aarch64, Bullseye. On WiFi with a **DHCP** address in `192.168.0.0/21` (`.255` is a normal host address there) — not pinned yet, so it may change after a reboot.
- Repo is a git clone at `/var/www/pit_1_idojo` (owner `pi`); PM2 app `pit_1_idojo` as user `pi` (group `gpio`); systemd unit `pm2-pi` runs `pm2 resurrect` at boot — run `pm2 save` after changing the process list. Node v22.23.5 + PM2 7.1.4 are system-wide (`/usr/bin`), unlike the F4 Pi's nvm setup.
- Apache :80 serves `000-default` plus the conf snippet `/etc/apache2/conf-available/pit_1_idojo.conf` (`a2enconf`) → `http://localhost/I-DOJO/`. MariaDB 10.5 bound to `127.0.0.1`, DB `pit1idojo` / user `idojo`; the password Korn chose lives only in the Pi's `backend/.env` (600) — never change it (an earlier `setup-pi.sh` run clobbered it via `ALTER USER`; the script now refuses to touch an existing user). phpMyAdmin is also installed.
- Bullseye is past LTS: `bullseye-security` in `/etc/apt/sources.list` points at `archive.debian.org` (security.debian.org 404s on the .debs). Don't `apt upgrade` the whole box.
- Health: `curl -s http://localhost/I-DOJO/api/health` → `"db":"mariadb"`, `/I-DOJO/api/gpio` → `"driver":"raspi-gpio"`, `curl -s "http://localhost/gpio?status=x"` → 400 (no pin touched).
- Deploy = Korn commits/pushes from the PC, then on the Pi `git pull` → `cd frontend && npm run build` → `pm2 restart pit_1_idojo`. Don't leave uncommitted edits in the Pi's clone (they block `git pull`).

## Conventions

- Code comments and UI strings in Thai.
- `CHANGELOG.md` entries under `## [Unreleased]` in Thai.
- Korn does all commits and pushes — don't run `git add/commit/push`.
