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

En aquesta captura es veu la configuració de la instància abans de crear-la. Es pot comprovar que he seleccionat Ubuntu Server 24.04 LTS, el tipus t3.small i un disc de 20 GB.

![Regles d'entrada del grup de seguretat](captures/captura02.png)

Aquí es veuen les regles del grup de seguretat. He deixat obert el port 22 només per a la meva IP, mentre que els ports 80 i 443 permeten accedir al servei web.

**IP elàstica.** He reservat una IP elàstica i l'he associada a la instància EC2. D'aquesta manera, el servidor manté la mateixa adreça IP pública i no depenc d'una IP que pugui canviar quan es reinicia la instància.

![IP elàstica associada](captures/captura03.png)

En aquesta captura es veu la IP elàstica i la instància EC2 a la qual està associada.

**Nom de domini.** He utilitzat DuckDNS per crear el domini moodle-dunabou.duckdns.org. Després l'he configurat perquè apunti a la IP elàstica del servidor.

He comprovat que la resolució del domini funciona utilitzant nslookup. Això és important perquè el domini ha d'apuntar correctament al servidor abans de poder configurar el certificat HTTPS.

![DuckDNS i nslookup](captures/captura04.png)(captures/captura05.png)

En aquesta captura es veu el domini creat a DuckDNS i la IP pública que hi he configurat. Amb nslookup he comprovat que el domini es resol correctament i retorna la IP del servidor.

**Connexió per SSH:** Per administrar la instància m'he connectat mitjançant SSH utilitzant el fitxer de clau privada .pem. Aquesta connexió em permet executar ordres, instal·lar paquets i configurar els serveis directament al servidor.

![Connexió SSH](captures/captura06.png)

En aquesta captura es veu el terminal connectat al servidor AWS amb l'usuari ubuntu.

### 3.2 El desplegament automatitzat (activitat 2)

Per automatitzar la instal·lació he preparat tres scripts de Bash. Així no he de fer manualment tots els passos cada vegada que desplego el Moodle.

Les dades que poden canviar, com el domini, el correu electrònic i les contrasenyes, estan guardades al fitxer scripts/.env. Al repositori només hi ha el fitxer .env.example, que serveix de plantilla i no conté les dades reals.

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
Primer he copiat el fitxer d'exemple i l'he editat per posar-hi les meves dades. Després he executat els tres scripts en ordre, ja que cadascun prepara una part necessària per al següent.

Què fa cada script:

| Script | Què fa |
|---|---|
| `install_lamp.sh` | Instal·la Apache, MariaDB i PHP 8.3 amb les extensions de Moodle; posa `max_input_vars = 5000`; configura MariaDB amb utf8mb4; comprova que no falti cap extensió. |
| `setup_letsencrypt_https.sh` | Comprova que el domini apunta al servidor, instal·la Certbot i demana el certificat en mode no interactiu; prova la renovació. |
| `deploy_moodle.sh` | Descarrega Moodle 5.3 a `/var/www/moodle`, crea `/var/moodledata`, la base de dades i l'usuari, escriu l'host virtual (`DocumentRoot` a `public/`, router `FallbackResource /r.php`), instal·la amb `admin/cli/install.php`, afegeix el tema, instal·la el connector Attendance compatible amb Moodle 5.3, configura el cron cada minut i deixa el codi de root en mode només lectura. |

![install_lamp.sh acabat](captures/captura07.png)
En aquesta captura es veu l'execució de l'script que instal·la Apache, MariaDB i PHP. També es poden veure les comprovacions que fa al final per assegurar que l'entorn disposa dels components necessaris.

![deploy_moodle.sh acabat](captures/captura08.png)
Aquí es veu la configuració del certificat de Let's Encrypt. Aquest certificat permet accedir al Moodle mitjançant HTTPS i xifrar la comunicació entre el navegador i el servidor.

![Moodle amb HTTPS](captures/captura09.png)
En aquesta captura es veu l'execució de l'script principal de desplegament. Aquest és el que prepara Moodle, configura la base de dades i afegeix el tema i el connector.


## 4. L'estructura de directoris de Moodle (activitat 3.1)
Durant aquesta activitat he revisat l'estructura de directoris de Moodle per entendre on es troba cada part i quina funció té.

| Element | Què és i per a què serveix |
|---|---|
| `public/` | Des de Moodle 5.1 és l'única carpeta que es serveix pel web (el `DocumentRoot` d'Apache). Hi ha `index.php`, el router `r.php` i el codi públic: temes, activitats, blocs, etc. Tot el que és fora de `public/` no es pot demanar des del navegador. |
| `config.php` | La configuració del lloc: dades de la base de dades (amb la contrasenya), `wwwroot` i la ruta de `moodledata`. El crea `install.php`. És a l'arrel del codi, fora de `public/`, i només el pot llegir el servidor web (permisos 640). |
| `moodledata` | La carpeta de dades: fitxers pujats pels usuaris, memòria cau, sessions, còpies de seguretat, fitxers temporals i la personalització de l'idioma. Ha d'estar fora del codi i fora del web (aquí, `/var/moodledata`), i `www-data` hi ha de poder escriure. |
| `admin/cli` | Scripts de la línia d'ordres: `install.php` (instal·lar), `upgrade.php` (actualitzar), `cron.php` (tasques programades), `purge_caches.php` (buidar la memòria cau), `cfg.php` (canviar la configuració). S'executen amb `www-data` i no són accessibles des del web. |
| `public/theme` | Els temes: `boost` (per defecte), `classic` i els que s'hi afegeixen, com `elmeucentre`. |
| Carpeta d'un connector | Un connector és una carpeta dins de `public/<tipus>/<nom>` (per exemple `public/mod/attendance`). Té `version.php` (versió i compatibilitat), `lib.php` i `classes/` (codi), `db/` (taules i permisos), `lang/` (textos) i `templates/` (plantilles Mustache). |

