#!/usr/bin/env bash
# Instalează (sau actualizează) site-ul Portal Dosare pe serverul OVH.
# Se rulează pe server, așa (nu cu `| sudo bash`):
#
#   curl -fsSL "https://raw.githubusercontent.com/luke82141-commits/portal-dosare/main/tool/portal_web/instaleaza.sh" -o instaleaza-web.sh && sudo bash instaleaza-web.sh
#
# - Ia ultima versiune a site-ului de la GitHub Releases („web-<număr>”,
#   făcută de .github/workflows/build-web.yml) și verifică sumele de control.
# - Serverul intermediar rulează ca utilizatorul separat `portalweb`, doar
#   local, pe portul 8788. NU atinge EtoroBot (8765) și nici proxy-ul LexSnap
#   (8787), doar îl face accesibil și pe adresa nouă.
# - HTTPS prin Caddy, cu certificat gratuit, pe numele serverului dat de OVH
#   (sau pe PORTAL_DOMENIU=site.ro, când ai un domeniu).
# - Se poate rula din nou oricând (actualizează site-ul).
set -euo pipefail

REPO="luke82141-commits/portal-dosare"
PORT=8788
WWW=/var/www/portal-dosare

pas() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
ok() { printf '\033[1;32m✓ %s\033[0m\n' "$*"; }
atentie() { printf '\033[1;33m! %s\033[0m\n' "$*"; }
eroare() { printf '\n\033[1;31m✗ %s\033[0m\n' "$*"; exit 1; }

[ "$(id -u)" -eq 0 ] || eroare "Rulează cu sudo (vezi comanda din instrucțiuni)."

# Numele dat de OVH (vps-....vps.ovh.net): rămâne și el, pentru aplicațiile
# de telefon mai vechi, care intră în cont prin această adresă.
OVH="$(hostname -f 2>/dev/null || hostname)"
case "$OVH" in
  *.*) ;;
  *) OVH="$(hostname).vps.ovh.net" ;;
esac
# Numele site-ului: domeniul ales (PORTAL_DOMENIU=portal-dosare.ro, ținut
# minte la următoarele instalări), altfel cel de la OVH.
if [ -n "${PORTAL_DOMENIU:-}" ]; then
  DOMENIU="$PORTAL_DOMENIU"
elif [ -f /etc/portal-web/domeniu ]; then
  DOMENIU="$(cat /etc/portal-web/domeniu)"
else
  DOMENIU="$OVH"
fi
# Pe domeniu: www.domeniu trimite la domeniu; adresa OVH merge în continuare.
ADRESE="$DOMENIU"
EXTRA=""
if [ "$DOMENIU" != "$OVH" ]; then
  ADRESE="$DOMENIU, $OVH"
  case "$DOMENIU" in
    www.*) ;;
    *) EXTRA="www.$DOMENIU {
	redir https://$DOMENIU{uri} permanent
}" ;;
  esac
fi

pas "1/6 Verific porturile (EtoroBot pe 8765 rămâne neatins)"
if ss -ltn | grep -q ":$PORT " && ! systemctl is-active --quiet portal-web; then
  eroare "Portul $PORT e folosit de alt program. Spune-i lui Claude."
fi
ok "Portul $PORT e liber"

pas "2/6 Descarc ultima versiune a site-ului de pe GitHub"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
curl -fsSL "https://api.github.com/repos/$REPO/releases?per_page=100" -o "$TMP/releases.json"
# Lista GitHub nu e mereu în ordinea versiunilor: luăm numărul cel mai mare.
TAG="$(grep -o '"tag_name": *"web-[0-9]*"' "$TMP/releases.json" | grep -o 'web-[0-9]*' | sort -t- -k2 -n | tail -1 || true)"
[ -n "$TAG" ] || eroare "Nu găsesc nicio versiune „web-...” la Releases. Spune-i lui Claude."
BAZA="https://github.com/$REPO/releases/download/$TAG"
for f in SHA256SUMS portal-web.tar.gz portal-web-server; do
  curl -fsSL "$BAZA/$f" -o "$TMP/$f"
