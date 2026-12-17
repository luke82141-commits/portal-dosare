// Releu Cloudflare pentru legislatie.just.ro (site-ul Portal Dosare).
// legislatie.just.ro taie conexiunile de la serverele din afara României și nu
// permite cereri directe din browser (CORS). Workerul rulează la Cloudflare
// lângă utilizator și duce cererea mai departe, doar pentru contul Google
// logat pe site (token Firebase verificat aici) și doar spre legislatie.just.ro.

const PROIECT = 'portal-dosare';
// Adresele site-ului: domeniul și adresa veche de la OVH (aplicațiile mai vechi).
const SITURI = ['https://portal-dosare.ro', 'https://www.portal-dosare.ro', 'https://vps-984b7369.vps.ovh.net'];
// Documentația oficială dă adresa pe http; https mai răspunde 502 prin Cloudflare.
const TINTE = ['https://legislatie.just.ro', 'http://legislatie.just.ro'];
const CAI = [/^\/apiws\/FreeWebService\.svc\/SOAP$/, /^\/Public\/[A-Za-z]+(\/\d+)?$/];
const CHEI = 'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';

let cache = { chei: null, pana: 0 };

const b64 = (s) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));

async function chei() {
  if (cache.chei && Date.now() < cache.pana) return cache.chei;
  const r = await fetch(CHEI);
  cache = { chei: (await r.json()).keys, pana: Date.now() + 3600e3 };
  return cache.chei;
}

async function verifica(token) {
  const [h, p, s] = token.split('.');
  if (!s) return false;
  const antet = JSON.parse(new TextDecoder().decode(b64(h)));
  const date = JSON.parse(new TextDecoder().decode(b64(p)));
  const acum = Date.now() / 1000;
  if (antet.alg !== 'RS256') return false;
  if (date.aud !== PROIECT || date.iss !== `https://securetoken.google.com/${PROIECT}`) return false;
  if (!(date.exp > acum) || !(date.iat <= acum + 300) || !date.sub) return false;
  const jwk = (await chei()).find((k) => k.kid === antet.kid);
  if (!jwk) return false;
  const cheie = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
  return crypto.subtle.verify('RSASSA-PKCS1-v1_5', cheie, b64(s), new TextEncoder().encode(`${h}.${p}`));
}

const corsPentru = (req) => ({
  'Access-Control-Allow-Origin': SITURI.includes(req.headers.get('Origin')) ? req.headers.get('Origin') : SITURI[0],
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Authorization, Content-Type, SOAPAction, Accept',
  'Access-Control-Max-Age': '86400',
  Vary: 'Origin',
});

export default {
  async fetch(req) {
    const url = new URL(req.url);
    const cors = corsPentru(req);
    if (url.pathname === '/proba') {
      let text = '';
      for (const t of TINTE) {
        const r = await fetch(t + '/', { headers: { 'User-Agent': 'Mozilla/5.0' } }).catch((e) => ({ status: 'eroare ' + e.message }));
        text += `legislatie ${t.split(':')[0]}: ${r.status}\n`;
      }
      // Proba SOAP: cere un token (nu are date personale), ca să vedem ce răspunde serviciul.
      const plic = '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><GetToken xmlns="http://tempuri.org/" /></s:Body></s:Envelope>';
      for (const t of TINTE) {
        const r = await fetch(t + '/apiws/FreeWebService.svc/SOAP', {
          method: 'POST',
          headers: { 'User-Agent': 'Mozilla/5.0 (PortalDosare)', 'Content-Type': 'text/xml; charset=utf-8', SOAPAction: '"http://tempuri.org/IFreeWebService/GetToken"' },
          body: plic,
        }).catch((e) => new Response('eroare ' + e.message, { status: 599 }));
        const corp = (await r.text().catch(() => '')).replace(/\s+/g, ' ').slice(0, 300);
        text += `\nsoap ${t.split(':')[0]}: ${r.status}\n${corp}\n`;
      }
      return new Response(text, { headers: cors });
    }
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    if (!CAI.some((re) => re.test(url.pathname))) return new Response('Nu', { status: 404, headers: cors });
    const auth = req.headers.get('Authorization') || '';
    const ok = auth.startsWith('Bearer ') && (await verifica(auth.slice(7)).catch(() => false));
    if (!ok) return new Response('Fără cont', { status: 401, headers: cors });

    const antete = new Headers({ 'User-Agent': 'Mozilla/5.0 (PortalDosare)' });
    for (const k of ['Content-Type', 'SOAPAction', 'Accept']) {
      const v = req.headers.get(k);
      if (v) antete.set(k, v);
    }
    const corp = req.method === 'POST' ? await req.arrayBuffer() : undefined;
    let r;
    for (const t of TINTE) {
      r = await fetch(t + url.pathname + url.search, { method: req.method, headers: antete, body: corp })
        .catch((e) => new Response('Eroare: ' + e.message, { status: 502 }));
      if (r.status < 500) break;
    }
    const raspuns = new Response(r.body, r);
    for (const [k, v] of Object.entries(cors)) raspuns.headers.set(k, v);
    return raspuns;
  },
};
