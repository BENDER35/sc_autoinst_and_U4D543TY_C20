#!/usr/bin/env bash
# auto_install_android.sh — Instala (o planifica) en Android los equivalentes de
# las aplicaciones inventariadas en un equipo Linux con generar_inventario.py.
#
# Seguro por defecto: sin --apply SOLO genera un informe; no instala ni abre tiendas.
#
# Uso rápido en Termux:
#   pkg install python
#   ./auto_install_android.sh --inventory inventory/apps.json --plan
#   ./auto_install_android.sh --inventory inventory/apps.json --apply --yes
#   ./auto_install_android.sh --verify

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
INVENTORY="$ROOT_DIR/inventory/apps.json"
REPORT=""
OFFLINE_DIR=""
MODE="plan"
ASSUME_YES=0
OPEN_LIMIT=10
MIN_FREE_MB=512
TARGET_PATH=""

usage() {
  cat <<'EOF'
Uso: auto_install_android.sh [opciones]

  --inventory ARCHIVO   JSON generado por generar_inventario.py (por defecto inventory/apps.json)
  --plan                (por defecto) sólo analiza y escribe el informe
  --apply               ejecuta la instalación de lo que quepa en disco
  --verify              comprueba qué paquetes ya están instalados
  --yes                 no pide confirmación en --apply
  --report ARCHIVO      ruta del informe (por defecto inventory/plan.txt)
  --offline-dir DIR     instala APKs locales cuyo nombre/package coincida con el plan
  --open-limit N        máximo de páginas de tienda que se abren (por defecto 10)
  --min-free-mb N       espacio mínimo que debe quedar libre (por defecto 512)
  --target PATH         ruta cuyo filesystem se usa para calcular espacio
  -h, --help            muestra esta ayuda

Nota: las apps de Play/F-Droid requieren confirmación manual en la tienda;
el script abre las fichas y deja todos los enlaces en un fichero .txt.
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --inventory) INVENTORY="$2"; shift 2 ;;
    --plan) MODE="plan"; shift ;;
    --apply) MODE="apply"; shift ;;
    --verify) MODE="verify"; shift ;;
    --yes) ASSUME_YES=1; shift ;;
    --report) REPORT="$2"; shift 2 ;;
    --offline-dir) OFFLINE_DIR="$2"; shift 2 ;;
    --open-limit) OPEN_LIMIT="$2"; shift 2 ;;
    --min-free-mb) MIN_FREE_MB="$2"; shift 2 ;;
    --target) TARGET_PATH="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Opción desconocida: $1" >&2; usage >&2; exit 2 ;;
  esac
done

[ -n "$REPORT" ] || REPORT="$ROOT_DIR/inventory/plan.txt"

log() { printf '%s\n' "$*"; }

# ---------------------------------------------------------------------------
# 1. Detección del entorno Android / Termux
# ---------------------------------------------------------------------------
PY=""
if command -v python3 >/dev/null 2>&1; then PY="python3"
elif command -v python >/dev/null 2>&1; then PY="python"
fi

IS_TERMUX=0
case "${PREFIX:-}" in
  *com.termux*) IS_TERMUX=1 ;;
esac
[ -d "/data/data/com.termux" ] && IS_TERMUX=1

getprop_cmd() { command -v getprop >/dev/null 2>&1 && getprop "$1" 2>/dev/null || true; }
ANDROID_REL="$(getprop_cmd ro.build.version.release)"
ANDROID_SDK="$(getprop_cmd ro.build.version.sdk)"
ANDROID_MODEL="$(getprop_cmd ro.product.model)"
ARCH_RAW="$(uname -m 2>/dev/null || echo unknown)"
case "$ARCH_RAW" in
  aarch64|arm64|ARM64) ARCH="arm64" ;;
  armv7*|armv6*|arm) ARCH="arm" ;;
  x86_64|amd64) ARCH="x86_64" ;;
  i?86) ARCH="x86" ;;
  *) ARCH="$ARCH_RAW" ;;
