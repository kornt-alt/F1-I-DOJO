#!/usr/bin/env bash
# ติดตั้งครั้งแรกบน Pi (Raspberry Pi OS Bullseye): MariaDB + Apache + Node 22 + PM2 แล้วรัน backend
# ใช้: อัปโหลดโฟลเดอร์ backend/ (มี build/ แล้ว) ไปไว้ที่ /var/www/f1_idojo/backend ก่อน แล้วรัน
#   bash setup-pi.sh            (รันในชื่อ user ที่จะรัน PM2 — ต้องอยู่กลุ่ม gpio และ sudo ได้ · ห้ามรันเป็น root)
# รันซ้ำได้: ข้ามส่วนที่ทำไปแล้ว และไม่เขียนทับ backend/.env ที่มีอยู่
set -euo pipefail

APP_DIR=/var/www/f1_idojo
APP_NAME=f1_idojo
DB_NAME=f1_idojo
DB_USER=idojo
RUN_USER=$(id -un)
HERE=$(cd "$(dirname "$0")" && pwd)

[ "$RUN_USER" = root ] && { echo "ห้ามรันเป็น root — รันในชื่อ user ที่จะรัน PM2"; exit 1; }
id -nG | grep -qw gpio || { echo "user $RUN_USER ไม่อยู่กลุ่ม gpio: sudo usermod -aG gpio $RUN_USER แล้ว login ใหม่"; exit 1; }
[ -f "$APP_DIR/backend/index.js" ] || { echo "ไม่พบ $APP_DIR/backend/index.js — อัปโหลดโค้ดก่อน"; exit 1; }
[ -f "$APP_DIR/backend/build/index.html" ] || { echo "ไม่พบ backend/build — build frontend บน PC ก่อนอัปโหลด"; exit 1; }

echo "== 1. apt: mariadb-server apache2"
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
ENV_FILE="$APP_DIR/backend/.env"
if [ ! -f "$ENV_FILE" ]; then
  DB_PASS=$(openssl rand -hex 16)
  sudo mysql -e "CREATE DATABASE IF NOT EXISTS \`$DB_NAME\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
    CREATE USER IF NOT EXISTS '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASS';
    ALTER USER '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASS';
    GRANT ALL PRIVILEGES ON \`$DB_NAME\`.* TO '$DB_USER'@'localhost'; FLUSH PRIVILEGES;"
  umask 077
  printf 'PORT=5000\nDB_HOST=localhost\nDB_USER=%s\nDB_PASS=%s\nDB_NAME=%s\n' "$DB_USER" "$DB_PASS" "$DB_NAME" > "$ENV_FILE"
  echo "สร้าง $ENV_FILE แล้ว (chmod 600)"
else
  echo "มี $ENV_FILE อยู่แล้ว — ไม่แตะ"
fi
chmod 600 "$ENV_FILE"

echo "== 4. npm install (backend)"
sudo chown -R "$RUN_USER:$RUN_USER" "$APP_DIR"
(cd "$APP_DIR/backend" && npm install --omit=dev --no-audit --no-fund)

echo "== 5. Apache"
sudo cp "$HERE/apache-f1_idojo.conf" /etc/apache2/sites-available/f1_idojo.conf
sudo a2enmod rewrite proxy proxy_http alias >/dev/null
sudo a2ensite f1_idojo >/dev/null
sudo a2dissite 000-default >/dev/null 2>&1 || true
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
