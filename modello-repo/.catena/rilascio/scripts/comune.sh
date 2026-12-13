#!/usr/bin/env bash
# Funzioni comuni degli script della catena. Si carica con `source`, non si esegue.
#
# Variabili d'ambiente attese (tutte con un predefinito ragionevole):
#   CATENA        cartella della catena (questo repository, in checkout)
#   REPO_DIR      checkout del progetto su cui si lavora
#   PIATTAFORMA   github (predefinito) | gitlab …: sceglie piattaforme/<nome>/adattatore.sh
#   ESITO_DIR     cartella scambiata tra il job agente e il job esito (artifact)
#   CONTESTO      cartella dei file dati che riceve Claude (fuori dal repo)
#   LOG_DIR       log completi dei controlli (fuori dal repo)
#
# Lo stato della catena vive sulle issue, in commenti che cominciano con un titolo fisso
# (docs/specifica.md, sezione «Stati»). I titoli stanno qui, in un posto solo.

CATENA=${CATENA:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
REPO_DIR=${REPO_DIR:-$PWD}
PIATTAFORMA=${PIATTAFORMA:-github}
TMP_BASE=${RUNNER_TEMP:-${TMPDIR:-/tmp}}
ESITO_DIR=${ESITO_DIR:-$TMP_BASE/esito}
CONTESTO=${CONTESTO:-$TMP_BASE/contesto}
LOG_DIR=${LOG_DIR:-$TMP_BASE/catena-log}
CONFIG=${CATENA_CONFIG:-$REPO_DIR/.catena/config.yml}

# Titoli dei commenti che fanno da stato
T_SPECIFICA="## Specifica"
T_DOMANDA="## Domanda"
T_DOMANDA_DEV="## Domanda del developer"
T_RISPOSTA="## Risposta del team leader"
T_REV_OK="## Revisione: approvata"
T_REV_SOTTOTASK="## Revisione: sottotask aggiunti"
T_REV_RIMOSSI="## Revisione: file rimossi"
T_REV_RISERVE="## Revisione: con riserve"
T_ESCALATION="## Escalation"
T_RIPARAZIONE="## Riparazione"
T_PR_PRONTA="## Pull request pronta"
T_RETRO="## Retrospettiva"
T_CONFLITTI="## Conflitti con develop"
T_LIMITE="## Limite di Claude"

# Etichette
E_TASK=task; E_HOTFIX=hotfix; E_SOTTOTASK=sotto-task; E_AUTO=auto; E_UNIONE=unione-automatica
E_IN_DEVELOP=in-develop
# Etichette di turno: sull'issue (e sul sotto-task su cui si lavora) una sola alla volta, di chi è la palla
E_TURN_TL=turn-team-leader; E_TURN_DEV=turn-developer; E_TURN_REV=turn-reviewer
E_TURN_ED=turn-editor; E_TURN_CI=turn-ci; E_TURN_HUMAN=turn-human
E_RETRO=retrospective; E_RETRO_OK=retrospective-approved

# Tetti
MAX_TENTATIVI=2        # tentativi del developer per sottotask
MAX_GIRI_REVISIONE=2   # giri di revisione prima delle riserve
MAX_ESCALATION=1       # escalation al team leader per sottotask
MAX_DOMANDE=2          # domande del developer al team leader per sottotask
MAX_RIPARAZIONI=1      # riparazioni dopo una CI rossa
MAX_CONFLITTI=2        # risoluzioni dei conflitti dell'agente per milestone

# ---------------------------------------------------------------- configurazione
# cfg <chiave> [predefinito]: un valore da .catena/config.yml (file piatto, una chiave per riga)
cfg() {
  local v=""
  if [ -f "$CONFIG" ]; then
    v=$(sed -n "s/^$1:[[:space:]]*//p" "$CONFIG" | sed -n 1p | sed -E 's/[[:space:]]+#.*$//; s/^"(.*)"$/\1/; s/[[:space:]]+$//')
  fi
  printf '%s' "${v:-${2:-}}"
}

RAMO_SVILUPPO=$(cfg ramo_sviluppo develop)
RAMO_PRODUZIONE=$(cfg ramo_produzione master)
RE_TEST=$(cfg file_test '\.(test|spec)\.[^/]+$')
RE_E2E=$(cfg file_e2e '(^|/)(e2e|e2e-screenshots)/|playwright\.config|\.e2e\.')
# File che nessun agente può toccare: catena, istruzioni di Claude, segreti, più quelli del progetto
RE_PROTETTI='^(\.github/|\.gitlab-ci|\.gitlab/|\.claude/)|(^|/)CLAUDE\.md$|^\.catena/|(^|/)\.env($|\.(?!example$))'
[ -z "$(cfg file_protetti)" ] || RE_PROTETTI="$RE_PROTETTI|$(cfg file_protetti)"
RE_DOCS=$(cfg docs '^docs/|^README\.md$')
# File che la retrospettiva approvata può modificare (applica); mai .github/ né .env
RE_APPLICA='(^|/)CLAUDE\.md$|^\.claude/|^\.catena/config\.yml$|^docs/|^README\.md$'
WORKFLOW_CATENA=sviluppo.yml
WORKFLOW_VERIFICA=verifica.yml
# unione: l'issue si chiude quando la PR entra nella base; produzione: entrata in develop
# resta aperta con `in-develop` e la chiude il rilascio (tag-master del progetto)
CHIUDI_ISSUE=$(cfg chiudi_issue unione)

# ---------------------------------------------------------------- utilità
avviso() { echo "::warning::$*" >&2; }
errore() { echo "::error::$*" >&2; }
log() { echo "[catena] $*" >&2; }

# staging_enabled: vero se lo staging è acceso (la variabile CATENA_STAGING, se c'è, vale al posto
# della chiave `staging`)
staging_enabled() {
  local v; v=$(pf_variabile CATENA_STAGING)
  [ "${v:-$(cfg staging no)}" = si ]
}

# versione_del_ramo <ramo>: la versione x.y.z di release/x.y.z e hotfix/x.y.z; per gli hotfix
# della catena (hotfix/issue-N) l'ultimo tag x.y.z più uno sulla patch, saltando quelli che ci
# sono già (servono i tag nel checkout). Vuoto per gli altri rami
versione_del_ramo() {
  local tag ultimo ma mi pa versione
  case "$1" in
    hotfix/issue-*)
      tag=$(git tag -l | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' || true)
      ultimo=$(sort -V <<< "$tag" | tail -1)
      IFS=. read -r ma mi pa <<< "${ultimo:-0.0.0}"
      versione="$ma.$mi.$((pa + 1))"
      while grep -qxF "$versione" <<< "$tag"; do IFS=. read -r ma mi pa <<< "$versione"; versione="$ma.$mi.$((pa + 1))"; done ;;
    release/*|hotfix/*) versione=${1#*/} ;;
    *) return 0 ;;
  esac
  echo "$versione"
}

