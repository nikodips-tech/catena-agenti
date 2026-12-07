#!/usr/bin/env bash
# Esito dei conflitti (token in scrittura, niente Claude, docs/milestone.md): il merge di develop
# nel ramo della milestone, con i conflitti risolti dall'agente, diventa un merge commit vero
# (genitori: la testa del ramo e il develop unito) e va sul ramo. La verifica della PR della
# milestone la fa ripartire il job `rilancia` di agente.yml (push dell'App), poi l'unione.
# Senza risoluzione: la palla al proprietario, sulla PR e sull'issue.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"
stato=$(cat "$ESITO_DIR/stato" 2> /dev/null || echo mancante)
cons=$(cat "$ESITO_DIR/consumo.txt" 2> /dev/null || echo "consumo non disponibile")
ramo=$(ramo_milestone "$(milestone_di "$ISSUE")"); base=$RAMO_SVILUPPO
pr=$(pf_pr_aperta "$ramo" "$base" | jq -r '.numero // empty')
pausa_limite conflitti

non_risolti() {
  local testo="Catena, conflitti: $1 Va riportato \`$base\` in \`$ramo\` a mano, poi la verifica della PR riparte."
  pf_commenta_testo "$ISSUE" "$testo$(riga_esecuzione)"
  [ -z "$pr" ] || pf_pr_commenta "$pr" "$testo (#$ISSUE)"
  exit 0
}

[ "$stato" = ok ] || non_risolti "l'agente non li ha risolti ($(head -n 1 "$ESITO_DIR/motivo.txt" 2> /dev/null || echo "$stato"), $cons)."
da=$(cat "$ESITO_DIR/unisci-da"); inizio=$(cat "$ESITO_DIR/inizio")
ramo_checkout "$ramo" "$base"
[ "$(git rev-parse HEAD)" = "$inizio" ] || non_risolti "\`$ramo\` è andato avanti mentre l'agente lavorava."
git apply --index "$ESITO_DIR/patch.diff"
# La raccolta gira nel job di Claude: qui si ricontrolla che non restino marcatori
restano=$(git diff --cached --name-only "$inizio" | while IFS= read -r f; do
  if [ -f "$f" ] && grep -qE '^(<<<<<<<|>>>>>>>)( |$)' -- "$f"; then echo "$f"; fi
done)
[ -z "$restano" ] || non_risolti "marcatori ancora presenti in: $(paste -sd, - <<< "$restano")."
git_identita
commit=$(git commit-tree "$(git write-tree)" -p "$inizio" -p "$da" -m "Merge $base in $ramo (conflitti risolti)")
git reset -q --hard "$commit"
pf_push "$ramo"
echo "ramo=$ramo" >> "${GITHUB_OUTPUT:-/dev/null}"
pf_commenta_testo "$ISSUE" "Conflitti con \`$base\` risolti sul ramo \`$ramo\` ($cons): la verifica della PR ${pr:+#$pr }riparte."
