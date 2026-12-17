# Site-ul Portal Dosare (web, cu cont Google)

Aceeași aplicație Flutter, compilată pentru browser. Fără cont Google nu se
vede nimic.

## Cum e făcut

- **Login**: Firebase Authentication, doar Google. Pagina de login e în
  `web/index.html` + `web/portal_cont.js`; aplicația pornește abia după login.
- **Datele contului**: Firestore, `users/{uid}/prefs/{cheie}`, câte un
  document pentru fiecare setare din aplicație (aceleași chei ca
  `shared_preferences`, valoarea în `v`, ca text JSON). La login se aduc în
  browser, apoi orice modificare urcă pe cont la câteva secunde. La „Ieși din
  cont” se salvează, iar datele se șterg din browser. Regulile din
  `firestore.rules` lasă pe fiecare cont să-și vadă doar datele lui.
  Aplicația de telefon va folosi același format, când va avea login.
- **Serverul intermediar** (`server.dart`): browserul nu poate interoga
  direct portalurile. Site-ul cheamă `/api/x/<portal>/...` (vezi
  `lib/services/retea.dart`), iar serverul verifică tokenul Firebase la
  fiecare cerere și o duce mai departe doar la portalquery.just.ro,
  portal-be.csm1909.ro, legislatie.just.ro și api.scj.ro. Opțional,
  `PORTAL_EMAILURI` limitează accesul la anumite conturi.
- **Găzduire**: serverul OVH, cu Caddy (HTTPS automat) care servește site-ul
  din `/var/www/portal-dosare` și trimite `/api/*` la serverul intermediar
  (port 8788, doar local). EtoroBot (8765) și LexSnap (8787) nu sunt atinse.
  Fișierele Firebase JS stau tot pe server, nu pe un CDN.

Ce nu există pe site: LexSnap (OCR doar pe telefon), widgeturi, notificări
în fundal, orele de liniște, backup în fișier, calendarul telefonului.

## Firebase (o singură dată)

1. https://console.firebase.google.com → Create a project.
2. Build → Authentication → Get started → Google → Enable → Save.
3. Authentication → Settings → Authorized domains → Add domain: numele
   serverului (ex. `vps-xxxx.vps.ovh.net`, sau domeniul .ro mai târziu).
4. Build → Firestore Database → Create database → eur3 (Europe) →
   production mode. Apoi tab-ul Rules: lipește `firestore.rules` → Publish.
5. Project settings → Your apps → Web (</>) → Register; valorile din
   `firebaseConfig` merg în `web/firebase_config.js` (nu sunt secrete).

## Build

Automat, la fiecare modificare pe `main`: `.github/workflows/build-web.yml`
publică la Releases `web-<număr>` cu site-ul, serverul și `SHA256SUMS`.

Local:

```
flutter build web --release --no-web-resources-cdn
bash tool/portal_web/firebase_js.sh build/web
```

## Instalare / actualizare pe server

```
curl -fsSL "https://raw.githubusercontent.com/luke82141-commits/portal-dosare/main/tool/portal_web/instaleaza.sh" -o instaleaza-web.sh && sudo bash instaleaza-web.sh
```

Cu domeniu propriu: `sudo PORTAL_DOMENIU=dosare.exemplu.ro bash instaleaza-web.sh`.

Jurnal: `journalctl -u portal-web -f` (doar ora, portalul, codul și durata).

## Portaluri blocate pentru serverele din afara României

- **portal-be.csm1909.ro** (ECRIS V) taie conexiunile de la serverul OVH, dar
  acceptă cereri din browser (CORS), deci site-ul îl întreabă direct.
- **legislatie.just.ro** le taie și nu acceptă CORS: merge prin releul
  Cloudflare din `cloudflare/worker.js` (Workers, plan gratuit; contul
  Cloudflare e pe contact@typewriter.ro). Workerul verifică tokenul Firebase
  și duce cererea doar la legislatie.just.ro. Adresa lui e în
  `web/firebase_config.js` (`PORTAL_RELEU_LEGISLATIE`). Test: `<adresă>/proba`.
