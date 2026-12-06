#!/usr/bin/env bash
# Costruisce le immagini del progetto con `.catena/build.sh` (sul runner, nessun token che
# scrive) e le salva in una cartella da passare a pubblica.sh: un tar per servizio e
# `immagini.txt` con le righe `<servizio> <immagine locale>`.
# Senza build.sh non fa niente. In $GITHUB_OUTPUT: prodotte=si|no.
# build.sh riceve VERSIONE, la versione da scrivere nelle immagini: quella data, oppure x.y.z
# dal ramo della release o dell'hotfix (RAMO; servono i tag nel checkout), altrimenti vuota.
# Variabili: REPO_DIR, IMMAGINI_DIR (predefinita $TMP_BASE/immagini), VERSIONE, RAMO.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../comune.sh"
cd "$REPO_DIR" || exit 1
uscita=${GITHUB_OUTPUT:-/dev/stdout}
dir=${IMMAGINI_DIR:-$TMP_BASE/immagini}

if [ ! -f .catena/build.sh ]; then
  log "il progetto non ha .catena/build.sh: niente immagini"
  echo "prodotte=no" >> "$uscita"; exit 0
fi

VERSIONE=${VERSIONE:-$(versione_del_ramo "${RAMO:-}")}
export VERSIONE
log "immagini con la versione «$VERSIONE»"
# Su stdout solo le righe `<servizio> <immagine>`: il resto di build.sh va su stderr
elenco=$(bash .catena/build.sh)
mkdir -p "$dir"; : > "$dir/immagini.txt"
while read -r servizio immagine resto; do
  [ -n "$servizio" ] || continue
  if [[ ! "$servizio" =~ ^[a-z0-9][a-z0-9._-]*$ ]] || [ -z "$immagine" ] || [ -n "$resto" ]; then
    errore "build.sh: riga non valida «$servizio $immagine $resto» (<servizio> <immagine locale>)"; exit 1
  fi
  docker save -o "$dir/$servizio.tar" "$immagine"
  echo "$servizio $immagine" >> "$dir/immagini.txt"
done <<< "$elenco"

if [ -s "$dir/immagini.txt" ]; then echo "prodotte=si" >> "$uscita"; else echo "prodotte=no" >> "$uscita"; fi