**Què passaria si `moodledata` fos dins de `public/`?** Si moodledata estigués dins de public/, els fitxers que hi ha guardats podrien quedar accessibles des del navegador si no hi hagués proteccions adequades. Això seria un problema de seguretat perquè podria exposar documents privats dels cursos, còpies de seguretat o altres fitxers dels usuaris.

Per aquest motiu Moodle recomana que moodledata estigui fora del directori públic. En el meu desplegament l'he situat a /var/moodledata, separat del codi de Moodle..

## 5. Personalitzacions

Per personalitzar el campus he inventat un centre educatiu anomenat Institut Serra Blava. He escollit el blau #1B5E8C com a color principal i el groc #F2A900 com a color d'accent.

La idea és que Moodle tingui una aparença pròpia del centre i que no sembli la instal·lació per defecte. Per fer-ho he utilitzat un tema fill, un connector i la personalització de l'idioma. No he modificat els fitxers del nucli de Moodle.

| # | Què he canviat | Per què | Fitxers o opcions utilitzats |
|---|---|---|---|
| 1 | Tema fill `elmeucentre`, basat en Boost | Per personalitzar l'aparença sense modificar el tema original. | `theme/elmeucentre/config.php`, `version.php` i `lib.php`. |
| 2 | Color blau del centre | Per donar una identitat visual pròpia al campus. | `lib.php`, amb la variable `$primary`. |
| 3 | Logo del centre | Per identificar visualment l'Institut Serra Blava. | Opcions de logos del tema i fitxers `pix/logo.svg` i `pix/logo-compacte.svg`. |
| 4 | Cinc regles SCSS pròpies | Per adaptar diferents elements de la interfície als colors del centre. | `theme/elmeucentre/scss/post.scss`. |
| 5 | Peu de pàgina personalitzat | Per mostrar el nom i les dades del centre a les pàgines del Moodle. | `theme/elmeucentre/templates/theme_boost/footer.mustache`. |
| 6 | Connector Attendance | Perquè el professorat pugui controlar l'assistència de l'alumnat. | `public/mod/attendance` i configuració de l'activitat al curs de prova. |
| 7 | «Àrea personal» → «El meu institut» | Per adaptar el vocabulari del campus al nom del centre. | Personalització de l'idioma. |
| 8 | «Els meus cursos» → «Les meves aules» | Per utilitzar una expressió més habitual al centre. | Personalització de l'idioma. |
| 9 | «Inici» → «Inici del campus» | Per deixar més clar que és la pàgina inicial del campus virtual. | Personalització de l'idioma. |

### 5.1. Tema fill de Boost

He creat el tema `elmeucentre` a partir de Boost. He escollit aquesta opció perquè Boost és el tema base de Moodle i permet personalitzar l'aparença sense haver de modificar els fitxers originals.

L'estructura principal del tema és:

```text
theme/elmeucentre/
├── config.php
├── version.php
├── lib.php
├── lang/
│   └── en/
│       └── theme_elmeucentre.php
├── pix/
│   ├── logo.svg
│   └── logo-compacte.svg
├── scss/
│   └── post.scss
└── templates/
    └── theme_boost/
        └── footer.mustache
```
He separat els fitxers segons la seva funció. Per exemple, `config.php` defineix la configuració del tema, `version.php` indica la seva versió i compatibilitat, i `lib.php` conté les funcions que permeten afegir la personalització SCSS.

**Logo i colors.**

He preparat dos logos en format SVG: un de complet i un de compacte. També he definit el blau `#1B5E8C` com a color principal i el groc `#F2A900` com a color secundari.

**Regles SCSS.**

Al fitxer `post.scss` he afegit cinc regles d'estil pròpies:

1. Una línia groga a la barra de navegació.
2. Els títols de les pàgines en blau.
3. Una vora superior blava a les targetes.
4. Els botons principals amb les vores arrodonides.
5. Un estil propi per al peu de pàgina.