done
(cd "$TMP" && sha256sum -c --quiet SHA256SUMS) || eroare "Fișierele descărcate nu sunt corecte. Mai încearcă o dată."
ok "Versiunea $TAG descărcată și verificată"

pas "3/6 Site-ul"
mkdir -p "$WWW.nou"
rm -rf "${WWW:?}.nou/"*
tar -xzf "$TMP/portal-web.tar.gz" -C "$WWW.nou"
PROIECT="$(grep -o "projectId: *'[^']*'" "$WWW.nou/firebase_config.js" | sed "s/.*'\(.*\)'/\1/" || true)"
[ -n "$PROIECT" ] || eroare "Versiunea $TAG nu are încă datele Firebase (firebase_config.js e gol). Spune-i lui Claude."
# Fișierele mari (main.dart.js ~6 MB, canvaskit.wasm ~6 MB) comprimate o
# singură dată aici, nu la fiecare vizită: Caddy le trimite gata făcute.
echo "Comprim fișierele site-ului (câteva secunde)..."
find "$WWW.nou" -type f \( -name '*.js' -o -name '*.mjs' -o -name '*.wasm' -o -name '*.json' \
  -o -name '*.html' -o -name '*.ttf' -o -name '*.otf' -o -name '*.css' -o -name '*.svg' \) \
  -size +1k | while read -r f; do
  gzip -9 -k -f "$f"
  if command -v zstd >/dev/null; then zstd -q -19 -f "$f" -o "$f.zst"; fi
done
chmod -R a+rX "$WWW.nou"
rm -rf "$WWW.vechi"
[ -d "$WWW" ] && mv "$WWW" "$WWW.vechi"
mv "$WWW.nou" "$WWW"
ok "Site instalat în $WWW (proiect Firebase: $PROIECT)"

pas "4/6 Serverul intermediar"
id portalweb >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin portalweb
install -m 755 "$TMP/portal-web-server" /usr/local/bin/portal-web-server
mkdir -p /etc/portal-web
echo "$DOMENIU" > /etc/portal-web/domeniu
EMAILURI=""
if [ -f /etc/portal-web/server.env ]; then
  EMAILURI="$(grep '^PORTAL_EMAILURI=' /etc/portal-web/server.env | cut -d= -f2- || true)"
fi
cat > /etc/portal-web/server.env <<EOF
PORTAL_FIREBASE_PROJECT=$PROIECT
PORTAL_PORT=$PORT
# Dacă vrei ca doar anumite conturi să poată folosi site-ul, scrie-le aici,
# separate prin virgulă (ex. ion@gmail.com,maria@firma.ro), apoi
# sudo systemctl restart portal-web. Gol = orice cont Google.
PORTAL_EMAILURI=$EMAILURI
EOF
chmod 644 /etc/portal-web/server.env
curl -fsSL "https://raw.githubusercontent.com/$REPO/main/tool/portal_web/portal-web.service" -o /etc/systemd/system/portal-web.service
systemctl daemon-reload
systemctl enable portal-web >/dev/null 2>&1
systemctl restart portal-web
sleep 2
if ! curl -fsS --max-time 5 "http://127.0.0.1:$PORT/api/sanatate" >/dev/null; then
  journalctl -u portal-web -n 20 --no-pager
  eroare "Serverul intermediar nu răspunde. Trimite-i lui Claude o poză."
fi
ok "Serverul intermediar merge (pornește singur și după restart)"

pas "5/6 HTTPS cu Caddy pe https://$DOMENIU"
if ! command -v caddy >/dev/null; then
  export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l NEEDRESTART_SUSPEND=1
  echo "Instalez Caddy (1-2 minute)..."
  apt-get -o DPkg::Lock::Timeout=600 -y update -q
  apt-get -o DPkg::Lock::Timeout=600 -y install -q caddy
