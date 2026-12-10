# F1-I-DOJO — Deployment

**ทุกการแก้โค้ดต้องไม่ทำให้ค่าในเอกสารนี้พัง** ถ้าต้องเปลี่ยน ให้แก้เอกสารนี้ใน commit เดียวกัน

## Production host

| รายการ | ค่า |
|---|---|
| เครื่อง | Raspberry Pi 4 Model B `192.168.0.255` (`raspberrypi`, aarch64, Raspberry Pi OS Bullseye) · WiFi `wlan0` รับ IP จาก DHCP วง `192.168.0.0/21` — `.255` เป็น IP ปกติของวงนี้ **ยังไม่ได้ fix IP** |
| Repo | `/var/www/pit_1_idojo` (git clone ของ `kornt-alt/F1-I-DOJO`, owner `pi`) |
| Web server | Apache2 :80 · vhost `000-default` + conf snippet `/etc/apache2/conf-available/pit_1_idojo.conf` (`a2enconf`) |
| Database | MariaDB 10.5.29 บนเครื่องเดียวกัน bind `127.0.0.1` (`/etc/mysql/mariadb.conf.d/99-f1-idojo.cnf`) · DB `pit1idojo` · user `idojo`@localhost (รหัสอยู่ใน `backend/.env` เท่านั้น) · มี phpMyAdmin ลงไว้ด้วย |
| Node.js | v22.23.5 (NodeSource `/usr/bin/node`) · PM2 7.1.4 (`npm i -g`, `/usr/bin/pm2`) |
| Process manager | PM2 process `pit_1_idojo` · รันเป็น user `pi` (อยู่กลุ่ม `gpio`, ห้าม root) · systemd unit `pm2-pi` (enabled, `pm2 resurrect` ตอนบูต) |

SSH: `ssh pi@192.168.0.255` · ติดตั้งครั้งแรก 2026-12-08

### apt บน Bullseye (หมด LTS แล้ว)
`security.debian.org` ยังมี index ของ `bullseye-security` แต่ลบไฟล์ .deb ไปแล้ว → `apt install` ได้ 404 · แก้แล้วโดยเปลี่ยนบรรทัดนั้นใน `/etc/apt/sources.list` เป็น `http://archive.debian.org/debian-security bullseye-security ...` (ไฟล์เดิม `/etc/apt/sources.list.bak-20261208`; `setup-pi.sh` แก้ให้เองถ้ายังไม่แก้) · **อย่า `apt upgrade` ทั้งเครื่อง** (ค้าง ~410 แพ็กเกจ รวม kernel/chromium) ลงเฉพาะที่ใช้

## URL

- หน้าเว็บ `http://192.168.0.255/I-DOJO/gpio` (บน Pi: `http://localhost/I-DOJO/`) · `/` เป็นหน้า default ของ Apache
- API `/I-DOJO/api/...` → Apache proxy → `http://127.0.0.1:5000/api/...`
- รับสัญญาณจากเครื่องอื่น `http://192.168.0.255/gpio?status=high|low[&pulse=ms][&pin=n]` → Apache proxy (`nocanon`) → `http://127.0.0.1:5000/gpio` (API เดียวกับ F2_1-I-DOJO)
- route: `GET /gpio` + `GET /api/signal` (รับสัญญาณ), `POST /api/trigger` (= ปุ่มสั่ง trigger), `GET /api/health`, `GET /api/gpio`, `POST /api/gpio/pin/:n/{high|low|input|pulse|release}`, `POST /api/gpio/release-all`, `POST /api/gpio/edges/clear`, `GET`/`PUT /api/gpio/config`, `POST /api/gpio/inspect`
- base path `/I-DOJO/` ตายตัว (`vite.config.ts` `base`, `routes.tsx` `basename`, Apache `Alias`)

## รับสัญญาณสั่งขา (`/gpio`)

