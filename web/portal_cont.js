// Contul Google al site-ului Portal Dosare.
//
// 1. Arată pagina de login; aplicația NU pornește fără cont.
// 2. După login, aduce datele contului (Firestore: users/{uid}/prefs/{cheie})
//    în localStorage, unde le citește aplicația (shared_preferences), și abia
//    apoi pornește aplicația.
// 3. Cât timp e deschisă, trimite pe cont orice modificare (la câteva secunde
//    și când închizi fila).
// 4. La ieșirea din cont salvează, șterge datele din browser și revine aici.
//
// Aplicația (lib/web/cont_js.dart) folosește window.portalCont: email, nume,
// token() pentru serverul intermediar, tokenCalendar() pentru Google
// Calendar și iesire().
//
// Fișierele Firebase sunt găzduite pe același server (dosarul firebase/,
// pus la build de tool/portal_web/firebase_js.sh), nu de pe un CDN.
import { initializeApp } from './firebase/firebase-app.js';
import {
  getAuth, onAuthStateChanged, signInWithPopup, signInWithRedirect,
  getRedirectResult, GoogleAuthProvider, signOut, setPersistence,
  browserLocalPersistence, reauthenticateWithPopup,
} from './firebase/firebase-auth.js';
import {
  getFirestore, collection, getDocs, doc, writeBatch, serverTimestamp,
} from './firebase/firebase-firestore.js';

const PREFIX = 'flutter.';          // cheile shared_preferences pe web
const MARCAJ = 'portal.uid';        // al cui cont sunt datele din browser
const MAX_VALOARE = 900 * 1024;     // un document Firestore are max. 1 MB
const INTERVAL_SALVARE = 5000;

const $ = (id) => document.getElementById(id);

function arata(stare, mesaj) {
  $('cont-login').hidden = stare !== 'login';
  $('cont-incarc').hidden = stare !== 'incarc';
  $('cont-eroare').hidden = !mesaj;
  if (mesaj) $('cont-eroare').textContent = mesaj;
}

function datePreferinte() {
  const rezultat = {};
  for (let i = 0; i < localStorage.length; i++) {
    const k = localStorage.key(i);
    if (k && k.startsWith(PREFIX)) rezultat[k.slice(PREFIX.length)] = localStorage.getItem(k);
  }
  return rezultat;
}

function stergePreferinte() {
  const chei = [];
  for (let i = 0; i < localStorage.length; i++) {
    const k = localStorage.key(i);
    if (k && k.startsWith(PREFIX)) chei.push(k);
  }
  chei.forEach((k) => localStorage.removeItem(k));
}

// Numele documentului: cheia așa cum e (sunt litere, cifre și „_”); orice
// alt caracter e codat, ca să nu încurce căile Firestore.
const idDocument = (cheie) => encodeURIComponent(cheie).replace(/\./g, '%2E');

// Valorile prea mari pentru un document (dosarele urmărite) sunt puse de
// aplicație în mai multe documente „cheie~bucata~N~i”; aici le lipim la loc.
// O valoare în bucăți complete are întâietate față de documentul vechi.
const MARCAJ_BUCATA = '~bucata~';
function asambleaza(brut) {
  const rezultat = {};
  const bucati = {};
  for (const [k, v] of Object.entries(brut)) {
    const j = k.indexOf(MARCAJ_BUCATA);
    if (j < 0) { rezultat[k] = v; continue; }
    const [n, i] = k.slice(j + MARCAJ_BUCATA.length).split('~').map(Number);
    if (!Number.isInteger(n) || !Number.isInteger(i)) continue;
    const peCheie = (bucati[k.slice(0, j)] ??= {});
    (peCheie[n] ??= {})[i] = v;
  }
  for (const [cheie, peN] of Object.entries(bucati)) {
    for (const [n, parti] of Object.entries(peN)) {
      const lista = [];
      for (let i = 0; i < Number(n); i++) {
        if (!(i in parti)) { lista.length = 0; break; }
        lista.push(parti[i]);
      }
      if (lista.length > 0) { rezultat[cheie] = lista.join(''); break; }
    }
  }
  return rezultat;
}

