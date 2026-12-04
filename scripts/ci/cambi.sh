#!/usr/bin/env bash
# CI, job `cambi`: cosa c'è da controllare, per gli altri job (in $GITHUB_OUTPUT).
# - codice: si | no. Una pull request che non cambia file, o che cambia solo documentazione
#   (chiave `docs`) e .github/, non accende lint, tipi, test, test-db e migrazioni (job
#   saltati, che contano come verdi) e salta i passi di build. Fuori dalle PR sempre si: il
#   push in develop ricontrolla tutto, ed è quello che dà i check alla PR di release.
# - lint, tipi, test, test_db: si se c'è codice e il controllo è configurato in .catena.yml.
# - immagini: la matrice JSON delle immagini da costruire, da `immagini`
#   ("<servizio>=<dockerfile> …") o da `dockerfile` (servizio: la cartella del Dockerfile);
#   [] se il progetto non ha immagini.
# Variabili: EVENTO, BASE (la base della PR).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../comune.sh"
cd "$REPO_DIR" || exit 1
uscita=${GITHUB_OUTPUT:-/dev/stdout}
riepilogo=${GITHUB_STEP_SUMMARY:-/dev/null}

codice=si
if [ "${EVENTO:-}" = pull_request ] && [ -n "${BASE:-}" ]; then
  # HEAD è il merge della PR nella base: i file che l'unione cambierebbe
  cambiati=$(git diff --name-only "origin/$BASE...HEAD")
  if [ -z "$cambiati" ]; then
    codice=no
    echo "Nessun file cambiato rispetto a $BASE: niente controlli." >> "$riepilogo"
  elif ! grep -qvP -- "$RE_DOCS|^\.github/" <<< "$cambiati"; then
    codice=no
    echo "Solo documentazione e .github/: niente controlli." >> "$riepilogo"
  fi
fi

immagini=$(cfg immagini)
dockerfile=$(cfg dockerfile)
if [ -z "$immagini" ] && [ -n "$dockerfile" ]; then
  cartella=$(dirname "$dockerfile")
  servizio=$(basename "$cartella"); [ "$cartella" != . ] || servizio=app
  immagini="$servizio=$dockerfile"
fi
matrice="[]"
for voce in $immagini; do
  [[ "$voce" =~ ^[a-z0-9-]+=[A-Za-z0-9._/-]+$ ]] || { errore ".catena.yml: immagine non valida «$voce» (<servizio>=<dockerfile>)"; exit 1; }
  servizio=${voce%%=*}; file=${voce#*=}
  [ -f "$file" ] || { errore ".catena.yml: il Dockerfile $file non esiste"; exit 1; }
  matrice=$(jq -c --arg s "$servizio" --arg f "$file" --arg c "$(dirname "$file")" '. + [{servizio: $s, file: $f, context: $c}]' <<< "$matrice")
done

{
  echo "codice=$codice"
  for c in lint tipi test test_db; do
    if [ "$codice" = si ] && [ -n "$(cfg "$c")" ]; then echo "$c=si"; else echo "$c=no"; fi
  done
  echo "immagini=$matrice"
} >> "$uscita"
