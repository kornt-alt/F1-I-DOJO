# Changelog

## [Unreleased]

### Added — API รับสัญญาณสั่งขาแบบ F2_1-I-DOJO
- `GET /gpio?status=high|low[&pulse=ms][&pin=n]` (alias `/api/signal`) ให้เครื่องอื่นยิงมาสั่งขา: ไม่ใส่ `pulse` = ค้างระดับ, ใส่ `pulse` = pulse แล้วคืนค่าเดิม, ไม่ใส่ `pin` = ขา trigger ที่ตั้งไว้ (ค่าเริ่มต้น GPIO17) · คั่นด้วย `?` แทน `&` ก็ได้
- `POST /api/trigger` = กดปุ่ม "สั่ง trigger" จากภายนอก
- หน้า GPIO มีการ์ด "ยิงสัญญาณสั่งขา": เลือกขา / HIGH-LOW / pulse หรือค้าง → ได้ URL พร้อมปุ่มคัดลอกและยิงทดสอบ
- Apache conf `deploy/apache-pit_1_idojo.conf` เพิ่ม `ProxyPass /gpio ... nocanon` · ยังเก็บ config ใน MariaDB เหมือนเดิม (ไม่ได้ย้ายเป็นไฟล์ JSON แบบ F2_1)

### Added — เริ่มโปรเจกต์ F1-I-DOJO (หน้า GPIO อย่างเดียว)
- แยกหน้า `/I-DOJO/gpio` มาจาก F4-I-DOJO: ดูระดับ GPIO 2–27 สด + log ขอบขึ้น/ลง, สั่ง HIGH/LOW/pulse/input pull/ปล่อย (ต้องปลดล็อกก่อน), ตั้งชื่อขา, ทดสอบกล้องตรวจ OK/NG · `backend/gpio.js` ก๊อปมาไม่แก้
- backend เหลือแค่ API GPIO + ตาราง `gpio_config` + `GET /api/health` (ไม่มีเกม / editor / อัปโหลดรูป / VDO)
- `/` และ `/I-DOJO/` พาไปหน้า GPIO · header เป็น PIT 1
- `deploy/setup-pi.sh` ติดตั้ง Pi ครั้งแรก (MariaDB + Apache + Node 22 + PM2 + pm2 startup) และ `deploy/apache-pit_1_idojo.conf`
- เครื่อง dev ใช้ PGlite + ขาจำลองได้ผ่าน `run-dev.bat`

### Added — โหมด "สั่ง trigger อย่างเดียว"
- สถานี F1 ไม่มีกล้องส่งผล OK/NG กลับ เดิมกด "ถ่ายรูปตรวจ" แล้วขึ้น "หมดเวลา — กล้องไม่ตอบ" ทุกครั้ง · เพิ่มค่า `inspect.waitResult` (ค่าเริ่มต้น `false`): กดปุ่ม "สั่ง trigger (GPIOxx)" แล้วส่ง pulse ออกขา trigger อย่างเดียว ขึ้น "ส่ง trigger แล้ว" (ผล `SENT`) · ติ๊ก "รอผล OK / NG จากกล้อง" เพื่อกลับเป็นโหมดตรวจกล้องแบบเดิม (ช่องขา OK/NG ซ่อนเมื่อไม่ติ๊ก)

### Changed — deploy บน Pi `192.168.0.255` (2026-12-08)
- ใช้ git clone ที่ `/var/www/pit_1_idojo`, PM2 `pit_1_idojo`, DB `pit1idojo` · Apache เปลี่ยนจาก vhost เป็น conf snippet `conf-available/pit_1_idojo.conf` (ใช้กับ `000-default` → `http://localhost/I-DOJO/`) · ไฟล์ `deploy/apache-f1_idojo.conf` → `deploy/apache-pit_1_idojo.conf`
- ติดตั้ง Node 22 + PM2 + `pm2 startup` (unit `pm2-pi`) · ตรวจแล้ว `/I-DOJO/api/gpio` อ่านขาจริง (`raspi-gpio`)
- แก้ apt ของ Pi: `bullseye-security` ย้ายไป `archive.debian.org` (Bullseye หมด LTS ไฟล์บน security.debian.org หายแล้ว) · `setup-pi.sh` แก้ให้เองด้วย
- เปลี่ยน Node ใน `setup-pi.sh` จาก 20 (หมดอายุ) เป็น 22 LTS

### Fixed — `setup-pi.sh` ทับรหัส DB ที่ตั้งไว้เอง
- เดิมรัน `ALTER USER idojo` ด้วยรหัสสุ่มทุกครั้งที่ยังไม่มี `.env` ทำให้รหัสที่ตั้งไว้เองใช้ไม่ได้ · ตอนนี้ถ้ามี user อยู่แล้วจะไม่แตะรหัส ให้สร้าง `.env` เองแล้วรันใหม่
