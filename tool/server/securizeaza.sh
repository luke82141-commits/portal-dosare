#!/usr/bin/env bash
# Securizează serverul OVH împotriva încercărilor de ghicire a parolei.
# Se rulează pe server, așa (nu cu `| sudo bash`):
#
#   curl -fsSL "https://raw.githubusercontent.com/luke82141-commits/portal-dosare/<commit>/tool/server/securizeaza.sh" -o securizeaza.sh && sudo bash securizeaza.sh
#
# Ce face:
# - SSH doar cu cheie: oprește parola și intrarea ca root, DAR numai dacă
#   utilizatorul are deja o cheie în ~/.ssh/authorized_keys (altfel sare
#   pasul, ca să nu rămâi blocat afară). Configurația e verificată cu
#   `sshd -t` înainte de aplicare și pusă la loc dacă e greșită.
# - fail2ban: blochează IP-urile care greșesc des la SSH (1 oră, apoi mai mult).
# - firewall (ufw): intră doar SSH, 80 și 443. Botul eToro (8765), LexSnap
#   (8787) și serverul site-ului (8788) ascultă doar local, nu sunt atinse.
# - actualizări de securitate automate.
# - fișierele cu chei citibile doar de proprietar.
# Se poate rula din nou oricând.
set -euo pipefail

pas() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
ok() { printf '\033[1;32m✓ %s\033[0m\n' "$*"; }
atentie() { printf '\033[1;33m! %s\033[0m\n' "$*"; }
eroare() { printf '\n\033[1;31m✗ %s\033[0m\n' "$*"; exit 1; }

[ "$(id -u)" -eq 0 ] || eroare "Rulează cu sudo (vezi comanda din instrucțiuni)."
trap 'eroare "S-a oprit la linia $LINENO. Trimite o captură; nu am schimbat nimic după pasul de mai sus."' ERR

U="${SUDO_USER:-ubuntu}"
[ "$U" = root ] && U=ubuntu
ACASA="$(getent passwd "$U" | cut -d: -f6)"
[ -n "$ACASA" ] || eroare "Nu găsesc utilizatorul $U."

pas "Pachete: fail2ban, ufw, actualizări automate"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq fail2ban ufw unattended-upgrades >/dev/null
ok "instalate"

pas "SSH doar cu cheie"
CHEI="$ACASA/.ssh/authorized_keys"
# Pe Ubuntu nou SSH pornește doar la conectare (ssh.socket), iar directorul
# de care are nevoie `sshd -t` / `sshd -T` poate lipsi până atunci.
mkdir -p /run/sshd
chmod 755 /run/sshd
PORT_SSH="$( (sshd -T 2>/dev/null || true) | awk '/^port /{print $2; exit}')"
PORT_SSH="${PORT_SSH:-22}"
if [ -s "$CHEI" ] && grep -qE '^(ssh-ed25519|ssh-rsa|ecdsa-sha2-|sk-)' "$CHEI"; then
  chown -R "$U:$U" "$ACASA/.ssh"
  chmod 700 "$ACASA/.ssh"
  chmod 600 "$CHEI"
  CONF=/etc/ssh/sshd_config.d/00-portal-securitate.conf
  # Prefixul 00: fișierele se citesc în ordine și prima valoare câștigă,
  # deci bate 50-cloud-init.conf (care la OVH pornește parola).
  cat > "$CONF" <<EOF
# Pus de securizeaza.sh (Portal Dosare): intrare doar cu cheie.
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
PubkeyAuthentication yes
MaxAuthTries 4
EOF
  if sshd -t; then
    systemctl reload ssh 2>/dev/null || systemctl restart ssh 2>/dev/null || true
    ok "parola la SSH e oprită; intri doar cu cheia de pe PC (utilizatorul $U)"
    atentie "NU închide fereastra asta până nu verifici într-una nouă: ssh $U@<server>"
  else
    rm -f "$CONF"
    atentie "Configurația SSH nu a trecut verificarea; am lăsat-o cum era."
  fi
else
  atentie "Nu găsesc nicio cheie în $CHEI. Parola rămâne pornită ca să nu rămâi blocat afară."
  atentie "Pune întâi cheia (pașii 1–3), apoi rulează din nou scriptul."
fi

pas "fail2ban"
cat > /etc/fail2ban/jail.d/portal-securitate.local <<EOF
[DEFAULT]
bantime = 1h
bantime.increment = true
findtime = 10m
maxretry = 5

[sshd]
enabled = true
port = $PORT_SSH
backend = systemd
EOF
systemctl enable --now fail2ban >/dev/null 2>&1
systemctl restart fail2ban
ok "pornit (5 greșeli în 10 minute = blocat 1 oră, apoi tot mai mult)"

pas "Firewall"
ufw default deny incoming >/dev/null
ufw default allow outgoing >/dev/null
ufw allow "$PORT_SSH/tcp" comment 'SSH' >/dev/null
ufw allow 80/tcp comment 'site' >/dev/null
ufw allow 443/tcp comment 'site' >/dev/null
ufw allow 443/udp comment 'site HTTP/3' >/dev/null
ufw --force enable >/dev/null
ok "intră doar SSH ($PORT_SSH), 80 și 443"

pas "Actualizări de securitate automate"
cat > /etc/apt/apt.conf.d/20auto-upgrades <<EOF
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF
systemctl enable --now unattended-upgrades >/dev/null 2>&1 || true
ok "pornite (zilnic)"

pas "Fișierele cu chei"
for f in /etc/lexsnap/proxy.env /etc/portal-web/server.env; do
  [ -f "$f" ] && chmod 600 "$f" && ok "$f doar pentru proprietar"
done
chmod 750 "$ACASA"
ok "$ACASA închis pentru ceilalți utilizatori"
if [ -d "$ACASA/EtoroBot" ]; then
  UTIL_BOT="$(systemctl show -p User --value etorobot 2>/dev/null || true)"
  if [ -z "$UTIL_BOT" ] || [ "$UTIL_BOT" = "$U" ] || [ "$UTIL_BOT" = root ]; then
    chmod 700 "$ACASA/EtoroBot"
    ok "EtoroBot citibil doar de $U (botul merge mai departe)"
  else
    atentie "EtoroBot rulează ca $UTIL_BOT; nu i-am schimbat drepturile."
  fi
fi

pas "Verificare"
for s in etorobot lexsnap-proxy portal-web caddy fail2ban; do
  if systemctl list-unit-files "$s.service" >/dev/null 2>&1 && systemctl cat "$s" >/dev/null 2>&1; then
    if systemctl is-active --quiet "$s"; then ok "$s merge"; else atentie "$s nu merge"; fi
  fi
done
echo
echo "Porturi deschise în afară:"
ufw status | sed -n '/^To/,$p'
echo
ok "Gata."
