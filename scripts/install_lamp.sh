#!/bin/bash
# install_lamp.sh - Apache + MariaDB + PHP 8.3 amb les extensions de Moodle 5.3
# Ubuntu Server 24.04 LTS. Executa'l amb: sudo ./install_lamp.sh
set -euo pipefail
cd "$(dirname "$0")"

[ "$(id -u)" -eq 0 ] || { echo "ERROR: executa'l amb sudo"; exit 1; }
[ -f .env ] || { echo "ERROR: falta scripts/.env (copia .env.example i edita'l)"; exit 1; }
set -a; source .env; set +a

export DEBIAN_FRONTEND=noninteractive
export NEEDRESTART_MODE=a

echo ">>> Actualitzant el sistema"
apt-get update
apt-get upgrade -y

echo ">>> Instal·lant Apache, MariaDB i PHP 8.3"
apt-get install -y apache2 mariadb-server \
  php8.3 libapache2-mod-php8.3 php8.3-cli php8.3-common \
  php8.3-mysql php8.3-curl php8.3-gd php8.3-intl php8.3-mbstring \
  php8.3-xml php8.3-zip php8.3-soap php8.3-ldap php8.3-opcache php8.3-bcmath \
  unzip curl git dnsutils

echo ">>> Mòduls d'Apache"
a2enmod rewrite ssl headers
systemctl enable --now apache2 mariadb

echo ">>> Configurant PHP (max_input_vars = 5000)"
set_php() {  # fitxer clau valor
  if grep -qE "^[;[:space:]]*$2[[:space:]]*=" "$1"; then
    sed -i -E "s|^[;[:space:]]*$2[[:space:]]*=.*|$2 = $3|" "$1"
  else
    echo "$2 = $3" >> "$1"
  fi
}
for ini in /etc/php/8.3/apache2/php.ini /etc/php/8.3/cli/php.ini; do
  set_php "$ini" max_input_vars 5000
done
APACHE_INI=/etc/php/8.3/apache2/php.ini
set_php "$APACHE_INI" memory_limit 256M
set_php "$APACHE_INI" upload_max_filesize 100M
set_php "$APACHE_INI" post_max_size 100M

echo ">>> Configurant MariaDB (utf8mb4)"
cat > /etc/mysql/mariadb.conf.d/60-moodle.cnf <<'CNF'
[mysqld]
character-set-server = utf8mb4
collation-server     = utf8mb4_unicode_ci
innodb_file_per_table = 1
CNF
systemctl restart mariadb

echo ">>> Assegurant MariaDB (sense usuaris anònims ni base de dades de proves)"
mysql <<'SQL'
DELETE FROM mysql.global_priv WHERE User='';
DROP DATABASE IF EXISTS test;
FLUSH PRIVILEGES;
SQL

systemctl restart apache2

echo ">>> Comprovant les extensions de PHP que demana Moodle"
FALTEN=0
for ext in curl gd intl mbstring xml zip soap mysqli sodium ctype dom iconv json simplexml xmlreader xmlwriter openssl; do
  if php -m | grep -qix "$ext"; then echo "  ok  $ext"; else echo "  FALTA  $ext"; FALTEN=1; fi
done
[ "$FALTEN" -eq 0 ] || { echo "ERROR: falten extensions de PHP"; exit 1; }

php -v | head -n1
echo "max_input_vars = $(php -r 'echo ini_get("max_input_vars");')"
echo ">>> install_lamp.sh acabat correctament"