# ha <lista separata da spazi> <voce>
ha() { [[ " $1 " == *" $2 "* ]]; }

# tronca <n caratteri>: legge da stdin, taglia e segnala il taglio
tronca() { awk -v n="$1" '{ s = s $0 "\n" } END { if (length(s) > n) printf "%s\n[… troncato]\n", substr(s, 1, n); else printf "%s", s }'; }

# json_valido <file> <espressione jq che deve essere vera>
json_valido() { [ -f "$1" ] && jq -e "$2" "$1" > /dev/null 2>&1; }

# consumo <claude.json>: una riga con turni, costo e durata dell'esecuzione di Claude
consumo() {
  [ -f "$1" ] || { echo "consumo non disponibile"; return; }
  jq -r '"\(.num_turns // "?") turni, \((.total_cost_usd // 0) * 100 | round / 100) USD, \(((.duration_ms // 0) / 60000) | floor) min"' "$1" 2> /dev/null || echo "consumo non leggibile"
}

# riga_esecuzione: la riga finale dei commenti con il link all'esecuzione
riga_esecuzione() { printf '\n\nEsecuzione: %s\n' "$(pf_url_esecuzione)"; }

# ---------------------------------------------------------------- limite di utilizzo di Claude
# Il limite dell'abbonamento (5 ore, settimanale) non è un fallimento del lavoro: niente
# tentativo consumato, il turno resta e il guardiano riprende dopo il reset (docs/flusso.md)
RE_LIMITE='(?i)(usage limit|hit your (usage )?limit|limit reached|limit will reset|rate.?limit|out of extra usage|credit balance is too low)'

