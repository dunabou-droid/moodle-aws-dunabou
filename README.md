# Implantació i personalització de Moodle a AWS

| | |
|---|---|
| **Mòdul** | M09 Implantació d'aplicacions web |
| **Cicle** | ASIX |
| **Alumne/a** | Duna Bou Crespi |
| **Data** | 16/12/2026 |

## 1. El meu Moodle

- **Adreça:** https://moodle-dunabou.duckdns.org
- **Usuaris de prova**:

| Rol | Usuari | Contrasenya |
|---|---|---|
| Administrador | `admin` | Contrasenya2- |
| Professor | `professor1` | Professor1- |
| Alumne | `alumne_prova` | Alumne1- |

## 2. Estructura del repositori

```text
.
├── README.md
├── conf
│   └── moodle.conf              # host virtual d'Apache (80 -> 443, public/ i router)
├── scripts
│   ├── .env.example             # variables amb valors d'exemple
│   ├── install_lamp.sh          # Apache + MariaDB + PHP 8.3
│   ├── setup_letsencrypt_https.sh   # Certbot + Let's Encrypt
│   └── deploy_moodle.sh         # Moodle 5.3, Attendance, BD, host virtual, cron
├── theme
│   └── elmeucentre/             # tema fill de Boost
└── captures                     # captures de pantalla del README
```

## 3. Procés d'implantació, pas a pas

### 3.1 El servidor a AWS (activitat 1)

**Instància EC2.** Des de la consola d'AWS (EC2 → Launch instance) he creat una instància amb:

- AMI: Ubuntu Server 24.04 LTS (Canonical, Quick Start)
- Tipus: `t3.small` (2 GB de RAM)
- Disc: 20 GB
- Parell de claus nou: `moodle-dunabou-clau.pem` (fitxer `.pem` guardat fora del repositori)
- Grup de seguretat: ports d'entrada 22 (SSH, 185.58.175.177/32), 80 (HTTP) i 443 (HTTPS)

![Resum del llançament de la instància](captures/captura01.png)

