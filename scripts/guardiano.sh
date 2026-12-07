#!/usr/bin/env bash
# Il guardiano (a orario, niente Claude): se nessuna esecuzione della catena è attiva e una
# issue è in corso (un `turn-*` diverso da turn-human) da troppo senza novità (un workflow morto
# per timeout o per un errore di GitHub), la fa ripartire dal punto giusto, leggendo lo stato dai
# commenti e dal ramo. Un'issue in pausa per il limite di Claude (ultimo commento T_LIMITE)
# riparte dopo l'ora scritta lì, non prima e senza aspettare la soglia. Se non c'è niente in
# corso, avvia la coda.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"
soglia=$(cfg guardiano_minuti 90)

attive=$(( $(pf_esecuzioni_attive) - 1 ))   # meno questa
[ "$attive" -le 0 ] || { log "guardiano: $attive esecuzioni attive, non tocco niente"; exit 0; }

adesso=$(date -u +%s)
issue=""; motivo=""
while IFS=$'\t' read -r numero aggiornata; do
  [ -n "$numero" ] || continue
  dopo=$(limite_ripresa "$numero")
  if [ -n "$dopo" ]; then
    if [ "$adesso" -ge "$dopo" ]; then issue=$numero; motivo="il limite di utilizzo di Claude è passato."; break; fi
    log "guardiano: la #$numero aspetta il limite di Claude fino al $(date -u -d "@$dopo" '+%d/%m %H:%M UTC')"
  elif [ $(( (adesso - $(date -u -d "$aggiornata" +%s)) / 60 )) -gt "$soglia" ]; then
    issue=$numero; motivo="nessuna esecuzione attiva e nessuna novità da più di $soglia minuti."; break
  fi
done < <(issue_in_corso | jq -r 'sort_by(.numero) | .[] | "\(.numero)\t\(.aggiornata)"')

if [ -n "$issue" ]; then
  pf_commenta_testo "$issue" "Ripresa automatica: $motivo"
  # Senza turno l'avvio non la scambia per un doppio avvio e riparte dal punto giusto
  turno "$issue" ""
  passo avvio "$issue"
  exit 0
fi
bash "$CATENA/scripts/coda.sh"
