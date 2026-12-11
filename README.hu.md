[English](README.md) · **Magyar**

# AI Database Insights

Oracle APEX-alkalmazás, amelyben a felhasználók köznyelven kérdezhetnek egy adatbázisról, és amely egyben a hitelesítési és adatvédelmi funkciók biztonsági laborja is. 28 oldala és 4 bejelentkező oldala van; a teljes alkalmazás szövegként (APEXlang darabolt export) van tárolva, és az APEX Builderen kívül szerkesztem.

**Állapot:** személyes portfólióprojekt, 2026 októbere óta fejlesztve; nyilvános élő példány nincs.

**Nyelvek:** angol (elsődleges) és magyar, az APEX fordítási tárolóján keresztül. Váltani a navigációs sáv vagy a bejelentkezési űrlap alatti *Magyar* / *English* linkkel lehet; az új munkamenet a böngésző nyelvével indul. Korlát: az APEX beépített szövegei (például az interaktív riport eszköztára) angolok maradnak, mert a helyi környezet a csak angol APEX-csomagot telepíti; ugyanígy angolok maradnak az adatbázisból érkező szabad szöveges eredmények (generált válaszok, demóadatok).

## Gyorsindítás bírálóknak

Minden helyben, konténerekben fut: Oracle AI Database 26ai Free, ORDS és
APEX 26.2. Követelmények: Docker Compose v2-vel (vagy Podman
`podman compose`-zal), bash, kb. 20 GB szabad lemezterület, 4 GB RAM és az
első indításhoz internetkapcsolat. A gépen nem kell Oracle-fiók, SQLcl vagy Java.

```bash
git clone https://github.com/bozsikarmand/ai-db-insights.git
cd ai-db-insights
./run.sh up        # első futás: letölti a képeket, letölti és telepíti az APEX 26.2-t (kb. 15-25 perc)
./run.sh install   # LIB-könyvtár, sémák, mintaadatok, APEX-munkaterület, 104-es alkalmazás (néhány perc)
./run.sh test      # 30 PL/SQL-ellenőrzés: Ask the Data védőkorlátok és az alkalmazás által használt LIB-részek
./run.sh demo      # kiírja a demó belépési adatokat (és újratölti a hiányzó mintaadatokat)
```

Az `install` közben a `loadjava` az `slf4j-api-1.7.36.jar` betöltésekor
„Failures occurred during processing” üzenetet és `SubstituteLogger` sorokat ír ki. Ez
várt viselkedés: a fel nem oldott naplózó osztályokat semmi nem használja, a `lib_crypto`
VALID állapotú lesz, és a `./run.sh test` Argon2-ellenőrzései átmennek.

A `make up install test demo` ugyanezt teszi. Ezután nyisd meg a
http://localhost:8192/ords/r/central/ai-db-insights/ címet, és lépj be
`demo@ai-db-insights.dev` (admin szerepkör) vagy `viewer@ai-db-insights.dev`
felhasználóként; a jelszó a `.env` fájl `DEMO_PASSWORD` értéke.

- **Jelszavak:** az első futáskor generálódnak a `.env` fájlba (sablon:
  `.env.example`), és telepítéskor felváltják a demófelhasználók
  `CHANGE_ME_BEFORE_INSTALL` helyőrzőit. App Builder:
  http://localhost:8192/ords/apex, munkaterület `CENTRAL`, felhasználó
  `CENTRAL_ADMIN`, jelszó `APEX_ADMIN_PASSWORD`.
- **MFA:** a bejelentkezés nélküle is működik; a második faktor kipróbálásához
  a *My MFA* oldalon bármely TOTP-alkalmazással beállítható.
- **LLM-kulcs (opcionális):** tegyél Groq-kulcsot a `.env` `GROQ_API_KEY`
  változójába, és futtasd újra a `./run.sh install` parancsot. Kulcs nélkül az
  Ask the Data a determinisztikus kulcsszavas tartalék megoldást futtatja, és ezt
  az oldal jelzi is.