```
GET /gpio?status=high                 ขา trigger HIGH ค้าง
GET /gpio?status=low                  ขา trigger LOW ค้าง
GET /gpio?status=high&pulse=500       HIGH 500 ms แล้วคืนค่าเดิม (ตอบทันที ไม่รอ pulse จบ)
GET /gpio?status=high&pulse=500&pin=27   ระบุขา (เลข BCM 2–27)
```
- ไม่ใส่ `pin` = ขา trigger ที่ตั้งในหน้า GPIO (ค่าเริ่มต้น GPIO17 / ขา 11) · `pulse` 1–60000 ms · `status` รับ `high/low/1/0/on/off`
- คั่นด้วย `?` แทน `&` ก็ได้ (`/gpio?status=high?pulse=500`) · สัญญาณใหม่ยกเลิก pulse เดิมที่ยังไม่จบของขานั้น
- ตอบ `{"ok":true,"pin":17,"status":"high","pulse":500}` · ค่าผิดได้ 400 `{"ok":false,"error":"..."}` โดยไม่แตะขา
- หน้า GPIO มีการ์ด "ยิงสัญญาณสั่งขา" สร้าง URL + ปุ่มคัดลอก + ยิงทดสอบ (ต้องปลดล็อกสั่งขาก่อน)
- `POST /api/trigger` = กดปุ่ม "สั่ง trigger" (ใช้ขา/ระดับ/ความยาวที่บันทึกไว้) · ไม่มีการตรวจสิทธิ์ทั้งคู่

## Config

`backend/.env` (chmod 600, owner `pi`, ไม่ commit):
```
PORT=5000
DB_HOST=localhost
DB_USER=idojo
DB_PASS=
DB_NAME=pit1idojo
```
ตาราง `gpio_config` ถูกสร้างเองตอน backend เริ่ม

## GPIO

- สั่งขาผ่านคำสั่ง `raspi-gpio` (มีใน Bullseye) — user ที่รัน PM2 ต้องอยู่กลุ่ม `gpio`
- สถานี F1 **ไม่มีกล้องส่งผล OK/NG กลับ** → การ์ด "สั่ง trigger" ค่าเริ่มต้น `waitResult: false` = ส่ง pulse ออกขา trigger (ค่าเริ่มต้น GPIO17 / ขา 11, HIGH 100 ms) แล้วขึ้น "ส่ง trigger แล้ว" ทันที · ติ๊ก "รอผล OK / NG จากกล้อง" เพื่อกลับเป็นโหมดตรวจกล้องแบบ F4
- ไม่แตะขาไหนจนกว่าจะสั่งจากหน้าเว็บ · `pm2 restart/stop` แล้วขาที่สั่งไว้คืนค่าเดิม
- ไม่มี `raspi-gpio` (เช่น Bookworm ขึ้นไป) → **ตกไปใช้ขาจำลองเงียบ ๆ** หน้าเว็บขึ้นป้าย "ขาจำลอง" — เช็ค `"driver":"raspi-gpio"` หลัง deploy เสมอ
- ไม่มีการตรวจสิทธิ์ — ใครเข้าหน้าเว็บได้ก็สั่งขาได้ (มีแค่สวิตช์ "ปลดล็อกสั่งขา")

## ติดตั้งครั้งแรก (บน Pi)

```bash
sudo mkdir -p /var/www && cd /var/www
git clone https://github.com/kornt-alt/F1-I-DOJO.git pit_1_idojo
cd pit_1_idojo/frontend && npm install && npm run build      # → backend/build (ต้องมี Node ก่อน — หรือรัน setup-pi.sh ครั้งแรกให้ลง Node แล้วค่อย build)
bash ../deploy/setup-pi.sh
```
`setup-pi.sh` แก้ apt ของ Bullseye, ลง mariadb-server + apache2 + Node 22 + pm2, สร้าง DB `pit1idojo` (user `idojo` ใหม่ + `.env` รหัสสุ่ม — **ถ้ามี user อยู่แล้วจะไม่แตะรหัส** ให้สร้าง `.env` เอง), ลง conf snippet Apache, `pm2 start` + `pm2 save` + `pm2 startup` (ไม่มี startup → reboot แล้ว API หาย) · ต้องมี internet ตอนรัน

## อัปเดตโค้ด

```bash
cd /var/www/pit_1_idojo && git pull
cd backend && npm install --omit=dev
cd ../frontend && npm install && npm run build
pm2 restart pit_1_idojo
```

## ตรวจหลัง deploy

```bash
curl -I http://localhost/I-DOJO/                         # 200
curl -s http://localhost/I-DOJO/api/health               # {"ok":true,"db":"mariadb"}
curl -s http://localhost/I-DOJO/api/gpio | head -c 40    # {"driver":"raspi-gpio",...
curl -s "http://localhost/gpio?status=x"                 # 400 (ไม่แตะขา) = Apache proxy /gpio ถึง Node แล้ว
pm2 logs pit_1_idojo --lines 20
```
