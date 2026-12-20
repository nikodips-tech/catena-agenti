#!/usr/bin/env bash
# I consumi della catena, per confrontare issue e milestone. Legge dai commenti di fine lancio la
# riga «N chiamate, N turni, N.NN USD stimati, N min» e fa una tabella con i totali. «k/turno»
# sono le migliaia di token letti in media a ogni turno (più è alto, più la sessione era lunga)
# e «rip.» le ripartenze dagli appunti: ci sono solo per i lanci che li riportano. Legge anche
# i commenti della catena di prima («N turni, N.NN USD, N min», sparsi tra l'issue e i suoi
# sotto-task): lì ogni riga è una chiamata e i minuti sono arrotondati per difetto.
# Il costo è la stima di Claude Code ai prezzi delle API: con l'abbonamento non è una spesa, ma
# tra un'issue e l'altra si confronta. La verifica non è contata.
#
# Uso: consumi.sh milestone <n>     le issue della milestone
#      consumi.sh <issue>…          le issue elencate
# Si lancia dal computer, dentro il repository: serve solo `gh` autenticato.
set -uo pipefail
export GH_REPO=${GH_REPO:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"

uso() { sed -n '2,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 2; }
case "${1:-}" in
  "" | -h | --help) uso ;;
  milestone)
    [ -n "${2:-}" ] || uso
    numeri=$(gh_r api --paginate "repos/$GH_REPO/issues?milestone=$2&state=all&per_page=100" \
      --jq '.[] | select(.pull_request == null) | .number' | sort -n) ;;
  *) numeri=$* ;;
esac

# Le righe della catena di prima in un'issue: chiamate (sempre 1), turni, USD, minuti
righe_prima() {
  gh_r api --paginate "repos/$GH_REPO/issues/$1/comments?per_page=100" --jq '.[] | .body // ""' \
    | grep -oE '[0-9]+ turni, [0-9.]+ USD, [0-9]+ min' \
    | sed -E 's/([0-9]+) turni, ([0-9.]+) USD, ([0-9]+) min/1\t\1\t\2\t\3/' || true
}

for n in $numeri; do
  titolo=$(gh_r api "repos/$GH_REPO/issues/$n" --jq .title) || continue
  { consumo_righe "$n" | sed 's/^/nuova\t/'
    for s in "$n" $(gh api "repos/$GH_REPO/issues/$n/sub_issues" --jq '.[].number' 2> /dev/null || true); do
      righe_prima "$s" | sed 's/^/prima\t/'
    done
  } | awk -F'\t' -v n="$n" -v t="$titolo" '
    { l += ($1 == "nuova"); c += $2; g += $3; u += $4; m += $5; r += $7; visto[$1] = 1
      if ($6 > 0) { kt += $6 * $3; tk += $3 } }
    END { q = visto["nuova"] ? (visto["prima"] ? "mista" : "nuova") : (visto["prima"] ? "prima" : "-")
          printf "%s\t%s\t%d\t%d\t%d\t%.2f\t%d\t%s\t%s\t%s\n", n, q, l, c, g, u, m, (tk ? int(kt / tk) : "-"), (tk ? r + 0 : "-"), t }'
done | awk -F'\t' '
  BEGIN { f = "%-6s %-6s %5s %8s %6s %8s %5s %7s %4s  %s\n"; printf f, "issue", "catena", "lanci", "chiamate", "turni", "USD", "min", "k/turno", "rip.", "titolo" }
  $2 == "-" { printf f, "#" $1, "-", "-", "-", "-", "-", "-", "-", "-", $10; next }
  { printf "%-6s %-6s %5s %8d %6d %8.2f %5d %7s %4s  %s\n", "#" $1, $2, ($2 == "prima" ? "-" : $3), $4, $5, $6, $7, $8, $9, $10
    k = $2; n[k]++; c[k] += $4; g[k] += $5; u[k] += $6; m[k] += $7 }
  END {
    for (i = 1; i <= split("nuova prima mista", ks, " "); i++) { k = ks[i]
      if (n[k]) printf "%-6s %-6s %5s %8d %6d %8.2f %5d %7s %4s  %d issue, in media %.2f USD, %d min e %.3f USD a turno\n", "totale", k, "", c[k], g[k], u[k], m[k], "", "", n[k], u[k] / n[k], m[k] / n[k], (g[k] ? u[k] / g[k] : 0) }
  }'
