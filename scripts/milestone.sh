#!/usr/bin/env bash
# Milestone (niente Claude, docs/milestone.md): i task di una milestone tornano nel ramo
# milestone/<n>, che entra in develop una volta sola, a milestone finita.
#   prepara <issue>  all'avvio (avvio.yml, App): crea il ramo da develop, oppure ci porta develop
#                    (merge lato server) se nessuna PR è aperta verso il ramo. Un conflitto qui
#                    non ferma niente: lo risolve la fine della milestone
#   avanti <issue>   dopo l'unione di un task nel ramo (unione.sh, App): `auto` al prossimo task
#                    aperto della milestone; se non ce ne sono, la PR del ramo verso develop
# Variabili: APP_TOKEN (App), GH_TOKEN (token di Actions: legge le issue).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"
azione=$1 issue=$2

tipo=$(tipo_issue "$(pf_issue_etichette "$issue")")
[ "$tipo" = task ] || exit 0
m=$(milestone_di "$issue"); [ -n "$m" ] || exit 0
ramo=$(ramo_milestone "$m")

case "$azione" in
  prepara)
    if ! pf_ramo_esiste "$ramo"; then
      pf_ramo_crea "$ramo" "$RAMO_SVILUPPO"
      log "milestone $m: creato $ramo da $RAMO_SVILUPPO"
    elif [ -z "$(pf_pr_aperte_verso "$ramo")" ]; then
      log "milestone $m: $RAMO_SVILUPPO in $ramo: $(pf_ramo_unisci "$ramo" "$RAMO_SVILUPPO" || echo errore)"
    fi ;;

  avanti)
    # I task aperti della milestone (i sotto-task non contano)
    aperti=$(pf_milestone_issue "$m" open | jq --arg s "$E_SOTTOTASK" '[.[] | select(.etichette | index($s) | not)]')
    if [ "$(jq length <<< "$aperti")" -gt 0 ]; then
      # La milestone va avanti da sola: `auto` al primo task che non ce l'ha e non è fermo.
      # L'etichetta del token di Actions non avvia workflow: lo avvia la coda, subito dopo
      prossimo=$(jq -r --arg a "$E_AUTO" --arg h "$E_TURN_HUMAN" \
        '[.[] | select((.etichette | index($a) | not) and (.etichette | index($h) | not) and (any(.etichette[]; startswith("turn-")) | not))] | first | .numero // empty' <<< "$aperti")
      [ -z "$prossimo" ] || { pf_etichetta_aggiungi "$prossimo" "$E_AUTO"; log "milestone $m: auto alla #$prossimo"; }
      exit 0
    fi
    # Milestone finita: la PR verso develop, con merge commit (unione.sh)
    pr=$(pf_pr_aperta "$ramo" "$RAMO_SVILUPPO" | jq -r '.numero // empty')
    if [ -z "$pr" ]; then
      dati=$(pf_milestone "$m")
      { printf 'Milestone **%s**: tutti i task sono uniti nel ramo `%s`.\n\n' "$(jq -r .titolo <<< "$dati")" "$ramo"
        pf_milestone_issue "$m" closed | jq -r '.[] | "- #\(.numero) \(.titolo)"'
        printf '\nA verifica verde si unisce da sola in `%s` con un merge commit; la milestone si chiude.\n\nAperta dalla catena di agenti.\n' "$RAMO_SVILUPPO"
      } > "$TMP_BASE/corpo.md"
      pr=$(pf_pr_apri "$ramo" "$RAMO_SVILUPPO" "$(titolo_squash "$(jq -r .titolo <<< "$dati")" task)" "$TMP_BASE/corpo.md" "$E_TASK,$E_UNIONE")
    fi
    pf_commenta_testo "$issue" "Era l'ultimo task della milestone: #$pr porta \`$ramo\` in \`$RAMO_SVILUPPO\`." ;;

  *) errore "azione sconosciuta: $azione"; exit 2 ;;
esac