# limite_reset <testo dell'errore>: l'ora (epoch) dopo cui riprovare, con 5 minuti di margine.
# Riconosce "…|<epoch>" e "resets 3pm (Europe/Rome)" / "resets Oct 6, 1pm"; altrimenti fra un'ora
limite_reset() {
  local ora ep t tz
  ora=$(date -u +%s)
  ep=$(grep -oP '\|\K[0-9]{10}\b' <<< "$1" | sed -n 1p || true)
  if [ -z "$ep" ]; then
    t=$(grep -oiP 'resets?\s+(at\s+)?\K[^·∙\n]+' <<< "$1" | sed -n 1p || true)
    tz=$(grep -oP '\(\K[A-Za-z_]+(/[A-Za-z_]+)+(?=\))' <<< "$t" || true)
    t=$(sed -E 's/\(.*\)//; s/,//g; s/[[:space:]]+$//' <<< "$t")
    [ -z "$t" ] || ep=$(TZ=${tz:-UTC} date -d "$t" +%s 2> /dev/null || true)
    if [ -n "$ep" ] && [ "$ep" -le "$ora" ]; then ep=$((ep + 86400)); fi
  fi
  [ -n "$ep" ] || ep=$((ora + 3600))
  echo $((ep + 300))
}

# limite_claude <claude.json> <claude.err> <codice di uscita>: se Claude si è fermato per il
# limite di utilizzo stampa l'ora del reset (epoch), altrimenti esce con 1
limite_claude() {
  local testo
  testo=$({ jq -r 'select(.is_error == true) | .result // ""' "$1"; [ "$3" = 0 ] || tail -n 50 "$2"; } 2> /dev/null || true)
  grep -qP "$RE_LIMITE" <<< "$testo" || return 1
  limite_reset "$testo"
}

# pausa_limite <ruolo>: nel job esito, se la raccolta ha visto il limite (stato `limite`) lo
# scrive sull'issue con l'ora della ripresa, che il guardiano legge, ed esce. Il turno resta:
# la coda non avvia altro e il lavoro riparte dal punto giusto
pausa_limite() {
  [ "$(cat "$ESITO_DIR/stato" 2> /dev/null)" = limite ] || return 0
  local dopo quando
  dopo=$(grep -oE '^[0-9]+' "$ESITO_DIR/limite" 2> /dev/null || true)
  [ -n "$dopo" ] || dopo=$(($(date -u +%s) + 3600))
  quando=$(date -u -d "@$dopo" '+%d/%m alle %H:%M UTC')
  case "$1" in
    retrospettiva) printf '%s\n\nLa retrospettiva si è fermata per il limite di utilizzo di Claude (reset verso il %s). Non riparte da sola: si rilancia a mano dal workflow Sviluppo, passo `retrospettiva`.%s' \
      "$T_LIMITE" "$quando" "$(riga_esecuzione)" | pf_issue_commenta "$ISSUE" - ;;
    applica) printf '%s\n\nI consigli della retrospettiva non sono stati applicati per il limite di utilizzo di Claude (reset verso il %s). Dopo, rimetti `%s`.%s' \
      "$T_LIMITE" "$quando" "$E_RETRO_OK" "$(riga_esecuzione)" | pf_issue_commenta "$ISSUE" - ;;
    conflitti) printf '%s\n\nLa risoluzione dei conflitti della milestone si è fermata per il limite di utilizzo di Claude (reset verso il %s). Dopo, rilancia la verifica della pull request della milestone: l'\''unione la riavvia.%s' \
      "$T_LIMITE" "$quando" "$(riga_esecuzione)" | pf_issue_commenta "$ISSUE" - ;;
    *) printf '%s\n\nIl %s si è fermato per il limite di utilizzo di Claude: nessun tentativo consumato. Riprendo da solo dopo il %s.%s<!-- riprendi: %s -->\n' \
      "$T_LIMITE" "$1" "$quando" "$(riga_esecuzione)" "$dopo" | pf_issue_commenta "$ISSUE" - ;;
  esac
  log "$1: limite di Claude, ripresa dopo il $quando"
  exit 0
}

