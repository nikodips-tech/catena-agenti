#!/usr/bin/env bash
# Prove del motore della catena: funzioni e script di .catena/motore con un gh e un claude finti
# (niente GitHub, niente Claude). Si lanciano con `bash .catena/prove/gira.sh`, in un container.
set -uo pipefail
export GH_REPO=prova/prova PROPRIETARIO=capo RUNNER_TEMP=/tmp/rt
mkdir -p $RUNNER_TEMP
git config --global user.name prova; git config --global user.email prova@example.com; git config --global init.defaultBranch develop
git config --global --add safe.directory '*'
ok=0; ko=0
uguale() { if [ "$2" = "$3" ]; then ok=$((ok+1)); echo "ok   $1"; else ko=$((ko+1)); echo "KO   $1: atteso [$3] avuto [$2]"; fi; }

# ---- repository di prova
rm -rf /tmp/origine /tmp/repo; mkdir /tmp/origine && cd /tmp/origine && git init -q
mkdir -p .catena .github/workflows src
printf 'ramo_sviluppo: develop\ncontainer: node:22-alpine\nservizi:\nprefisso_task: feat   # commento\nchiudi_issue: produzione\n' > .catena/config.yml
echo "on: push" > .github/workflows/ci.yml; echo uno > src/a.txt
git add -A; git commit -qm base
git clone -q /tmp/origine /tmp/repo
export REPO_DIR=/tmp/repo MOTORE=/motore/.catena/motore
source /motore/.catena/motore/comune.sh

uguale "cfg valore" "$(cfg container)" "node:22-alpine"
uguale "cfg con commento" "$(cfg prefisso_task x)" "feat"
uguale "cfg vuota nel lavoro → predefinito" "$(cfg servizi pred)" "pred"
uguale "cfg dal motore" "$(cfg lanci_massimi 1)" "8"
uguale "titolo_commit" "$(titolo_commit 'Verifica dei dati' feat 118)" "feat: Verifica dei dati (#118)"
uguale "titolo_commit con prefisso" "$(titolo_commit 'fix: cosa' feat 3)" "fix: cosa (#3)"
uguale "numero_da_ramo" "$(numero_da_ramo catena/118)" "118"
uguale "numero_da_ramo altro" "$(numero_da_ramo issue-118)" ""
uguale "milestone_da_ramo" "$(milestone_da_ramo milestone/1)" "1"

# ---- limite di Claude (limite.json è una risposta vera della CLI al limite delle 5 ore)
ora=$(date -u +%s)
dopo=$(limite_claude /prove/limite.json /dev/null) && rc=0 || rc=$?
uguale "limite riconosciuto" "$rc" "0"
atteso=$(date -u -d "2am" +%s); [ "$atteso" -gt "$ora" ] || atteso=$((atteso+86400))
uguale "limite: reset alle 2 UTC + 5 min" "$dopo" "$((atteso+300))"
echo '{"is_error":false,"subtype":"success","result":"fatto, nessun limit reached qui? no"}' > /tmp/okj.json
echo '{"is_error":true,"subtype":"error_during_execution","result":"API Error: 529 overloaded"}' > /tmp/err.json
limite_claude /tmp/err.json /dev/null > /dev/null && rc=0 || rc=$?
uguale "errore generico non è il limite" "$rc" "1"
# il giorno fra tre giorni: con una data fissa la prova scade (un reset passato vale per domani)
g=$(LC_ALL=C date -u -d '+3 days' '+%b %-d')
r=$(limite_reset "You've hit your weekly limit · resets $g, 1pm (Europe/Rome)")
uguale "limite settimanale con fuso" "$r" "$(( $(TZ=Europe/Rome date -d "$g 1pm" +%s) + 300 ))"
r=$(limite_reset "Claude usage limit reached|1796900000")
uguale "limite con epoch" "$r" "1796900300"