esac

if [ -z "$TARGET_PATH" ]; then
  if [ "$IS_TERMUX" -eq 1 ]; then TARGET_PATH="${PREFIX:-/data/data/com.termux/files/usr}"
  elif [ -d /storage/emulated/0 ]; then TARGET_PATH="/storage/emulated/0"
  else TARGET_PATH="$ROOT_DIR"; fi
fi

df_free_mb() {
  local ruta="$1" valor=""
  valor="$(df -k -P "$ruta" 2>/dev/null | awk 'NR==2 {print int($4/1024)}')"
  if [ -z "$valor" ] || ! printf '%s' "$valor" | grep -qE '^[0-9]+$'; then
    valor="$(df -k "$ruta" 2>/dev/null | awk 'NR==2 {print int($4/1024)}')"
  fi
  printf '%s' "${valor:-0}"
}
df_total_mb() {
  local valor=""
  valor="$(df -k -P "$1" 2>/dev/null | awk 'NR==2 {print int($2/1024)}')"
  if [ -z "$valor" ] || ! printf '%s' "$valor" | grep -qE '^[0-9]+$'; then
    valor="$(df -k "$1" 2>/dev/null | awk 'NR==2 {print int($2/1024)}')"
  fi
  printf '%s' "${valor:-0}"
}
FREE_MB="$(df_free_mb "$TARGET_PATH")"
TOTAL_MB="$(df_total_mb "$TARGET_PATH")"
FREE_GB="$(awk -v m="$FREE_MB" 'BEGIN {printf "%.2f", m/1024}')"
TOTAL_GB="$(awk -v m="$TOTAL_MB" 'BEGIN {printf "%.2f", m/1024}')"

PM_BIN=""
if command -v pm >/dev/null 2>&1; then PM_BIN="pm"
elif command -v cmd >/dev/null 2>&1; then PM_BIN="cmd package"
fi
AM_BIN=""
if command -v am >/dev/null 2>&1; then AM_BIN="am"
fi
URL_OPENER=""
if command -v termux-open-url >/dev/null 2>&1; then URL_OPENER="termux-open-url"
elif command -v xdg-open >/dev/null 2>&1; then URL_OPENER="xdg-open"
fi

store_installed() {
  [ -n "$PM_BIN" ] || return 1
  $PM_BIN list packages 2>/dev/null | grep -q "^package:$1$"
}
HAS_PLAY=0; store_installed com.android.vending && HAS_PLAY=1
HAS_FDROID=0; store_installed org.fdroid.fdroid && HAS_FDROID=1
HAS_TERMUX=0; store_installed com.termux && HAS_TERMUX=1

log "=== auto_install_android.sh ==="
log "Modo: $MODE"
log "Dispositivo: ${ANDROID_MODEL:-desconocido} | Android ${ANDROID_REL:-?} (API ${ANDROID_SDK:-?}) | CPU $ARCH ($ARCH_RAW)"
log "Termux: $IS_TERMUX | Play Store: $HAS_PLAY | F-Droid: $HAS_FDROID"
log "Partición de destino: $TARGET_PATH"
log "  tamaño: ${TOTAL_GB} GB | libre: ${FREE_GB} GB | margen mínimo: ${MIN_FREE_MB} MB"

log ""
log "Particiones y montajes visibles:"
if [ -r /proc/partitions ]; then
  awk 'NR>2 && $3>0 {printf "  /dev/%-12s %8.2f GB\n", $4, $3*1024/1000000000}' /proc/partitions 2>/dev/null | head -25
fi
df -h 2>/dev/null | grep -E '^Filesystem|^/dev/|^/storage|^/mnt' | head -25 | sed 's/^/  /'