fi
cat > /etc/caddy/portal-web.caddy <<EOF
$ADRESE {
	encode zstd gzip
	header {
		Strict-Transport-Security "max-age=31536000"
		X-Content-Type-Options "nosniff"
		X-Frame-Options "SAMEORIGIN"
		Referrer-Policy "strict-origin-when-cross-origin"
		Permissions-Policy "camera=(), microphone=(), geolocation=()"
		-Server
	}
	request_body {
		max_size 1MB
	}
	handle /api/* {
		reverse_proxy 127.0.0.1:$PORT
	}
	handle /lexsnap/* {
		reverse_proxy 127.0.0.1:8787
	}
	# Fereastra de login Google prin site (PORTAL_AUTH_PE_SITE în
	# firebase_config.js): /__/auth/ și /__/firebase/ vin de la Firebase.
	handle /__/* {
		reverse_proxy https://$PROIECT.firebaseapp.com {
			header_up Host {upstream_hostport}
		}
	}
	handle {
		root * $WWW
		@mereu_nou path / /index.html /flutter_bootstrap.js /firebase_config.js /portal_cont.js /version.json /manifest.json
		header @mereu_nou Cache-Control "no-cache"
		try_files {path} /index.html
		file_server {
			precompressed zstd gzip
		}
	}
}
$EXTRA
EOF
if [ ! -f /etc/caddy/Caddyfile ]; then
  echo 'import portal-web.caddy' > /etc/caddy/Caddyfile
elif ! grep -q 'import portal-web.caddy' /etc/caddy/Caddyfile; then
  cp /etc/caddy/Caddyfile "/etc/caddy/Caddyfile.inainte-de-site"
  echo 'import portal-web.caddy' >> /etc/caddy/Caddyfile
fi
if command -v ufw >/dev/null && ufw status | grep -q 'Status: active'; then
  ufw allow 80/tcp >/dev/null
  ufw allow 443/tcp >/dev/null
fi
chmod 644 /etc/caddy/Caddyfile /etc/caddy/portal-web.caddy
if ! caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile >"$TMP/caddy.log" 2>&1; then
  tail -5 "$TMP/caddy.log"
  eroare "Configurația Caddy nu e validă. Trimite-i lui Claude o poză."
fi
systemctl enable caddy >/dev/null 2>&1
systemctl reload caddy 2>/dev/null || systemctl restart caddy || {
  journalctl -u caddy -n 15 --no-pager
  eroare "Caddy nu a pornit. Trimite-i lui Claude o poză."
}
ok "Caddy pornit"

pas "6/6 Probă"
GATA=""
for _ in $(seq 1 12); do
  if curl -fsS --max-time 10 "https://$DOMENIU/api/sanatate" >/dev/null 2>&1; then GATA=1; break; fi
  sleep 5
done
[ -n "$GATA" ] || eroare "HTTPS nu merge încă (certificatul). Verifică în panoul OVH că porturile 80 și 443 sunt deschise."
COD="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "https://$DOMENIU/api/x/portalquery/query.asmx" -X POST || true)"
[ "$COD" = "401" ] && ok "Fără cont, serverul refuză cererile (corect)" || atentie "Răspuns neașteptat fără cont: $COD"
for p in "http://portalquery.just.ro/query.asmx" "https://portal-be.csm1909.ro/api/" "https://legislatie.just.ro/"; do
  C="$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "$p" || true)"
  if [ "$C" = "000" ] || [ "$C" = "403" ]; then
    atentie "Serverul nu ajunge la $p (cod $C)"
  else
    ok "Serverul ajunge la $p"
  fi
done

printf '\nSite-ul: \033[1mhttps://%s\033[0m\n' "$DOMENIU"
printf 'Dacă nu l-ai pus deja, adaugă „%s” în Firebase → Authentication → Settings → Authorized domains.\n' "$DOMENIU"
printf 'Scrie-i lui Claude: „gata, merge”.\n'