# ---- segni nei commenti
commenti_json() { cat /tmp/commenti.json; }
c() { jq -n --arg a "$1" --arg b "$2" '{id: 1, autore: $a, quando: "2026-12-10T08:00:00Z", corpo: $b}'; }
fai() { jq -s '.' > /tmp/commenti.json; }
{ c capo "ciao"; c bot "parto <!-- catena:lancio nuovo -->"; c bot "x <!-- catena:nota -->"; c bot "parto <!-- catena:lancio -->"; } | fai
uguale "lanci: nuovo + 1" "$(lanci_contati 1)" "2"
uguale "ultimo segno" "$(ultimo_segno 1)" "lancio"
{ c bot "parto <!-- catena:lancio -->"; c bot "parto <!-- catena:lancio -->"; c capo "riprova così"; c bot "parto <!-- catena:lancio nuovo -->"; } | fai
uguale "lanci: il commento del proprietario azzera" "$(lanci_contati 1)" "1"
{ c bot "parto <!-- catena:lancio -->"; c bot "## Pausa <!-- catena:pausa riprendi=1796900000 -->"; c bot "## Stato del lavoro

appunti

riga uno
riga due
<!-- catena:stato -->"; } | fai
uguale "pausa_fino" "$(pausa_fino 1)" "1796900000"
uguale "ultimo segno pausa" "$(ultimo_segno 1)" "pausa"
uguale "stato_leggi" "$(stato_leggi 1 | tr -d '\n')" "riga unoriga due"
{ c bot "parto <!-- catena:lancio -->"; c bot "## Pausa <!-- catena:pausa riprendi=1796900000 -->"; c bot "parto <!-- catena:lancio -->"; } | fai
uguale "pausa superata da un lancio" "$(pausa_fino 1)" ""
uguale "lanci: una pausa non conta" "$(lanci_contati 1)" "1"
echo '[]' > /tmp/commenti.json
uguale "nessun commento: lanci" "$(lanci_contati 1)" "0"
uguale "nessun commento: segno" "$(ultimo_segno 1)" ""
uguale "nessun commento: pausa" "$(pausa_fino 1)" ""

# ---- impacchetta (estratta da lavoro.sh)
eval "$(sed -n '/^impacchetta() {/,/^}/p' /motore/.catena/motore/lavoro.sh)"
ESITO=/tmp/esito; mkdir -p $ESITO
cd /tmp/repo; git checkout -q -B catena/1 origin/develop; INIZIO=$(git rev-parse HEAD); UNITA=""
impacchetta "feat: niente" && rc=0 || rc=$?
uguale "impacchetta: niente di nuovo" "$rc" "1"
echo due > src/b.txt; git add -A; git commit -qm "intermedio 1"; echo tre >> src/a.txt; echo "on: pull_request" > .github/workflows/ci.yml; echo nuovo > .github/workflows/x.yml
impacchetta "feat: cosa (#1)" && rc=0 || rc=$?
uguale "impacchetta: novità" "$rc" "0"
uguale "un solo commit sopra l'inizio" "$(git rev-list --count $INIZIO..HEAD)" "1"
uguale "messaggio" "$(git log -1 --format=%s)" "feat: cosa (#1)"
uguale "file del lavoro presenti" "$(cat src/b.txt) $(tail -n1 src/a.txt)" "due tre"
uguale "workflow rimessi come prima" "$(cat .github/workflows/ci.yml); $(ls .github/workflows | tr '\n' ' ')" "on: push; ci.yml "
uguale "diff dei workflow salvato" "$(grep -c 'pull_request\|nuovo' $ESITO/workflow.diff)" "2"
uguale "albero pulito" "$(git status --porcelain)" ""

# con la base andata avanti e un conflitto risolto a metà dall'agente (merge in corso)
cd /tmp/origine; echo base2 > src/c.txt; echo uno-base > src/a.txt; git add -A; git commit -qm "base avanti"
cd /tmp/repo; git fetch -q origin; INIZIO=$(git rev-parse HEAD); UNITA=$(git rev-parse origin/develop)
git merge -q --no-edit origin/develop > /dev/null 2>&1 && echo "(merge senza conflitti)" || true
uguale "conflitto presente" "$(git diff --name-only --diff-filter=U)" "src/a.txt"
printf 'uno-base\ntre\n' > src/a.txt
impacchetta "feat: cosa (#1)" && rc=0 || rc=$?
uguale "impacchetta dopo il merge" "$rc" "0"
uguale "due genitori: inizio e base" "$(git log -1 --format=%P)" "$INIZIO $UNITA"
uguale "la base è dentro" "$(cat src/c.txt)" "base2"
git merge-base --is-ancestor origin/develop HEAD && rc=0 || rc=$?
uguale "base antenata della testa" "$rc" "0"
# merge annullato dall'agente: la base non deve risultare unita
cd /tmp/origine; echo base3 > src/a.txt; git add -A; git commit -qm "base avanti 2"
cd /tmp/repo; git fetch -q origin; INIZIO=$(git rev-parse HEAD); UNITA=$(git rev-parse origin/develop)
git merge -q --no-edit origin/develop > /dev/null 2>&1 || git merge --abort
echo quattro > src/d.txt
impacchetta "wip" && rc=0 || rc=$?
uguale "merge annullato: un solo genitore" "$(git log -1 --format=%P)" "$INIZIO"


# ---- un ramo creato dopo il checkout (quello di una milestone nuova) arriva con aggiorna_rami
cd /tmp/origine; git branch milestone/2
cd /tmp/repo
git show-ref -q --verify refs/remotes/origin/milestone/2 && rc=0 || rc=1
uguale "ramo nuovo: prima il checkout non lo conosce" "$rc" "1"
aggiorna_rami segretissimo && rc=0 || rc=$?
uguale "aggiorna_rami riesce" "$rc" "0"
git show-ref -q --verify refs/remotes/origin/milestone/2 && rc=0 || rc=1
uguale "ramo nuovo: dopo c'è" "$rc" "0"
uguale "il token non resta nel checkout" "$(grep -rl -e segretissimo -e "$(printf 'x-access-token:segretissimo' | base64)" .git/config .git/FETCH_HEAD 2> /dev/null | wc -l)" "0"

# ---- la milestone va avanti (gh finto: risponde dai file in /tmp/gh)
mkdir -p /tmp/gh; : > /tmp/gh/log
gh() {
  local f="" i a=("$@") src
  for ((i = 0; i < ${#a[@]}; i++)); do [ "${a[i]}" != --jq ] || f=${a[i+1]}; done
  echo "$*" >> /tmp/gh/log
  case "$*" in
    *"issues?milestone=1&state=open"*) src=/tmp/gh/aperti.json ;;
    *"issues?milestone=1&state=closed"*) src=/tmp/gh/chiusi.json ;;
    *"branches/"*) [ -e /tmp/gh/ramo ]; return ;;
    *"compare/"*) src=/tmp/gh/compare.json ;;
    *"milestones/1"*) src=/tmp/gh/milestone.json ;;
    *"/labels"*) return 0 ;;
    *"issues/118/comments"*) src=/tmp/gh/commenti.json ;;
    *"issues/118"*) src=/tmp/gh/issue118.json ;;
    "pr list"*) src=/tmp/gh/pr.json ;;
    "pr create"*) echo "https://github.com/prova/prova/pull/200"; return 0 ;;
    *) echo "gh non previsto: $*" >&2; return 1 ;;
  esac
  if [ -n "$f" ]; then jq -rc "$f" "$src"; else cat "$src"; fi
}
export APP_TOKEN=finto
i() { jq -n --argjson n "$1" --arg e "${2:-}" '{number: $n, title: "Task \($n)", state: "open", labels: ($e | split(",") | map(select(. != "") | {name: .}))}'; }
echo '{"title":"Admin separata"}' > /tmp/gh/milestone.json
echo '{"ahead_by":3}' > /tmp/gh/compare.json
echo '[]' > /tmp/gh/pr.json; touch /tmp/gh/ramo
{ i 116; i 117; } | jq -s . > /tmp/gh/chiusi.json
i 118 | jq '.state = "closed"' > /tmp/gh/issue118.json

