#!/bin/bash
# deploy_moodle.sh - Descarrega, configura i instal·la Moodle 5.3
# Ordre: install_lamp.sh -> setup_letsencrypt_https.sh -> deploy_moodle.sh
# Executa'l amb: sudo ./deploy_moodle.sh
set -euo pipefail
cd "$(dirname "$0")"
SCRIPTS_DIR="$(pwd)"
REPO_DIR="$(dirname "$SCRIPTS_DIR")"

[ "$(id -u)" -eq 0 ] || { echo "ERROR: executa'l amb sudo"; exit 1; }
[ -f .env ] || { echo "ERROR: falta scripts/.env"; exit 1; }
set -a; source .env; set +a

export DEBIAN_FRONTEND=noninteractive
PHP=/usr/bin/php
CLI="sudo -u www-data $PHP $MOODLE_DIR/admin/cli"

[ -f "/etc/letsencrypt/live/$DOMINI/fullchain.pem" ] || {
  echo "ERROR: no hi ha certificat. Executa abans setup_letsencrypt_https.sh"; exit 1; }

# ---------------------------------------------------------------- 1. Codi
if [ ! -f "$MOODLE_DIR/admin/cli/install.php" ]; then
  echo ">>> Descarregant Moodle (branca $MOODLE_BRANCA)"
  mkdir -p "$MOODLE_DIR"
  URL="https://download.moodle.org/download.php/direct/stable${MOODLE_BRANCA}/moodle-latest-${MOODLE_BRANCA}.tgz"
  if curl -fL --retry 3 -o /tmp/moodle.tgz "$URL"; then
    tar -xzf /tmp/moodle.tgz -C "$MOODLE_DIR" --strip-components=1
    rm -f /tmp/moodle.tgz
  else
    echo "  (descàrrega directa fallida; faig servir git)"
    rm -rf "$MOODLE_DIR"
    git clone --depth 1 --branch "MOODLE_${MOODLE_BRANCA}_STABLE" https://github.com/moodle/moodle.git "$MOODLE_DIR"
  fi
else
  echo ">>> El codi de Moodle ja és a $MOODLE_DIR"
fi
[ -d "$MOODLE_DIR/public" ] || { echo "ERROR: no hi ha public/. No és Moodle 5.1 o posterior?"; exit 1; }

# ---------------------------------------------------------------- 2. moodledata
echo ">>> Creant moodledata fora de la carpeta web: $MOODLEDATA_DIR"
mkdir -p "$MOODLEDATA_DIR"
chown -R www-data:www-data "$MOODLEDATA_DIR"
chmod 770 "$MOODLEDATA_DIR"