*[[COMPLETA: què es veu: la consola amb l'AMI Ubuntu 24.04, el tipus t3.small i el disc de 20 GB.]]*

![Regles d'entrada del grup de seguretat](captures/captura02.png)

*[[COMPLETA: què es veu: les regles d'entrada per als ports 22, 80 i 443.]]*

**IP elàstica.** He reservat una IP elàstica i l'he associada a la instància.

![IP elàstica associada](captures/captura03.png)

*[[COMPLETA: què es veu: la IP elàstica i la instància a la qual està associada.]]*

**Nom de domini.** He registrat `moodle-dunabou` a DuckDNS i l'he fet apuntar a la IP elàstica. Comprovació:

![DuckDNS i nslookup](captures/captura04.png)(captures/captura05.png)

*[[COMPLETA: què es veu: el domini a DuckDNS i la sortida de nslookup amb la IP elàstica.]]*

**Connexió per SSH:**

![Connexió SSH](captures/captura06.png)

*[[COMPLETA: què es veu: el terminal connectat com a ubuntu@... al servidor.]]*

### 3.2 El desplegament automatitzat (activitat 2)

Les dades que canvien (domini, contrasenyes, correu) són al fitxer `scripts/.env`, que els scripts carreguen. Al repositori hi ha només el `.env.example`.

Al servidor:

```text
sudo apt update && sudo apt install -y git
git clone https://github.com/dunabou-droid/moodle-aws.git
cd moodle-aws/scripts
cp .env.example .env
nano .env                         # domini, correu i contrasenyes reals
chmod +x *.sh
sudo ./install_lamp.sh
sudo ./setup_letsencrypt_https.sh
sudo ./deploy_moodle.sh
```

Què fa cada script:

| Script | Què fa |
|---|---|
| `install_lamp.sh` | Instal·la Apache, MariaDB i PHP 8.3 amb les extensions de Moodle; posa `max_input_vars = 5000`; configura MariaDB amb utf8mb4; comprova que no falti cap extensió. |
| `setup_letsencrypt_https.sh` | Comprova que el domini apunta al servidor, instal·la Certbot i demana el certificat en mode no interactiu; prova la renovació. |
| `deploy_moodle.sh` | Descarrega Moodle 5.3 a `/var/www/moodle`, crea `/var/moodledata`, la base de dades i l'usuari, escriu l'host virtual (`DocumentRoot` a `public/`, router `FallbackResource /r.php`), instal·la amb `admin/cli/install.php`, afegeix el tema, instal·la el connector Attendance compatible amb Moodle 5.3, configura el cron cada minut i deixa el codi de root en mode només lectura. |

![install_lamp.sh acabat](captures/captura07.png)

![Certificat de Let's Encrypt](captures/07-certbot.png)

![deploy_moodle.sh acabat](captures/captura08.png)

![Moodle amb HTTPS](captures/captura10.png)

![Entorn sense errors](captures/10-entorn.png)

## 4. L'estructura de directoris de Moodle (activitat 3.1)

| Element | Què és i per a què serveix |
|---|---|
| `public/` | Des de Moodle 5.1 és l'única carpeta que es serveix pel web (el `DocumentRoot` d'Apache). Hi ha `index.php`, el router `r.php` i el codi públic: temes, activitats, blocs, etc. Tot el que és fora de `public/` no es pot demanar des del navegador. |
| `config.php` | La configuració del lloc: dades de la base de dades (amb la contrasenya), `wwwroot` i la ruta de `moodledata`. El crea `install.php`. És a l'arrel del codi, fora de `public/`, i només el pot llegir el servidor web (permisos 640). |
| `moodledata` | La carpeta de dades: fitxers pujats pels usuaris, memòria cau, sessions, còpies de seguretat, fitxers temporals i la personalització de l'idioma. Ha d'estar fora del codi i fora del web (aquí, `/var/moodledata`), i `www-data` hi ha de poder escriure. |
| `admin/cli` | Scripts de la línia d'ordres: `install.php` (instal·lar), `upgrade.php` (actualitzar), `cron.php` (tasques programades), `purge_caches.php` (buidar la memòria cau), `cfg.php` (canviar la configuració). S'executen amb `www-data` i no són accessibles des del web. |
| `public/theme` | Els temes: `boost` (per defecte), `classic` i els que s'hi afegeixen, com `elmeucentre`. |
| Carpeta d'un connector | Un connector és una carpeta dins de `public/<tipus>/<nom>` (per exemple `public/mod/attendance`). Té `version.php` (versió i compatibilitat), `lib.php` i `classes/` (codi), `db/` (taules i permisos), `lang/` (textos) i `templates/` (plantilles Mustache). |

**Què passaria si `moodledata` fos dins de `public/`?** Tot el que hi ha a `moodledata` quedaria accessible per URL des d'Internet: qualsevol podria baixar fitxers privats dels cursos, còpies de seguretat i fitxers de sessió (i amb una sessió d'administrador, entrar al lloc sense contrasenya). Moodle ho avisa com un problema de seguretat greu, i no s'ha de fer mai.

## 5. Personalitzacions

Centre inventat: **Institut Serra Blava** (blau `#1B5E8C`, groc d'accent `#F2A900`). 

| # | Què he canviat | Per què | Fitxers o opcions tocats | Com he comprovat que funciona |
|---|---|---|---|---|
| 1 | Tema fill `elmeucentre` (hereta de Boost) | Que els canvis sobrevisquin a les actualitzacions | `theme/elmeucentre/config.php`, `version.php`, `lib.php`, `lang/en/theme_elmeucentre.php` | 
| 2 | Color de marca blau del centre | Identitat visual | `lib.php` (`theme_elmeucentre_get_pre_scss`, variable `$primary`) 
| 3 | Logo del centre | Identitat visual | Administració del lloc → Aparença → Logos (fitxers `pix/logo.svg` i `pix/logo-compacte.svg`)|
| 4 | Cinc regles SCSS pròpies (barra superior, títols, targetes, botons, peu) | Aparença del centre | `theme/elmeucentre/scss/post.scss` |
| 5 | Plantilla Mustache del peu de pàgina amb nom i adreça | Mostrar les dades del centre a totes les pàgines | `theme/elmeucentre/templates/theme_boost/footer.mustache` | 
| 6 | Connector `Attendance` (`mod_attendance`, versió `v2026111201`) | Permet al professorat registrar l'assistència, els retards i les absències de l'alumnat | `public/mod/attendance`, configuració de sessions i estats d'assistència al curs de prova | 
| 7 | Cadena `myhome`: «Àrea personal» → «El meu institut» | Que l'alumnat reconegui l'espai com a propi del centre | Administració del lloc → Idioma → Personalització de l'idioma |
| 8 | Cadena `mycourses`: «Els meus cursos» → «Les meves aules» | Vocabulari habitual al centre | Personalització de l'idioma | 
| 9 | Cadena `home`: «Inici» → «Inici del campus» | Deixar clar que és el campus virtual | Personalització de l'idioma | 

**Per què he triat el connector `Attendance`:** permet al professorat registrar l'assistència de l'alumnat, crear sessions i marcar presents, absents, retards o justificats. És útil per gestionar el seguiment de les classes d'un centre educatiu. La versió `v2026111201` està publicada com a compatible amb Moodle 5.3 i és mantinguda per Dan Marsden.

### Verificació

He comprovat tots els canvis amb un usuari professor i un d'alumne, i que es mantenen després de buidar la memòria cau (`sudo -u www-data php /var/www/moodle/admin/cli/purge_caches.php`).

![Vista de professor](captures/professor.png)

![Vista d'alumne](captures/alumne.png)

![Després de buidar la memòria cau](captures/16-purga-cache.png)

*[[COMPLETA: què es veu: la purga de la memòria cau feta i els canvis encara visibles.]]*

## 6. Valoració personal

[[COMPLETA: què m'ha costat més, què he après i què milloraria.]]

## 7. Neteja (activitat 4)

Un cop avaluada la pràctica he esborrat la instància, els discos, les instantànies, el parell de claus i he alliberat la IP elàstica.

![Neteja d'AWS](captures/17-neteja.png)

*[[COMPLETA: què es veu: instància terminada, IP elàstica alliberada, sense volums ni instantànies.]]*