# ---------------------------------------------------------------------------
# 2. Verificación rápida de paquetes ya instalados
# ---------------------------------------------------------------------------
if [ "$MODE" = "verify" ]; then
  [ -f "$INVENTORY" ] || { echo "No existe $INVENTORY" >&2; exit 1; }
  [ -n "$PY" ] || { echo "Se necesita python (pkg install python)" >&2; exit 1; }
  log ""
  log "Paquetes del inventario ya presentes:"
  total=0; presentes=0
  while IFS=$'\t' read -r tipo id nombre; do
    [ -n "$id" ] || continue
    total=$((total+1))
    if [ "$tipo" = "termux" ]; then
      if command -v dpkg-query >/dev/null 2>&1 && dpkg-query -W -f='${Status}' "$id" 2>/dev/null | grep -q "install ok installed"; then
        presentes=$((presentes+1)); log "  [TERMUX ] $nombre ($id)"
      fi
    elif [ -n "$PM_BIN" ] && store_installed "$id"; then
      presentes=$((presentes+1)); log "  [ANDROID] $nombre ($id)"
    fi
  done < <("$PY" - "$INVENTORY" <<'PY'
import json, sys
try:
    d = json.load(open(sys.argv[1], encoding='utf-8'))
except Exception as exc:
    print('#ERROR', exc, file=sys.stderr); raise SystemExit(1)
for a in d.get('apps', []):
    t = a['destino']
    if t.get('auto') and t.get('tipo') in ('termux', 'play', 'fdroid', 'apk') and t.get('id'):
        print(f"{t['tipo']}\t{t['id']}\t{a['nombre']}")
PY
)
  log "Resultado: $presentes de $total candidatos instalados."
  exit 0
fi

# ---------------------------------------------------------------------------
# 3. Planificación: espacio, API, tienda y disponibilidad
# ---------------------------------------------------------------------------
[ -f "$INVENTORY" ] || { echo "No existe el inventario: $INVENTORY" >&2; echo "Genera uno con scripts/generar_inventario.py en el equipo Linux." >&2; exit 1; }
[ -n "$PY" ] || { echo "Se necesita Python en el dispositivo: pkg install python" >&2; exit 1; }

PLAN_TSV="$(mktemp 2>/dev/null || echo /tmp/auto_install_plan.tsv)"
ALL_TSV="$(mktemp 2>/dev/null || echo /tmp/auto_install_all.tsv)"
"$PY" - "$INVENTORY" > "$ALL_TSV" <<'PY'
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8'))
for a in d.get('apps', []):
    t = a['destino']
    if not t.get('auto') or t.get('tipo') not in ('termux', 'play', 'fdroid', 'apk') or not t.get('id'):
        continue
    notas = (t.get('notas') or '').replace('\t', ' ')
    print('\t'.join(str(x) for x in (
        t['tipo'], t['id'], a['nombre'], t.get('mb_estimados', 0),
        t.get('api_minima', 21), t.get('confianza', ''), notas,
    )))
PY

if [ ! -s "$ALL_TSV" ]; then
  echo "El inventario no contiene candidatos auto-instalables." >&2
  exit 1
fi

BUDGET=$((FREE_MB - MIN_FREE_MB))
[ "$BUDGET" -lt 0 ] && BUDGET=0
NEEDED=0
SKIPPED_SPACE=0
SKIPPED_API=0
SKIPPED_STORE=0
SKIPPED_UNAVAILABLE=0
ALREADY=0
CANDIDATES=0
declare -A VISTOS=()

INSTALLED_TERMUX=""
if command -v dpkg-query >/dev/null 2>&1; then
  INSTALLED_TERMUX="$(dpkg-query -W -f='${binary:Package}\n' 2>/dev/null | sort -u)"
fi