- **Mit csinál a telepítő:** a `LIB` csomagkönyvtár a
  [`db/lib/`](db/lib/README.md) alatt van bemásolva (migrációk SYS-ként,
  Java-osztály az Argon2-höz `loadjava`-val, csomagok a `CENTRAL` sémába); a
  [`db/sample-datasets.sql`](db/sample-datasets.sql) létrehozza a kiskereskedelmi
  és projekt demótáblákat szintetikus adatokkal; az alkalmazás importja futtatja a
  supporting objecteket (alkalmazástáblák, demófelhasználók, ALTCHA-kulcs); a
  [`db/translations/hu.sql`](db/translations/hu.sql) feltölti és publikálja a
  magyar fordítást (1041-es app); a
  hálózati ACL-ek az api.groq.com, az api.pwnedpasswords.com és a
  router.project-osrm.org címre kapnak engedélyt.
- **Portok** (csak 127.0.0.1): adatbázis 1532 (`localhost:1532/FREEPDB1`),
  ORDS 8192; a `.env` fájlban módosíthatók. A `./run.sh down` leállítja a
  konténereket, a `./run.sh clean` a köteteket is törli; a `./run.sh status` az
  állapotot mutatja, a `./run.sh sql` SQLcl-munkamenetet nyit.
- **Verziók:** az APEXlang-exporthoz APEX 26.2 kell. Az ORDS-kép nem tartalmaz
  APEX-et, ezért a compose fájl letölti az `apex_26.2_en.zip` fájlt az
  oracle.com-ról, és az ORDS az első indításkor telepíti. Az ORDS-képben lévő
  SQLcl (26.1) nem tud 26.2-es APEXlang-exportot importálni, ezért az SQLcl 26.3
  is letöltődik.

## Funkciók

### Ask the Data – köznyelvből SQL, védőkorlátokkal
A felhasználó beír egy kérdést, például „total revenue per store”. Az alkalmazás egy LLM segítségével SQL-lé alakítja, lefuttatja, megmutatja az első 50 sort, és egymondatos választ ad.

A modellben az alkalmazás soha nem bízik vakon. Minden generált utasítás többrétegű ellenőrzésen megy át az `ai_query_util` PL/SQL-csomagban:

1. **Szándékszűrő:** a romboló műveletet kérő kérdések (delete, drop, truncate…) el sem jutnak a modellig.
2. **Korlátozott prompt:** a modell csak a dokumentált sémát és a szabályokat látja (csak SELECT, dokumentált összekapcsolási kulcsok, `FETCH FIRST 50 ROWS ONLY`, egyetlen utasítás).
3. **Biztonsági ellenőrzés:** a kimenetnek `SELECT`-tel kell kezdődnie, és nem tartalmazhat DML-, DDL- vagy jogosultságkezelő kulcsszót.
4. **Sorkorlát:** a lekérdezésre kötelezően `FETCH FIRST` záradék kerül.
5. **Elemzési ellenőrzés:** az utasítást futtatás előtt a `DBMS_SQL` elemzi (parse).
6. **Tartalék megoldás:** ha a modell nem érhető el, vagy bármelyik ellenőrzés elbukik, helyette determinisztikus kulcsszavas keresés fut, és a felület jelzi, melyik út adta az eredményt.

Minden kérdés naplózódik, és a *Question history* oldalon visszanézhető.

### Adatfeltárás
Az Explore, Customers, Customer orders, Projects, Orders calendar és Smart filters oldalak egy kiskereskedelmi demó-adatkészleten (vevők, üzletek, termékek, rendelések) dolgoznak.