# limite_ripresa <issue>: se l'ultimo commento è una pausa per il limite stampa l'ora della ripresa
limite_ripresa() {
  pf_issue_commenti "$1" | jq -r --arg t "$T_LIMITE" 'last | .corpo // "" | select(startswith($t))' \
    | grep -oP '<!-- riprendi: \K[0-9]+' | sed -n 1p || true
}

# ---------------------------------------------------------------- issue e rami
# tipo_issue <etichette>: task | hotfix | vuoto
tipo_issue() { if ha "$1" "$E_HOTFIX"; then echo hotfix; elif ha "$1" "$E_TASK"; then echo task; fi; }

# base_di <tipo> [issue]: il ramo da cui parte e in cui torna il lavoro. Un task in una
# milestone torna nel ramo della milestone (docs/milestone.md)
base_di() {
  if [ "$1" = hotfix ]; then echo "$RAMO_PRODUZIONE"; return; fi
  local m=""; [ -z "${2:-}" ] || m=$(milestone_di "$2")
  if [ -n "$m" ]; then ramo_milestone "$m"; else echo "$RAMO_SVILUPPO"; fi
}

# ---------------------------------------------------------------- milestone (docs/milestone.md)
# milestone_di <issue>: il numero della milestone dell'issue, o vuoto
milestone_di() { pf_issue_milestone "$1" | jq -r '.numero // empty'; }
# ramo_milestone <numero>: il ramo che raccoglie i task della milestone
ramo_milestone() { echo "milestone/$1"; }
# milestone_da_ramo <ramo>: il numero, o vuoto se il ramo non è di una milestone
milestone_da_ramo() { if [[ "$1" =~ ^milestone/([0-9]+)$ ]]; then echo "${BASH_REMATCH[1]}"; fi; }

# ramo_di <issue> <tipo>: issue-<n>, oppure hotfix/issue-<n>
ramo_di() { if [ "$2" = hotfix ]; then echo "hotfix/issue-$1"; else echo "issue-$1"; fi; }

# issue_da_ramo <ramo>: il numero, o vuoto se il ramo non è della catena
issue_da_ramo() { if [[ "$1" =~ ^(hotfix/)?issue-([0-9]+)$ ]]; then echo "${BASH_REMATCH[2]}"; fi; }

# prefisso_di <tipo>: il prefisso del commit squash richiesto dal workflow di release
prefisso_di() { if [ "$1" = hotfix ]; then cfg prefisso_hotfix fix; else cfg prefisso_task feat; fi; }

# titolo_squash <titolo> <tipo> [issue]: "feat: titolo (#n)", senza raddoppiare un prefisso già presente
titolo_squash() {
  local titolo=$1 pref; pref=$(prefisso_di "$2")
  [[ "$titolo" =~ ^[a-z]+(\([^\)]*\))?!?:\  ]] || titolo="$pref: $titolo"
  if [ -n "${3:-}" ]; then echo "$titolo (#$3)"; else echo "$titolo"; fi
}
# commento_con_titolo <issue> <titolo>: il corpo dell'ultimo commento che comincia così (vuoto se nessuno)
commento_con_titolo() { pf_issue_commenti "$1" | jq -r --arg t "$2" '[.[] | select(.corpo | startswith($t))] | last | .corpo // ""'; }

