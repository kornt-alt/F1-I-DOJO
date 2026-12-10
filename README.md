# F1-I-DOJO — GPIO monitor (PIT 1)

หน้าเว็บดู/สั่งสัญญาณ GPIO ของ Raspberry Pi สถานี F1 (input สด + log ขอบขึ้น/ลง, สั่ง output/pulse, ตั้งชื่อขา, ปุ่มสั่ง trigger — สถานีนี้ไม่มีกล้องส่ง OK/NG กลับ)
แยกมาจากหน้า `/gpio` ของ `D:\SCRIPT\IOT\F4-I-DOJO` — ไม่มีเกม / editor / VDO

- `backend/` — Express (CommonJS) + MariaDB · `gpio.js` สั่งขาผ่าน `raspi-gpio`
- `frontend/` — React 18 + Vite 6 + TypeScript + Tailwind v4 · build ไปที่ `backend/build`
- `deploy/` — Apache vhost + สคริปต์ติดตั้ง Pi ครั้งแรก

## Dev บน Windows

ดับเบิลคลิก `run-dev.bat` (ไม่มี `backend\.env` จะถามว่าใช้ PGlite หรือ MariaDB) → `http://localhost:5173/I-DOJO/`
เครื่องที่ไม่มี `raspi-gpio` ใช้ขาจำลองอัตโนมัติ

Production บน Pi ดู `DEPLOYMENT.md`