# il difetto del 10 dicembre 2026: l'elenco dà ancora per aperta l'issue appena chiusa
i 118 vai | jq -s . > /tmp/gh/aperti.json
uguale "milestone: l'appena chiusa non riparte, si apre la pull request" "$(milestone_avanti 1 118 2> /dev/null)" "pr 200"
uguale "milestone: nessun vai rimesso all'issue chiusa" "$(grep -c 'issues/118/labels' /tmp/gh/log)" "0"
uguale "milestone: il corpo elenca anche l'ultima issue, una volta sola" "$(grep -c '^- #' /tmp/rt/corpo-milestone.md) $(grep -c '^- #118 ' /tmp/rt/corpo-milestone.md)" "3 1"
{ i 116; i 117; i 118; } | jq -s . > /tmp/gh/chiusi.json
milestone_avanti 1 118 > /dev/null 2>&1
uguale "milestone: niente doppioni se l'elenco delle chiuse è già aggiornato" "$(grep -c '^- #118 ' /tmp/rt/corpo-milestone.md)" "1"

{ i 118 vai; i 119 domanda; i 120; i 121 sotto-task; i 122; } | jq -s . > /tmp/gh/aperti.json
uguale "milestone: via al primo task libero" "$(milestone_avanti 1 118 2> /dev/null)" "task 120"
{ i 119 domanda; i 121 sotto-task; } | jq -s . > /tmp/gh/aperti.json
uguale "milestone: restano solo task in attesa del proprietario" "$(milestone_avanti 1 118 2> /dev/null)" ""

echo '[]' > /tmp/gh/aperti.json
uguale "milestone: senza issue appena chiusa (dalla guardia)" "$(milestone_avanti 1 2> /dev/null)" "pr 200"
echo '[{"number":200,"headRefOid":"abc","baseRefName":"develop","labels":[],"title":"x"}]' > /tmp/gh/pr.json
uguale "milestone: pull request già aperta" "$(milestone_avanti 1 2> /dev/null)" ""
echo '[]' > /tmp/gh/pr.json; echo '{"ahead_by":0}' > /tmp/gh/compare.json
uguale "milestone: niente da portare in develop" "$(milestone_avanti 1 2> /dev/null)" ""
echo '{"ahead_by":3}' > /tmp/gh/compare.json; rm /tmp/gh/ramo
uguale "milestone: il ramo non c'è" "$(milestone_avanti 1 2> /dev/null)" ""

# ---- consumo
jq -n '[{body: "## Pull request pronta\n\n#1 verso `develop`. _2 chiamate, 62 turni, 2.83 USD stimati, 14 min_\n\n<!-- catena:consegna -->"},
        {body: "Catena: riparto. _1 chiamate, 20 turni, 0.50 USD stimati, 6 min_ [esecuzione](x)"},
        {body: "Unita. _In tutto: 2 lanci, 3 chiamate, 82 turni, 3.33 USD stimati, 20 min._"},
        {body: "Developer: fatto (48 turni, 0.54 USD, 6 min)."}, {body: null}]' > /tmp/gh/commenti.json
uguale "consumo: somma i lanci, non il totale né la catena di prima" "$(consumo_totale 118)" "2 lanci, 3 chiamate, 82 turni, 3.33 USD stimati, 20 min"
echo '[{"body":"ciao"}]' > /tmp/gh/commenti.json
uguale "consumo: nessun dato" "$(consumo_totale 118)" ""
unset -f gh


# ---- consumo con token a turno e ripartenze
gh() { jq -r '.[] | .body // ""' /tmp/gh/commenti.json; }
jq -n '[{body: "Pronta. _2 chiamate, 62 turni, 2.83 USD stimati, 14 min_"},
        {body: "Riparto. _5 chiamate, 200 turni, 4.00 USD stimati, 30 min, 90k token a turno, 1 ripartenza_"},
        {body: "Aggiornata. _3 chiamate, 100 turni, 1.00 USD stimati, 10 min, 30k token a turno_"}]' > /tmp/gh/commenti.json
uguale "consumo: token a turno pesati sui turni che li riportano, ripartenze sommate" "$(consumo_totale 118)" "3 lanci, 10 chiamate, 362 turni, 7.83 USD stimati, 54 min, 70k token a turno, 1 ripartenza"
unset -f gh