# ---------------------------------------------------------------- 3. Base de dades
echo ">>> Creant la base de dades i l'usuari"
mysql <<SQL
CREATE DATABASE IF NOT EXISTS \`$BD_NOM\` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '$BD_USUARI'@'localhost' IDENTIFIED BY '$BD_CONTRASENYA';
ALTER USER '$BD_USUARI'@'localhost' IDENTIFIED BY '$BD_CONTRASENYA';
GRANT ALL PRIVILEGES ON \`$BD_NOM\`.* TO '$BD_USUARI'@'localhost';
FLUSH PRIVILEGES;
SQL

# ---------------------------------------------------------------- 4. Host virtual
echo ">>> Configurant l'host virtual d'Apache"
sed -e "s|__DOMINI__|$DOMINI|g" -e "s|__MOODLE_DIR__|$MOODLE_DIR|g" \
  "$REPO_DIR/conf/moodle.conf" > /etc/apache2/sites-available/moodle.conf
a2dissite 000-default >/dev/null 2>&1 || true
a2ensite moodle >/dev/null
apache2ctl configtest
systemctl reload apache2

# ---------------------------------------------------------------- 5. Tema fill
if [ -d "$REPO_DIR/theme/elmeucentre" ]; then
  echo ">>> Copiant el tema fill elmeucentre a public/theme/"
  rm -rf "$MOODLE_DIR/public/theme/elmeucentre"
  cp -r "$REPO_DIR/theme/elmeucentre" "$MOODLE_DIR/public/theme/elmeucentre"
fi

# ---------------------------------------------------------------- 6. Connector Attendance
# Connector d'activitat oficial del Moodle Marketplace, fixat a una versió compatible
# amb Moodle 5.3. No modifica cap fitxer del nucli.
ATTENDANCE_VERSION="v2026111201"
ATTENDANCE_TMP="/tmp/moodle-mod_attendance"
ATTENDANCE_DEST="$MOODLE_DIR/public/mod/attendance"

if [ ! -f "$ATTENDANCE_DEST/version.php" ]; then
  echo ">>> Descarregant el connector Attendance ($ATTENDANCE_VERSION)"
  rm -rf "$ATTENDANCE_TMP"
  git clone --depth 1 --branch "$ATTENDANCE_VERSION" \
    https://github.com/danmarsden/moodle-mod_attendance.git "$ATTENDANCE_TMP"
  mkdir -p "$(dirname "$ATTENDANCE_DEST")"
  rm -rf "$ATTENDANCE_TMP/.git" "$ATTENDANCE_DEST"
  cp -a "$ATTENDANCE_TMP/." "$ATTENDANCE_DEST/"
  rm -rf "$ATTENDANCE_TMP"
else
  echo ">>> El connector Attendance ja és present"
fi

# ---------------------------------------------------------------- 7. Instal·lació
# install.php crea config.php: durant la instal·lació www-data ha de poder escriure al codi
chown -R www-data:www-data "$MOODLE_DIR"
cd "$MOODLE_DIR/admin/cli"
if [ ! -f "$MOODLE_DIR/config.php" ]; then
  echo ">>> Instal·lant Moodle amb admin/cli/install.php"
  sudo -u www-data $PHP install.php \
    --lang=en \
    --wwwroot="https://$DOMINI" \
    --dataroot="$MOODLEDATA_DIR" \
    --dbtype=mariadb --dbhost=localhost \
    --dbname="$BD_NOM" --dbuser="$BD_USUARI" --dbpass="$BD_CONTRASENYA" \
    --fullname="$MOODLE_NOM_COMPLET" --shortname="$MOODLE_NOM_CURT" \
    --summary="Campus virtual de l'Institut Serra Blava" \
    --adminuser="$MOODLE_ADMIN_USUARI" --adminpass="$MOODLE_ADMIN_CONTRASENYA" \
    --adminemail="$MOODLE_ADMIN_CORREU" --supportemail="$MOODLE_ADMIN_CORREU" \
    --non-interactive --agree-license
else
  echo ">>> Moodle ja instal·lat; executo l'actualització (registra el tema i el connector nous)"
  sudo -u www-data $PHP upgrade.php --non-interactive
fi

# ---------------------------------------------------------------- 8. Configuració bàsica
echo ">>> Configuració bàsica (zona horària, país, tema)"
$CLI/cfg.php --name=timezone --set=Europe/Madrid
$CLI/cfg.php --name=country  --set=ES
[ -d "$MOODLE_DIR/public/theme/elmeucentre" ] && $CLI/cfg.php --name=theme --set=elmeucentre

echo ">>> Paquet d'idioma català (si no es pot descarregar, el lloc queda en anglès)"
LANGURL="https://download.moodle.org/download.php/direct/langpack/5.3/ca.zip"
if curl -fsSL -o /tmp/ca.zip "$LANGURL"; then
  mkdir -p "$MOODLEDATA_DIR/lang"
  unzip -oq /tmp/ca.zip -d "$MOODLEDATA_DIR/lang"
  chown -R www-data:www-data "$MOODLEDATA_DIR/lang"
  rm -f /tmp/ca.zip
  $CLI/cfg.php --name=lang --set=ca
else
  echo "  AVÍS: no s'ha pogut descarregar el paquet 'ca'. Instal·la'l des de Administració del lloc > Idioma."
fi

# ---------------------------------------------------------------- 9. Cron cada minut
echo ">>> Configurant el cron de Moodle (cada minut, usuari www-data)"
LINIA="* * * * * $PHP $MOODLE_DIR/admin/cli/cron.php > /dev/null"
EXISTENT=$(crontab -u www-data -l 2>/dev/null | grep -v 'admin/cli/cron.php' || true)
printf '%s\n%s\n' "$EXISTENT" "$LINIA" | sed '/^$/d' | crontab -u www-data -

# ---------------------------------------------------------------- 10. Permisos finals
echo ">>> Tancant permisos: el codi és de root i www-data només el llegeix"
chown -R root:root "$MOODLE_DIR"
find "$MOODLE_DIR" -type d -exec chmod 755 {} +
find "$MOODLE_DIR" -type f -exec chmod 644 {} +
chown root:www-data "$MOODLE_DIR/config.php"
chmod 640 "$MOODLE_DIR/config.php"

$CLI/purge_caches.php

echo
echo ">>> deploy_moodle.sh acabat correctament"
echo "    Obre https://$DOMINI i entra com a $MOODLE_ADMIN_USUARI"