: > "$PLAN_TSV"
while IFS=$'\t' read -r tipo id nombre mb api conf notas; do
  [ -n "$id" ] || continue
  clave_destino="$tipo:$id"
  [ -n "${VISTOS[$clave_destino]+x}" ] && continue
  VISTOS[$clave_destino]=1
  CANDIDATES=$((CANDIDATES+1))
  ya=0
  if [ "$tipo" = "termux" ]; then
    printf '%s\n' "$INSTALLED_TERMUX" | grep -qxF "$id" && ya=1
  elif [ -n "$PM_BIN" ]; then
    store_installed "$id" && ya=1
  fi
  if [ "$ya" -eq 1 ]; then
    ALREADY=$((ALREADY+1)); continue
  fi

  if [ -n "$ANDROID_SDK" ] && [ "$api" -gt 0 ] && [ "$api" -gt "$ANDROID_SDK" ]; then
    SKIPPED_API=$((SKIPPED_API+1)); continue
  fi
  case "$tipo" in
    play)   [ "$HAS_PLAY" -eq 1 ] || { SKIPPED_STORE=$((SKIPPED_STORE+1)); continue; } ;;
    fdroid) [ "$HAS_FDROID" -eq 1 ] || { SKIPPED_STORE=$((SKIPPED_STORE+1)); continue; } ;;
  esac
  if [ "$tipo" = "termux" ] && command -v apt-cache >/dev/null 2>&1; then
    if apt-cache policy "$id" 2>/dev/null | grep -q 'Candidate: (none)'; then
      SKIPPED_UNAVAILABLE=$((SKIPPED_UNAVAILABLE+1)); continue
    fi
  fi
  if [ $((NEEDED + mb)) -gt "$BUDGET" ]; then
    SKIPPED_SPACE=$((SKIPPED_SPACE+1)); continue
  fi
  NEEDED=$((NEEDED + mb))
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$tipo" "$id" "$nombre" "$mb" "$api" "$conf" "$notas" >> "$PLAN_TSV"
done < "$ALL_TSV"

mkdir -p "$(dirname "$REPORT")"
{
  log "INFORME DE INSTALACIÓN ANDROID"
  log "================================"
  log "Generado: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  log "Inventario: $INVENTORY"
  log "Destino: $TARGET_PATH (${TOTAL_GB} GB totales, ${FREE_GB} GB libres)"
  log "Espacio utilizable: ${BUDGET} MB (margen ${MIN_FREE_MB} MB)"
  log "Candidatos del inventario: $CANDIDATES"
  log "Ya instalados: $ALREADY"
  log "Descartados por API baja: $SKIPPED_API"
  log "Descartados sin tienda: $SKIPPED_STORE"
  log "Descartados no disponible en repositorio: $SKIPPED_UNAVAILABLE"
  log "Descartados por falta de espacio: $SKIPPED_SPACE"
  log "Espacio estimado necesario: ${NEEDED} MB"
  log ""
  log "PAQUETERÍA TERMUX (se instala con pkg)"
  log "-------------------------------------"
  awk -F '\t' '$1=="termux" {printf "  %-28s %6s MB  %s\n", $2, $4, $3}' "$PLAN_TSV"
  log ""
  log "APLICACIONES ANDROID (requieren confirmación en la tienda)"
  log "--------------------------------------------------------"
  awk -F '\t' '$1!="termux" {printf "  [%-6s] %-38s %6s MB  %s\n", $1, $2, $4, $3}' "$PLAN_TSV"
  log ""
  log "AVISOS"
  log "------"
  log "  - Las apps de Play/F-Droid no se pueden silenciar: Android exige confirmación manual."
  log "  - Los tamaños son estimaciones del catálogo, no valores reales de la tienda."
  log "  - En CPU x86/x86_64 (emulador) algunas apps ARM pueden no estar disponibles."
  log "  - Revisa 'alternativas' y 'notas' en inventory/apps.json antes de instalar."
} > "$REPORT"

log ""
log "Informe escrito en: $REPORT"
log "Paquetes termux listos: $(awk -F '\t' '$1=="termux"' "$PLAN_TSV" | wc -l | tr -d ' ')"
log "Apps de tienda listas:  $(awk -F '\t' '$1!="termux"' "$PLAN_TSV" | wc -l | tr -d ' ')"

