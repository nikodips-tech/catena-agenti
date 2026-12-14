#!/usr/bin/env bash
# Dopo la chiusura di una pull request (niente Claude). La chiama unione.sh appena ha unito una
# pull request della catena, e il workflow quando una pull request la chiude qualcun altro.
#
# Della catena (ramo `catena/<n>`, `epic/<n>` o `milestone/<n>`, etichetta `catena`):
#   unita   → ordine sull'issue: sotto-issue chiuse, etichette tolte, chiusa (o `in-develop` se
#             è entrata in develop e si chiude in produzione), totale dei consumi; poi la
#             sua epic o la milestone va avanti. Per il ramo di un'epic o di una milestone: si
#             chiude l'epic, o la milestone.
#   chiusa senza unione (l'ha fatto il proprietario) → `fermo`: la catena non riapre da sola un
#             lavoro che è stato scartato.
# Le altre, unite in develop: le issue citate nella descrizione o nei commit (Closes, Fixes,
#   Resolves o Refs #n) ricevono `in-develop` e un commento; le chiude il rilascio. In develop si
#   scrive «Refs #n»: con «Closes #n» GitHub chiuderebbe l'issue da solo.
#
# Uso: chiusa.sh <pr> <ramo> <base> <true|false: unita>. Variabili: GH_TOKEN; APP_TOKEN se c'è
# (senza, la pull request di una milestone la apre la guardia); DA_UNIONE=1 da unione.sh.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"
pr=${1:?}; ramo=${2:?}; base=${3:?}; unita=${4:?}
issue=$(numero_da_ramo "$ramo"); m_ramo=$(milestone_da_ramo "$ramo"); e_ramo=$(epic_da_ramo "$ramo")

# ---------------------------------------------------------------- non è della catena
if [ -z "$issue$m_ramo$e_ramo" ] || ! ha_etichetta "$(dati_numero "$pr")" "$E_PR"; then
  { [ "$unita" = true ] && [ "$base" = "$RAMO_SVILUPPO" ]; } || exit 0
  case "$ramo" in "$RAMO_PRODUZIONE" | riporto/*) exit 0 ;; esac   # issue già in produzione
  numeri=$(gh_r pr view "$pr" --json body,commits \
    --jq '.body + "\n" + ([.commits[] | .messageHeadline + "\n" + .messageBody] | join("\n"))' \
    | grep -oiE '(close[sd]?|fix(e[sd])?|resolve[sd]?|refs?) +#[0-9]+' | grep -oE '[0-9]+$' | sort -un || true)
  for n in $numeri; do
    [ "$(gh api "repos/$GH_REPO/issues/$n" --jq 'select(.pull_request == null) | .state' 2> /dev/null || true)" = open ] || continue
    etichetta_metti "$n" "$E_IN_DEVELOP"
    commenta_testo "$n" "Entrata in \`$RAMO_SVILUPPO\` con la pull request #$pr: va in produzione con la prossima release. Se qualcosa non va, scrivilo qui."
    log "in develop: #$n"
  done
  exit 0
fi

# ---------------------------------------------------------------- della catena
lavoro=${issue:-$pr}
# Chiamata dall'evento: se l'ordine è già fatto (l'ha unita la catena) non c'è più `in-corso`
if [ -z "${DA_UNIONE:-}" ] && ! ha_etichetta "$(dati_numero "$lavoro")" "$E_CORSO"; then
  log "la #$pr è già a posto"; exit 0
fi

if [ "$unita" != true ]; then
  etichetta_togli "$pr" "$E_VAI" "$E_CORSO"
  if [ -n "$e_ramo" ]; then
    etichetta_metti "$e_ramo" "$E_FERMO"
    commenta_testo "$e_ramo" "@$PROPRIETARIO la pull request #$pr è stata chiusa senza unirla: mi fermo qui. Il ramo \`$ramo\` resta. Se manca qualcosa aggiungi una casella o correggi il testo dell'epic, poi scrivi un commento qui per ripartire." fermo
    exit 0
  fi
  [ -n "$issue" ] || exit 0
  etichetta_metti "$issue" "$E_FERMO"
  commenta_testo "$issue" "@$PROPRIETARIO la pull request #$pr è stata chiusa senza unirla: mi fermo qui. Il ramo \`$ramo\` resta. Per ripartire scrivi un commento con cosa non andava." fermo
  exit 0
fi

etichetta_togli "$pr" "$E_VAI" "$E_CORSO"
if [ -n "$e_ramo" ]; then
  etichetta_togli "$e_ramo" "$E_VAI"
  commenta_testo "$e_ramo" "Epic unita in \`$base\` con la pull request #$pr." unita
  gh_r issue close "$e_ramo" --reason completed > /dev/null || true
  commenta_testo "$pr" "Epic #$e_ramo unita in \`$base\` e chiusa." unita
  exit 0
fi
if [ -n "$m_ramo" ]; then
  gh_r api -X PATCH "repos/$GH_REPO/milestones/$m_ramo" -f state=closed --silent || true
  commenta_testo "$pr" "Milestone unita in \`$base\` e chiusa." unita
  exit 0
fi

# Un task: le sotto-issue rimaste aperte si chiudono con lui
for s in $(gh api "repos/$GH_REPO/issues/$issue/sub_issues" --jq '.[] | select(.state == "open") | .number' 2> /dev/null || true); do
  gh_r issue close "$s" --reason completed --comment "Chiusa con la #$issue (pull request #$pr)." > /dev/null || true
done
etichetta_togli "$issue" "$E_VAI" "$E_CORSO" "$E_DOMANDA" "$E_FERMO"
m=$(milestone_da_ramo "$base")
tot=$(consumo_totale "$issue" || true); [ -z "$tot" ] || tot=" _In tutto: ${tot}._"
if [ -z "$m" ] && [ "$base" = "$RAMO_SVILUPPO" ] && [ "$(cfg chiudi_issue unione)" = produzione ]; then
  etichetta_metti "$issue" "$E_IN_DEVELOP"
  commenta_testo "$issue" "Unita in \`$base\` con la pull request #$pr. Resta aperta finché non va in produzione: se qualcosa non va, scrivilo qui.$tot" unita
else
  commenta_testo "$issue" "Unita in \`$base\` con la pull request #$pr.$tot" unita
  gh_r issue close "$issue" --reason completed > /dev/null || true
fi
# Il task di un'epic: l'epic va avanti (casella spuntata, task dopo o pull request finale)
e=$(epic_di "$(gh_r api "repos/$GH_REPO/issues/$issue" --jq '.body // ""' || true)")
if [ -n "$e" ]; then
  epic_avanti "$e" "$issue" > /dev/null || log "epic $e: non sono riuscita a mandarla avanti, ci riprova la guardia"
  exit 0
fi
[ -n "$m" ] || exit 0

# La milestone va avanti: il task dopo, o la sua pull request verso develop
if [ -z "${APP_TOKEN:-}" ]; then
  log "milestone $m: senza il token della App la manda avanti la guardia"
  exit 0
fi
fatto=$(milestone_avanti "$m" "$issue") || log "milestone $m: non sono riuscita a mandarla avanti, ci riprova la guardia"
case "$fatto" in
  "pr "*) commenta_testo "$issue" "Era l'ultimo task della milestone: #${fatto#pr } porta \`$base\` in \`$RAMO_SVILUPPO\`." nota ;;
esac