D'aquesta manera, he pogut modificar diferents parts de la interfície i mantenir els mateixos colors a tot el campus.

**Plantilla Mustache.**

També he sobreescrit la plantilla `footer.mustache` de Boost. Això permet mostrar el nom de l'Institut Serra Blava i les seves dades de contacte al peu de pàgina.

He fet aquesta modificació dins del tema fill, sense tocar la plantilla original de Boost. Així, els canvis queden separats del nucli de Moodle i són més fàcils de mantenir.

### 5.2. Connector Attendance

He triat el connector **Attendance** perquè és útil en un centre educatiu. Permet al professorat crear sessions de classe i registrar si els alumnes han assistit, han faltat, han arribat tard o tenen una absència justificada.

He instal·lat el connector a la carpeta:

```text
/var/www/moodle/public/mod/attendance
```
La versió utilitzada és `v2026111201`, fixada a l'script de desplegament.

He creat un curs de prova anomenat `Curs de prova - Institut Serra Blava` i hi he afegit una activitat d'assistència anomenada `Control d'assistència`.

Després he creat una sessió de prova per comprovar que el professor pot registrar els estats d'assistència dels alumnes. He triat aquest connector perquè facilita el seguiment de l'assistència i pot ser útil per a l'organització diària d'un centre.

### 5.3. Personalització dels textos

També he modificat tres textos de Moodle mitjançant l'eina de personalització de l'idioma.

He anat a **Administració del lloc → Idioma → Personalització de l'idioma** i he modificat les cadenes corresponents.
Els canvis són:

| Text original | Text personalitzat |
|---|---|
| Àrea personal | El meu institut |
| Els meus cursos | Les meves aules |
| Inici | Inici del campus |

He fet servir aquesta eina perquè permet canviar els textos que es mostren als usuaris sense editar directament els fitxers originals de l'idioma de Moodle. Les personalitzacions queden guardades a les dades del lloc.

## 6. Verificació dels canvis

Per comprovar que les personalitzacions funcionen, he utilitzat dos usuaris amb rols diferents: un professor i un alumne.

Primer he comprovat el funcionament amb el professor. He verificat que pot entrar al curs de prova, veure el tema personalitzat i utilitzar l'activitat Attendance per crear sessions i registrar l'assistència.

Després he entrat amb l'usuari alumne. He comprovat que pot accedir al curs i veure els canvis visuals i els textos personalitzats. En canvi, no pot gestionar les sessions d'assistència com ho fa el professor, perquè no té els mateixos permisos.

![Vista de professor](captures/professor.png)
En aquesta captura es veu el campus amb la sessió del professor. Serveix per comprovar que el tema personalitzat es mostra correctament i que el professor pot accedir a les opcions de gestió del curs.

![Vista d'alumne](captures/alumne.png)
En aquesta captura es veu el campus amb la sessió de l'alumne. He comprovat que l'aparença es manté, però que les opcions disponibles són diferents perquè l'alumne té menys permisos que el professor.

**Comprovació després de buidar la memòria cau.**

Finalment, he executat l'script de Moodle per buidar la memòria cau:

```bash
sudo -u www-data php /var/www/moodle/admin/cli/purge_caches.php
```
![Després de buidar la memòria cau](captura11.png)

En aquesta captura es veu l'execució de la purga de la memòria cau. Després de buidar-la, el tema, els colors, el peu de pàgina i els textos personalitzats continuen apareixent correctament.


## 6. Valoració personal

Aquesta pràctica m'ha servit per entendre millor com es pot desplegar Moodle en un servidor al núvol i com es pot adaptar a les necessitats d'un centre educatiu.

Una de les parts que m'ha costat més ha estat automatitzar la instal·lació amb els scripts de Bash, perquè cal tenir en compte l'ordre en què s'han de configurar els serveis i les dependències entre Apache, PHP, MariaDB i Moodle. També he hagut de revisar alguns errors de compatibilitat i permisos durant el desplegament.

De la part de personalització, he après que no és necessari modificar els fitxers originals de Moodle per canviar-ne l'aparença. Amb un tema fill de Boost, les regles SCSS i les plantilles Mustache es poden fer canvis propis sense tocar el tema original. També he après a instal·lar un connector i a modificar els textos mitjançant la personalització de l'idioma.

Crec que separar les personalitzacions del nucli és important perquè facilita les actualitzacions i evita perdre els canvis quan s'instal·la una nova versió.

Com a millora, afegiria més personalitzacions visuals i provaria altres connectors que poguessin ser útils per al professorat i l'alumnat.

## 7. Neteja (activitat 4)

Un cop avaluada la pràctica he esborrat la instància, els discos, les instantànies, el parell de claus i he alliberat la IP elàstica.

![Neteja d'AWS](captures/17-neteja.png)

*[[COMPLETA: què es veu: instància terminada, IP elàstica alliberada, sense volums ni instantànies.]]*
