#!/bin/bash
# setup_letsencrypt_https.sh - Certbot + certificat de Let's Encrypt (no interactiu)
# Requisits: el domini ja apunta a la IP elàstica i el port 80 és obert.
# Executa'l amb: sudo ./setup_letsencrypt_https.sh
set -euo pipefail
cd "$(dirname "$0")"

[ "$(id -u)" -eq 0 ] || { echo "ERROR: executa'l amb sudo"; exit 1; }
[ -f .env ] || { echo "ERROR: falta scripts/.env"; exit 1; }
set -a; source .env; set +a

export DEBIAN_FRONTEND=noninteractive

echo ">>> Instal·lant Certbot"
apt-get install -y certbot python3-certbot-apache dnsutils curl

if [ -f "/etc/letsencrypt/live/$DOMINI/fullchain.pem" ]; then
  echo ">>> Ja hi ha un certificat per a $DOMINI. No cal fer res."
  certbot certificates
  exit 0
fi

echo ">>> Comprovant que $DOMINI apunta a aquest servidor"
IP_SERVIDOR=$(curl -fsS https://checkip.amazonaws.com | tr -d '[:space:]')
IP_DOMINI=$(dig +short "$DOMINI" A | tail -n1)
echo "  IP del servidor: $IP_SERVIDOR"
echo "  IP del domini:   $IP_DOMINI"
if [ "$IP_SERVIDOR" != "$IP_DOMINI" ]; then
  echo "ERROR: el domini no apunta a aquest servidor. Revisa DuckDNS i la IP elàstica."
  exit 1
fi

echo ">>> Host virtual temporal al port 80 (deploy_moodle.sh el substituirà)"
cat > /etc/apache2/sites-available/moodle.conf <<CONF
<VirtualHost *:80>
    ServerName $DOMINI
    DocumentRoot /var/www/html
</VirtualHost>
CONF
a2dissite 000-default >/dev/null 2>&1 || true
a2ensite moodle >/dev/null
apache2ctl configtest
systemctl reload apache2

echo ">>> Demanant el certificat a Let's Encrypt"
certbot certonly --apache -d "$DOMINI" \
  --agree-tos -m "$CORREU_CERTBOT" --no-eff-email --non-interactive \
  --deploy-hook "systemctl reload apache2"

echo ">>> Provant la renovació automàtica"
certbot renew --dry-run

echo ">>> setup_letsencrypt_https.sh acabat correctament"