# ---- sessioni a tappe (claude finto: risponde dai file /tmp/c/risposta-<n>.json)
mkdir -p /tmp/bin /tmp/c /tmp/esito-c /tmp/log-c
cat > /tmp/bin/claude <<'FINTO'
#!/usr/bin/env bash
C=/tmp/c; n=$(( $(cat $C/n 2> /dev/null || echo 0) + 1 )); echo $n > $C/n
r=no; t=""; a=("$@"); for ((i = 0; i < ${#a[@]}; i++)); do [ "${a[i]}" != --resume ] || r=${a[i+1]}; [ "${a[i]}" != --max-turns ] || t=${a[i+1]}; [ "${a[i]}" != --model ] || m=${a[i+1]}; done
echo "$n sessione=$r turni=$t modello=$m: $(printf '%s' "$2" | tr '\n' ' ' | cut -c1-700)" >> $C/log
# Come la CLI vera: il costo di una chiamata che riprende una sessione è il totale della
# sessione fino a lì. Con $C/da-zero fa come le versioni vecchie: solo il costo della chiamata
id=$(jq -r .session_id $C/risposta-$n.json); prima=0
[ "$r" = no ] || [ -e $C/da-zero ] || prima=$(cat $C/costo-$r 2> /dev/null || echo 0)
tot=$(awk -v a="$prima" -v b="$(jq -r .total_cost_usd $C/risposta-$n.json)" 'BEGIN { printf "%.6f", a + b }')
echo "$tot" > $C/costo-$id
jq --argjson c "$tot" '.total_cost_usd = $c' $C/risposta-$n.json
FINTO
chmod +x /tmp/bin/claude
risposta() { # <n> <esito> <sessione> <turni> <token letti> [costo della chiamata] [di cui scritti in cache] [sotto-agenti]
  jq -n --arg s "$2" --arg id "$3" --argjson t "$4" --argjson k "$5" --argjson c "${6:-0.5}" --argjson w "${7:-0}" --argjson a "${8:-0}" \
    '{type: "result", subtype: $s, is_error: ($s != "success"), session_id: $id, num_turns: $t, total_cost_usd: $c, duration_ms: 60000, usage: {input_tokens: 10, cache_read_input_tokens: ($k - $w), cache_creation_input_tokens: $w, output_tokens: 5}, subagent_stats: {spawned: $a}}' > /tmp/c/risposta-$1.json
}
tappe() { # il resto delle prove non deve vedere queste variabili: tutto in una sotto-shell
  ( export PATH=/tmp/bin:$PATH ESITO=/tmp/esito-c LOG_DIR=/tmp/log-c LAVORO=/tmp/rt/catena
    rm -f /tmp/c/n /tmp/c/log /tmp/c/costo-* $ESITO/*; mkdir -p $LAVORO
    source /motore/.catena/motore/claude.sh
    MODELLO=sonnet; PROMPT_BASE="Sei un agente."; PAUSA_ERRORE=0
    "$@" 2> /tmp/c/err; echo "esce $?" >> /tmp/c/log; consumo > /tmp/c/consumo )
}
uguale "config: 60 turni, soglia a 120k" "$(REPO_DIR=/motore cfg turni) $(REPO_DIR=/motore cfg contesto_massimo)" "60 120000"

# sotto la soglia: finiti i turni continua la stessa sessione
risposta 1 error_max_turns s1 60 3000000; risposta 2 success s1 10 600000
tappe sessione_claude "Sei un agente."
uguale "tappe: sotto la soglia continua la stessa sessione" "$(cut -d: -f1 /tmp/c/log | tr '\n' ';')" "1 sessione=no turni=60 modello=sonnet;2 sessione=s1 turni=60 modello=sonnet;esce 0;"
uguale "tappe: consumo con i token a turno" "$(cat /tmp/c/consumo)" "2 chiamate, 70 turni, 1.00 USD stimati, 2 min, 51k token a turno"

# sopra la soglia: appunti nella sessione vecchia, poi una sessione nuova che riparte da lì
risposta 1 error_max_turns s1 60 9000000; risposta 2 success s1 2 300000; risposta 3 success s2 20 800000
tappe sessione_claude "Sei un agente."
uguale "tappe: sopra la soglia appunti e sessione nuova" "$(cut -d: -f1 /tmp/c/log | tr '\n' ';')" "1 sessione=no turni=60 modello=sonnet;2 sessione=s1 turni=15 modello=sonnet;3 sessione=no turni=60 modello=sonnet;esce 0;"
uguale "tappe: la vecchia sessione aggiorna gli appunti" "$(sed -n 2p /tmp/c/log | grep -c 'Aggiorna adesso /tmp/esito-c/stato.md')" "1"
uguale "tappe: la nuova riparte dalle istruzioni e dagli appunti" "$(sed -n 3p /tmp/c/log | grep -c ': Sei un agente.  Il lavoro è già cominciato in una sessione precedente.*/tmp/esito-c/stato.md')" "1"
uguale "tappe: la ripartenza è nel consumo" "$(cat /tmp/c/consumo)" "3 chiamate, 82 turni, 1.50 USD stimati, 3 min, 123k token a turno, 1 ripartenza"

# una sessione finita ma già lunga: il messaggio dopo (controlli rossi) va a una sessione nuova
risposta 1 success s1 50 9000000; risposta 2 success s1 2 300000; risposta 3 success s2 5 100000
due() { sessione_claude "Sei un agente." && sessione_claude "I controlli sono rossi."; }
tappe due
uguale "tappe: dopo una sessione lunga il messaggio va a una nuova" "$(cut -d: -f1 /tmp/c/log | tr '\n' ';')" "1 sessione=no turni=60 modello=sonnet;2 sessione=s1 turni=15 modello=sonnet;3 sessione=no turni=60 modello=sonnet;esce 0;"
uguale "tappe: la nuova riceve anche il messaggio" "$(sed -n 3p /tmp/c/log | grep -c 'riparti da lì.*I controlli sono rossi.')" "1"

# la soglia guarda il contesto a fine chiamata, non la media: 90k di media in una sessione
# nuova vuol dire un contesto arrivato a 150k
risposta 1 error_max_turns s1 60 5400000; risposta 2 success s1 2 300000; risposta 3 success s2 20 800000
tappe sessione_claude "Sei un agente."
uguale "tappe: media sotto la soglia ma contesto sopra fa tappa" "$(cut -d: -f1 /tmp/c/log | tr '\n' ';')" "1 sessione=no turni=60 modello=sonnet;2 sessione=s1 turni=15 modello=sonnet;3 sessione=no turni=60 modello=sonnet;esce 0;"
uguale "tappe: nel log il contesto stimato" "$(grep -c 'tappa: contesto a circa 150k token (soglia 120k)' /tmp/c/err)" "1"

# la chiamata dopo parte da dove è arrivata quella prima: 50k di media (fine a 70k), poi 100k
# di media (fine a 130k): tappa; la sessione nuova, 40k di media, finisce a 50k
risposta 1 error_max_turns s1 60 3000000; risposta 2 error_max_turns s1 60 6000000; risposta 3 success s1 2 300000; risposta 4 success s2 20 800000
tappe sessione_claude "Sei un agente."
uguale "tappe: il contesto di una chiamata ripresa parte dalla fine di quella prima" "$(cut -d: -f1 /tmp/c/log | tr '\n' ';')" "1 sessione=no turni=60 modello=sonnet;2 sessione=s1 turni=60 modello=sonnet;3 sessione=s1 turni=15 modello=sonnet;4 sessione=no turni=60 modello=sonnet;esce 0;"
uguale "tappe: stime nel log" "$(grep -o 'contesto a circa [0-9]*k$' /tmp/c/err | tr '\n' ';')" "contesto a circa 70k;contesto a circa 130k;contesto a circa 50k;"

# il contesto stimato non scende sotto la media (una sessione nuova con pochi token)
stima() { claude_lancia x; registra "$ESITO/claude.json"; echo "$LETTI_TURNO $CONTESTO_STIMATO" > /tmp/c/stima; }
risposta 1 success s1 10 200000
tappe stima
uguale "tappe: il contesto stimato non scende sotto la media" "$(cat /tmp/c/stima)" "20001 20001"

# il costo: la CLI dà il totale della sessione, in consumo.tsv va quello della chiamata
risposta 1 error_max_turns s1 60 3000000 1.5 40000 2; risposta 2 success s1 10 600000 0.25
tappe sessione_claude "Sei un agente."
uguale "consumo: una chiamata ripresa conta solo il suo costo" "$(cut -f2 /tmp/esito-c/consumo.tsv | tr '\n' ';')" "1.500000;0.250000;"
uguale "consumo: il totale non conta due volte la sessione" "$(cat /tmp/c/consumo)" "2 chiamate, 70 turni, 1.75 USD stimati, 2 min, 51k token a turno"
uguale "consumo: token scritti in cache e sotto-agenti nel file" "$(cut -f5,6 /tmp/esito-c/consumo.tsv | tr '\t\n' ' ;')" "40000 2;0 0;"
uguale "consumo: la chiamata nel log" "$(grep -c 'claude (sonnet): uscita 0, error_max_turns, 60 turni, 1.50 USD, 50k token a turno (40k scritti in cache), contesto a circa 70k, 2 sotto-agenti$' /tmp/c/err)" "1"

# dopo una tappa la sessione è nuova: il suo costo riparte da zero
risposta 1 error_max_turns s1 60 9000000 2; risposta 2 success s1 2 300000 0.1; risposta 3 success s2 20 800000 0.4
tappe sessione_claude "Sei un agente."
uguale "consumo: dopo la tappa il costo della sessione nuova è intero" "$(cut -f2 /tmp/esito-c/consumo.tsv | tr '\n' ';')" "2.000000;0.100000;0.400000;"

# una CLI vecchia riparte da zero a ogni chiamata: il numero è già il costo della chiamata
touch /tmp/c/da-zero
risposta 1 error_max_turns s1 60 3000000 1.5; risposta 2 success s1 10 600000 0.25
tappe sessione_claude "Sei un agente."
uguale "consumo: se il totale scende è già il costo della chiamata" "$(cut -f2 /tmp/esito-c/consumo.tsv | tr '\n' ';')" "1.500000;0.250000;"
rm -f /tmp/c/da-zero

# con la soglia a 0 le tappe sono spente
risposta 1 error_max_turns s1 60 9000000; risposta 2 success s1 10 900000
spente() { SOGLIA_CONTESTO=0; sessione_claude "Sei un agente."; }
tappe spente
uguale "tappe: spente con la soglia a 0" "$(cut -d: -f1 /tmp/c/log | tr '\n' ';')" "1 sessione=no turni=60 modello=sonnet;2 sessione=s1 turni=60 modello=sonnet;esce 0;"

# il limite di Claude chiude in pausa, come prima
jq -n '{type: "result", subtype: "error_during_execution", is_error: true, session_id: "s1", num_turns: 3, total_cost_usd: 0.1, duration_ms: 1000, result: "Claude usage limit reached|1796900000", usage: {}}' > /tmp/c/risposta-1.json
tappe sessione_claude "Sei un agente."
uguale "tappe: il limite di Claude chiude in pausa" "$(tail -n 1 /tmp/c/log) $(cat /tmp/esito-c/pausa 2> /dev/null)" "esce 10 1796900300"

# ---- unione e chiusa come script, con un gh finto eseguibile che risponde dai file di /tmp/g
mkdir -p /tmp/bin /tmp/g
cat > /tmp/bin/gh <<'FINE'
#!/usr/bin/env bash
f=""; a=("$@"); for ((i = 0; i < ${#a[@]}; i++)); do [ "${a[i]}" != --jq ] || f=${a[i+1]}; done
G=/tmp/g
case "$*" in
  "pr list"*) src=$G/pr-list.json ;;
  "pr view"*) src=$G/pr-view.json ;;
  "pr merge"*) echo "unione $*" >> $G/azioni; [ ! -e $G/unione-fallisce ]; exit ;;
  "run list"*) src=$G/run-list.json ;;
  "run rerun"*) echo "rilancio $3 $4" >> $G/azioni
    # già rilanciata da un altro giro: GitHub rifiuta e la corsa è di nuovo in coda
    if [ -e $G/rilancio-altrui ]; then jq '.status = "queued" | .attempt = 2' $G/run-view.json > $G/rv && mv $G/rv $G/run-view.json; exit 1; fi
    [ ! -e $G/rilancio-fallisce ]; exit ;;
  "run view"*) src=$G/run-view.json ;;
  "issue close"*) echo "chiusa $3" >> $G/azioni; exit 0 ;;
  "workflow run"*) echo "avvio $*" >> $G/azioni; exit 0 ;;
  *"/reviews"*) src=$G/reviews.json ;;
  *"/compare/"*) src=$G/compare.json ;;
  *"-X POST"*"/comments"*) for x in "$@"; do case "$x" in body=@*) echo "commento $(tr '\n' ' ' < "${x#body=@}")" >> $G/azioni ;; esac; done; exit 0 ;;
  *"-X POST"*"/labels"*) echo "etichetta $(grep -oE 'issues/[0-9]+' <<< "$*") $(grep -oE 'labels\[\]=[a-z-]+' <<< "$*")" >> $G/azioni; exit 0 ;;
  *"-X DELETE"*) echo "$(grep -oE 'issues/[0-9]+/labels/[a-z-]+' <<< "$*")" >> $G/tolte; exit 0 ;;
  "label create"*) exit 0 ;;
  *"/branches/"*) exit 0 ;;
  *"-X PATCH"*"/issues/"*) for x in "$@"; do case "$x" in body=@*) cp "${x#body=@}" $G/corpo-nuovo.md ;; title=*) echo "titolo ${x#title=}" >> $G/azioni ;; esac; done; echo "aggiornata $(grep -oE 'issues/[0-9]+' <<< "$*")" >> $G/azioni; exit 0 ;;
  *"issues?state=open&labels="*) e=$(grep -oE 'labels=[a-z-]+' <<< "$*"); src=$G/con-${e#labels=}.json; [ -f "$src" ] || src=$G/vuoto.json ;;
  *"issues?state=open&per_page"*) src=$G/aperte.json ;;
  *"milestones?state=open"*) src=$G/vuoto.json ;;
  *"/comments"*) src=$G/commenti.json ;;
  *"/sub_issues"*) echo; exit 0 ;;
  *"issues?milestone="*) src=$G/vuoto.json ;;
  *"/issues/"*) src=$G/issue-$(grep -oE 'issues/[0-9]+' <<< "$*" | grep -oE '[0-9]+').json ;;
  *) echo "gh non previsto: $*" >&2; exit 1 ;;