### Biztonsági labor
- Többfaktoros hitelesítés (TOTP), minden új bejelentkezésnél friss második faktorral
- Bejelentkezés helyreállító kóddal
- Jelszóeszközök (Argon2-hasheléssel együtt) és erősjelszó-generátor pontos jelszócsere-diagnosztikával
- Titkosítási demó (`DBMS_CRYPTO`), kiszivárgott jelszavak ellenőrzése és proof-of-work demó
- Proof-of-work CAPTCHA a bejelentkező oldalon: az [apex-altcha-plugin](https://github.com/bozsikarmand/apex-altcha-plugin) elem-plugin, replay-védelemmel (`altcha_used` tábla, naponta takarítva)
- Hozzáférés-kezelés, audit-böngésző és eseménynapló
- Felhasználónkénti profil-, téma- és MFA-beállítások

### Műveleti modul: állatszállítás-koordináció
- Segítők önregisztrációja ellenőrzési kapuval
- Állatnyilvántartás, szállításkiosztás és a szállítás életciklusa
- Útvonaltervező, amely a regisztrált segítők útvonalait láncba fűzi, és az OSRM segítségével valódi utakhoz illeszti

## Technológiák

| Réteg | Technológia |
|---|---|
| Alkalmazás | Oracle APEX (APEXlang `.apx` darabolt export), Universal Theme |
| Adatbázis | Oracle Database: PL/SQL-csomagok, `DBMS_SQL`, `DBMS_CRYPTO` |
| LLM | `APEX_AI.GENERATE` egy OpenAI-kompatibilis generatív AI-szolgáltatáson keresztül (Groq, `openai/gpt-oss-120b`) |
| Térkép / útvonal | OSRM |

## A repó felépítése

```
application.apx                 alkalmazásszintű beállítások, folyamatok (pl. MFA kikényszerítése)
pages/                          oldalanként egy fájl (p00001-home … p09999-login)
shared-components/              listák, LOV-ok, morzsamenük, téma, statikus fájlok
workspace-components/           generatív AI-szolgáltatás és hitelesítőadat-definíciók (titkos értékek nélkül)
supporting-objects/             telepítő szkriptek (táblák, csomagok, demóadatok) és eltávolító szkript
deployments/default.json        telepítési beállítások
db/lib/                         bemásolt LIB csomagkönyvtár (hitelesítés, MFA, RBAC, naplózás)
db/sample-datasets.sql          kiskereskedelmi és projekt demótáblák szintetikus adatokkal
db/translations/hu.sql          magyar fordítás: seed, kitöltés, publikálás (minden import után)
tests/run_tests.sql             PL/SQL-tesztek (utPLSQL nélkül)
docker/, docker-compose.yml     helyi konténeres környezet; a run.sh / Makefile vezérli
```

## Telepítés meglévő APEX-példányba

1. Telepítsd a `db/lib/` LIB-könyvtárát (lásd a README-jét) a parsing sémába, és futtasd ott a `db/sample-datasets.sql` szkriptet.
2. Cseréld le a `supporting-objects/install-scripts/demo-user.sql` és a `lib-demo-data.sql` `CHANGE_ME_BEFORE_INSTALL` helyőrzőit saját jelszavakra, majd importáld az alkalmazást (`apex import`, SQLcl 26.3 vagy újabb). A supporting objectek telepítő szkriptjei létrehozzák az alkalmazástáblákat és a demóadatokat.
3. Igény szerint tárold egy OpenAI-kompatibilis szolgáltató saját kulcsát a `credentials-for-groq` webes hitelesítő adatban (érték: `Bearer <kulcs>`). Ebben a repóban nincs kulcs tárolva.
4. A proof-of-work demó ALTCHA HMAC-kulcsa telepítésenként véletlenszerűen generálódik (`ai_app_secrets` tábla, `ai_app_secret` függvény); a parsing sémának `EXECUTE` jog kell a `DBMS_CRYPTO` csomagra.
5. A magyar felülethez minden import után futtasd a parsing sémában a `db/translations/hu.sql` szkriptet. Ez a `hu` nyelvet az 1041-es alkalmazásazonosítóhoz rendeli (elsődleges azonosító × 10 + 1), feltölti a fordítási tárolót, kitölti és publikálja a lefordított alkalmazást. A teljes szövegek (címkék, címsorok, súgószövegek) pontos egyezéssel cserélődnek; a JavaScript-, PL/SQL- és SQL-forrásokban csak az idézett üzenetszövegek, így egy később megváltozott szöveg egyszerűen angol marad.

## Tesztek

A `tests/run_tests.sql` 30 ellenőrzést futtat egy kis `ok()` segédeljárással, utPLSQL nélkül: a szándékszűrőt, az `ai_query_util` biztonsági, sorkorlát- és elemzési ellenőrzéseit, a kulcsszavas tartalék megoldást (egyetlen utasítás, legfeljebb 50 sor, HTML-escape-elt cellák), az Argon2-t és a HMAC-SHA256-ot a LIB-könyvtárban, a demófelhasználókat, és azt, hogy a sémában nincs érvénytelen objektum. A `./run.sh test` a konténeres környezetben futtatja. A repóban nincs CI-konfiguráció.

## Licenc és szerző

A repóban nincs licencfájl. Készítette és karbantartja Bozsik Armand Viktor. A fejlesztés AI-segítséggel (Claude Code) történt, és minden változtatást kézzel átnéztem.
