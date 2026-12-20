#!/usr/bin/env bash
# L'unione (niente Claude): guarda una pull request e fa la mossa giusta. Tre tipi:
#
# Della catena (etichetta `catena`: il ramo di un'issue, o quello di una milestone verso develop)
#   verifica verde   → si unisce (squash per un task, merge commit per il ramo di una milestone),
#                      poi chiusa.sh: l'issue si chiude o resta `in-develop`, parte il task dopo
#                      della milestone o, finiti i task, la sua pull request verso develop
#   verifica rossa   → al primo rosso si rilanciano i soli job falliti (un test instabile non
#                      costa un agente); al secondo riparte l'agente, che riceve i log
#   verifica assente → la rilancia
#   conflitti        → riparte l'agente, che porta la base nel ramo e li risolve
#
# Diretta (etichetta `unione-automatica`, non verso master: un lavoro fatto in sessione)
#   verifica verde   → squash; rossa (al secondo rosso, come sopra) o in conflitto → un
#                      commento al proprietario
#
# Verso master (ramo `release/*` o `hotfix/*`): solo dopo la verifica con le immagini che parte
#   all'approvazione del proprietario (rilascio.yml), cioè con MASTER=si. Verde, approvata
#   sull'ultimo commit e con master antenato del ramo → merge commit. L'approvazione è il rilascio.
#
# Lo stato lo legge da GitHub ogni volta: non importa quale evento l'ha chiamata.
#
# Uso: unione.sh ramo <ramo> | pr <numero>. Variabili: GH_TOKEN (Actions), APP_TOKEN (App); per
# master anche MASTER=si, RUN_CI (la corsa di Rilascio) e SHA (il commit verificato).
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"

case "${1:-}" in
  ramo) pr=$(pr_del_ramo "$2" | jq -r '.numero // empty'); [ -n "$pr" ] || { log "nessuna pull request aperta per $2"; exit 0; } ;;
  pr) pr=$2 ;;
  *) echo "uso: unione.sh ramo <ramo> | pr <numero>" >&2; exit 2 ;;
esac

dati=$(gh_r pr view "$pr" --json number,title,state,headRefName,headRefOid,baseRefName,labels,mergeable,updatedAt \
  --jq '{numero: .number, titolo: .title, stato: .state, ramo: .headRefName, sha: .headRefOid, base: .baseRefName, etichette: [.labels[].name], unibile: .mergeable, aggiornata: .updatedAt}') || exit 1
[ "$(jq -r .stato <<< "$dati")" = OPEN ] || { log "la #$pr non è aperta"; exit 0; }
ramo=$(jq -r .ramo <<< "$dati"); base=$(jq -r .base <<< "$dati"); sha=$(jq -r .sha <<< "$dati"); titolo=$(jq -r .titolo <<< "$dati")

if [ "$base" = "$RAMO_PRODUZIONE" ]; then
  [[ "$ramo" =~ ^(release|hotfix)/ ]] || { log "la #$pr va verso $base ma non è una release né un hotfix: non la tocco"; exit 0; }
  tipo=produzione
elif ha_etichetta "$dati" "$E_PR"; then tipo=catena
elif ha_etichetta "$dati" "$E_UNIONE"; then tipo=diretta
else log "la #$pr non è della catena e non ha $E_UNIONE: non la tocco"; exit 0
fi

unisci() { GH_TOKEN=${APP_TOKEN:?manca il token della App} gh_r pr merge "$pr" "$@"; }
url_corsa() { echo "${GITHUB_SERVER_URL:-https://github.com}/$GH_REPO/actions/runs/$1"; }