esac
[ -f "$src" ] || { echo "manca $src per: $*" >&2; exit 1; }
if [ -n "$f" ]; then jq -rc "$f" "$src"; else cat "$src"; fi
FINE
chmod +x /tmp/bin/gh
G=/tmp/g; M=/motore/.catena/motore
PATH=/tmp/bin:$PATH gh_r comando sconosciuto 2> /dev/null && rc=0 || rc=$?
uguale "gh_r: un errore che non si riprova arriva al chiamante" "$rc" "1"
gira() { : > $G/azioni; PATH=/tmp/bin:$PATH APP_TOKEN=finto bash "$@" > $G/uscita 2>&1; }
prv() { jq -n --arg r "$1" --arg b "$2" --arg e "${3:-}" --arg t "${4:-Titolo}" '{number: 5, title: $t, state: "OPEN", headRefName: $r, headRefOid: "abc", baseRefName: $b, mergeable: "MERGEABLE", updatedAt: "2026-12-10T08:00:00Z", labels: ($e | split(",") | map(select(. != "") | {name: .}))}' > $G/pr-view.json; jq -s . $G/pr-view.json > $G/pr-list.json; }
echo '[]' > $G/commenti.json; echo '[]' > $G/vuoto.json
verde='{"jobs":[{"name":"verifica / verifica","conclusion":"success"}]}'
ok_proprietario='[{"user":{"login":"capo"},"state":"APPROVED","commit_id":"abc"}]'

