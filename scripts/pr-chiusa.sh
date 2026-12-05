#!/usr/bin/env bash
# Una pull request chiusa (niente Claude).
# - Della catena (unita a mano, o chiusa senza unione): si fa ordine sull'issue, si cancella il
#   ramo e si avvia la coda. Senza questo passo il turno resterebbe per sempre e la coda si
#   fermerebbe.
# - Unita in develop, di altri rami: le issue citate nella descrizione o nei commit (Closes,
#   Fixes, Resolves o Refs #N) ricevono un commento e `in-develop`; restano aperte, le chiude
#   tag-master al rilascio. Si salta il riporto di master in develop (porta issue già in
#   produzione); i rami della catena (issue-N) li segue l'unione. In develop si scrive "Refs #N":
#   con "Closes #N" GitHub chiuderebbe l'issue da solo.
# Variabili: PR, RAMO, BASE, UNITA (true|false).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"
issue=$(issue_da_ramo "$RAMO")

# in_develop: le issue citate dalla PR unita in develop
in_develop() {
  local testo numeri n
  testo=$(gh pr view "$PR" -R "$GH_REPO" --json body,commits \
    -q '.body + "\n" + ([.commits[] | .messageHeadline + "\n" + .messageBody] | join("\n"))')
  numeri=$(grep -oiE '(close[sd]?|fix(e[sd])?|resolve[sd]?|refs?) +#[0-9]+' <<< "$testo" | grep -oE '[0-9]+$' | sort -un || true)
  [ -z "$numeri" ] || gh label create "$E_IN_DEVELOP" -R "$GH_REPO" --color 0075CA \
    --description "In develop: si chiude quando va in produzione" > /dev/null 2>&1 || true
  for n in $numeri; do
    [ "$(gh issue view "$n" -R "$GH_REPO" --json state -q .state 2> /dev/null || true)" = OPEN ] || continue
    gh issue edit "$n" -R "$GH_REPO" --add-label "$E_IN_DEVELOP" > /dev/null
    gh issue comment "$n" -R "$GH_REPO" --body \
      "Entrata in $RAMO_SVILUPPO con la pull request #$PR: va in produzione con la prossima release. Se qualcosa non va, scrivilo qui."
    echo "in develop: #$n"
  done
}

if [ -n "$issue" ]; then
  if [ "$UNITA" = true ]; then
    # Unita dall'unione automatica: ha già fatto lei. Unita a mano: come l'unione
    ultimo=$(pf_issue_commenti "$issue" | jq -r 'last | .corpo // ""')
    [[ "$ultimo" == "Unita in"* ]] || issue_unita "$issue" "$BASE" "Unita in \`$BASE\` dalla pull request #$PR."
    pf_ramo_cancella "$RAMO"
  else
    pf_commenta_testo "$issue" "La pull request #$PR è stata chiusa senza unione: la catena si ferma qui. Il ramo \`$RAMO\` resta; per ripartire rimetti \`$E_AUTO\`."
  fi
  turno "$issue" ""
elif [ "$UNITA" = true ] && [ "$BASE" = "$RAMO_SVILUPPO" ] && [ "$RAMO" != "$RAMO_PRODUZIONE" ]; then
  in_develop
fi
bash "$CATENA/scripts/coda.sh"
