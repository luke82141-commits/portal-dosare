#!/usr/bin/env bash
# Copiază fișierele Firebase JS (login Google + Firestore) în build/web/firebase,
# ca site-ul să nu încarce cod de pe alte servere. Rulat de build-web.yml după
# `flutter build web`. Versiunea e fixată; o schimbi aici.
set -euo pipefail
VERSIUNE="13.5.1"
DEST="${1:-build/web}/firebase"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
(cd "$TMP" && npm pack "firebase@$VERSIUNE" --silent >/dev/null && tar xzf firebase-*.tgz)
mkdir -p "$DEST"
for f in firebase-app.js firebase-auth.js firebase-firestore.js; do
  # Fișierele se importă între ele de pe gstatic.com; le legăm local.
  sed "s#https://www.gstatic.com/firebasejs/$VERSIUNE/#./#g" "$TMP/package/$f" > "$DEST/$f"
done
if grep -l "gstatic.com/firebasejs" "$DEST"/*.js; then
  echo "Au rămas adrese gstatic în fișierele Firebase." >&2
  exit 1
fi
echo "Firebase JS $VERSIUNE copiat în $DEST"