# release verso master: l'approvazione del proprietario sull'ultimo commit è il rilascio
prv release/1.2.0 master "" "Release 1.2.0"
echo "$verde" > $G/run-view.json; echo "$ok_proprietario" > $G/reviews.json; echo '{"status":"ahead"}' > $G/compare.json
MASTER=si SHA=abc RUN_CI=9 gira $M/unione.sh ramo release/1.2.0
uguale "master: verde e approvata si unisce con un merge commit" "$(cat $G/azioni)" "unione pr merge 5 --merge --delete-branch --subject Release 1.2.0"
gira $M/unione.sh ramo release/1.2.0
uguale "master: dopo la verifica della pull request non si unisce" "$(cat $G/azioni)" ""
MASTER=si SHA=vecchio RUN_CI=9 gira $M/unione.sh ramo release/1.2.0
uguale "master: verifica di un commit superato" "$(cat $G/azioni)" ""
echo '[{"user":{"login":"capo"},"state":"APPROVED","commit_id":"prima"}]' > $G/reviews.json
MASTER=si SHA=abc RUN_CI=9 gira $M/unione.sh ramo release/1.2.0
uguale "master: approvazione su un commit vecchio" "$(cat $G/azioni)" ""
echo '[{"user":{"login":"capo"},"state":"APPROVED","commit_id":"abc"},{"user":{"login":"capo"},"state":"CHANGES_REQUESTED","commit_id":"abc"}]' > $G/reviews.json
MASTER=si SHA=abc RUN_CI=9 gira $M/unione.sh ramo release/1.2.0
uguale "master: l'ultima revisione chiede modifiche" "$(cat $G/azioni)" ""
echo '[{"user":{"login":"un-altro"},"state":"APPROVED","commit_id":"abc"}]' > $G/reviews.json
MASTER=si SHA=abc RUN_CI=9 gira $M/unione.sh ramo release/1.2.0
uguale "master: approvata da un altro" "$(cat $G/azioni)" ""
echo "$ok_proprietario" > $G/reviews.json; echo '{"jobs":[{"name":"verifica / verifica","conclusion":"failure"}]}' > $G/run-view.json
MASTER=si SHA=abc RUN_CI=9 gira $M/unione.sh ramo release/1.2.0
uguale "master: verifica rossa, un commento e niente unione" "$(grep -c '^unione' $G/azioni) $(grep -c '^commento @capo la verifica partita' $G/azioni)" "0 1"
echo '{"jobs":[{"name":"verifica / immagini","conclusion":"success"}]}' > $G/run-view.json
MASTER=si SHA=abc RUN_CI=9 gira $M/unione.sh ramo release/1.2.0
uguale "master: la verifica non ha girato" "$(cat $G/azioni)" ""
echo "$verde" > $G/run-view.json; echo '{"status":"diverged"}' > $G/compare.json
MASTER=si SHA=abc RUN_CI=9 gira $M/unione.sh ramo release/1.2.0
uguale "master: master è andato avanti, un commento e niente unione" "$(grep -c '^unione' $G/azioni) $(grep -c 'va riportato prima' $G/azioni)" "0 1"
echo '{"status":"ahead"}' > $G/compare.json
prv diretta/cosa master unione-automatica
MASTER=si SHA=abc RUN_CI=9 gira $M/unione.sh ramo diretta/cosa
uguale "master: un ramo qualunque non entra" "$(cat $G/azioni)" ""

