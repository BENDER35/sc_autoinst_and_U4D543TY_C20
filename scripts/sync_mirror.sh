#!/usr/bin/env bash
# sync_mirror.sh — Sincronización bidireccional GitHub <-> GitLab.
#
# Se usa tanto desde GitHub Actions como desde GitLab CI. No depende de tokens
# escritos en el repo: se leen de GH_TOKEN / GL_TOKEN (o de las variables de
# entorno proporcionadas por la CI).
#
# Política de conflictos: gana la versión con commit más reciente para ese
# fichero. Cada commit generado lleva la marca "[skip mirror]" para no provocar
# bucles entre plataformas.
#
# Variables opcionales:
#   GH_REMOTE / GL_REMOTE  URLs (o rutas locales) de los remotos
#   SYNC_BRANCH            rama a sincronizar (por defecto main)
#   SYNC_REASON            push | schedule | manual (informativo)

set -euo pipefail

BRANCH="${SYNC_BRANCH:-main}"
REASON="${SYNC_REASON:-manual}"
GH_URL="${GH_REMOTE:-https://x-access-token:${GH_TOKEN:-}@github.com/BENDER35/sc_autoinst_and_U4D543TY_C20.git}"
GL_URL="${GL_REMOTE:-https://oauth2:${GL_TOKEN:-}@gitlab.com/BENDER_5000/sc_autoinst_and_U4D543TY_C20.git}"

command -v git >/dev/null 2>&1 || { echo "git no disponible" >&2; exit 1; }
[ -n "${GH_TOKEN:-}" ] || [ -n "${GH_REMOTE:-}" ] || { echo "Falta GH_TOKEN" >&2; exit 1; }
[ -n "${GL_TOKEN:-}" ] || [ -n "${GL_REMOTE:-}" ] || { echo "Falta GL_TOKEN" >&2; exit 1; }

git config user.name "${GIT_USER_NAME:-Mirror Bot}"
git config user.email "${GIT_USER_EMAIL:-mirror@users.noreply.github.com}"

restore_remote() {
  if git remote get-url "$1" >/dev/null 2>&1; then
    git remote set-url "$1" "$2"
  else
    git remote add "$1" "$2"
  fi
}
restore_remote github "$GH_URL"
restore_remote gitlab "$GL_URL"

echo "[mirror] motivo=$REASON rama=$BRANCH"
git fetch --no-tags --quiet github "+refs/heads/*:refs/remotes/github/*"
git fetch --no-tags --quiet gitlab "+refs/heads/*:refs/remotes/gitlab/*"

if ! git rev-parse --verify -q "github/$BRANCH" >/dev/null; then
  echo "[mirror] No existe github/$BRANCH; no hay nada que sincronizar."
  exit 0
fi
if ! git rev-parse --verify -q "gitlab/$BRANCH" >/dev/null; then
  echo "[mirror] No existe gitlab/$BRANCH; empujando desde GitHub."
  git push gitlab "refs/remotes/github/$BRANCH:refs/heads/$BRANCH"
  exit 0
fi

git checkout -q -B "$BRANCH" "github/$BRANCH"
GH_HEAD="$(git rev-parse "github/$BRANCH")"
GL_HEAD="$(git rev-parse "gitlab/$BRANCH")"

if [ "$GH_HEAD" = "$GL_HEAD" ]; then
  echo "[mirror] Repositorios ya iguales en $GH_HEAD"
  exit 0
fi

if git merge-base --is-ancestor "$GL_HEAD" "$GH_HEAD"; then
  echo "[mirror] GitHub -> GitLab (GitLab estaba rezagado)"
  git push gitlab "refs/remotes/github/$BRANCH:refs/heads/$BRANCH"
  exit 0
fi

if git merge-base --is-ancestor "$GH_HEAD" "$GL_HEAD"; then
  echo "[mirror] GitLab -> GitHub (GitHub estaba rezagado)"
  git push github "refs/remotes/gitlab/$BRANCH:refs/heads/$BRANCH"
  exit 0
fi

echo "[mirror] Historiales divergentes: fusionando con resolución por fecha"
if ! git merge --no-edit --no-ff "gitlab/$BRANCH" -m "merge: sincronización de mirror [skip mirror]"; then
  conflictos="$(git diff --name-only --diff-filter=U)"
  [ -n "$conflictos" ] || { echo "[mirror] Falló la fusión sin conflictos visibles" >&2; exit 1; }
  while IFS= read -r fichero; do
    [ -n "$fichero" ] || continue
    t_gh="$(git log -1 --format=%ct "github/$BRANCH" -- "$fichero" 2>/dev/null || echo 0)"
    t_gl="$(git log -1 --format=%ct "gitlab/$BRANCH" -- "$fichero" 2>/dev/null || echo 0)"
    if [ "${t_gl:-0}" -gt "${t_gh:-0}" ]; then
      echo "[mirror] conflicto: $fichero -> versión GitLab (más reciente)"
      git checkout --theirs -- "$fichero"
    else
      echo "[mirror] conflicto: $fichero -> versión GitHub (más reciente)"
      git checkout --ours -- "$fichero"
    fi
    git add -- "$fichero"
  done <<< "$conflictos"
  git -c core.editor=true commit --no-edit \
    -m "merge: sincronización de mirror (conflictos por fecha) [skip mirror]"
fi

# La fusión puede incluir cambios de ambos lados: actualizamos los dos remotos.
git push github "refs/heads/$BRANCH:refs/heads/$BRANCH"
git push gitlab "refs/heads/$BRANCH:refs/heads/$BRANCH"

echo "[mirror] Sincronizado. HEAD=$(git rev-parse "$BRANCH")"
