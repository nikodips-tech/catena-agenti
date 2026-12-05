#!/usr/bin/env bash
# Pubblica nel registry le immagini salvate da immagini.sh: docker load, tag
# ghcr.io/<proprietario>/<repo>/<servizio>:<tag> (minuscolo) e push. Non esegue niente del
# progetto. Stampa su stdout le righe `<servizio> <riferimento nel registry>`.
# In più pubblica `catena-indice:<tag>`, un'immagine vuota con l'elenco dei servizi nell'etichetta
# `catena.servizi`: la produzione ci legge quali immagini riusare (produzione.sh).
# Uso: pubblica.sh <cartella> <tag>   (es. pubblica.sh "$RUNNER_TEMP/immagini" sha-<commit>)
# Variabili: GH_TOKEN (con packages: write), GH_REPO.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../comune.sh"
dir=$1 tag=$2
[ -s "$dir/immagini.txt" ] || { log "nessuna immagine da pubblicare in $dir"; exit 0; }
registro="ghcr.io/$(tr '[:upper:]' '[:lower:]' <<< "$GH_REPO")"

trap 'docker logout ghcr.io > /dev/null 2>&1 || true' EXIT
printf '%s' "$GH_TOKEN" | docker login ghcr.io -u "${GITHUB_ACTOR:-catena}" --password-stdin > /dev/null
servizi=""
while read -r servizio immagine; do
  riferimento="$registro/$servizio:$tag"
  docker load -q -i "$dir/$servizio.tar" >&2
  docker tag "$immagine" "$riferimento"
  docker push -q "$riferimento" >&2
  echo "$servizio $riferimento"
  servizi+="${servizi:+ }$servizio"
done < "$dir/immagini.txt"

indice="$registro/catena-indice:$tag"
printf 'FROM scratch\nLABEL catena.servizi="%s"\n' "$servizi" | docker build -q -t "$indice" - >&2
docker push -q "$indice" >&2
