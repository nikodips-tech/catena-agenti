#!/usr/bin/env bash
# Produzione: le immagini della versione, senza ricostruirle (niente codice del progetto).
# Uso: produzione.sh prepara | promuovi
# - prepara: il tag VERSIONE deve stare su master. Le immagini sono state pubblicate dalla verifica
#   della release con `sha-<testa della release>`, il secondo genitore del merge del tag: se
#   l'indice `catena-indice:sha-<testa>` (pubblica.sh) c'è, si riusano; altrimenti vanno costruite
#   dal commit del tag. Senza .catena/deploy.sh non si fa niente. In $GITHUB_OUTPUT: deploy=si|no,
#   build=si|no, testa (il commit del tag `sha-…` delle immagini; vuoto se il progetto non ha
#   .catena/build.sh).
# - promuovi: aggiunge il tag VERSIONE alle immagini `sha-<TESTA>` (docker buildx imagetools
#   create, senza ricostruire). In $GITHUB_OUTPUT: riferimenti = righe `<servizio> <riferimento>`.
# Variabili: REPO_DIR (checkout completo del tag, per prepara), GH_TOKEN (packages: read per
# prepara, write per promuovi), GH_REPO, VERSIONE, TESTA (per promuovi).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../comune.sh"
cd "$REPO_DIR" || exit 1
uscita=${GITHUB_OUTPUT:-/dev/stdout}
riepilogo=${GITHUB_STEP_SUMMARY:-/dev/null}
registro="ghcr.io/$(tr '[:upper:]' '[:lower:]' <<< "$GH_REPO")"
[[ "${VERSIONE:-}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { errore "versione non valida: ${VERSIONE:-}"; exit 1; }

trap 'docker logout ghcr.io > /dev/null 2>&1 || true' EXIT
accedi() { printf '%s' "$GH_TOKEN" | docker login ghcr.io -u "${GITHUB_ACTOR:-catena}" --password-stdin > /dev/null; }

# servizi_di <commit>: i servizi dell'indice `sha-<commit>`; vuoto se l'indice non c'è
servizi_di() {
  local indice="$registro/catena-indice:sha-$1"
  docker pull -q "$indice" > /dev/null 2>&1 || return 0
  docker image inspect --format '{{index .Config.Labels "catena.servizi"}}' "$indice"
}

prepara() {
  local commit testa="" build=no deploy=no
  commit=$(git rev-parse "refs/tags/$VERSIONE^{commit}") || { errore "il tag $VERSIONE non esiste"; exit 1; }
  git merge-base --is-ancestor "$commit" "origin/$RAMO_PRODUZIONE" \
    || { errore "il tag $VERSIONE non sta su $RAMO_PRODUZIONE: non si mette in produzione"; exit 1; }
  if [ -f .catena/deploy.sh ]; then
    deploy=si
    if [ -f .catena/build.sh ]; then
      testa=$commit build=si
      # Il merge commit della PR: la testa della release è il suo secondo genitore
      if [ "$(git rev-list --parents -n 1 "$commit" | wc -w)" -ge 3 ]; then
        accedi
        if [ -n "$(servizi_di "$(git rev-parse "$commit^2")")" ]; then testa=$(git rev-parse "$commit^2") build=no; fi
      fi
    fi
  else
    echo "Il progetto non ha .catena/deploy.sh: niente produzione per $VERSIONE." >> "$riepilogo"
  fi
  if [ "$build" = si ]; then echo "$VERSIONE: immagini da costruire dal tag." >> "$riepilogo"
  elif [ -n "$testa" ]; then echo "$VERSIONE: immagini di sha-$testa già nel registry." >> "$riepilogo"; fi
  { echo "deploy=$deploy"; echo "build=$build"; echo "testa=$testa"; } >> "$uscita"
}

promuovi() {
  local servizi s righe=""
  [[ "${TESTA:-}" =~ ^[0-9a-f]{40}$ ]] || { errore "commit delle immagini non valido: ${TESTA:-}"; exit 1; }
  accedi
  servizi=$(servizi_di "$TESTA")
  [ -n "$servizi" ] || { errore "nessuna immagine sha-$TESTA nel registry"; exit 1; }
  for s in $servizi; do
    docker buildx imagetools create -t "$registro/$s:$VERSIONE" "$registro/$s:sha-$TESTA" >&2
    righe+="$s $registro/$s:$VERSIONE"$'\n'
  done
  { echo "riferimenti<<FINE"; printf '%s' "$righe"; echo "FINE"; } >> "$uscita"
}

case "${1:-}" in
  prepara) prepara ;;
  promuovi) promuovi ;;
  *) echo "uso: produzione.sh prepara | promuovi" >&2; exit 2 ;;
esac
