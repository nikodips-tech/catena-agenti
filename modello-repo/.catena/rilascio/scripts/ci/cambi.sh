#!/usr/bin/env bash
# Verifica, primo passo: cosa c'è da controllare (in $GITHUB_OUTPUT) e su quale develop.
# - codice: si | no. Una pull request che non cambia file, o che cambia solo documentazione
#   (chiave `docs`) e .github/, non ha niente da controllare: i passi della verifica si saltano
#   e il job conta come verde. Fuori dalle PR sempre si.
# - base: in $RUNNER_TEMP/base/base lo SHA del develop su cui si verifica (artifact `base`, lo
#   legge unione.sh). Nelle PR è HEAD^1 (HEAD è il merge della PR nella base); in un avvio a
#   mano solo se develop è già dentro il commit verificato.
# Variabili: EVENTO, BASE (la base della PR).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../comune.sh"
cd "$REPO_DIR" || exit 1
uscita=${GITHUB_OUTPUT:-/dev/stdout}
riepilogo=${GITHUB_STEP_SUMMARY:-/dev/null}

mkdir -p "$TMP_BASE/base"
if [ "${EVENTO:-}" = pull_request ]; then
  git rev-parse 'HEAD^1' > "$TMP_BASE/base/base"
elif git merge-base --is-ancestor "origin/$RAMO_SVILUPPO" HEAD 2> /dev/null; then
  git rev-parse "origin/$RAMO_SVILUPPO" > "$TMP_BASE/base/base"
fi

codice=si
if [ "${EVENTO:-}" = pull_request ] && [ -n "${BASE:-}" ]; then
  cambiati=$(git diff --name-only "origin/$BASE...HEAD")
  if [ -z "$cambiati" ]; then
    codice=no
    echo "Nessun file cambiato rispetto a $BASE: niente controlli." >> "$riepilogo"
  elif ! grep -qvP -- "$RE_DOCS|^\.github/" <<< "$cambiati"; then
    codice=no
    echo "Solo documentazione e .github/: niente controlli." >> "$riepilogo"
  fi
fi

echo "codice=$codice" >> "$uscita"