# pull request diretta
prv diretta/cosa develop unione-automatica "fix: una cosa"
echo '[{"databaseId":7,"status":"completed","conclusion":"success","createdAt":"2026-12-10T08:01:00Z"}]' > $G/run-list.json
gira $M/unione.sh ramo diretta/cosa
uguale "diretta: verde si unisce con uno squash" "$(cat $G/azioni)" "unione pr merge 5 --squash --delete-branch --subject fix: una cosa (#5)"
prv diretta/cosa develop task "fix: una cosa"
gira $M/unione.sh ramo diretta/cosa
uguale "diretta: senza unione-automatica non si tocca" "$(cat $G/azioni)" ""
prv diretta/cosa develop unione-automatica
echo '[{"databaseId":7,"status":"completed","conclusion":"failure","createdAt":"2026-12-10T08:01:00Z"}]' > $G/run-list.json
rossa() { jq -n --argjson t "$1" '{status: "completed", attempt: $t, jobs: [{name: "verifica / verifica", conclusion: "failure"}]}' > $G/run-view.json; }
rossa 1
gira $M/unione.sh ramo diretta/cosa
uguale "diretta: primo rosso, si rilanciano i job falliti e nessun commento" "$(cat $G/azioni)" "rilancio 7 --failed"
rossa 2
gira $M/unione.sh ramo diretta/cosa
uguale "diretta: rossa, un commento al proprietario e nessun agente" "$(grep -c '^commento @capo la verifica di questa' $G/azioni) $(grep -c '^avvio\|^unione\|^rilancio' $G/azioni)" "1 0"
echo '[{"body":"x <!-- catena:avviso-rossa abc -->","user":{"login":"bot"},"created_at":"2026-12-10T08:02:00Z","id":1}]' > $G/commenti.json
gira $M/unione.sh ramo diretta/cosa
uguale "diretta: lo stesso avviso non si ripete" "$(cat $G/azioni)" ""
echo '[]' > $G/commenti.json
# la guardia guarda le dirette anche senza il workflow_run (il rilancio l'ha fatto il token di Actions)
jq -n '[{number: 5, pull_request: {}, labels: [{name: "unione-automatica"}]}]' > $G/con-unione-automatica.json
rossa 1
gira $M/guardia.sh
uguale "guardia: una diretta al primo rosso, rilancio" "$(grep -c '^rilancio 7' $G/azioni)" "1"
rossa 2
gira $M/guardia.sh
uguale "guardia: una diretta al secondo rosso, il commento" "$(grep -c '^commento @capo la verifica di questa' $G/azioni)" "1"
rm $G/con-unione-automatica.json