# ---------------------------------------------------------------- verso master
if [ "$tipo" = produzione ]; then
  [ "${MASTER:-no}" = si ] || { log "la #$pr verso $base si unisce solo dopo la verifica all'approvazione"; exit 0; }
  [ "$sha" = "${SHA:-}" ] || { log "la verifica all'approvazione è di un commit superato"; exit 0; }
  esito=$(gh_r run view "${RUN_CI:?manca la corsa di Rilascio}" --json jobs --jq '.jobs[] | select(.name == "verifica / verifica") | .conclusion' | sed -n 1p)
  case "$esito" in
    success) ;;
    failure | timed_out)
      commenta_testo "$pr" "@$PROPRIETARIO la verifica partita con l'approvazione è rossa ([esecuzione]($(url_corsa "$RUN_CI"))): non unisco in \`$base\`. Dopo la correzione serve una nuova approvazione."
      exit 0 ;;
    *) log "nella corsa $RUN_CI la verifica non ha girato (${esito:-assente})"; exit 0 ;;
  esac
  if ! pr_approvata "$pr" "$sha"; then log "la #$pr aspetta l'approvazione del proprietario sull'ultimo commit"; exit 0; fi
  if ! [[ "$(gh_r api "repos/$GH_REPO/compare/$base...$sha" --jq .status)" =~ ^(ahead|identical)$ ]]; then
    commenta_testo "$pr" "@$PROPRIETARIO \`$base\` ha commit che questo ramo non ha: va riportato prima di unire."
    exit 0
  fi
  if unisci --merge --delete-branch --subject "$titolo"; then log "unita la #$pr in $base"
  else commenta_testo "$pr" "@$PROPRIETARIO la verifica è verde e l'approvazione c'è, ma non riesco a unire in \`$base\`: guarda le regole del ramo."
  fi
  exit 0
fi

issue=""; lavoro=""
if [ "$tipo" = catena ]; then
  issue=$(numero_da_ramo "$ramo")            # vuoto per la pull request di una milestone
  lavoro=${issue:-$pr}                       # su chi riparte l'agente
  # Solo le pull request consegnate: un ramo con un lavoro a metà (pausa, controlli rossi,
  # errore) non si unisce neanche se la verifica è verde, lo riprende l'agente
  segno=$(ultimo_segno "$lavoro")
  case "$segno" in
    consegna | "") ;;
    *) log "la #$lavoro non è consegnata (ultimo segno: $segno)"
       [ -z "${DA_GUARDIA:-}" ] || avvia_lavoro "$lavoro"
       exit 0 ;;
  esac
fi

# avviso <tipo> <testo>: alle pull request dirette un solo commento per commit, non uno a evento
avviso() {
  local s="avviso-$1 $sha"
  if commenti_json "$pr" | jq -e --arg s "<!-- catena:$s -->" 'any(.[]; .corpo | contains($s))' > /dev/null; then return 0; fi
  commenta_testo "$pr" "@$PROPRIETARIO $2" "$s"
}

if [ "$(jq -r .unibile <<< "$dati")" = CONFLICTING ]; then
  if [ "$tipo" = diretta ]; then
    log "la #$pr ha conflitti con $base"
    avviso conflitti "questa pull request ha conflitti con \`$base\`: non la unisco finché il ramo non è aggiornato."
  else
    log "la #$pr ha conflitti con $base: riparte l'agente"
    avvia_lavoro "$lavoro" "La pull request #$pr ha conflitti con \`$base\`: porta la base nel ramo e risolvili."
  fi
  exit 0
fi

corsa=$(gh_r run list --workflow "$WORKFLOW_VERIFICA" --commit "$sha" --limit 20 --json databaseId,status,conclusion,createdAt \
  --jq 'sort_by(.createdAt) | last | select(. != null) | "\(.status) \(.conclusion) \(.databaseId)"' || true)
read -r stato conclusione id <<< "${corsa:-nessuna - -}"
# Rossa ma senza un job fallito: la verifica non è nemmeno partita (errore di GitHub o del
# runner). Non c'è niente da riparare: vale come assente
if [ "$stato $conclusione" = "completed failure" ] && [ "$(gh_r run view "$id" --json jobs \
     --jq '[.jobs[] | select(.conclusion == "failure" or .conclusion == "timed_out")] | length' || echo 1)" = 0 ]; then
  conclusione=non-partita