# conta_commenti <issue> <titolo...>: quanti commenti cominciano con uno dei titoli
conta_commenti() {
  local issue=$1; shift
  pf_issue_commenti "$issue" | jq -r --args '[.[] | select(.corpo as $c | $ARGS.positional | any(. as $t | $c | startswith($t)))] | length' "$@"
}

# domanda_aperta <issue o sotto-task>: vero se, tra i commenti che cominciano con T_DOMANDA_DEV o
# T_RISPOSTA, l'ultimo è una domanda del developer (il team leader non ha ancora risposto)
domanda_aperta() {
  pf_issue_commenti "$1" | jq -e --arg d "$T_DOMANDA_DEV" --arg r "$T_RISPOSTA" \
    '[.[] | select(.corpo | startswith($d) or startswith($r))] | last | (.corpo // "") | startswith($d)' > /dev/null
}

# domande_md <issue o sotto-task>: le domande del developer e le risposte, in ordine
domande_md() {
  pf_issue_commenti "$1" | jq -r --arg d "$T_DOMANDA_DEV" --arg r "$T_RISPOSTA" \
    '[.[] | select(.corpo | startswith($d) or startswith($r)) | .corpo] | join("\n\n---\n\n")'
}

# aspetta_produzione <base>: vero se l'issue, unita in quella base, resta aperta fino al rilascio
# (in un ramo di milestone la base non è develop: l'issue si chiude all'unione, il riferimento resta nella milestone)
aspetta_produzione() { [ "$CHIUDI_ISSUE" = produzione ] && [ "$1" = "$RAMO_SVILUPPO" ]; }

# riferimento_issue <issue> <base>: la riga per PR e commit. "Closes" in develop (ramo
# predefinito) farebbe chiudere l'issue a GitHub; "Refs" la lascia aperta per il rilascio
riferimento_issue() { if aspetta_produzione "$2"; then echo "Refs #$1"; else echo "Closes #$1"; fi; }

# issue_unita <issue> <base> <testo>: l'issue dopo l'unione: chiusa, oppure aperta con
# `in-develop` fino al rilascio; senza turno; poi, se il giro ha avuto problemi, la retrospettiva
issue_unita() {
  if aspetta_produzione "$2"; then
    pf_commenta_testo "$1" "$3 Resta aperta finché non va in produzione: se qualcosa non va, scrivilo qui."
    pf_etichetta_aggiungi "$1" "$E_IN_DEVELOP"
  else
    [ "$(pf_issue_stato "$1")" != OPEN ] || pf_issue_chiudi "$1"
    pf_commenta_testo "$1" "$3"
  fi
  turno "$1" ""
  retrospettiva_avvia "$1" || log "retrospettiva non avviata"
}

# ramo_retro <issue>: il ramo della PR che applica i consigli della retrospettiva
ramo_retro() { echo "retrospettiva/issue-$1"; }

# giro_con_problemi <issue>: vero se il giro ha avuto domande, giri di revisione, riparazioni,
# risultati non validi, escalation, domande del developer o tentativi falliti
giro_con_problemi() {
  local n
  if [ "$(conta_commenti "$1" "$T_DOMANDA" "$T_REV_SOTTOTASK" "$T_REV_RIMOSSI" "$T_REV_RISERVE" "$T_RIPARAZIONE" \
    "Team leader: risultato non valido" "Revisore: risultato non valido")" -gt 0 ]; then return 0; fi
  # Sotto-task anche chiusi
  for n in $(pf_sottoissue "$1" | jq -r '.[].numero'); do
    if [ "$(conta_commenti "$n" "$T_ESCALATION" "$T_DOMANDA_DEV" "Tentativo ")" -gt 0 ]; then return 0; fi
  done
  return 1
}