# della catena: verifica rossa. Al primo rosso un rilancio, al secondo l'agente
prv catena/118 develop catena,task
i 118 in-corso,vai,task > $G/issue-118.json; i 5 catena > $G/issue-5.json
rossa 1
gira $M/unione.sh ramo catena/118
uguale "catena: primo rosso, un rilancio dei job falliti e nessun agente" "$(cat $G/azioni)" "rilancio 7 --failed"
rossa 2
gira $M/unione.sh ramo catena/118
uguale "catena: secondo rosso, riparte l'agente" "$(grep -c '^avvio workflow run catena.yml .*numero=118' $G/azioni) $(grep -c '^rilancio' $G/azioni)" "1 0"
rossa 1; touch $G/rilancio-fallisce
gira $M/unione.sh ramo catena/118
uguale "catena: rilancio non riuscito, riparte l'agente" "$(grep -c '^rilancio' $G/azioni) $(grep -c '^avvio workflow run catena.yml .*numero=118' $G/azioni)" "1 1"
rm $G/rilancio-fallisce
rossa 1; touch $G/rilancio-altrui
gira $M/unione.sh ramo catena/118
uguale "catena: rilancio rifiutato perché già rilanciata da un altro giro, nessun agente" "$(grep -c '^rilancio' $G/azioni) $(grep -c '^avvio' $G/azioni)" "1 0"
rm $G/rilancio-altrui

# della catena: verde → squash con «Closes» verso una milestone, «Refs» verso develop
prv catena/118 milestone/1 catena,task
echo '[{"databaseId":7,"status":"completed","conclusion":"success","createdAt":"2026-12-10T08:01:00Z"}]' > $G/run-list.json
i 118 in-corso,vai,task > $G/issue-118.json; i 5 catena > $G/issue-5.json
gira $M/unione.sh ramo catena/118
uguale "catena: task di una milestone, squash con Closes" "$(grep '^unione' $G/azioni)" "unione pr merge 5 --squash --delete-branch --subject feat: Task 118 (#118) --body Closes #118 (pull request #5)"
uguale "catena: dopo l'unione l'issue si chiude" "$(grep -c '^chiusa 118' $G/azioni) $(grep -c 'catena:unita' $G/azioni)" "1 1"
touch $G/unione-fallisce
gira $M/unione.sh ramo catena/118
uguale "catena: unione rifiutata da GitHub, l'issue resta aperta" "$(grep -c '^unione' $G/azioni) $(grep -c '^chiusa\|catena:unita' $G/azioni)" "1 0"
rm $G/unione-fallisce
prv catena/118 develop catena,task
gira $M/unione.sh ramo catena/118
uguale "catena: in develop con chiusura in produzione, Refs e in-develop" "$(grep -c 'body Refs #118 (pull request #5)' $G/azioni) $(grep -c 'etichetta issues/118 labels\[\]=in-develop' $G/azioni) $(grep -c '^chiusa' $G/azioni)" "1 1 0"

# chiusa.sh dall'evento
prv diretta/cosa develop task; i 5 task > $G/issue-5.json
jq '. + {body: "Corsia: diretta\n\nRefs #12, closes #13", commits: [{messageHeadline: "fix: x", messageBody: "Refs #14"}]}' $G/pr-view.json > $G/t && mv $G/t $G/pr-view.json
i 12 > $G/issue-12.json; i 13 | jq '.state = "closed"' > $G/issue-13.json; i 14 > $G/issue-14.json
gira $M/chiusa.sh 5 diretta/cosa develop true
uguale "chiusa: in-develop alle issue aperte citate" "$(grep -c 'etichetta issues/12 ' $G/azioni) $(grep -c 'etichetta issues/13 ' $G/azioni) $(grep -c 'etichetta issues/14 ' $G/azioni)" "1 0 1"
gira $M/chiusa.sh 5 riporto/1.2.0 develop true
uguale "chiusa: il riporto di master non segna niente" "$(cat $G/azioni)" ""
gira $M/chiusa.sh 5 diretta/cosa milestone/1 true
uguale "chiusa: fuori da develop non segna niente" "$(cat $G/azioni)" ""
i 5 catena,in-corso > $G/issue-5.json; i 118 in-corso,vai > $G/issue-118.json
gira $M/chiusa.sh 5 catena/118 develop false
uguale "chiusa: pull request della catena scartata, l'issue va in fermo" "$(grep -c 'etichetta issues/118 labels\[\]=fermo' $G/azioni) $(grep -c 'catena:fermo' $G/azioni)" "1 1"
i 50 epic,vai > $G/issue-50.json
gira $M/chiusa.sh 5 epic/50 develop false
uguale "chiusa: pull request di un'epic scartata, l'epic va in fermo e non la riapre nessuno" "$(grep -c 'etichetta issues/50 labels\[\]=fermo' $G/azioni) $(grep -c 'catena:fermo' $G/azioni)" "1 1"
i 118 task > $G/issue-118.json
gira $M/chiusa.sh 5 catena/118 develop true
uguale "chiusa: unita dalla catena, già a posto" "$(cat $G/azioni)" ""
i 118 in-corso,vai > $G/issue-118.json
gira $M/chiusa.sh 5 catena/118 develop true
uguale "chiusa: unita a mano, fa l'ordine che avrebbe fatto la catena" "$(grep -c 'etichetta issues/118 labels\[\]=in-develop' $G/azioni) $(grep -c 'catena:unita' $G/azioni)" "1 1"

source /prove/analisi.sh
source /prove/controlli.sh
source /prove/epic.sh

echo; echo "ok=$ok ko=$ko"; [ "$ko" -eq 0 ]
