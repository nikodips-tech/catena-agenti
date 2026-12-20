#!/usr/bin/env bash
# La guardia (niente Claude): a orario, e alla fine di ogni lavoro e di ogni unione. Guarda lo
# stato su GitHub e manda avanti quello che è fermo senza motivo. È la rete di sicurezza: un job
# morto, un evento perso o un errore di GitHub non fermano la catena, al più la ritardano.
#   - le analisi (etichetta `analisi`) ferme senza motivo ripartono: non stanno nella coda dello
#     sviluppo, si guardano anche mentre un lavoro è in corso;
#   - le pull request dirette (`unione-automatica`) passano da unione.sh: anche loro fuori dalla
#     coda. Un rilancio della verifica fatto con il token di Actions può non far partire il
#     `workflow_run` (vale per gli eventi di quel token): il suo esito lo raccoglie qui;
#   - se un lavoro è in corso o in coda, non tocca altro;
#   - l'issue `in-corso` (una sola): in pausa per il limite → aspetta l'ora scritta; con una pull
#     request aperta → unione.sh (verde: unisce; rossa: rilancia i job falliti la prima volta,
#     poi agente; assente: rilancia); senza → agente;
#   - nessuna in corso: parte la più vecchia con `vai`; se non ce n'è, manda avanti le milestone
#     già avviate rimaste a metà (task dopo, o pull request verso develop).
# `domanda` e `fermo` aspettano il proprietario e non tengono la coda.
#
# Variabili: GH_TOKEN (Actions), APP_TOKEN (App, per l'unione).
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"

# Le analisi: fuori dalla coda. Ferma senza motivo = non aspetta il proprietario né il limite
# di Claude e non ha un'esecuzione viva. Il tetto dei rilanci lo tiene analisi.sh
for a in $(gh_r api --paginate "repos/$GH_REPO/issues?state=open&labels=$E_ANALISI&per_page=100" \
    --jq ".[] | select(.pull_request == null) | select([.labels[].name] | (index(\"$E_DOMANDA\") or index(\"$E_FERMO\") or index(\"$E_CORSO\")) | not) | .number" || true); do
  dopo=$(pausa_fino "$a")
  if [ -n "$dopo" ] && [ "$(adesso)" -lt "$dopo" ]; then continue; fi
  [ "$(analisi_attive "$a")" -eq 0 ] || continue
  avvia_analisi "$a" || true
done

for p in $(gh_r api --paginate "repos/$GH_REPO/issues?state=open&labels=$E_UNIONE&per_page=100" \
    --jq '.[] | select(.pull_request != null) | .number' || true); do
  bash "$MOTORE/unione.sh" pr "$p" || true
done

attivi=$(lavori_attivi)
[ "$attivi" -eq 0 ] || { log "guardia: $attivi lavori attivi, non tocco niente"; exit 0; }

# Issue e pull request aperte con un'etichetta, senza quelle che aspettano il proprietario o
# l'analisi
aperte_con() {
  gh_r api --paginate "repos/$GH_REPO/issues?state=open&labels=$1&per_page=100" \
    --jq '.[] | {numero: .number, pr: (.pull_request != null), etichette: [.labels[].name]}' | jq -s --arg d "$E_DOMANDA" --arg f "$E_FERMO" --arg s "$E_SOTTOTASK" --arg a "$E_ANALISI" --arg e "$E_EPIC" \
    '[.[] | select((.etichette | index($d) | not) and (.etichette | index($f) | not) and (.etichette | index($s) | not) and (.etichette | index($a) | not) and (.etichette | index($e) | not))] | sort_by(.numero)'
}

corrente=$(aperte_con "$E_CORSO" | jq -c 'first // empty')
if [ -z "$corrente" ]; then
  prossima=$(aperte_con "$E_VAI" | jq -r 'first | .numero // empty')
  if [ -n "$prossima" ]; then avvia_lavoro "$prossima"; exit 0; fi
  # Le epic con il via: spunta i task finiti, crea o avvia il prossimo, o apre la pull request finale
  for ep in $(gh_r api --paginate "repos/$GH_REPO/issues?state=open&labels=$E_EPIC,$E_VAI&per_page=100" \
      --jq '.[] | select(.pull_request == null) | .number' || true); do
    fatto=$(epic_avanti "$ep") || continue
    case "$fatto" in
      "task "*) avvia_lavoro "${fatto#task }"; exit 0 ;;
      "pr "*) GUARDIA_GIRO=1 exec bash "$0" ;;
    esac
  done
  # Niente in corso e niente in coda: una milestone già avviata (ha il suo ramo) può essere
  # rimasta a metà, se il passaggio al task dopo o alla pull request verso develop è saltato
  for m in $(gh_r api --paginate "repos/$GH_REPO/milestones?state=open&per_page=100" --jq '.[] | select(.closed_issues > 0) | .number' || true); do
    ramo_esiste "$(ramo_milestone "$m")" || continue
    # Un task che aspetta il proprietario (o già avviato) tiene ferma la sua milestone
    in_attesa=$(gh_r api --paginate "repos/$GH_REPO/issues?milestone=$m&state=open&per_page=100" \
      --jq '.[] | select(.pull_request == null) | .labels[].name' | grep -cxE "$E_VAI|$E_CORSO|$E_DOMANDA|$E_FERMO" || true)
    [ "${in_attesa:-0}" -eq 0 ] || continue
    fatto=$(milestone_avanti "$m") || continue
    case "$fatto" in
      "task "*) avvia_lavoro "${fatto#task }"; exit 0 ;;
      "pr "*) exit 0 ;;
    esac
  done
  log "guardia: niente da fare"
  exit 0
fi

n=$(jq -r .numero <<< "$corrente")
dopo=$(pausa_fino "$n")
if [ -n "$dopo" ] && [ "$(adesso)" -lt "$dopo" ]; then
  log "guardia: la #$n aspetta il limite di Claude fino al $(quando "$dopo")"
  exit 0
fi
if [ "$(jq -r .pr <<< "$corrente")" = true ]; then pr=$n; else pr=$(pr_del_ramo "$(ramo_di "$n")" | jq -r '.numero // empty'); fi
if [ -n "$pr" ]; then
  rm -f "$TMP_BASE/catena-unita"
  DA_GUARDIA=1 bash "$MOTORE/unione.sh" pr "$pr"
  # Unita: subito un altro giro, per il task dopo o per la pull request della milestone
  if [ -e "$TMP_BASE/catena-unita" ] && [ -z "${GUARDIA_GIRO:-}" ]; then GUARDIA_GIRO=1 exec bash "$0"; fi
else
  avvia_lavoro "$n"
fi
