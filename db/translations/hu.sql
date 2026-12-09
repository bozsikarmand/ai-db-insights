-- Hungarian translation of app AI-DB-INSIGHTS (APEX translation repository).
-- Run as CENTRAL after every app import: maps 'hu' to translated app id
-- <primary id>*10+1, seeds the repository, fills it, and publishes.
-- e(): whole strings (labels, headings, help texts); p(): replacements of quoted
-- message literals inside JavaScript, PL/SQL and SQL sources. A string that
-- changes in the app no longer matches and simply stays English.
set define off serveroutput on feedback off
declare
  type t_map is table of varchar2(32767) index by varchar2(32767);
  type t_list is table of varchar2(32767) index by pls_integer;
  m t_map; pa t_list; pb t_list;
  l_app number; l_ws number; l_s varchar2(32767); l_t varchar2(32767); l_n pls_integer := 0;
  procedure e(a varchar2, b varchar2) is begin m(a) := b; end;
  procedure p(a varchar2, b varchar2) is begin pa(pa.count + 1) := a; pb(pb.count + 1) := b; end;
begin
  e(q'~&APP_TITLE. - Animals~',
    q'~&APP_TITLE. - Állatok~');
  e(q'~&APP_TITLE. - Dispatch Admin~',
    q'~&APP_TITLE. - Diszpécser-admin~');
  e(q'~&APP_TITLE. - Helper Registration~',
    q'~&APP_TITLE. - Segítő regisztráció~');
  e(q'~&APP_TITLE. - MFA Challenge~',
    q'~&APP_TITLE. - MFA-ellenőrzés~');
  e(q'~&APP_TITLE. - My Transports~',
    q'~&APP_TITLE. - Szállításaim~');
  e(q'~&APP_TITLE. - Password~',
    q'~&APP_TITLE. - Jelszó~');
  e(q'~&APP_TITLE. - Recovery Code~',
    q'~&APP_TITLE. - Helyreállító kód~');
  e(q'~&APP_TITLE. - Sign In~',
    q'~&APP_TITLE. - Bejelentkezés~');
  e(q'~6-digit code~',
    q'~6 jegyű kód~');
  e(q'~6-digit code to confirm~',
    q'~6 jegyű kód a megerősítéshez~');
  e(q'~< My Profile~',
    q'~< Profilom~');
  e(q'~< Security Lab~',
    q'~< Biztonsági labor~');
  e(q'~<h4>This page runs the real pipeline, demo-sized. The Groq-powered model generates the SQL.</h4>~'
    || chr(10) || q'~<ol>~'
    || chr(10) || q'~  <li><strong>Intent guard</strong> - the question is screened for destructive verbs before the model is called; hostile input never reaches the generator.</li>~'
    || chr(10) || q'~  <li><strong>Retrieve the relevant schema</strong> - table and column metadata is embedded in the prompt.</li>~'
    || chr(10) || q'~  <li><strong>Generate SQL with few-shot examples</strong> - done by apex_ai.generate against the workspace GenAI service.</li>~'
    || chr(10) || q'~  <li><strong>Validate it</strong> - the page process enforces SELECT-only, rejects DML/DDL keywords, parses the statement, and caps the rows at execution. In production this runs as a read-only database user with a table whitelist.</li>~'
    || chr(10) || q'~  <li><strong>Execute and log</strong> - the validated SQL is executed by the process and rendered as a report; the question, SQL, user and timestamp are written to the audit log (Question History page).</li>~'
    || chr(10) || q'~</ol>~'
    || chr(10) || q'~<p>If the model is unreachable or unsafe output is detected, the process falls back to a keyword search so the page never breaks - the orange banner says which path ran.</p>~',
    q'~<h4>Ez az oldal a valódi folyamatot futtatja, bemutató méretben. Az SQL-t a Groq által futtatott modell generálja.</h4>~'
    || chr(10) || q'~<ol>~'
    || chr(10) || q'~  <li><strong>Szándékszűrés</strong> – a kérdést a modell hívása előtt romboló igékre szűrjük; a rosszindulatú bemenet sosem jut el a generátorig.</li>~'
    || chr(10) || q'~  <li><strong>A releváns séma kikeresése</strong> – a táblák és oszlopok metaadatai bekerülnek a promptba.</li>~'
    || chr(10) || q'~  <li><strong>SQL-generálás few-shot példákkal</strong> – az apex_ai.generate végzi a munkaterület GenAI-szolgáltatásán.</li>~'
    || chr(10) || q'~  <li><strong>Ellenőrzés</strong> – az oldalfolyamat csak SELECT-et enged, elutasítja a DML/DDL kulcsszavakat, értelmezi az utasítást, és futtatáskor korlátozza a sorok számát. Éles környezetben ez csak olvasási jogú adatbázis-felhasználóval, táblafehérlistával fut.</li>~'
    || chr(10) || q'~  <li><strong>Futtatás és naplózás</strong> – az ellenőrzött SQL-t a folyamat lefuttatja és riportként jeleníti meg; a kérdés, az SQL, a felhasználó és az időbélyeg a naplóba kerül (Kérdéselőzmények oldal).</li>~'
    || chr(10) || q'~</ol>~'
    || chr(10) || q'~<p>Ha a modell nem érhető el, vagy nem biztonságos kimenetet észlelünk, a folyamat kulcsszavas keresésre vált, így az oldal sosem omlik össze – a narancssárga sáv mutatja, melyik út futott.</p>~');
  e(q'~<ol style="line-height:1.7;margin:0;padding-left:20px;"><li><strong>Report</strong> - click anywhere on the map; the incident snaps to the nearest registered help point (22 geolocated stores).</li><li><strong>Network</strong> - helpers register the road segments they drive (below). An edge exists where at least one <em>verified</em> helper covers the segment; Toth Bea&rsquo;s unverified shortcut does not count.</li><li><strong>Shortest chain</strong> - all-pairs <strong>Floyd-Warshall</strong> (O(n^3), n = 22) in pure PL/SQL collections finds the best chain of helper segments from the incident to the destination - possibly in several legs even when a direct line exists.</li><li><strong>Dispatch</strong> - each leg is assigned its covering helper with the smallest trunk that fits the animal (amber legs do not fit).</li><li>The chain is stored as an <strong>SDO_GEOMETRY LineString</strong> per session and rendered by the map layer.</li></ol>~',
    q'~<ol style="line-height:1.7;margin:0;padding-left:20px;"><li><strong>Bejelentés</strong> – kattintson bárhová a térképen; az eset a legközelebbi regisztrált segítőponthoz kerül (22 geokódolt üzlet).</li><li><strong>Hálózat</strong> – a segítők regisztrálják az általuk bejárt útszakaszokat (lent). Él ott van, ahol legalább egy <em>ellenőrzött</em> segítő vállalja a szakaszt; Tóth Bea ellenőrizetlen rövidítése nem számít.</li><li><strong>Legrövidebb lánc</strong> – a minden pontpárra futó <strong>Floyd–Warshall</strong> (O(n^3), n = 22) tisztán PL/SQL-gyűjteményekben keresi meg a segítői szakaszok legjobb láncát az esettől a célig – akár több szakaszban is, ha van közvetlen vonal.</li><li><strong>Kiosztás</strong> – minden szakasz azt a vállaló segítőt kapja, akinek a legkisebb, de az állatnak elég csomagtartója van (a borostyánszínű szakaszokba nem fér bele).</li><li>A lánc munkamenetenként <strong>SDO_GEOMETRY LineString</strong>-ként tárolódik, és a térképréteg rajzolja ki.</li></ol>~');
  e(q'~<p>Central app-event stream written by <strong>lib_event_pkg</strong>. AUTH rows come from lib_authentication_pkg: every login attempt (success and each failure reason) lands here with a structured, catalogued error code from lib_errors_pkg - greppable, documented, one file.</p>~',
    q'~<p>A <strong>lib_event_pkg</strong> által írt központi alkalmazás-eseményfolyam. Az AUTH sorok a lib_authentication_pkg-ból jönnek: minden bejelentkezési kísérlet (a sikeresek és minden hibaok) ide kerül, a lib_errors_pkg strukturált, katalogizált hibakódjával – kereshető, dokumentált, egy fájlban.</p>~');
  e(q'~<p>Emails are composed from templates and queued by the LIB mail stack (lib_email_pkg.send_template_email over lib_mail_pkg / apex_mail). Without an SMTP server the queue keeps the messages - exactly what you see here.</p>~',
    q'~<p>Az e-maileket a LIB levelezőkészlet sablonokból állítja össze és állítja sorba (lib_email_pkg.send_template_email a lib_mail_pkg / apex_mail fölött). SMTP-szerver nélkül a sor megtartja az üzeneteket – pontosan ezt látja itt.</p>~');
  e(q'~<p>Every tool in the lab runs through the LIB package library - the same PL/SQL packages that power the homelab APEX service (Argon2id in the database JVM via password4j, loaded with loadjava). Pick a card to open a tool.</p>~',
    q'~<p>A labor minden eszköze a LIB csomagkönyvtáron fut – ugyanazokon a PL/SQL-csomagokon, amelyek a homelab APEX-szolgáltatást is működtetik (Argon2id az adatbázis JVM-jében a password4j-vel, loadjava-val betöltve). Válasszon egy kártyát egy eszköz megnyitásához.</p>~');
  e(q'~<p>RBAC and tenancy straight from the LIB library: roles and permissions (lib_rbac_pkg), tenants and tenant settings (lib_tenant_pkg / lib_settings_pkg). This page itself requires the <strong>admin.access</strong> permission - a viewer-role user never sees this menu.</p>~',
    q'~<p>RBAC és bérlőkezelés közvetlenül a LIB könyvtárból: szerepkörök és jogosultságok (lib_rbac_pkg), bérlők és bérlői beállítások (lib_tenant_pkg / lib_settings_pkg). Ehhez az oldalhoz az <strong>admin.access</strong> jogosultság kell – a megtekintő szerepkörű felhasználó ezt a menüt nem is látja.</p>~');
  e(q'~<p>When enabled, your sign-in is <strong>email -> 6-digit code only</strong> - no password page. The TOTP from your authenticator is the single factor, so it only makes sense together with MFA. Stored per user in <strong>ai_user_prefs</strong>, checked by the login flow via <strong>ai_login_util</strong>.</p>~',
    q'~<p>Bekapcsolva a bejelentkezés <strong>e-mail -> csak 6 jegyű kód</strong> – nincs jelszóoldal. A hitelesítő alkalmazás TOTP-kódja az egyetlen faktor, ezért csak MFA-val együtt van értelme. Felhasználónként az <strong>ai_user_prefs</strong> táblában tárolódik, a bejelentkezési folyamat az <strong>ai_login_util</strong>-lal ellenőrzi.</p>~');
  e(q'~<p>Your account, powered by the LIB library: profile data (lib_profile_pkg), password change (lib_password_pkg), TOTP MFA (lib_mfa_pkg), theme preference (lib_theme_pkg), session info from lib_session.</p>~',
    q'~<p>Az Ön fiókja a LIB könyvtárral: profiladatok (lib_profile_pkg), jelszócsere (lib_password_pkg), TOTP MFA (lib_mfa_pkg), témabeállítás (lib_theme_pkg), munkamenet-adatok a lib_session táblából.</p>~');
  e(q'~AI Error~',
    q'~AI-hiba~');
  e(q'~About~',
    q'~Névjegy~');
  e(q'~Access Control~',
    q'~Hozzáférés-kezelés~');
  e(q'~Account~',
    q'~Fiók~');
  e(q'~Action~',
    q'~Művelet~');
  e(q'~Active~',
    q'~Aktív~');
  e(q'~Address / location notes~',
    q'~Cím / helyszíni megjegyzés~');
  e(q'~All animal reports~',
    q'~Összes állatbejelentés~');
  e(q'~Animal registered.~',
    q'~Állat regisztrálva.~');
  e(q'~Animal reports (admin overview)~',
    q'~Állatbejelentések (admin áttekintés)~');
  e(q'~Animal size (trunk need)~',
    q'~Állat mérete (csomagtartó-igény)~');
  e(q'~Animals~',
    q'~Állatok~');
  e(q'~Answer~',
    q'~Válasz~');
  e(q'~Argon2id Hash~',
    q'~Argon2id-hash~');
  e(q'~Ask~',
    q'~Kérdezés~');
  e(q'~Ask a Question~',
    q'~Kérdezzen~');
  e(q'~Ask a question about the data...~',
    q'~Tegyen fel kérdést az adatokról...~');
  e(q'~Ask the Data~',
    q'~Kérdezze az adatokat~');
  e(q'~Asked~',
    q'~Kérdezve~');
  e(q'~Audit Explorer~',
    q'~Naplóböngésző~');
  e(q'~Authenticated~',
    q'~Hitelesítve~');
  e(q'~Authenticator, emailed, or recovery code~',
    q'~Hitelesítő, e-mailben kapott vagy helyreállító kód~');
  e(q'~Available for transports~',
    q'~Szállításra elérhető~');
  e(q'~Back~',
    q'~Vissza~');
  e(q'~Breach Check~',
    q'~Szivárgásellenőrzés~');
  e(q'~Breach Result~',
    q'~Szivárgásellenőrzés eredménye~');
  e(q'~Breach check (lib_hibp_pkg - Have I Been Pwned, k-anonymity)~',
    q'~Szivárgásellenőrzés (lib_hibp_pkg – Have I Been Pwned, k-anonimitás)~');
  e(q'~Browser~',
    q'~Böngésző~');
  e(q'~Budget~',
    q'~Költségkeret~');
  e(q'~Calendar~',
    q'~Naptár~');
  e(q'~Cancel registration~',
    q'~Regisztráció megszakítása~');
  e(q'~Category~',
    q'~Kategória~');
  e(q'~Challenge (algorithm, salt, signature)~',
    q'~Kihívás (algoritmus, só, aláírás)~');
  e(q'~Change Password~',
    q'~Jelszó módosítása~');
  e(q'~Change Status~',
    q'~Módosítás állapota~');
  e(q'~Change password~',
    q'~Jelszó módosítása~');
  e(q'~Change password (lib_password_pkg)~',
    q'~Jelszó módosítása (lib_password_pkg)~');
  e(q'~Check breach count~',
    q'~Szivárgások számának ellenőrzése~');
  e(q'~City~',
    q'~Város~');
  e(q'~Clear route~',
    q'~Útvonal törlése~');
  e(q'~Click the map to report an incident~',
    q'~Kattintson a térképre egy eset bejelentéséhez~');
  e(q'~Complete verification~',
    q'~Ellenőrzés befejezése~');
  e(q'~Complete your helper profile to verify your account. Until then the rest of the application stays locked - just like the dispatch office checking your papers before handing you the keys.~',
    q'~Töltse ki a segítői profilját a fiókja ellenőrzéséhez. Addig az alkalmazás többi része zárolva marad – ahogy a diszpécseriroda is ellenőrzi a papírjait, mielőtt átadja a kulcsokat.~');
  e(q'~Completed~',
    q'~Befejezve~');
  e(q'~Completed Tasks~',
    q'~Befejezett feladatok~');
  e(q'~Condition description~',
    q'~Állapot leírása~');
  e(q'~Confirm new password~',
    q'~Új jelszó megerősítése~');
  e(q'~Continue~',
    q'~Tovább~');
  e(q'~Country~',
    q'~Ország~');
  e(q'~Create challenge~',
    q'~Kihívás létrehozása~');
  e(q'~Create transport tasks (one per leg)~',
    q'~Szállítási feladatok létrehozása (szakaszonként egy)~');
  e(q'~Current password~',
    q'~Jelenlegi jelszó~');
  e(q'~Customer 360~',
    q'~Vásárló 360~');
  e(q'~Customer ID~',
    q'~Vásárlóazonosító~');
  e(q'~Customer Orders~',
    q'~A vásárló rendelései~');
  e(q'~Customers~',
    q'~Vásárlók~');
  e(q'~Date~',
    q'~Dátum~');
  e(q'~Decrypt~',
    q'~Visszafejtés~');
  e(q'~Decrypted~',
    q'~Visszafejtve~');
  e(q'~Department~',
    q'~Részleg~');
  e(q'~Description~',
    q'~Leírás~');
  e(q'~Destination help point~',
    q'~Cél-segítőpont~');
  e(q'~Destination help point (where it goes)~',
    q'~Cél-segítőpont (ahová kerül)~');
  e(q'~Details~',
    q'~Részletek~');
  e(q'~Dispatch Admin~',
    q'~Diszpécser-admin~');
  e(q'~Dispatch controls~',
    q'~Diszpécservezérlés~');
  e(q'~Dispatch plan~',
    q'~Diszpécserterv~');
  e(q'~Display email~',
    q'~Megjelenített e-mail~');
  e(q'~Domain~',
    q'~Tartomány~');
  e(q'~Verification~',
    q'~Ellenőrzés~');
  e(q'~Email~',
    q'~E-mail~');
  e(q'~Email Log~',
    q'~E-mail-napló~');
  e(q'~Email Status~',
    q'~E-mail állapota~');
  e(q'~Email me a code~',
    q'~Kód küldése e-mailben~');
  e(q'~Email this report~',
    q'~Riport küldése e-mailben~');
  e(q'~Employee~',
    q'~Alkalmazott~');
  e(q'~Enable MFA~',
    q'~MFA bekapcsolása~');
  e(q'~Encrypt~',
    q'~Titkosítás~');
  e(q'~Encrypt / Decrypt (lib_crypto_pkg.encrypt + decrypt)~',
    q'~Titkosítás / visszafejtés (lib_crypto_pkg.encrypt + decrypt)~');
  e(q'~Encrypt and Decrypt~',
    q'~Titkosítás és visszafejtés~');
  e(q'~Encrypted (base64)~',
    q'~Titkosítva (base64)~');
  e(q'~Encryption~',
    q'~Titkosítás~');
  e(q'~Error~',
    q'~Hiba~');
  e(q'~Event Log~',
    q'~Eseménynapló~');
  e(q'~Explore Orders~',
    q'~Rendelések böngészése~');
  e(q'~Filters~',
    q'~Szűrők~');
  e(q'~First name~',
    q'~Keresztnév~');
  e(q'~Floyd-Warshall route planner over the rescue network~',
    q'~Floyd–Warshall-útvonaltervező a mentőhálózaton~');
  e(q'~Full name~',
    q'~Teljes név~');
  e(q'~Generate~',
    q'~Generálás~');
  e(q'~Generate secret~',
    q'~Titok generálása~');
  e(q'~Generate strong password~',
    q'~Erős jelszó generálása~');
  e(q'~Generated Password~',
    q'~Generált jelszó~');
  e(q'~Generated Query Result~',
    q'~A generált lekérdezés eredménye~');
  e(q'~Generated SQL~',
    q'~Generált SQL~');
  e(q'~Grant~',
    q'~Kiosztás~');
  e(q'~Grant Role~',
    q'~Szerepkör kiosztása~');
  e(q'~Grant Status~',
    q'~Kiosztás állapota~');
  e(q'~Grant a role (lib_rbac_pkg.assign_role)~',
    q'~Szerepkör kiosztása (lib_rbac_pkg.assign_role)~');
  e(q'~Hash to check against~',
    q'~Ellenőrzendő hash~');
  e(q'~Help points~',
    q'~Segítőpontok~');
  e(q'~Helper~',
    q'~Segítő~');
  e(q'~Helper Onboarding~',
    q'~Segítők felvétele~');
  e(q'~Helper Registration~',
    q'~Segítő regisztráció~');
  e(q'~Helper accounts waiting for approval~',
    q'~Jóváhagyásra váró segítői fiókok~');
  e(q'~Helper approvals~',
    q'~Segítők jóváhagyása~');
  e(q'~Helper network~',
    q'~Segítőhálózat~');
  e(q'~Helper profile~',
    q'~Segítői profil~');
  e(q'~Helper registration~',
    q'~Segítő regisztráció~');
  e(q'~Home~',
    q'~Kezdőlap~');
  e(q'~How a Production Text-to-SQL Pipeline Works~',
    q'~Hogyan működik egy éles szöveg–SQL folyamat~');
  e(q'~How the planner works~',
    q'~Hogyan működik a tervező~');
  e(q'~ID~',
    q'~Azonosító~');
  e(q'~Insufficient privileges, user is not an Administrator~',
    q'~Nincs elég jogosultság, a felhasználó nem adminisztrátor~');
  e(q'~Job~',
    q'~Munkakör~');
  e(q'~Key~',
    q'~Kulcs~');
  e(q'~Key Metrics~',
    q'~Fő mutatók~');
  e(q'~LIB Events~',
    q'~LIB-események~');
  e(q'~LIB Session Events~',
    q'~LIB-munkamenet-események~');
  e(q'~LIB email log~',
    q'~LIB e-mail-napló~');
  e(q'~Last name~',
    q'~Vezetéknév~');
  e(q'~Lead~',
    q'~Vezető~');
  e(q'~Length~',
    q'~Hossz~');
  e(q'~Locale~',
    q'~Területi beállítás~');
  e(q'~Login~',
    q'~Bejelentkezés~');
  e(q'~Login MFA~',
    q'~Bejelentkezés – MFA~');
  e(q'~Login Page~',
    q'~Bejelentkezési oldal~');
  e(q'~Login Password~',
    q'~Bejelentkezés – jelszó~');
  e(q'~MFA (lib_mfa_pkg - TOTP)~',
    q'~MFA (lib_mfa_pkg – TOTP)~');
  e(q'~MFA QR Code~',
    q'~MFA QR-kód~');
  e(q'~MFA Status~',
    q'~MFA állapota~');
  e(q'~Manual Setup Key~',
    q'~Kézi beállítási kulcs~');
  e(q'~Middle name~',
    q'~Középső név~');
  e(q'~Monthly Revenue~',
    q'~Havi bevétel~');
  e(q'~Multi-Factor Auth~',
    q'~Többfaktoros hitelesítés~');
  e(q'~Multi-Factor Authentication~',
    q'~Többfaktoros hitelesítés~');
  e(q'~Multi-factor auth~',
    q'~Többfaktoros hitelesítés~');
  e(q'~My LIB Session~',
    q'~LIB-munkamenetem~');
  e(q'~My Profile~',
    q'~Profilom~');
  e(q'~My Transports~',
    q'~Szállításaim~');
  e(q'~My transport tasks~',
    q'~Szállítási feladataim~');
  e(q'~My transport tasks (auto-refreshes every 15 seconds)~',
    q'~Szállítási feladataim (15 másodpercenként frissül)~');
  e(q'~Name~',
    q'~Név~');
  e(q'~New password~',
    q'~Új jelszó~');
  e(q'~No~',
    q'~Nem~');
  e(q'~No customers found.~',
    q'~Nincs találat a vásárlók között.~');
  e(q'~No emails queued yet - use "Email this report" on the Home page.~',
    q'~Még nincs sorban álló e-mail – használja a Kezdőlap „Riport küldése e-mailben” gombját.~');
  e(q'~No events yet - ask a question or use the Security Lab.~',
    q'~Még nincs esemény – tegyen fel kérdést, vagy használja a Biztonsági labort.~');
  e(q'~No orders found for this customer.~',
    q'~Ennek a vásárlónak nincs rendelése.~');
  e(q'~No questions asked yet.~',
    q'~Még nem érkezett kérdés.~');
  e(q'~One-time recovery codes~',
    q'~Egyszer használatos helyreállító kódok~');
  e(q'~Open Tasks~',
    q'~Nyitott feladatok~');
  e(q'~Open vs Completed Tasks per Project~',
    q'~Nyitott és befejezett feladatok projektenként~');
  e(q'~Order~',
    q'~Rendelés~');
  e(q'~Order Results~',
    q'~Rendelési eredmények~');
  e(q'~Orders~',
    q'~Rendelések~');
  e(q'~Orders Calendar~',
    q'~Rendelési naptár~');
  e(q'~Orders by Store~',
    q'~Rendelések üzletenként~');
  e(q'~Outbound Mail~',
    q'~Kimenő levelek~');
  e(q'~Page~',
    q'~Oldal~');
  e(q'~Password~',
    q'~Jelszó~');
  e(q'~Password Generator~',
    q'~Jelszógenerátor~');
  e(q'~Password Generator (lib_password_generator_pkg)~',
    q'~Jelszógenerátor (lib_password_generator_pkg)~');
  e(q'~Password Hasher~',
    q'~Jelszóhashelő~');
  e(q'~Password Hasher (lib_crypto_pkg.hash)~',
    q'~Jelszóhashelő (lib_crypto_pkg.hash)~');
  e(q'~Password Tools~',
    q'~Jelszóeszközök~');
  e(q'~Password to check (only the first 5 chars of its SHA-1 leave the database)~',
    q'~Ellenőrizendő jelszó (csak az SHA-1-ének első 5 karaktere hagyja el az adatbázist)~');
  e(q'~Password to hash~',
    q'~Hashelendő jelszó~');
  e(q'~Passwordless Sign-in~',
    q'~Jelszó nélküli bejelentkezés~');
  e(q'~Passwordless Status~',
    q'~Jelszó nélküli bejelentkezés állapota~');
  e(q'~Passwordless sign-in (per-user setting)~',
    q'~Jelszó nélküli bejelentkezés (felhasználónkénti beállítás)~');
  e(q'~Payload~',
    q'~Adattartalom~');
  e(q'~Permissions~',
    q'~Jogosultságok~');
  e(q'~Phone~',
    q'~Telefon~');
  e(q'~Photos (multiple allowed)~',
    q'~Fényképek (több is lehet)~');
  e(q'~Pickup help point (where it is)~',
    q'~Felvételi segítőpont (ahol most van)~');
  e(q'~Plan route~',
    q'~Útvonal tervezése~');
  e(q'~Plan the transport~',
    q'~A szállítás megtervezése~');
  e(q'~Planned route~',
    q'~Tervezett útvonal~');
  e(q'~Profile~',
    q'~Profil~');
  e(q'~Profile (lib_profile_pkg)~',
    q'~Profil (lib_profile_pkg)~');
  e(q'~Profile Data~',
    q'~Profiladatok~');
  e(q'~Profile data~',
    q'~Profiladatok~');
  e(q'~Profile photo~',
    q'~Profilfénykép~');
  e(q'~Project~',
    q'~Projekt~');
  e(q'~Projects~',
    q'~Projektek~');
  e(q'~Proof of Work~',
    q'~Munkabizonyíték (PoW)~');
  e(q'~Proof-of-work CAPTCHA demo (lib_altcha_pkg)~',
    q'~Munkabizonyítékos CAPTCHA-bemutató (lib_altcha_pkg)~');
  e(q'~Question~',
    q'~Kérdés~');
  e(q'~Question History~',
    q'~Kérdéselőzmények~');
  e(q'~Question Log~',
    q'~Kérdésnapló~');
  e(q'~Queued~',
    q'~Sorba állítva~');
  e(q'~Re-enroll / rotate key~',
    q'~Újraregisztrálás / kulcscsere~');
  e(q'~Recipient~',
    q'~Címzett~');
  e(q'~Recipient email~',
    q'~Címzett e-mail-címe~');
  e(q'~Recovery Codes~',
    q'~Helyreállító kódok~');
  e(q'~Recovery Login~',
    q'~Bejelentkezés helyreállító kóddal~');
  e(q'~Recovery code~',
    q'~Helyreállító kód~');
  e(q'~Register an animal~',
    q'~Állat regisztrálása~');
  e(q'~Register an animal that needs transport. The route planner can then pick it and plan from where it is to where it must go.~',
    q'~Regisztráljon egy szállításra szoruló állatot. Az útvonaltervező ezután kiválaszthatja, és megtervezheti az utat a jelenlegi helyétől a céljáig.~');
  e(q'~Register animal~',
    q'~Állat regisztrálása~');
  e(q'~Registered animal (optional)~',
    q'~Regisztrált állat (nem kötelező)~');
  e(q'~Registered animals~',
    q'~Regisztrált állatok~');
  e(q'~Registered helper segments (verified helpers form the graph)~',
    q'~Regisztrált segítői szakaszok (az ellenőrzött segítők alkotják a gráfot)~');
  e(q'~Registered helpers~',
    q'~Regisztrált segítők~');
  e(q'~Registered helpers (identity-verified, vehicle + trunk)~',
    q'~Regisztrált segítők (ellenőrzött személyazonosság, jármű + csomagtartó)~');
  e(q'~Reported incident~',
    q'~Bejelentett eset~');
  e(q'~Reporter name~',
    q'~Bejelentő neve~');
  e(q'~Reporter phone~',
    q'~Bejelentő telefonszáma~');
  e(q'~Rescue Route Planner~',
    q'~Mentési útvonaltervező~');
  e(q'~Rescue network map~',
    q'~A mentőhálózat térképe~');
  e(q'~Result~',
    q'~Eredmény~');
  e(q'~Revenue~',
    q'~Bevétel~');
  e(q'~Road segments I cover~',
    q'~Az általam vállalt útszakaszok~');
  e(q'~Role~',
    q'~Szerepkör~');
  e(q'~Roles~',
    q'~Szerepkörök~');
  e(q'~Roles and Permissions~',
    q'~Szerepkörök és jogosultságok~');
  e(q'~Route Planner~',
    q'~Útvonaltervező~');
  e(q'~Route alternatives~',
    q'~Útvonal-alternatívák~');
  e(q'~Rows~',
    q'~Sorok~');
  e(q'~Salary~',
    q'~Fizetés~');
  e(q'~Sales Dashboard~',
    q'~Értékesítési irányítópult~');
  e(q'~Sample questions~',
    q'~Mintakérdések~');
  e(q'~Save Status~',
    q'~Mentés állapota~');
  e(q'~Save preference~',
    q'~Beállítás mentése~');
  e(q'~Save profile~',
    q'~Profil mentése~');
  e(q'~Save setting~',
    q'~Beállítás mentése~');
  e(q'~Save sign-in preference~',
    q'~Bejelentkezési beállítás mentése~');
  e(q'~Search~',
    q'~Keresés~');
  e(q'~Secret text~',
    q'~Titkos szöveg~');
  e(q'~Sections~',
    q'~Szakaszok~');
  e(q'~Security Lab~',
    q'~Biztonsági labor~');
  e(q'~Session~',
    q'~Munkamenet~');
  e(q'~Session (lib_session_pkg + lib_session)~',
    q'~Munkamenet (lib_session_pkg + lib_session)~');
  e(q'~Set a tenant setting (lib_settings_pkg)~',
    q'~Bérlői beállítás megadása (lib_settings_pkg)~');
  e(q'~Setting Status~',
    q'~Beállítás állapota~');
  e(q'~Setting key~',
    q'~Beállításkulcs~');
  e(q'~Severity~',
    q'~Súlyosság~');
  e(q'~Sign In~',
    q'~Bejelentkezés~');
  e(q'~Sign In with Recovery Code~',
    q'~Bejelentkezés helyreállító kóddal~');
  e(q'~Sign Out~',
    q'~Kijelentkezés~');
  e(q'~Sign in with email + authenticator code only (no password)~',
    q'~Bejelentkezés csak e-mail-címmel és hitelesítő kóddal (jelszó nélkül)~');
  e(q'~Sign-in code~',
    q'~Bejelentkezési kód~');
  e(q'~Signing in as~',
    q'~Bejelentkezés mint~');
  e(q'~Size (trunk need)~',
    q'~Méret (csomagtartó-igény)~');
  e(q'~Smart Filters~',
    q'~Intelligens szűrők~');
  e(q'~Solve PoW + verify~',
    q'~PoW megoldása + ellenőrzés~');
  e(q'~Source~',
    q'~Forrás~');
  e(q'~Species~',
    q'~Faj~');
  e(q'~Static Example Query Result~',
    q'~Statikus példalekérdezés eredménye~');
  e(q'~Status~',
    q'~Állapot~');
  e(q'~Status and capacity~',
    q'~Állapot és kapacitás~');
  e(q'~Store~',
    q'~Üzlet~');
  e(q'~Stores~',
    q'~Üzletek~');
  e(q'~Subject~',
    q'~Tárgy~');
  e(q'~Tenant~',
    q'~Bérlő~');
  e(q'~Tenant Setting~',
    q'~Bérlői beállítás~');
  e(q'~Tenant Settings~',
    q'~Bérlői beállítások~');
  e(q'~Tenant subtitle~',
    q'~Bérlői alcím~');
  e(q'~Tenants~',
    q'~Bérlők~');
  e(q'~The admin.access LIB permission is required~',
    q'~Az admin.access LIB-jogosultság szükséges~');
  e(q'~Theme Preference~',
    q'~Témabeállítás~');
  e(q'~Theme preference~',
    q'~Témabeállítás~');
  e(q'~Theme preference (lib_theme_pkg)~',
    q'~Témabeállítás (lib_theme_pkg)~');
  e(q'~Theme style (from the app Universal Theme)~',
    q'~Témastílus (az alkalmazás Universal Theme-jéből)~');
  e(q'~Tools~',
    q'~Eszközök~');
  e(q'~Top 5 Products by Revenue~',
    q'~Az 5 legnagyobb bevételű termék~');
  e(q'~Total~',
    q'~Összesen~');
  e(q'~Total Spent~',
    q'~Összes költés~');
  e(q'~Transport tasks~',
    q'~Szállítási feladatok~');
  e(q'~Transport tasks of the selected animal (PDF via report Download)~',
    q'~A kiválasztott állat szállítási feladatai (PDF a riport Letöltés funkciójával)~');
  e(q'~Trunk (cm)~',
    q'~Csomagtartó (cm)~');
  e(q'~Try one of these~',
    q'~Próbálja ki valamelyiket~');
  e(q'~Updated~',
    q'~Frissítve~');
  e(q'~Use a recovery code~',
    q'~Helyreállító kód használata~');
  e(q'~User~',
    q'~Felhasználó~');
  e(q'~Users and Roles~',
    q'~Felhasználók és szerepkörök~');
  e(q'~Value~',
    q'~Érték~');
  e(q'~Vehicle~',
    q'~Jármű~');
  e(q'~Vehicle upgrade requests~',
    q'~Nagyobb jármű iránti kérések~');
  e(q'~Vehicles I own (biggest becomes the primary)~',
    q'~Saját járműveim (a legnagyobb lesz az elsődleges)~');
  e(q'~Verification Result~',
    q'~Az ellenőrzés eredménye~');
  e(q'~Verified~',
    q'~Ellenőrizve~');
  e(q'~Verifier~',
    q'~Ellenőrző~');
  e(q'~Verifier (lib_crypto_pkg.verify)~',
    q'~Ellenőrző (lib_crypto_pkg.verify)~');
  e(q'~Verify~',
    q'~Ellenőrzés~');
  e(q'~Verify & Sign In~',
    q'~Ellenőrzés és bejelentkezés~');
  e(q'~When~',
    q'~Időpont~');
  e(q'~Yes~',
    q'~Igen~');
  p(q'~"Failed: "~',
    q'~"Hiba: "~');
  p(q'~"Plan failed: "~',
    q'~"A tervezés nem sikerült: "~');
  p(q'~"Theme save failed: "~',
    q'~"A téma mentése nem sikerült: "~');
  p(q'~"Generate a new secret to rotate the key - recovery codes are re-minted."~',
    q'~"Kulcscseréhez generáljon új titkot – a helyreállító kódok is újak lesznek."~');
  p(q'~"Challenge created."~',
    q'~"A kihívás elkészült."~');
  p(q'~"PoW solved and verified."~',
    q'~"A PoW megoldva és ellenőrizve."~');
  p(q'~"Breach check done."~',
    q'~"A szivárgásellenőrzés kész."~');
  p(q'~"Password changed via lib_password_pkg."~',
    q'~"Jelszó módosítva (lib_password_pkg)."~');
  p(q'~"Planned route cleared."~',
    q'~"A tervezett útvonal törölve."~');
  p(q'~"Decrypted."~',
    q'~"Visszafejtve."~');
  p(q'~"Report queued via lib_email_pkg."~',
    q'~"A riport sorba állítva (lib_email_pkg)."~');
  p(q'~"Encrypted."~',
    q'~"Titkosítva."~');
  p(q'~"Password generated."~',
    q'~"Jelszó generálva."~');
  p(q'~"Role granted via lib_rbac_pkg."~',
    q'~"Szerepkör kiosztva (lib_rbac_pkg)."~');
  p(q'~"Hashed with lib_crypto_pkg."~',
    q'~"Hash elkészült (lib_crypto_pkg)."~');
  p(q'~"MFA enabled via lib_mfa_pkg."~',
    q'~"MFA bekapcsolva (lib_mfa_pkg)."~');
  p(q'~"TOTP secret generated."~',
    q'~"TOTP-titok generálva."~');
  p(q'~"Route planned - "~',
    q'~"Útvonal megtervezve – "~');
  p(q'~" alternative(s)."~',
    q'~" alternatíva."~');
  p(q'~"Profile saved via lib_profile_pkg."~',
    q'~"Profil mentve (lib_profile_pkg)."~');
  p(q'~"Sign-in preference saved."~',
    q'~"Bejelentkezési beállítás mentve."~');
  p(q'~"Setting saved via lib_settings_pkg."~',
    q'~"Beállítás mentve (lib_settings_pkg)."~');
  p(q'~"Code sent to "~',
    q'~"Kód elküldve ide: "~');
  p(q'~"your email"~',
    q'~"az e-mail-címére"~');
  p(q'~" (check Outbound Mail)."~',
    q'~" (lásd: Kimenő levelek)."~');
  p(q'~"Transport tasks created: "~',
    q'~"Szállítási feladatok létrehozva: "~');
  p(q'~" legs, "~',
    q'~" szakasz, "~');
  p(q'~" helpers notified (run #"~',
    q'~" segítő értesítve (futás #"~');
  p(q'~"Verification complete."~',
    q'~"Az ellenőrzés kész."~');
  p(q'~": pickup at "~',
    q'~": felvétel: "~');
  p(q'~" - deliver to "~',
    q'~" – cél: "~');
  p(q'~". Press Plan route."~',
    q'~". Nyomja meg az Útvonal tervezése gombot."~');
  p(q'~"Generated and copied to the clipboard: "~',
    q'~"Generálva és a vágólapra másolva: "~');
  p(q'~" - now press Change password to apply it."~',
    q'~" – a Jelszó módosítása gombbal alkalmazhatja."~');
  p(q'~"Generated password: "~',
    q'~"Generált jelszó: "~');
  p(q'~"Question processed."~',
    q'~"A kérdés feldolgozva."~');
  p(q'~'<br><strong>Cage capacity (70% packing):</strong> '~',
    q'~'<br><strong>Ketrec-kapacitás (70%-os kihasználtsággal):</strong> '~');
  p(q'~'up to '~',
    q'~'legfeljebb '~');
  p(q'~'-cages for a '~',
    q'~' ketrec, állat: '~');
  p(q'~<strong>Profile complete.</strong> Your account waits for the dispatch admin''s approval - you can edit your data here in the meantime.~',
    q'~<strong>A profil kész.</strong> A fiókja a diszpécser-adminisztrátor jóváhagyására vár – addig is itt szerkesztheti az adatait.~');
  p(q'~'<strong>Primary vehicle:</strong> '~',
    q'~'<strong>Elsődleges jármű:</strong> '~');
  p(q'~' cm trunk)'~',
    q'~' cm-es csomagtartó)'~');
  p(q'~'<br><strong>Availability:</strong> '~',
    q'~'<br><strong>Elérhetőség:</strong> '~');
  p(q'~then 'available'~',
    q'~then 'elérhető'~');
  p(q'~'NOT available - you are out of the planner network'~',
    q'~'NEM elérhető – kimarad a tervező hálózatából'~');
  p(q'~'<br><strong>Account:</strong> verified and approved'~',
    q'~'<br><strong>Fiók:</strong> ellenőrizve és jóváhagyva'~');
  p(q'~<strong>Store these one-time recovery codes safely.</strong> Each works once if your authenticator is unavailable. ~',
    q'~<strong>Tárolja biztonságosan ezeket az egyszer használatos helyreállító kódokat.</strong> Mindegyik egyszer használható, ha a hitelesítő alkalmazás nem érhető el. ~');
  p(q'~Recovery codes copied.~',
    q'~Helyreállító kódok másolva.~');
  p(q'~>Copy all codes</button>~',
    q'~>Összes kód másolása</button>~');
  p(q'~'Active recovery codes: <strong>'~',
    q'~'Aktív helyreállító kódok: <strong>'~');
  p(q'~'</strong>. New codes are shown once after each (re-)enrollment.</div>'~',
    q'~'</strong>. Az új kódok minden (újra)regisztráció után egyszer jelennek meg.</div>'~');
  p(q'~'Dispatch admin pages are restricted to users with the <strong>admin</strong> role.</div>'~',
    q'~'A diszpécser-adminisztrációs oldalakat csak <strong>admin</strong> szerepkörű felhasználók érhetik el.</div>'~');
  p(q'~' &middot; registered '~',
    q'~' &middot; regisztrálva: '~');
  p(q'~' &middot; photo on file'~',
    q'~' &middot; fénykép feltöltve'~');
  p(q'~">Approve</button>~',
    q'~">Jóváhagyás</button>~');
  p(q'~">Reject</button>~',
    q'~">Elutasítás</button>~');
  p(q'~'No helper is waiting for approval.</div>'~',
    q'~'Nincs jóváhagyásra váró segítő.</div>'~');
  p(q'~' km &middot; run #'~',
    q'~' km &middot; futás #'~');
  p(q'~' &middot; segment '~',
    q'~' &middot; szakasz '~');
  p(q'~;">Note: '~',
    q'~;">Megjegyzés: '~');
  p(q'~">Accept</button>~',
    q'~">Elfogadás</button>~');
  p(q'~">Decline</button>~',
    q'~">Elutasítás</button>~');
  p(q'~">Depart</button>~',
    q'~">Indulás</button>~');
  p(q'~">Cancel</button>~',
    q'~">Mégse</button>~');
  p(q'~">Picked up</button>~',
    q'~">Felvéve</button>~');
  p(q'~">Delivered</button>~',
    q'~">Leszállítva</button>~');
  p(q'~">Note</button>~',
    q'~">Megjegyzés</button>~');
  p(q'~'No transport tasks assigned to you yet. Tasks appear here when a planner assigns a leg of a route to your helper account - register under <em>Helper Registration</em> first.</div>'~',
    q'~'Még nincs Önhöz rendelt szállítási feladat. A feladatok akkor jelennek meg itt, amikor egy tervező egy útvonalszakaszt a segítői fiókjához rendel – ehhez előbb regisztráljon a <em>Segítő regisztráció</em> oldalon.</div>'~');
  p(q'~'You are not registered as a helper yet - open <em>Helper Registration</em> to join the transport network.</div>'~',
    q'~'Még nincs segítőként regisztrálva – a szállítási hálózathoz a <em>Segítő regisztráció</em> oldalon csatlakozhat.</div>'~');
  p(q'~'<strong>Vehicle upgrade requested.</strong> The leg <em>'~',
    q'~'<strong>Nagyobb jármű szükséges.</strong> A(z) <em>'~');
  p(q'~'</em> needs a trunk of at least '~',
    q'~'</em> szakaszhoz legalább '~');
  p(q'~'&nbsp;cm (your current car has '~',
    q'~'&nbsp;cm-es csomagtartó kell (a jelenlegi autójáé '~');
  p(q'~'&nbsp;cm). Pick a bigger vehicle above and save - the request closes itself once the car fits.</div>'~',
    q'~'&nbsp;cm). Válasszon fent nagyobb járművet és mentse – a kérés magától lezárul, amint az autó megfelel.</div>'~');
  p(q'~'Sales analytics on the CENTRAL sample datasets'~',
    q'~'Értékesítési elemzés a CENTRAL mintaadatain'~');
  p(q'~'No plan yet. Click the map to report an incident, pick a destination help point and an animal size, then press <strong>Plan route</strong>.</div>'~',
    q'~'Még nincs terv. Kattintson a térképre egy eset bejelentéséhez, válasszon cél-segítőpontot és állatméretet, majd nyomja meg az <strong>Útvonal tervezése</strong> gombot.</div>'~');
  p(q'~' min</td>'~',
    q'~' perc</td>'~');
  p(q'~' - fits '~',
    q'~' – elfér '~');
  p(q'~' cage(s)'~',
    q'~' ketrec'~');
  p(q'~' - does not fit, upgrade requested (helper notified)'~',
    q'~' – nem fér el, nagyobb jármű kérve (segítő értesítve)'~');
  p(q'~' legs'~',
    q'~' szakasz'~');
  p(q'~' &middot; ETA '~',
    q'~' &middot; becsült idő '~');
  p(q'~' &middot; direct line '~',
    q'~' &middot; légvonalban '~');
  p(q'~' &middot; network of '~',
    q'~' &middot; hálózat: '~');
  p(q'~' help points'~',
    q'~' segítőpont'~');
  p(q'~'<br><strong>Chain:</strong> '~',
    q'~'<br><strong>Lánc:</strong> '~');
  p(q'~">Leg</th>~',
    q'~">Szakasz</th>~');
  p(q'~">ETA</th>~',
    q'~">Becsült idő</th>~');
  p(q'~">Assigned helper (cage capacity)</th>~',
    q'~">Kijelölt segítő (ketrec-kapacitás)</th>~');
  p(q'~MATCH - the password verifies against this Argon2id hash.~',
    q'~EGYEZÉS – a jelszó megfelel ennek az Argon2id-hashnek.~');
  p(q'~select 'Total Revenue' label~',
    q'~select 'Teljes bevétel' label~');
  p(q'~select 'Orders',~',
    q'~select 'Rendelések',~');
  p(q'~select 'Customers',~',
    q'~select 'Vásárlók',~');
  p(q'~select 'Stores',~',
    q'~select 'Üzletek',~');
  p(q'~'Small (50 cm trunk)'~',
    q'~'Kicsi (50 cm-es csomagtartó)'~');
  p(q'~'Medium (100 cm trunk)'~',
    q'~'Közepes (100 cm-es csomagtartó)'~');
  p(q'~'Large (160 cm trunk)'~',
    q'~'Nagy (160 cm-es csomagtartó)'~');
  p(q'~then 'yes' else 'NO - not usable' end~',
    q'~then 'igen' else 'NEM – nem használható' end~');
  p(q'~then 'yes' else 'no' end~',
    q'~then 'igen' else 'nem' end~');
  p(q'~'Order ' || order_id~',
    q'~'Rendelés ' || order_id~');
  p(q'~;">revenue of stores?</span>~',
    q'~;">üzletek bevétele?</span>~');
  p(q'~;">top 5 products by revenue</span>~',
    q'~;">az 5 legnagyobb bevételű termék</span>~');
  p(q'~;">orders per month in 2024</span>~',
    q'~;">rendelések havonta 2024-ben</span>~');
  p(q'~;">top 5 customers by total spend</span>~',
    q'~;">az 5 legtöbbet költő vásárló</span>~');
  p(q'~;">average order value by store</span>~',
    q'~;">átlagos rendelési érték üzletenként</span>~');

  select application_id, workspace_id into l_app, l_ws
    from apex_applications where alias = 'AI-DB-INSIGHTS';
  apex_util.set_security_group_id(l_ws);
  begin
    apex_lang.create_language_mapping(p_application_id => l_app, p_language => 'hu',
                                      p_translation_application_id => l_app * 10 + 1);
  exception when others then null;  -- mapping exists from an earlier install
  end;
  apex_lang.seed_translations(p_application_id => l_app, p_language => 'hu');
  for r in (select id, dbms_lob.substr(from_string, 32767, 1) s
              from apex_application_trans_repos
             where application_id = l_app and language_code = 'hu') loop
    l_s := r.s;
    if l_s is null then continue; end if;
    if m.exists(l_s) then
      l_t := m(l_s);
    else
      l_t := l_s;
      for i in 1 .. pa.count loop l_t := replace(l_t, pa(i), pb(i)); end loop;
    end if;
    if l_t <> l_s then
      apex_lang.update_translated_string(p_id => r.id, p_language => 'hu', p_string => l_t);
      l_n := l_n + 1;
    end if;
  end loop;
  apex_lang.publish_application(p_application_id => l_app, p_language => 'hu');
  commit;
  dbms_output.put_line('hu: ' || l_n || ' strings translated, app ' || (l_app * 10 + 1) || ' published');
end;
/