if [ "$MODE" != "apply" ]; then
  log "Modo plan: no se ha instalado nada. Usa --apply para ejecutar."
  rm -f "$PLAN_TSV" "$ALL_TSV"
  exit 0
fi

# ---------------------------------------------------------------------------
# 4. Aplicación (sólo con --apply)
# ---------------------------------------------------------------------------
if [ "$ASSUME_YES" -ne 1 ]; then
  printf '¿Continuar con la instalación? [s/N] '
  read -r respuesta || respuesta="n"
  case "$respuesta" in s|S|si|SI|sí|Sí) ;; *) echo "Cancelado."; exit 0 ;; esac
fi

LOGFILE="$ROOT_DIR/inventory/instalacion.log"
PLAY_LINKS="$ROOT_DIR/inventory/play_links.txt"
FDROID_LINKS="$ROOT_DIR/inventory/fdroid_links.txt"
: > "$LOGFILE"; : > "$PLAY_LINKS"; : > "$FDROID_LINKS"

termux_ids="$(awk -F '\t' '$1=="termux" {print $2}' "$PLAN_TSV" | paste -sd ' ' -)"
if [ -n "$termux_ids" ]; then
  if command -v pkg >/dev/null 2>&1; then
    log "Instalando paquetes Termux: $termux_ids"
    # shellcheck disable=SC2086
    pkg install -y $termux_ids 2>&1 | tee -a "$LOGFILE"
  else
    log "AVISO: 'pkg' no disponible; no se instala paquetería Termux."
  fi
fi

opened=0
while IFS=$'\t' read -r tipo id nombre mb api conf notas; do
  case "$tipo" in
    play)
      echo "https://play.google.com/store/apps/details?id=$id  # $nombre" >> "$PLAY_LINKS"
      if [ -n "$AM_BIN" ] && [ "$opened" -lt "$OPEN_LIMIT" ]; then
        $AM_BIN start -a android.intent.action.VIEW -d "market://details?id=$id" >/dev/null 2>&1 && opened=$((opened+1))
      elif [ -n "$URL_OPENER" ] && [ "$opened" -lt "$OPEN_LIMIT" ]; then
        $URL_OPENER "https://play.google.com/store/apps/details?id=$id" >/dev/null 2>&1 && opened=$((opened+1))
      fi
      ;;
    fdroid)
      echo "https://f-droid.org/packages/$id/  # $nombre" >> "$FDROID_LINKS"
      if [ -n "$URL_OPENER" ] && [ "$opened" -lt "$OPEN_LIMIT" ]; then
        $URL_OPENER "https://f-droid.org/packages/$id/" >/dev/null 2>&1 && opened=$((opened+1))
      elif [ -n "$AM_BIN" ] && [ "$opened" -lt "$OPEN_LIMIT" ]; then
        $AM_BIN start -a android.intent.action.VIEW -d "https://f-droid.org/packages/$id/" >/dev/null 2>&1 && opened=$((opened+1))
      fi
      ;;
    apk)
      if [ -n "$OFFLINE_DIR" ] && [ -d "$OFFLINE_DIR" ] && [ -n "$PM_BIN" ]; then
        for apk in "$OFFLINE_DIR"/*.apk; do
          [ -e "$apk" ] || continue
          base="$(basename "$apk" .apk)"
          case "$base" in *"$id"*|"$id"*) $PM_BIN install -r "$apk" 2>&1 | tee -a "$LOGFILE" ;; esac
        done
      fi
      ;;
  esac
done < "$PLAN_TSV"

log "Enlaces guardados en: $PLAY_LINKS y $FDROID_LINKS"
log "Páginas abiertas automáticamente: $opened (límite $OPEN_LIMIT)"
log "Registro: $LOGFILE"
log "Fin. Ejecuta --verify para comprobar el resultado."
rm -f "$PLAN_TSV" "$ALL_TSV"
