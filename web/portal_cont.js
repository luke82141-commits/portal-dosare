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

const config = window.PORTAL_FIREBASE;
if (!config || !config.apiKey) {
  arata('login', 'Site-ul nu e configurat încă (lipsesc datele Firebase).');
  $('cont-google').disabled = true;
} else {
  pornesteCont(config);
}

function pornesteCont(config) {
  const app = initializeApp(config);
  const auth = getAuth(app);
  const db = getFirestore(app);
  auth.languageCode = 'ro';
  setPersistence(auth, browserLocalPersistence).catch(() => {});
  const provider = new GoogleAuthProvider();
  provider.setCustomParameters({ prompt: 'select_account' });

  let pornita = false;
  let salvate = {};         // ce știm că e deja pe cont
  let salvareInCurs = null;

  $('cont-google').addEventListener('click', async () => {
    arata('login');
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
        if (salvate[k] === v) continue;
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
        if (!(k in acum)) {
          batch.delete(doc(db, 'users', user.uid, 'prefs', idDocument(k)));
          schimbari++;
        }
      }
      if (schimbari === 0) return;
      if (schimbari > 450) {
        // O singură tranzacție are max. 500 de operații: rar (prima salvare),
        // așa că trimitem tot, câte una.
        for (const [k, v] of Object.entries(acum)) {
          if (salvate[k] === v || v.length > MAX_VALOARE) continue;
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
    const snap = await getDocs(collection(db, 'users', user.uid, 'prefs'));
    const peCont = {};
    snap.forEach((d) => {
      const x = d.data();
      if (typeof x.cheie === 'string' && typeof x.v === 'string') peCont[x.cheie] = x.v;
    });
    // Contul are întâietate; ce e doar în browser se urcă la prima salvare.
    for (const [k, v] of Object.entries(peCont)) localStorage.setItem(PREFIX + k, v);
    localStorage.setItem(MARCAJ, user.uid);
    salvate = peCont;
  }

  const calendar = { token: null, pana: 0 };
  window.portalCont = {
    email: null,
    nume: null,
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
    iesire: async () => {
      calendar.token = null;
      await salveaza();
      stergePreferinte();
      localStorage.removeItem(MARCAJ);
      await signOut(auth);
      location.reload();
    },
  };

  onAuthStateChanged(auth, async (user) => {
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
      arata('login', 'Nu am putut aduce datele contului. Verifică internetul și reîncarcă pagina.');
      return;
    }
    window.portalCont.email = user.email;
    window.portalCont.nume = user.displayName;
    pornita = true;
    setInterval(salveaza, INTERVAL_SALVARE);
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'hidden') salveaza();
    });
    window.addEventListener('pagehide', () => { salveaza(); });
    window.pornesteAplicatia();
  });
}
