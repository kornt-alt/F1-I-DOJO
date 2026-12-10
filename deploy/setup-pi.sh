#!/usr/bin/env bash
# ติดตั้งครั้งแรกบน Pi (Raspberry Pi OS Bullseye): MariaDB + Apache + Node 22 + PM2 แล้วรัน backend
# ใช้: git clone repo ไปที่ /var/www/pit_1_idojo แล้ว build frontend (cd frontend && npm install && npm run build) ก่อน แล้วรัน
#   bash deploy/setup-pi.sh     (รันในชื่อ user ที่จะรัน PM2 — ต้องอยู่กลุ่ม gpio และ sudo ได้ · ห้ามรันเป็น root)
# รันซ้ำได้: ข้ามส่วนที่ทำไปแล้ว · ไม่เขียนทับ backend/.env ที่มีอยู่ · ไม่เปลี่ยนรหัสของ DB user ที่มีอยู่แล้ว
set -euo pipefail

APP_DIR=/var/www/pit_1_idojo
APP_NAME=pit_1_idojo
DB_NAME=pit1idojo
DB_USER=idojo
RUN_USER=$(id -un)
HERE=$(cd "$(dirname "$0")" && pwd)

[ "$RUN_USER" = root ] && { echo "ห้ามรันเป็น root — รันในชื่อ user ที่จะรัน PM2"; exit 1; }
id -nG | grep -qw gpio || { echo "user $RUN_USER ไม่อยู่กลุ่ม gpio: sudo usermod -aG gpio $RUN_USER แล้ว login ใหม่"; exit 1; }
[ -f "$APP_DIR/backend/index.js" ] || { echo "ไม่พบ $APP_DIR/backend/index.js — git clone ก่อน"; exit 1; }
[ -f "$APP_DIR/backend/build/index.html" ] || { echo "ไม่พบ backend/build — cd frontend && npm install && npm run build ก่อน"; exit 1; }

echo "== 1. apt: mariadb-server apache2"
# Bullseye หมด LTS แล้ว: ไฟล์ .deb ของ bullseye-security ย้ายไป archive.debian.org (security.debian.org ได้ 404)
if grep -q "^deb http://security.debian.org/debian-security bullseye-security" /etc/apt/sources.list; then
  sudo cp -n /etc/apt/sources.list /etc/apt/sources.list.bak
  sudo sed -i "s#^deb http://security.debian.org/debian-security bullseye-security#deb http://archive.debian.org/debian-security bullseye-security#" /etc/apt/sources.list
fi
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y mariadb-server apache2 curl ca-certificates openssl

echo "== 2. Node.js 22 LTS (NodeSource) + PM2"
if ! command -v node >/dev/null || [ "$(node -p 'process.versions.node.split(".")[0]')" -lt 18 ]; then
  curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
  sudo apt-get install -y nodejs
fi
command -v pm2 >/dev/null || sudo npm install -g pm2
node -v; pm2 -v

echo "== 3. MariaDB: bind 127.0.0.1, DB $DB_NAME, user $DB_USER"
echo -e "[mysqld]\nbind-address = 127.0.0.1" | sudo tee /etc/mysql/mariadb.conf.d/99-f1-idojo.cnf >/dev/null
sudo systemctl enable --now mariadb
sudo systemctl restart mariadb
sudo mysql -e "CREATE DATABASE IF NOT EXISTS \`$DB_NAME\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
ENV_FILE="$APP_DIR/backend/.env"
if [ ! -f "$ENV_FILE" ]; then
  if [ -n "$(sudo mysql -N -e "SELECT 1 FROM mysql.user WHERE user='$DB_USER' AND host='localhost'")" ]; then
    # user มีอยู่แล้ว — ห้ามเปลี่ยนรหัส (เคยทับรหัสที่ตั้งไว้เองมาแล้ว)
    echo "มี DB user $DB_USER อยู่แล้ว: cp .env.example backend/.env แล้วใส่ DB_USER/DB_PASS/DB_NAME เอง จากนั้นรันสคริปต์นี้ใหม่"
    exit 1
  fi
  DB_PASS=$(openssl rand -hex 16)
  sudo mysql -e "CREATE USER '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASS';"
  umask 077
  printf 'PORT=5000\nDB_HOST=localhost\nDB_USER=%s\nDB_PASS=%s\nDB_NAME=%s\n' "$DB_USER" "$DB_PASS" "$DB_NAME" > "$ENV_FILE"
  echo "สร้าง $ENV_FILE แล้ว (chmod 600)"
else
  echo "มี $ENV_FILE อยู่แล้ว — ไม่แตะ"
fi
sudo mysql -e "GRANT ALL PRIVILEGES ON \`$DB_NAME\`.* TO '$DB_USER'@'localhost'; FLUSH PRIVILEGES;"
sudo chown "$RUN_USER:$RUN_USER" "$ENV_FILE"
chmod 600 "$ENV_FILE"

echo "== 4. npm install (backend)"
(cd "$APP_DIR/backend" && npm install --omit=dev --no-audit --no-fund)

echo "== 5. Apache (conf snippet ใช้กับ 000-default → http://localhost/I-DOJO/)"
sudo cp "$HERE/apache-pit_1_idojo.conf" /etc/apache2/conf-available/pit_1_idojo.conf
sudo a2enmod rewrite proxy proxy_http alias >/dev/null
sudo a2enconf pit_1_idojo >/dev/null
sudo apache2ctl configtest
sudo systemctl enable apache2
sudo systemctl reload apache2

echo "== 6. PM2 ($APP_NAME) + startup ตอนบูต"
cd "$APP_DIR/backend"
if pm2 describe "$APP_NAME" >/dev/null 2>&1; then pm2 restart "$APP_NAME"; else pm2 start index.js --name "$APP_NAME"; fi
pm2 save
sudo env PATH="$PATH" "$(command -v pm2)" startup systemd -u "$RUN_USER" --hp "$HOME"
pm2 save

echo "== 7. ตรวจ"
sleep 3
curl -s -o /dev/null -w "frontend /I-DOJO/ -> %{http_code}\n" http://localhost/I-DOJO/
curl -s http://localhost/I-DOJO/api/health; echo
curl -s http://localhost/I-DOJO/api/gpio | head -c 40; echo
echo "เสร็จ: เปิด http://$(hostname -I | awk '{print $1}')/I-DOJO/gpio"