# retrospettiva_avvia <issue>: se la chiave `retrospettiva` non è `no` e il giro ha avuto problemi
retrospettiva_avvia() {
  [ "$(cfg retrospettiva si)" != no ] || return 0
  if giro_con_problemi "$1"; then passo retrospettiva "$1"; fi
  return 0
}

# corsia_di <specifica>: diretta | completa (la riga "Corsia: diretta" nella specifica)
corsia_di() { if grep -qiE '^Corsia:[[:space:]]*diretta' <<< "$1"; then echo diretta; else echo completa; fi; }

# senza_test <corpo sottotask>: vero se il corpo ha la riga "Test: no"
senza_test() { tr -d '\r' <<< "$1" | grep -qx 'Test: no'; }

# elenco_riga <testo> <prefisso>: i valori della riga "<prefisso>: a, b", uno per riga
elenco_riga() {
  tr -d '\r' <<< "$1" | sed -n "s/^$2:[[:space:]]*//p" | tr ',' '\n' \
    | sed -E 's/^[[:space:]`]+//; s/[[:space:]`]+$//' | grep -v '^$' || true
}

# test_bloccati <testo>: i test della base che il revisore ha fatto ripristinare e che il
# developer non può toccare (la riga "Test bloccati: a, b" del sotto-task), uno per riga
test_bloccati() { elenco_riga "$1" "Test bloccati"; }

# Manifest delle dipendenze (li giudica il revisore, manifest.diff) e lock (enormi: fuori dal diff)
RE_MANIFEST=$(cfg file_dipendenze '(^|/)(package\.json|composer\.json|requirements[^/]*\.txt|pyproject\.toml|Cargo\.toml|go\.mod|Gemfile)$')
RE_LOCK='(^|/)(package-lock\.json|npm-shrinkwrap\.json|yarn\.lock|pnpm-lock\.yaml|composer\.lock|Cargo\.lock|poetry\.lock|uv\.lock|Gemfile\.lock|go\.sum)$'
LOCK_ESCLUSI=(':(exclude,glob)**/package-lock.json' ':(exclude,glob)**/npm-shrinkwrap.json' ':(exclude,glob)**/yarn.lock'
  ':(exclude,glob)**/pnpm-lock.yaml' ':(exclude,glob)**/composer.lock' ':(exclude,glob)**/Cargo.lock'
  ':(exclude,glob)**/poetry.lock' ':(exclude,glob)**/uv.lock' ':(exclude,glob)**/Gemfile.lock' ':(exclude,glob)**/go.sum')

# righe_sottotask <file esito> <elemento jq>: le righe di servizio in fondo al corpo di un
# sotto-task. `== false` e non `// true`: per jq `false // true` vale true
righe_sottotask() {
  local tb
  [ "$(jq -r "$2.test == false" "$1")" != true ] || printf '\nTest: no\n'
  tb=$(jq -r "($2.test_bloccati // []) | join(\", \")" "$1")
  [ -z "$tb" ] || printf '\nTest bloccati: %s\n' "$tb"
}

