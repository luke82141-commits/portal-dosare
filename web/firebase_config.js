// Datele publice ale proiectului Firebase (Project settings → Your apps →
// Web app → firebaseConfig). Nu sunt secrete: orice site Firebase le are în
// pagină. Securitatea vine din regulile Firestore (tool/portal_web/
// firestore.rules), din domeniile autorizate și din serverul intermediar.
window.PORTAL_FIREBASE = {
  apiKey: 'AIzaSyDJiekKAYTyGc93looEfNi3qLedvp3_O18',
  authDomain: 'portal-dosare.firebaseapp.com',
  projectId: 'portal-dosare',
  storageBucket: 'portal-dosare.firebasestorage.app',
  messagingSenderId: '493229079861',
  appId: '1:493229079861:web:458c7820ea1029daf4207c',
};

// Releul Cloudflare pentru legislatie.just.ro (tool/portal_web/cloudflare/
// worker.js): site-ul statului blochează serverele din afara României.
window.PORTAL_RELEU_LEGISLATIE = 'https://portal-legislatie.noisy-haze-01d7.workers.dev';

// true după ce adresa https://<site>/__/auth/handler e adăugată în Google
// Cloud → Credentials → OAuth client „Web client” → Authorized redirect URIs.
// Atunci fereastra Google trece prin site (tool/portal_web/instaleaza.sh
// trimite /__/ la Firebase); e necesar pentru intrarea din aplicația mobilă.
window.PORTAL_AUTH_PE_SITE = false;