fi
case "$stato $conclusione" in
  "completed success") ;;
  "completed failure" | "completed timed_out")
    # Primo rosso: si rilanciano i soli job falliti ed è finita lì. Il tentativo lo dice GitHub,
    # niente stato da salvare. Se non si legge o il rilancio non parte, si va avanti come al secondo
    if [ "$(gh_r run view "$id" --json attempt --jq .attempt || true)" = 1 ]; then
      if gh_r run rerun "$id" --failed; then
        log "verifica rossa sulla #$pr ($id), primo tentativo: rilancio i job falliti"
        exit 0
      fi
      # Rifiutato perché un altro giro l'ha appena rilanciata: si aspetta quel rilancio
      if [ "$(gh_r run view "$id" --json status,attempt --jq '"\(.status) \(.attempt)"' || true)" != "completed 1" ]; then
        log "la verifica della #$pr ($id) è già stata rilanciata"
        exit 0
      fi
      log "non riesco a rilanciare la verifica della #$pr ($id): vado avanti come al secondo rosso"
    fi
    if [ "$tipo" = diretta ]; then
      log "verifica rossa sulla #$pr ($id)"
      avviso rossa "la verifica di questa pull request è rossa ([esecuzione]($(url_corsa "$id"))): non la unisco."
    else
      log "verifica rossa sulla #$pr ($id): riparte l'agente"
      avvia_lavoro "$lavoro" "La verifica della pull request #$pr è rossa (esecuzione $id): i log sono nel contesto."
    fi
    exit 0 ;;
  nessuna* | "completed "*)
    # Appena aperta o aggiornata, la verifica sta per partire da sola: si rilancia solo se manca da un po'
    if [ $(($(adesso) - $(date -u -d "$(jq -r .aggiornata <<< "$dati")" +%s))) -lt 900 ]; then
      log "nessuna verifica ancora sul commit $sha: aspetto"; exit 0
    fi
    log "nessuna verifica valida sul commit $sha ($stato $conclusione): la rilancio"
    gh_r workflow run "$WORKFLOW_VERIFICA" --ref "$ramo" || true
    exit 0 ;;
  *) log "verifica in corso sulla #$pr ($stato)"; exit 0 ;;
esac

# ---------------------------------------------------------------- verde: si unisce
if [ "$tipo" = diretta ]; then
  # Il corpo del commit lo mette GitHub dalla pull request: lì stanno i «Refs #n» che il rilascio cerca
  if unisci --squash --delete-branch --subject "$(titolo_commit "$titolo" "$(cfg prefisso_task feat)" "$pr")"; then
    log "unita la #$pr in $base"
  else
    log "la #$pr non si è unita"
    avviso unione "la verifica è verde ma non riesco a unire questa pull request: guarda le regole del ramo."
  fi
  exit 0
fi

if [ -n "$(milestone_da_ramo "$ramo")" ]; then
  metodo=--merge; soggetto="$titolo (#$pr)"; corpo="Milestone $(milestone_da_ramo "$ramo")"
elif [ -n "$(epic_da_ramo "$ramo")" ]; then
  metodo=--merge; soggetto="$titolo (#$pr)"; corpo="Epic #$(epic_da_ramo "$ramo")"
else
  metodo=--squash
  soggetto=$(titolo_commit "$(gh_r api "repos/$GH_REPO/issues/$issue" --jq .title)" "$(cfg prefisso_task feat)" "$issue")
  # Il rilascio chiude le issue che trova nei commit con Refs o Closes. In develop «Closes» la
  # farebbe chiudere subito a GitHub: se deve restare aperta fino alla produzione ci va «Refs»
  if [ "$base" = "$RAMO_SVILUPPO" ] && [ "$(cfg chiudi_issue unione)" = produzione ]; then corpo="Refs #$issue"; else corpo="Closes #$issue"; fi
  corpo="$corpo (pull request #$pr)"
fi
if ! unisci "$metodo" --delete-branch --subject "$soggetto" --body "$corpo"; then
  log "la #$pr non si è unita: riprovo al prossimo giro della guardia"
  exit 0
fi
log "unita la #$pr in $base"
: > "$TMP_BASE/catena-unita"   # la guardia fa subito un altro giro
DA_UNIONE=1 bash "$(dirname "${BASH_SOURCE[0]}")/chiusa.sh" "$pr" "$ramo" "$base" true