// Intrarea din aplicația de pe telefon: aplicația deschide site-ul cu
// #app=1&k=<cheie>&s=<stare>. După login, site-ul nu pornește, ci trimite
// înapoi în aplicație contul (tokenul de reîmprospătare Firebase), criptat
// cu cheia dată de aplicație (AES-GCM), la portaldosare://conectare.
// Cheia rămâne în fragmentul adresei, deci nu ajunge la niciun server.
const modApp = (() => {
  const h = new URLSearchParams(location.hash.slice(1));
  if (h.get('app') === '1' && h.get('k') && h.get('s')) {
    const m = { k: h.get('k'), s: h.get('s') };
    sessionStorage.setItem('portal.app', JSON.stringify(m));
    history.replaceState(null, '', location.pathname);
    return m;
  }
  try { return JSON.parse(sessionStorage.getItem('portal.app') || 'null'); } catch (_) { return null; }
})();

const b64url = (bytes) => btoa(String.fromCharCode(...bytes))
  .replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const dinB64url = (t) => Uint8Array.from(
  atob(t.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((t.length + 3) % 4)),
  (c) => c.charCodeAt(0));

async function trimiteInAplicatie(user) {
  arata('incarc');
  const cheie = await crypto.subtle.importKey('raw', dinB64url(modApp.k), 'AES-GCM', false, ['encrypt']);
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const date = new TextEncoder().encode(JSON.stringify({
    r: user.refreshToken, u: user.uid, e: user.email, n: user.displayName,
  }));
  const ct = new Uint8Array(await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, cheie, date));
  const tot = new Uint8Array(iv.length + ct.length);
  tot.set(iv); tot.set(ct, iv.length);
  sessionStorage.removeItem('portal.app');
  const tinta = `portaldosare://conectare?s=${encodeURIComponent(modApp.s)}&d=${b64url(tot)}`;
  const p = document.querySelector('#cont-incarc p');
  if (p) p.textContent = 'Gata. Te întorci în aplicație…';
  location.href = tinta;
}

const config = window.PORTAL_FIREBASE;
if (!config || !config.apiKey) {
  arata('login', 'Site-ul nu e configurat încă (lipsesc datele Firebase).');
  $('cont-google').disabled = true;
} else {
  pornesteCont(config);
}