# Validazione jq di un elenco di sotto-task (team leader e revisore)
SOTTOTASK_VALIDI='all(.[]; (.titolo | type) == "string" and (.titolo | length) > 0 and (.descrizione | type) == "string"
  and ((.test // true) | type) == "boolean"
  and ((.test_bloccati // []) | type) == "array" and all((.test_bloccati // [])[]; type == "string" and length > 0))'

# esegui <comando shell>: sempre nel `container` di config.yml, con il repository intero
# montato in /lavoro (cwd /lavoro)
esegui() {
  local container; container=$(cfg container)
  [ -n "$container" ] || { errore "manca la chiave \`container\` in .catena/config.yml: i controlli girano solo nel container"; return 1; }
  # shellcheck disable=SC2046
  docker run --rm --network "$(cfg container_rete host)" -e NO_COLOR=1 -e FORCE_COLOR=0 -e CI=1 $(cfg container_opzioni) \
    -v "$REPO_DIR:/lavoro" -w /lavoro "$container" sh -c "$1"
}

# chown_cambiati: nel container i file li scrive root; quelli cambiati tornano all'utente del runner
chown_cambiati() {
  local container changed; container=$(cfg container)
  [ -n "$container" ] || return 0
  mapfile -t changed < <(git -C "$REPO_DIR" status --porcelain | cut -c4-)
  [ "${#changed[@]}" -eq 0 ] || docker run --rm -v "$REPO_DIR:/r" -w /r "$container" chown "$(id -u):$(id -g)" -- "${changed[@]}" > /dev/null 2>&1 || true
}

# ---------------------------------------------------------------- turni
# Sull'issue una sola etichetta `turn-*` alla volta: di chi è la palla. `turn-human` = aspetta il
# proprietario (domanda, blocco, preflight): un suo commento o `auto` la fa ripartire. Lo stato
# vero resta nei commenti e nel ramo (avvio.sh riparte da lì); l'etichetta dice di chi è il turno.

# turno <issue> <etichetta o vuoto>: toglie i `turn-*` diversi da quella e la aggiunge se manca
turno() {
  local issue=$1 nuova=${2:-} presenti togli="" e
  presenti=$(pf_issue_etichette "$issue")
  for e in $presenti; do
    if [[ "$e" == turn-* && "$e" != "$nuova" ]]; then togli+="${togli:+,}$e"; fi
  done
  if [ -n "$togli" ]; then pf_etichetta_togli "$issue" "$togli"; fi
  if [ -n "$nuova" ] && ! ha "$presenti" "$nuova"; then pf_etichetta_aggiungi "$issue" "$nuova"; fi
  return 0
}

# in_corso <etichette>: vero se c'è un `turn-*` diverso da turn-human
in_corso() {
  local e
  for e in $1; do
    if [[ "$e" == turn-* && "$e" != "$E_TURN_HUMAN" ]]; then return 0; fi
  done
  return 1
}

# issue_in_corso: JSON [{numero, etichette[], aggiornata}] delle issue principali (non sotto-task) in corso
issue_in_corso() {
  pf_issue_aperte | jq --arg s "$E_SOTTOTASK" --arg h "$E_TURN_HUMAN" \
    '[.[] | select((.etichette | index($s) | not) and any(.etichette[]; startswith("turn-") and . != $h))]'
}

# passo <passo> <issue> [sottotask] [tentativo] [file nota]: mette il turno e avvia il passo
passo() {
  local t=""
  case "$1" in
    team-leader) t=$E_TURN_TL ;;
    developer) t=$E_TURN_DEV ;;
    revisore) t=$E_TURN_REV ;;
    editor) t=$E_TURN_ED ;;
    chiusura) t=$E_TURN_CI ;;
  esac
  if [ -n "$t" ]; then
    turno "$2" "$t"
    if [ -n "${3:-}" ] && [ "$3" != "$2" ] && { [ "$1" = developer ] || [ "$1" = team-leader ]; }; then turno "$3" "$t"; fi
  fi
  pf_passo_avvia "$@"
}

# fermo <issue> [sottotask]: aspetta il proprietario: l'issue a turn-human, il sotto-task senza turno
fermo() {
  turno "$1" "$E_TURN_HUMAN"
  if [ -n "${2:-}" ] && [ "$2" != "$1" ]; then turno "$2" ""; fi
  return 0
}

# ---------------------------------------------------------------- git
git_identita() {
  git -C "$REPO_DIR" config user.name "${GIT_NOME:-catena-agenti[bot]}"
  git -C "$REPO_DIR" config user.email "${GIT_EMAIL:-catena-agenti@users.noreply.github.com}"
}

