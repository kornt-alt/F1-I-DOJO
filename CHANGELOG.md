# Changelog

## [Unreleased]

### Added — เริ่มโปรเจกต์ F1-I-DOJO (หน้า GPIO อย่างเดียว)
- แยกหน้า `/I-DOJO/gpio` มาจาก F4-I-DOJO: ดูระดับ GPIO 2–27 สด + log ขอบขึ้น/ลง, สั่ง HIGH/LOW/pulse/input pull/ปล่อย (ต้องปลดล็อกก่อน), ตั้งชื่อขา, ทดสอบกล้องตรวจ OK/NG · `backend/gpio.js` ก๊อปมาไม่แก้
- backend เหลือแค่ API GPIO + ตาราง `gpio_config` + `GET /api/health` (ไม่มีเกม / editor / อัปโหลดรูป / VDO)
- `/` และ `/I-DOJO/` พาไปหน้า GPIO · header เป็น PIT 1
- `deploy/setup-pi.sh` ติดตั้ง Pi ครั้งแรก (MariaDB + Apache + Node 22 + PM2 + pm2 startup) และ `deploy/apache-f1_idojo.conf`
- เครื่อง dev ใช้ PGlite + ขาจำลองได้ผ่าน `run-dev.bat`

### Changed — deploy ครั้งแรกบน Pi `192.168.0.255` (2026-12-08)
- ติดตั้ง Node 22 + PM2, ตั้ง DB `f1_idojo`, Apache vhost, `pm2 startup` (unit `pm2-pi`) · ตรวจแล้ว `/I-DOJO/api/gpio` อ่านขาจริง (`raspi-gpio`)
- แก้ apt ของ Pi: `bullseye-security` ย้ายไป `archive.debian.org` (Bullseye หมด LTS ไฟล์บน security.debian.org หายแล้ว)
- เปลี่ยน Node ใน `setup-pi.sh` จาก 20 (หมดอายุ) เป็น 22 LTS
