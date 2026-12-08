require('dotenv').config();
const express = require('express');
const mariadb = require('mariadb');
const cors = require('cors');
const path = require('path');
const fs = require('fs');
const { setupGpio, createGpioRouter } = require('./gpio');

const app = express();

// mariadb driver คืนค่า BIGINT เป็น BigInt — แปลงเป็น string ตอนส่ง JSON
BigInt.prototype.toJSON = function () {
  return this.toString();
};

// ========== MIDDLEWARE ==========
// เปิดตรง port 5000 (ไม่มี Apache) frontend จะเรียก /I-DOJO/api/... — ตัด /I-DOJO ออกแบบเดียวกับ Apache/vite proxy
app.use((req, res, next) => {
  if (req.url.startsWith('/I-DOJO/api/')) req.url = req.url.slice('/I-DOJO'.length);
  next();
});
app.use(cors());
app.use(express.json({ limit: '1mb' }));

// ========== STATIC FILE SERVING + SPA FALLBACK ==========
// ใช้ตอนรันโดยไม่มี Apache (เปิดตรง port 5000) — บน Pi ส่วนนี้ Apache เสิร์ฟจาก backend/build เอง
const BUILD_PATH = path.join(__dirname, 'build');
if (fs.existsSync(BUILD_PATH)) {
  app.get('/', (req, res) => res.redirect('/I-DOJO/'));
  app.use('/I-DOJO', express.static(BUILD_PATH));
  app.get(['/I-DOJO', '/I-DOJO/*'], (req, res) => {
    res.sendFile(path.join(BUILD_PATH, 'index.html'));
  });
}

// ========== DATABASE ==========
// เครื่อง dev ที่ไม่มี MariaDB ตั้ง DB_DRIVER=pglite ใน .env — ไม่ได้ตั้ง = ใช้ MariaDB
const USE_PGLITE = process.env.DB_DRIVER === 'pglite';
const pool = USE_PGLITE ? null : mariadb.createPool({
  host: process.env.DB_HOST || 'localhost',
  user: process.env.DB_USER,
  password: process.env.DB_PASS,
  database: process.env.DB_NAME,
  connectionLimit: 5,
  acquireTimeout: 30000,
  timezone: '+07:00'
});

const query = USE_PGLITE ? require('./db/pglite').query : mariadbQuery;

async function mariadbQuery(sql, params = []) {
  let conn;
  try {
    conn = await pool.getConnection();
    return await conn.query(sql, params);
  } catch (err) {
    console.error('Database query error:', err);
    throw err;
  } finally {
    if (conn) conn.release();
  }
}

async function initDB() {
  // ตั้งค่าหน้า GPIO (ชื่อขา + กล้องตรวจ OK/NG) — ดู gpio.js normalizeConfig
  await query(`
    CREATE TABLE IF NOT EXISTS gpio_config (
      singleton  TINYINT UNSIGNED NOT NULL DEFAULT 1 PRIMARY KEY,
      data       TEXT NOT NULL,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
    )
  `);
  console.log('DB ready — gpio_config table ensured');
}

// ========== API ==========
app.get('/api/health', async (req, res) => {
  try {
    await query('SELECT 1');
    res.json({ ok: true, db: USE_PGLITE ? 'pglite' : 'mariadb' });
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message });
  }
});

// สั่งขาผ่าน raspi-gpio · เครื่องที่ไม่มี raspi-gpio หรือ GPIO_MOCK=1 = ขาจำลอง · ปิดโปรแกรมแล้วคืนค่าขาเดิม
app.use('/api/gpio', createGpioRouter({ query, ready: setupGpio() }));

// ========== START ==========
const PORT = process.env.PORT || 5000;
app.listen(PORT, () => {
  console.log(`F1 I-DOJO GPIO server running on port ${PORT}`);
  initDB().catch(err => {
    console.error('DB init failed:', err.message);
    process.exit(1);
  });
});
