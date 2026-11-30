#!/usr/bin/env bash
# build_release.sh — Empaqueta el proyecto en un ZIP listo para publicar.
# Uso: scripts/build_release.sh [versión]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-1.0.0}"
NAME="sc_autoinst_and_U4D543TY_C20-v${VERSION}"
OUT="$ROOT/$NAME.zip"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cd "$ROOT"
mkdir -p "$TMP/$NAME"

# Copia todo excepto metadatos, secretos y artefactos temporales.
find . -mindepth 1 -maxdepth 1 \
  ! -name '.git' \
  ! -name '*.zip' \
  ! -name '.DS_Store' \
  -exec cp -R {} "$TMP/$NAME/" \;

rm -rf "$TMP/$NAME/.github/workflows/__pycache__" "$TMP/$NAME/scripts/__pycache__"

if command -v zip >/dev/null 2>&1; then
  (cd "$TMP" && zip -qr "$OUT" "$NAME")
else
  python3 - "$TMP" "$OUT" "$NAME" <<'PY'
import os, sys, zipfile
tmp, out, name = sys.argv[1:4]
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
    base = os.path.join(tmp, name)
    for folder, _, files in os.walk(base):
        for f in files:
            full = os.path.join(folder, f)
            z.write(full, os.path.relpath(full, tmp))
PY
fi

echo "Creado: $OUT"
echo "Tamaño: $(du -h "$OUT" | cut -f1)"