function pornesteCont(config) {
  // Cu PORTAL_AUTH_PE_SITE, fereastra Google se deschide prin acest site
  // (Caddy trimite /__/auth/ la Firebase), nu prin firebaseapp.com: așa
  // merge și în browserele care blochează datele altor site-uri, și în
  // fereastra deschisă de aplicația de pe telefon.
  if (window.PORTAL_AUTH_PE_SITE) config = { ...config, authDomain: location.host };
  const app = initializeApp(config);
  const auth = getAuth(app);
  const db = getFirestore(app);
  auth.languageCode = 'ro';
  setPersistence(auth, browserLocalPersistence).catch(() => {});
  const provider = new GoogleAuthProvider();
  provider.setCustomParameters({ prompt: 'select_account' });

  let pornita = false;
  let salvate = {};         // ce știm că e deja pe cont
  // Cheile pe care aplicația le sincronizează singură, cu îmbinare (ca pe
  // telefon): pagina nu le mai scrie peste cont.
  const cheiAplicatie = new Set();
  const gestionataDeAplicatie = (k) => cheiAplicatie.has(k) || k.startsWith('cont_mobil');
  const sincronizeazaAplicatia = () =>
    (window.portalSincronizeaza ? window.portalSincronizeaza() : Promise.resolve())
      .catch((e) => console.error('Sincronizarea a eșuat:', e));
  let salvareInCurs = null;

  $('cont-google').addEventListener('click', async () => {
    arata('login');
    if (modApp) {
      // În fereastra deschisă de aplicație nu merg ferestrele noi.
      await signInWithRedirect(auth, provider);
      return;
    }
    try {
      await signInWithPopup(auth, provider);
    } catch (e) {
      if (e && (e.code === 'auth/popup-blocked' ||
                e.code === 'auth/operation-not-supported-in-this-environment')) {
        await signInWithRedirect(auth, provider);
      } else if (e && e.code !== 'auth/popup-closed-by-user' &&
                 e.code !== 'auth/cancelled-popup-request') {
        arata('login', 'Nu am putut intra în cont. Încearcă din nou.');
        console.error(e);
      }
    }
  });
  getRedirectResult(auth).catch((e) => {
    arata('login', 'Nu am putut intra în cont. Încearcă din nou.');
    console.error(e);
  });

  async function salveaza() {
    const user = auth.currentUser;
    if (!user || !pornita) return;
    if (salvareInCurs) return salvareInCurs;
    salvareInCurs = (async () => {
      const acum = datePreferinte();
      const batch = writeBatch(db);
      let schimbari = 0;
      for (const [k, v] of Object.entries(acum)) {
        if (salvate[k] === v || gestionataDeAplicatie(k)) continue;
        if (v.length > MAX_VALOARE) {
          console.warn(`„${k}” e prea mare pentru cont (${v.length} caractere); rămâne doar în browser.`);
          continue;
        }
        batch.set(doc(db, 'users', user.uid, 'prefs', idDocument(k)), {
          cheie: k, v, t: serverTimestamp(),
        });
        schimbari++;
      }
      for (const k of Object.keys(salvate)) {
        if (!(k in acum) && !gestionataDeAplicatie(k)) {
          batch.delete(doc(db, 'users', user.uid, 'prefs', idDocument(k)));
          schimbari++;
        }
      }
      if (schimbari === 0) return;
      if (schimbari > 450) {
        // O singură tranzacție are max. 500 de operații: rar (prima salvare),
        // așa că trimitem tot, câte una.
        for (const [k, v] of Object.entries(acum)) {
          if (salvate[k] === v || v.length > MAX_VALOARE || gestionataDeAplicatie(k)) continue;
          const b = writeBatch(db);
          b.set(doc(db, 'users', user.uid, 'prefs', idDocument(k)), { cheie: k, v, t: serverTimestamp() });
          await b.commit();
        }
      } else {
        await batch.commit();
      }
      salvate = Object.fromEntries(
        Object.entries(acum).filter(([, v]) => v.length <= MAX_VALOARE));
    })().catch((e) => console.error('Salvarea pe cont a eșuat:', e))
      .finally(() => { salvareInCurs = null; });
    return salvareInCurs;
  }

  async function incarcaDeLaCont(user) {
    // Datele din browser sunt ale altui cont: nu le amestecăm.
    if (localStorage.getItem(MARCAJ) !== user.uid) stergePreferinte();
    // Copia „de la intrare” stă în memorie, nu în localStorage: Safari (iPad,
    // iPhone) dă doar ~2,5 milioane de caractere pe site, iar datele + copia
    // lor nu mai încăpeau. Ștergem copia veche înainte de a scrie datele.
    localStorage.removeItem(PREFIX + 'cont_mobil_baza_v1');
    const snap = await getDocs(collection(db, 'users', user.uid, 'prefs'));
    const brut = {};
    snap.forEach((d) => {
      const x = d.data();
      if (typeof x.cheie === 'string' && typeof x.v === 'string') brut[x.cheie] = x.v;
    });
    const peCont = asambleaza(brut);
    // Contul are întâietate; ce e doar în browser se urcă la prima salvare.
    for (const [k, v] of Object.entries(peCont)) localStorage.setItem(PREFIX + k, v);
    localStorage.setItem(MARCAJ, user.uid);
    // Punctul de plecare pentru îmbinarea făcută de aplicație: ce era pe cont
    // la intrare. Aplicația îl ia o dată, cu portalCont.bazaInitiala().
    bazaInitiala = JSON.stringify(peCont);
    salvate = peCont;
  }

  let bazaInitiala = null;
  const calendar = { token: null, pana: 0 };
  const drive = { token: null, pana: 0 };
  window.portalCont = {
    email: null,
    nume: null,
    uid: null,
    // Aplicația anunță cheile pe care le sincronizează ea, cu îmbinare.
    bazaInitiala: () => { const t = bazaInitiala; bazaInitiala = null; return t; },
    predaChei: (lista) => { for (const k of lista) cheiAplicatie.add(String(k)); },
    token: (reinnoit) => auth.currentUser
      ? auth.currentUser.getIdToken(!!reinnoit) : Promise.resolve(null),
    // Acces la Google Calendar, cerut abia când utilizatorul apasă
    // „Conectează Google Calendar” (fereastra Google trebuie deschisă din
    // clic). Doar calendarele create de site (calendar.app.created): nu vede
    // și nu atinge celelalte calendare ale utilizatorului. Tokenul ține o
    // oră și stă doar în memorie.
    tokenCalendar: async (interactiv) => {
      // La „Conectează” cerem mereu din nou: accesul vechi poate fi mai
      // îngust (înainte site-ul vedea doar calendarul creat de el).
      if (!interactiv && calendar.token && Date.now() < calendar.pana) return calendar.token;
      if (!interactiv || !auth.currentUser) return null;
      const p = new GoogleAuthProvider();
      p.addScope('https://www.googleapis.com/auth/calendar.calendarlist.readonly');
      p.addScope('https://www.googleapis.com/auth/calendar.events');
      p.setCustomParameters({ login_hint: auth.currentUser.email || '' });
      const r = await reauthenticateWithPopup(auth.currentUser, p);
      const cred = GoogleAuthProvider.credentialFromResult(r);
      if (!cred || !cred.accessToken) return null;
      calendar.token = cred.accessToken;
      calendar.pana = Date.now() + 55 * 60 * 1000;
      return calendar.token;
    },
    // Acces la Google Drive pentru backup, cerut tot din clic. Doar fișierele
    // create de site (drive.file): nu vede restul Drive-ului.
    tokenDrive: async (interactiv) => {
      if (drive.token && Date.now() < drive.pana) return drive.token;
      if (!interactiv || !auth.currentUser) return null;
      const p = new GoogleAuthProvider();
      p.addScope('https://www.googleapis.com/auth/drive.file');
      p.setCustomParameters({ login_hint: auth.currentUser.email || '' });
      const r = await reauthenticateWithPopup(auth.currentUser, p);
      const cred = GoogleAuthProvider.credentialFromResult(r);
      if (!cred || !cred.accessToken) return null;
      drive.token = cred.accessToken;
      drive.pana = Date.now() + 55 * 60 * 1000;
      return drive.token;
    },
    iesire: async () => {
      calendar.token = null;
      drive.token = null;
      await sincronizeazaAplicatia();
      await salveaza();
      stergePreferinte();
      localStorage.removeItem(MARCAJ);
      await signOut(auth);
      location.reload();
    },
  };

  onAuthStateChanged(auth, async (user) => {
    if (modApp) {
      if (!user) { arata('login'); return; }
      try {
        await trimiteInAplicatie(user);
        // Contul rămâne în aplicație; din browserul ferestrei ieșim.
        setTimeout(() => signOut(auth).catch(() => {}), 1500);
      } catch (e) {
        console.error(e);
        arata('login', 'Nu am putut trimite contul în aplicație. Încearcă din nou din aplicație.');
      }
      return;
    }
    if (!user) {
      if (pornita) location.reload();
      arata('login');
      return;
    }
    if (pornita) return;
    arata('incarc');
    try {
      await incarcaDeLaCont(user);
    } catch (e) {
      console.error(e);
      arata('login', e && e.name === 'QuotaExceededError'
        ? 'Browserul nu mai are loc pentru datele contului. Închide celelalte file ale site-ului și reîncarcă pagina.'
        : `Nu am putut aduce datele contului. Verifică internetul și reîncarcă pagina. (${(e && (e.code || e.name)) || 'eroare'})`);
      return;
    }
    window.portalCont.email = user.email;
    window.portalCont.nume = user.displayName;
    window.portalCont.uid = user.uid;
    pornita = true;
    setInterval(salveaza, INTERVAL_SALVARE);
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'hidden') salveaza();
      // La revenirea pe pagină aducem ce s-a schimbat pe telefon.
      else sincronizeazaAplicatia();
    });
    window.addEventListener('pagehide', () => { salveaza(); });
    window.pornesteAplicatia();
  });
}
