#!/usr/bin/env bash
# Funzioni comuni del motore della catena. Si carica con `source`, non si esegue.
#
# Il motore gira dal ramo predefinito (cartella MOTORE), il lavoro sta in un altro checkout
# (REPO_DIR): così un task può cambiare anche il motore senza toccare l'esecuzione in corso.
#
# Lo stato vive su GitHub: le etichette dicono a che punto è un'issue, i commenti della catena
# finiscono con un segno `<!-- catena:<tipo> -->` che gli script rileggono.
#   vai       il proprietario ha dato il via (o la catena al task dopo di una milestone)
#   in-corso  la catena ci sta lavorando: una sola alla volta
#   domanda   aspetta una risposta del proprietario (solo dominio e prodotto)
#   fermo     tetto di lanci raggiunto: serve il proprietario
#   catena    sulle pull request aperte dalla catena
#   analisi   il proprietario chiede di dettagliare un'issue scritta alla buona (analisi.sh):
#             finché c'è, lo sviluppo non parte
#   epic      un'issue che elenca i suoi task come caselle: il `vai` va su di lei (epic.sh)

MOTORE=${MOTORE:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}
REPO_DIR=${REPO_DIR:-$PWD}
TMP_BASE=${RUNNER_TEMP:-${TMPDIR:-/tmp}}
LAVORO=${LAVORO:-$TMP_BASE/catena}
CONTESTO=$LAVORO/contesto      # cosa riceve l'agente
ESITO=$LAVORO/esito            # cosa lascia l'agente (domanda.md, consegna.md, stato.md…)
LOG_DIR=${LOG_DIR:-$TMP_BASE/catena-log}
PROPRIETARIO=${PROPRIETARIO:-${GITHUB_REPOSITORY_OWNER:-${GH_REPO%%/*}}}
WORKFLOW_CATENA=catena.yml
WORKFLOW_VERIFICA=verifica.yml

E_VAI=vai; E_CORSO=in-corso; E_DOMANDA=domanda; E_FERMO=fermo; E_PR=catena
E_TASK=task; E_HOTFIX=hotfix; E_SOTTOTASK=sotto-task; E_IN_DEVELOP=in-develop
E_UNIONE=unione-automatica   # sulle pull request dirette (fatte in sessione): a verifica verde si uniscono
E_ANALISI=analisi; E_BUG=bug

log() { echo "[catena] $*" >&2; }
errore() { echo "::error::$*" >&2; }
adesso() { date -u +%s; }
quando() { date -u -d "@$1" '+%d/%m alle %H:%M UTC'; }

# ---------------------------------------------------------------- configurazione
# cfg <chiave> [predefinito]: da .catena/config.yml del lavoro, poi da quello del motore
cfg() {
  local v="" f
  for f in "$REPO_DIR/.catena/config.yml" "$MOTORE/../config.yml"; do
    [ -f "$f" ] || continue
    if grep -qE "^$1:" "$f"; then
      v=$(sed -n "s/^$1:[[:space:]]*//p" "$f" | sed -n 1p | sed -E 's/[[:space:]]+#.*$//; s/^"(.*)"$/\1/; s/[[:space:]]+$//')
      break
    fi
  done
  printf '%s' "${v:-${2:-}}"
}

RAMO_SVILUPPO=$(cfg ramo_sviluppo develop)
RAMO_PRODUZIONE=$(cfg ramo_produzione master)

# ---------------------------------------------------------------- GitHub
# gh_r: gh che riprova sugli errori passeggeri (5xx, rete, limiti secondari). Niente stdin.
gh_r() {
  local n=0 out rc err="$TMP_BASE/gh-err.$$"
  while :; do
    out=$(gh "$@" 2> "$err") && rc=0 || rc=$?
    if [ "$rc" -eq 0 ]; then
      [ -z "$out" ] || printf '%s\n' "$out"
      return 0
    fi
    n=$((n + 1))
    if [ "$n" -ge 5 ] || ! grep -qiE 'HTTP 5[0-9][0-9]|timeout|timed out|connection|EOF|temporar|secondary rate|try again|TLS|reset by peer' "$err"; then
      cat "$err" >&2
      return "$rc"
    fi
    log "gh ${1:-} ${2:-}: errore passeggero, riprovo ($n)"
    sleep $((n * 15))
  done
}

# dati_numero <n>: l'issue o la pull request, JSON {numero, titolo, corpo, stato, etichette[], milestone, pr}
dati_numero() {
  gh_r api "repos/$GH_REPO/issues/$1" --jq '{numero: .number, titolo: .title, corpo: (.body // ""), stato: .state,
    etichette: [.labels[].name], milestone: (.milestone.number // null), pr: (.pull_request != null)}'
}
ha_etichetta() { jq -e --arg e "$2" '.etichette | index($e)' <<< "$1" > /dev/null; }
etichetta_metti() { # <n> <etichetta…>
  local n=$1 e; shift
  for e in "$@"; do gh_r api -X POST "repos/$GH_REPO/issues/$n/labels" -f "labels[]=$e" --silent; done
}
etichetta_togli() { # <n> <etichetta…>: toglierne una che non c'è non è un errore
  local n=$1 e; shift
  for e in "$@"; do gh api -X DELETE "repos/$GH_REPO/issues/$n/labels/$e" --silent > /dev/null 2>&1 || true; done
}
etichette_crea() {
  gh label create "$E_VAI" --color 0E8A16 --description "Catena: via del proprietario" --force > /dev/null 2>&1 || true
  gh label create "$E_CORSO" --color FBCA04 --description "Catena: al lavoro" --force > /dev/null 2>&1 || true
  gh label create "$E_DOMANDA" --color D93F0B --description "Catena: aspetta una risposta del proprietario" --force > /dev/null 2>&1 || true
  gh label create "$E_FERMO" --color B60205 --description "Catena: tetto raggiunto, serve il proprietario" --force > /dev/null 2>&1 || true
  gh label create "$E_PR" --color 5319E7 --description "Pull request aperta dalla catena" --force > /dev/null 2>&1 || true
  gh label create "$E_ANALISI" --color 1D76DB --description "Catena: da dettagliare in forma di task prima del via" --force > /dev/null 2>&1 || true
  gh label create "$E_EPIC" --color 3E4B9E --description "Catena: epic, i task sono le caselle del testo" --force > /dev/null 2>&1 || true
}

# commenta <n> <file>: il commento è il contenuto del file
commenta() { gh_r api -X POST "repos/$GH_REPO/issues/$1/comments" -F "body=@$2" --silent; }
# commenta_testo <n> <testo> [segno]: il segno va in fondo, `<!-- catena:<segno> -->`
commenta_testo() {
  local f="$TMP_BASE/commento.$$.md"
  { printf '%s\n' "$2"; [ -z "${3:-}" ] || printf '\n<!-- catena:%s -->\n' "$3"; } > "$f"
  commenta "$1" "$f"
}
# commenti_json <n>: JSON [{id, autore, quando, corpo}] in ordine di tempo
commenti_json() {
  gh_r api --paginate "repos/$GH_REPO/issues/$1/comments?per_page=100" \
    --jq '.[] | {id, autore: .user.login, quando: .created_at, corpo: (.body // "")}' | jq -s '.'
}
riga_esecuzione() { printf '[esecuzione](%s/%s/actions/runs/%s)' "${GITHUB_SERVER_URL:-https://github.com}" "$GH_REPO" "${GITHUB_RUN_ID:-0}"; }

# lanci_contati <n> [segno]: i lanci dell'agente dall'ultimo via del proprietario (un suo
# commento, o un lancio segnato `nuovo`: etichetta o risposta). Un lancio finito in pausa per il
# limite di Claude non conta: non è un tentativo fallito. È il tetto: docs in .catena/LEGGIMI.md.
# Il segno è `lancio` per lo sviluppo (predefinito) e `analisi` per l'analisi
lanci_contati() {
  commenti_json "$1" | jq --arg p "$PROPRIETARIO" --arg s "${2:-lancio}" '
    reduce .[] as $c (0;
      if ($c.corpo | contains("<!-- catena:" + $s + " nuovo -->")) then 1
      elif ($c.corpo | contains("<!-- catena:" + $s + " -->")) then . + 1
      elif ($c.corpo | contains("<!-- catena:pausa")) then ([. - 1, 0] | max)
      elif ($c.autore == $p and ($c.corpo | contains("<!-- catena:") | not)) then 0
      else . end)'
}
# pausa_fino <n>: se l'ultimo segno della catena è una pausa, l'ora (epoch) della ripresa
pausa_fino() {
  commenti_json "$1" | jq -r '
    [.[] | select(.corpo | test("<!-- catena:(lancio|pausa|domanda|fermo|consegna|nota|unita|analisi|dettagliata)"))] | last | (.corpo // "")
    | (capture("catena:pausa riprendi=(?<e>[0-9]+)") // {e: ""}) | .e' 2> /dev/null || true
}
# ultimo_segno <n>: il tipo dell'ultimo segno della catena sui commenti (lancio, consegna, pausa,
# domanda, fermo, nota, unita; analisi e dettagliata per l'analisi), o vuoto. `consegna` =
# l'agente ha finito e la pull request è sua
ultimo_segno() {
  commenti_json "$1" | jq -r '
    [.[] | .corpo | (capture("<!-- catena:(?<t>lancio|pausa|domanda|fermo|consegna|nota|unita|analisi|dettagliata)") // empty) | .t] | last // ""' 2> /dev/null || true
}
# discussione_md <n>: i commenti in ordine, per l'agente: senza i segni di servizio della catena
# (lanci, diario, note), i più lunghi tagliati
discussione_md() {
  commenti_json "$1" | jq -r '
    .[] | select(.corpo | test("<!-- catena:(lancio|stato|nota|analisi)") | not)
    | "### \(.autore), \(.quando)\n\n\(if (.corpo | length) > 12000 then .corpo[0:12000] + "\n[… tagliato]" else .corpo end)\n"'
}
# milestone_md <m>: l'obiettivo della milestone e l'elenco dei suoi task, per l'agente
milestone_md() {
  gh_r api "repos/$GH_REPO/milestones/$1" --jq '"# Milestone: \(.title)\n\n\(.description // "")"' || return 1
  printf '\n## Task della milestone\n\n'
  gh_r api --paginate "repos/$GH_REPO/issues?milestone=$1&state=all&per_page=100" \
    --jq '.[] | select(.pull_request == null) | select([.labels[].name] | index("sotto-task") | not) | "- #\(.number) [\(.state)] \(.title)"'
}
# stato_salva <n> <file>: il diario dell'agente in un solo commento, riscritto a ogni lancio
stato_salva() {
  local id f="$TMP_BASE/stato.$$.md"
  { printf '## Stato del lavoro\n\nAppunti dell'\''agente per chi riprende (li riscrive a ogni lancio).\n\n'
    head -c 20000 "$2"; printf '\n\n<!-- catena:stato -->\n'; } > "$f"
  id=$(commenti_json "$1" | jq -r '[.[] | select(.corpo | contains("<!-- catena:stato -->"))] | last | .id // empty')
  if [ -n "$id" ]; then gh_r api -X PATCH "repos/$GH_REPO/issues/comments/$id" -F "body=@$f" --silent
  else commenta "$1" "$f"; fi
}
# stato_leggi <n>: il diario salvato, senza intestazione
stato_leggi() {
  commenti_json "$1" | jq -r '[.[] | select(.corpo | contains("<!-- catena:stato -->"))] | last | .corpo // ""' \
    | sed '1,4d' | sed 's/<!-- catena:stato -->//'
}

# lavori_attivi [filtro jq in più]: quante altre esecuzioni "Catena: lavoro" sono in corso o in coda
lavori_attivi() {
  local n=0 s k
  for s in in_progress queued waiting requested pending; do
    k=$(gh run list --workflow "$WORKFLOW_CATENA" --status "$s" --limit 50 --json databaseId,displayTitle \
      --jq "[.[] | select((.displayTitle | startswith(\"Catena: lavoro\")) and .databaseId != ${GITHUB_RUN_ID:-0} ${1:-})] | length" 2> /dev/null || echo 0)
    n=$((n + ${k:-0}))
  done
  echo "$n"
}
# ramo_avvio: da dove parte il passo dopo. Lo stesso ramo di questa esecuzione, salvo quando il
# workflow dice PREDEFINITO: alla chiusura di una pull request il ramo è la sua base (es.
# `epic/<n>`) e l'environment della catena lo rifiuterebbe
ramo_avvio() { echo "${PREDEFINITO:-${GITHUB_REF_NAME:-$RAMO_SVILUPPO}}"; }
# avvia_lavoro <n> [nota]: un lancio dell'agente, da ramo_avvio
avvia_lavoro() {
  gh_r workflow run "$WORKFLOW_CATENA" --ref "$(ramo_avvio)" -f azione=lavoro -f numero="$1" -f nota="${2:-}"
  log "avviato il lavoro sulla #$1"
}
# analisi_attive <n>: quante altre esecuzioni «Catena: analisi #n» sono in corso o in coda
analisi_attive() {
  local n=0 s k
  for s in in_progress queued waiting requested pending; do
    k=$(gh run list --workflow "$WORKFLOW_CATENA" --status "$s" --limit 50 --json databaseId,displayTitle \
      --jq "[.[] | select(.displayTitle == \"Catena: analisi #$1\" and .databaseId != ${GITHUB_RUN_ID:-0})] | length" 2> /dev/null || echo 0)
    n=$((n + ${k:-0}))
  done
  echo "$n"
}
# avvia_analisi <n>: un lancio dell'analisi, da ramo_avvio
avvia_analisi() {
  gh_r workflow run "$WORKFLOW_CATENA" --ref "$(ramo_avvio)" -f azione=analisi -f numero="$1"
  log "avviata l'analisi della #$1"
}
# pr_del_ramo <ramo>: la pull request aperta con quella testa, JSON {numero, sha, base, etichette[], titolo} o vuoto
pr_del_ramo() {
  gh_r pr list --head "$1" --state open --json number,headRefOid,baseRefName,labels,title \
    --jq '.[0] | select(. != null) | {numero: .number, sha: .headRefOid, base: .baseRefName, etichette: [.labels[].name], titolo: .title}'
}
# pr_approvata <pr> <sha>: l'ultima revisione del proprietario è un'approvazione ed è su quel commit
pr_approvata() {
  local ultima
  ultima=$(gh_r api --paginate "repos/$GH_REPO/pulls/$1/reviews" \
    --jq ".[] | select(.user.login == \"$PROPRIETARIO\" and (.state == \"APPROVED\" or .state == \"CHANGES_REQUESTED\" or .state == \"DISMISSED\")) | \"\(.state) \(.commit_id)\"" | tail -n 1)
  [ "$ultima" = "APPROVED $2" ]
}
ramo_esiste() { gh api "repos/$GH_REPO/branches/$1" --silent > /dev/null 2>&1; }

# ---------------------------------------------------------------- rami
ramo_di() { echo "catena/$1"; }                       # il ramo di lavoro di un'issue
numero_da_ramo() { if [[ "$1" =~ ^catena/([0-9]+)$ ]]; then echo "${BASH_REMATCH[1]}"; fi; }
ramo_milestone() { echo "milestone/$1"; }
milestone_da_ramo() { if [[ "$1" =~ ^milestone/([0-9]+)$ ]]; then echo "${BASH_REMATCH[1]}"; fi; }
# milestone_avanti <m> [issue appena chiusa]: manda avanti una milestone già avviata. Mette `vai`
# sul primo task aperto che non aspetta il proprietario; finiti i task apre la pull request del
# ramo della milestone verso develop (che si unisce con un merge commit). Stampa cosa ha fatto:
# `task <n>`, `pr <n>` o niente. L'issue appena chiusa si esclude a mano: per qualche secondo
# l'elenco di GitHub la dà ancora per aperta, e senza escluderla il `vai` tornerebbe a lei.
# Variabili: APP_TOKEN (la pull request aperta dalla App fa partire la verifica).
milestone_avanti() {
  local m=$1 chiusa=${2:-0} ramo aperti prossimo mdati nuova avanti corpo="$TMP_BASE/corpo-milestone.md"
  ramo=$(ramo_milestone "$m")
  aperti=$(gh_r api --paginate "repos/$GH_REPO/issues?milestone=$m&state=open&per_page=100" \
    --jq '.[] | select(.pull_request == null) | {numero: .number, etichette: [.labels[].name]}' | jq -s --arg s "$E_SOTTOTASK" --argjson c "$chiusa" \
    '[.[] | select(.numero != $c) | select(.etichette | index($s) | not)] | sort_by(.numero)') || return 1
  if [ "$(jq length <<< "$aperti")" -gt 0 ]; then
    prossimo=$(jq -r --arg d "$E_DOMANDA" --arg f "$E_FERMO" \
      '[.[] | select((.etichette | index($d) | not) and (.etichette | index($f) | not))] | first | .numero // empty' <<< "$aperti")
    [ -n "$prossimo" ] || return 0
    etichetta_metti "$prossimo" "$E_VAI" || return 1
    log "milestone $m: via alla #$prossimo"
    echo "task $prossimo"
    return 0
  fi
  # Finiti i task: serve il ramo, qualcosa da portare in develop e nessuna pull request già aperta
  ramo_esiste "$ramo" || return 0
  [ -z "$(pr_del_ramo "$ramo")" ] || return 0
  avanti=$(gh_r api "repos/$GH_REPO/compare/$RAMO_SVILUPPO...$ramo" --jq .ahead_by) || return 1
  [ "${avanti:-0}" -gt 0 ] || return 0
  mdati=$(gh_r api "repos/$GH_REPO/milestones/$m" --jq '{titolo: .title}') || return 1
  { printf 'Milestone **%s**: tutti i task sono uniti nel ramo `%s`.\n\n' "$(jq -r .titolo <<< "$mdati")" "$ramo"
    gh_r api --paginate "repos/$GH_REPO/issues?milestone=$m&state=closed&per_page=100" --jq '.[] | select(.pull_request == null) | "- #\(.number) \(.title)"'
    [ "$chiusa" = 0 ] || gh_r api "repos/$GH_REPO/issues/$chiusa" --jq '"- #\(.number) \(.title)"'
    printf '\nA verifica verde si unisce da sola in `%s` con un merge commit e la milestone si chiude.\n\nAperta dalla catena.\n' "$RAMO_SVILUPPO"
  } | awk '!visto[$0]++ || !/^- #/' > "$corpo"
  nuova=$(GH_TOKEN=${APP_TOKEN:?manca il token della App} gh_r pr create --base "$RAMO_SVILUPPO" --head "$ramo" \
    --title "$(titolo_commit "$(jq -r .titolo <<< "$mdati")" "$(cfg prefisso_task feat)")" --body-file "$corpo" | sed -E 's#.*/##') || return 1
  [ -n "$nuova" ] || return 1
  etichetta_metti "$nuova" "$E_PR" "$E_TASK" "$E_VAI" "$E_CORSO"
  log "milestone $m: aperta la #$nuova verso $RAMO_SVILUPPO"
  echo "pr $nuova"
}

source "$MOTORE/epic.sh"

# ---------------------------------------------------------------- consumo
# I commenti della catena a fine lancio chiudono con «N chiamate, N turni, N.NN USD stimati,
# N min», poi se ci sono «Nk token a turno» (quanto si rilegge in media a ogni turno: la misura
# di quanto è lunga la sessione) e «N ripartenze» (le tappe: sessioni chiuse perché lunghe).
# consumo_righe <n>: una riga per lancio, con chiamate, turni, USD, minuti, migliaia di token a
# turno e ripartenze separati da tab (vuoti se mancano). Il costo è la stima di Claude Code ai
# prezzi delle API, non i crediti del piano.
RE_CONSUMO='_([0-9]+) chiamate, ([0-9]+) turni, ([0-9.]+) USD stimati, ([0-9]+) min(, ([0-9]+)k token a turno)?(, ([0-9]+) ripartenz[ae])?_'
consumo_righe() {
  gh_r api --paginate "repos/$GH_REPO/issues/$1/comments?per_page=100" --jq '.[] | .body // ""' \
    | grep -oE "$RE_CONSUMO" | sed -E "s/$RE_CONSUMO/\\1\t\\2\t\\3\t\\4\t\\6\t\\8/" || true
}
# consumo_totale <n>: «3 lanci, 5 chiamate, 210 turni, 9.40 USD stimati, 61 min, 48k token a
# turno, 1 ripartenza» (le ultime due voci solo se ci sono), o niente
consumo_totale() {
  consumo_righe "$1" | awk -F'\t' '{ n++; c += $1; t += $2; u += $3; m += $4; r += $6; if ($5 > 0) { k += $5 * $2; tk += $2 } }
    END { if (!n) exit
          printf "%d %s, %d chiamate, %d turni, %.2f USD stimati, %d min", n, (n == 1 ? "lancio" : "lanci"), c, t, u, m
          if (tk > 0) printf ", %dk token a turno", k / tk
          if (r > 0) printf ", %d %s", r, (r == 1 ? "ripartenza" : "ripartenze") }'
}

# titolo_commit <titolo> <prefisso> [issue]: "feat: titolo (#n)", senza raddoppiare un prefisso già presente
titolo_commit() {
  local t=$1
  [[ "$t" =~ ^[a-z]+(\([^\)]*\))?!?:\  ]] || t="$2: $t"
  if [ -n "${3:-}" ]; then echo "$t (#$3)"; else echo "$t"; fi
}

git_identita() {
  git -C "$REPO_DIR" config user.name "${GIT_NOME:-catena[bot]}"
  git -C "$REPO_DIR" config user.email "${GIT_EMAIL:-catena@users.noreply.github.com}"
}
# spingi <token> <ramo>: la testa del checkout sul ramo remoto. Il checkout non tiene credenziali:
# il token sta solo nell'indirizzo di questo push
spingi() {
  git -C "$REPO_DIR" push -q "https://x-access-token:$1@github.com/$GH_REPO.git" "HEAD:refs/heads/$2"
}
# aggiorna_rami <token>: i rami remoti di adesso in `origin/*` del checkout. Serve dopo aver
# creato un ramo dalle API (quello di una milestone): senza, il checkout non lo conosce. Il
# token vale solo per questo comando: non resta né nella configurazione né in FETCH_HEAD
aggiorna_rami() {
  git -C "$REPO_DIR" -c "http.https://github.com/.extraheader=AUTHORIZATION: basic $(printf 'x-access-token:%s' "$1" | base64 | tr -d '\n')" \
    fetch -q origin "+refs/heads/*:refs/remotes/origin/*"
}

# ---------------------------------------------------------------- container dei controlli
# esegui <comando shell>: nel `container` di config.yml, con il repository in /lavoro e la rete
esegui() {
  local container; container=$(cfg container)
  [ -n "$container" ] || { errore "manca la chiave \`container\` in .catena/config.yml"; return 1; }
  # shellcheck disable=SC2046
  docker run --rm --network "$(cfg container_rete host)" -e NO_COLOR=1 -e FORCE_COLOR=0 -e CI=1 $(cfg container_opzioni) \
    -v "$REPO_DIR:/lavoro" -w /lavoro "$container" sh -c "$1"
}
# chown_cambiati: nel container i file li scrive root; quelli cambiati tornano all'utente del runner
chown_cambiati() {
  local container changed; container=$(cfg container)
  [ "$(id -u)" != 0 ] && [ -n "$container" ] || return 0
  mapfile -t changed < <(git -C "$REPO_DIR" status --porcelain | cut -c4-)
  [ "${#changed[@]}" -eq 0 ] || docker run --rm -v "$REPO_DIR:/r" -w /r "$container" chown -R "$(id -u):$(id -g)" -- "${changed[@]}" > /dev/null 2>&1 || true
}

# ---------------------------------------------------------------- limite di utilizzo di Claude
# Il limite dell'abbonamento (5 ore, settimanale) non è un errore del lavoro: si aspetta il reset.
RE_LIMITE='(usage limit|hit your [a-z0-9 -]{0,30}limit|limit reached|limit will reset|out of extra usage|credit balance is too low|usage_limit_reached)'

# limite_reset <testo dell'errore>: l'ora (epoch) dopo cui riprovare, con 5 minuti di margine.
# Riconosce "…|<epoch>", "resets 2am (UTC)", "resets 3pm (Europe/Rome)", "resets Oct 6, 1pm";
# altrimenti fra un'ora
limite_reset() {
  local ora ep t tz
  ora=$(adesso)
  ep=$(grep -oP '\|\K[0-9]{10}\b' <<< "$1" | sed -n 1p || true)
  if [ -z "$ep" ]; then
    t=$(grep -oiP 'resets?\s+(at\s+)?\K[^·∙\n]+' <<< "$1" | sed -n 1p || true)
    tz=$(grep -oP '\(\K[A-Za-z_/+-]+(?=\))' <<< "$t" | sed -n 1p || true)
    t=$(sed -E 's/\(.*$//; s/,//g; s/[[:space:]]+$//' <<< "$t")
    [ -z "$t" ] || ep=$(TZ=${tz:-UTC} date -d "$t" +%s 2> /dev/null || true)
    if [ -n "$ep" ] && [ "$ep" -le "$ora" ]; then ep=$((ep + 86400)); fi
  fi
  [ -n "$ep" ] || ep=$((ora + 3600))
  echo $((ep + 300))
}
# limite_claude <claude.json> <claude.err>: se la chiamata si è fermata per il limite stampa
# l'ora del reset (epoch), altrimenti esce con 1
limite_claude() {
  local testo
  testo=$({ jq -r '.result // "", .api_error // ""' "$1"; tail -n 30 "$2"; } 2> /dev/null || true)
  if jq -e '.api_error == "usage_limit_reached"' "$1" > /dev/null 2>&1 || grep -qiP "$RE_LIMITE" <<< "$testo"; then
    limite_reset "$testo"
    return 0
  fi
  return 1
}
