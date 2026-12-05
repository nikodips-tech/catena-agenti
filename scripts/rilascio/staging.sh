#!/usr/bin/env bash
# Staging, la decisione (niente codice del progetto, solo git e file): in $GITHUB_OUTPUT
# costruisci=si|no (build, pubblicazione e `deploy.sh staging`) e spegni=si|no (`deploy.sh spegni
# staging`). Senza .catena/deploy.sh non c'è staging.
# - push in develop (EVENTO=sviluppo), staging acceso (chiave `staging` o variabile
#   CATENA_STAGING): se develop ha commit che master non ha (merge esclusi) e il push non tocca
#   solo documentazione e .github/ si costruisce; se non ne ha, si spegne;
# - a mano (EVENTO=manuale): AZIONE staging-accendi costruisce sempre, staging-spegni spegne;
#   solo dal ramo di sviluppo (deploy.sh riceve i segreti).
# Variabili: REPO_DIR (checkout completo), EVENTO, AZIONE, RAMO (ramo del run), PRIMA (commit prima del
# push), VARIABILI.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../comune.sh"
cd "$REPO_DIR" || exit 1
uscita=${GITHUB_OUTPUT:-/dev/stdout}
riepilogo=${GITHUB_STEP_SUMMARY:-/dev/null}
costruisci=no spegni=no

fine() {
  echo "costruisci=$costruisci" >> "$uscita"
  echo "spegni=$spegni" >> "$uscita"
  exit 0
}

if [ "${EVENTO:-}" = manuale ] && [ "${RAMO:-}" != "$RAMO_SVILUPPO" ]; then
  errore "lo staging si avvia a mano solo da $RAMO_SVILUPPO (il run è su ${RAMO:-?})"; exit 1
fi
if [ ! -f .catena/deploy.sh ]; then
  echo "Il progetto non ha .catena/deploy.sh: niente staging." >> "$riepilogo"; fine
fi

case "${EVENTO:-}:${AZIONE:-}" in
  manuale:staging-accendi) costruisci=si ;;
  manuale:staging-spegni) spegni=si ;;
  sviluppo:*)
    if ! staging_enabled; then
      echo "Staging spento (chiave staging o variabile CATENA_STAGING)." >> "$riepilogo"; fine
    fi
    in_piu=$(git log --no-merges --format=%H -n 1 "origin/$RAMO_PRODUZIONE..HEAD")
    if [ -z "$in_piu" ]; then
      spegni=si
      echo "$RAMO_SVILUPPO non ha commit in più di $RAMO_PRODUZIONE: staging da spegnere." >> "$riepilogo"
    elif [ -z "${PRIMA:-}" ] || [[ "$PRIMA" =~ ^0+$ ]] || ! git cat-file -e "$PRIMA^{commit}" 2> /dev/null; then
      costruisci=si
    else
      cambiati=$(git diff --name-only "$PRIMA" HEAD)
      if grep -qvP -- "$RE_DOCS|^\.github/" <<< "$cambiati"; then
        costruisci=si
      else
        echo "Il push tocca solo documentazione e .github/: lo staging resta com'è." >> "$riepilogo"
      fi
    fi ;;
  *) errore "evento non previsto: ${EVENTO:-}:${AZIONE:-}"; exit 1 ;;
esac
fine