# ramo_checkout <ramo> <base>: il ramo remoto se esiste, altrimenti nuovo dalla base
ramo_checkout() {
  cd "$REPO_DIR"
  git fetch -q origin "+refs/heads/*:refs/remotes/origin/*"
  if git show-ref -q --verify "refs/remotes/origin/$1"; then
    git checkout -q -B "$1" "origin/$1"
  else
    git checkout -q -B "$1" "origin/$2"
  fi
}

# commit_sul_ramo <ramo> <soggetto> <base>: il ramo remoto ha un commit con quel soggetto esatto?
commit_sul_ramo() {
  cd "$REPO_DIR"
  git show-ref -q --verify "refs/remotes/origin/$1" || return 1
  # grep senza -q: con -q esce al primo riscontro, git log prende SIGPIPE e con pipefail
  # la funzione direbbe "no" proprio quando il commit c'è
  git log --format=%s "origin/$3..origin/$1" | grep -xF -- "$2" > /dev/null
}

# commit_prima_di <ramo> <issue o sottotask> <base>: il commit del ramo prima del primo commit
# che riguarda quel numero (wip:, feat:, fix: #n); vuoto se non ce n'è nessuno
commit_prima_di() {
  cd "$REPO_DIR"
  local primo
  primo=$(git log --reverse --format='%H %s' "origin/$3..origin/$1" | grep -E " (wip|feat|fix|chore): #$2( |$)" | sed -n 1p | cut -d' ' -f1)
  [ -n "$primo" ] && git rev-parse "$primo^"
}

# ripristina_protetti <base>: nel checkout corrente rimette come nella base i file protetti
# toccati (o li cancella se nuovi). Stampa l'elenco dei file ripristinati, uno per riga.
ripristina_protetti() {
  cd "$REPO_DIR"
  local f
  git add -A -- . ":!esito.json" > /dev/null 2>&1 || true
  git diff --cached --name-only --no-renames | grep -P "$RE_PROTETTI" | while read -r f; do
    if git cat-file -e "origin/$1:$f" 2> /dev/null; then
      git checkout -q "origin/$1" -- "$f"
    else
      git rm -q --cached -- "$f" > /dev/null 2>&1 || true
      rm -f -- "$f"
    fi
    echo "$f"
  done
}

# file_vietati <base> <file dei test bloccati>: nella patch nell'indice (rispetto a HEAD)
# i file protetti o e2e toccati, e i test bloccati dal revisore toccati (qualsiasi stato).
# I test della base non bloccati sono ammessi. Uno per riga; vuoto se la patch è pulita
file_vietati() {
  cd "$REPO_DIR" || return 1
  local st f
  git diff --cached --name-status --no-renames HEAD | while IFS=$'\t' read -r st f; do
    if grep -qP -- "$RE_PROTETTI|$RE_E2E" <<< "$f"; then echo "$f"; continue; fi
    if [ -s "$2" ] && grep -qxF -- "$f" "$2"; then echo "$f"; fi
  done
}

# test_base_toccati <base> <rif>: i test che esistono in origin/<base> e che l'indice ha
# modificato o cancellato rispetto a <rif>. Righe "M<TAB>file" o "D<TAB>file"
test_base_toccati() {
  cd "$REPO_DIR" || return 1
  local st f
  git diff --cached --name-status --no-renames "$2" | while IFS=$'\t' read -r st f; do
    [ "$st" = M ] || [ "$st" = D ] || continue
    grep -qP -- "$RE_TEST" <<< "$f" || continue
    git cat-file -e "origin/$1:$f" 2> /dev/null || continue
    printf '%s\t%s\n' "$st" "$f"
  done
}

# ---------------------------------------------------------------- adattatore della piattaforma
# shellcheck source=../piattaforme/github/adattatore.sh
source "$CATENA/piattaforme/$PIATTAFORMA/adattatore.sh"
