# F1-I-DOJO — Deployment

**ทุกการแก้โค้ดต้องไม่ทำให้ค่าในเอกสารนี้พัง** ถ้าต้องเปลี่ยน ให้แก้เอกสารนี้ใน commit เดียวกัน

## Production host

| รายการ | ค่า |
|---|---|
| เครื่อง | Raspberry Pi 4 `192.168.20.182` (Raspberry Pi OS Bullseye) |
| Web server | Apache2 :80 — เสิร์ฟ `backend/build` + proxy API |
| Database | MariaDB บนเครื่องเดียวกัน bind `127.0.0.1` · DB `f1_idojo` · user `idojo`@localhost |
| Node.js | 20 (NodeSource) |
| Process manager | PM2 process `f1_idojo` · รันเป็น user ที่อยู่กลุ่ม `gpio` (ห้าม root) · systemd unit `pm2-<user>` |
| Path | `/var/www/f1_idojo/backend` |

> ค่า user SSH / เวอร์ชันจริง เติมหลังติดตั้งเสร็จ

## URL

- หน้าเว็บ `http://192.168.20.182/I-DOJO/gpio` (`/` และ `/I-DOJO/` พาไปหน้านี้)
- API `http://192.168.20.182/I-DOJO/api/...` → Apache proxy → `http://127.0.0.1:5000/api/...`
- route: `GET /api/health`, `GET /api/gpio`, `POST /api/gpio/pin/:n/{high|low|input|pulse|release}`, `POST /api/gpio/release-all`, `POST /api/gpio/edges/clear`, `GET`/`PUT /api/gpio/config`, `POST /api/gpio/inspect`
- base path `/I-DOJO/` ตายตัว (`vite.config.ts` `base`, `routes.tsx` `basename`, Apache `Alias`)

## Config

`backend/.env` (chmod 600, ไม่ commit) — `setup-pi.sh` สร้างให้พร้อมรหัส DB สุ่ม:
```
PORT=5000
DB_HOST=localhost
DB_USER=idojo
DB_PASS=
DB_NAME=f1_idojo
```
ตาราง `gpio_config` ถูกสร้างเองตอน backend เริ่ม

## GPIO

- สั่งขาผ่านคำสั่ง `raspi-gpio` (มีใน Bullseye) — user ที่รัน PM2 ต้องอยู่กลุ่ม `gpio`
- ไม่แตะขาไหนจนกว่าจะสั่งจากหน้าเว็บ · `pm2 restart/stop` แล้วขาที่สั่งไว้คืนค่าเดิม
- ไม่มี `raspi-gpio` (เช่น Bookworm ขึ้นไป) → **ตกไปใช้ขาจำลองเงียบ ๆ** หน้าเว็บขึ้นป้าย "ขาจำลอง" — เช็ค `"driver":"raspi-gpio"` หลัง deploy เสมอ
- ไม่มีการตรวจสิทธิ์ — ใครเข้าหน้าเว็บได้ก็สั่งขาได้ (มีแค่สวิตช์ "ปลดล็อกสั่งขา")
- ห้ามรันโปรแกรมอื่นที่สั่งขาเดียวกันพร้อมกัน

## ติดตั้งครั้งแรก

บน PC:
```bash
cd frontend && npm install && npm run build          # → backend/build
scp -r backend deploy <user>@192.168.20.182:/tmp/f1_idojo/   # ไม่เอา node_modules / .env / pglite-data
```
บน Pi:
```bash
sudo mkdir -p /var/www/f1_idojo && sudo chown $USER:$USER /var/www/f1_idojo
rsync -a --exclude node_modules --exclude .env --exclude pglite-data /tmp/f1_idojo/backend /var/www/f1_idojo/
bash /tmp/f1_idojo/deploy/setup-pi.sh
```
`setup-pi.sh` ลง mariadb-server + apache2 + Node 20 + pm2, สร้าง DB/user/`.env`, ตั้ง Apache vhost (`deploy/apache-f1_idojo.conf`), `pm2 start` + `pm2 save` + `pm2 startup` (ไม่มี startup → reboot แล้ว API หาย) · ต้องมี internet ตอนรัน

## อัปเดตโค้ด

build บน PC แล้วอัปโหลด `backend/` ทับ (ยกเว้น `.env`, `node_modules`) → บน Pi `cd /var/www/f1_idojo/backend && npm install --omit=dev && pm2 restart f1_idojo`
(มี git remote แล้วเปลี่ยนเป็น `git pull` → `cd frontend && npm run build` → `pm2 restart f1_idojo`)

## ตรวจหลัง deploy

```bash
curl -I http://localhost/I-DOJO/                         # 200
curl -s http://localhost/I-DOJO/api/health               # {"ok":true,"db":"mariadb"}
curl -s http://localhost/I-DOJO/api/gpio | head -c 40    # {"driver":"raspi-gpio",...
pm2 logs f1_idojo --lines 20
```
