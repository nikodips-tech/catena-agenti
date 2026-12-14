# Prove delle epic (epic.sh). La carica prova.sh con `source`; è l'ultima: definisce un gh
# finto suo, che tiene le issue in /tmp/ge e scrive in /tmp/ge/azioni cosa gli viene chiesto.

E=/tmp/ge; rm -rf $E; mkdir -p $E; : > $E/azioni
iss() { jq -n --argjson n "$1" --arg t "$2" --arg b "$3" --arg e "${4:-}" --arg s "${5:-open}" \
  '{number: $n, id: ($n + 9000), title: $t, body: $b, state: $s, labels: ($e | split(",") | map(select(. != "") | {name: .}))}' > $E/issue-$1.json; }
gh() {
  local f="" i a=("$@") n corpo titolo et=""
  for ((i = 0; i < ${#a[@]}; i++)); do
    case "${a[i]}" in
      --jq) f=${a[i+1]} ;;
      body=@*) corpo=$(cat "${a[i]#body=@}") ;;
      title=*) titolo=${a[i]#title=} ;;
      "labels[]="*) et="$et,${a[i]#labels[]=}" ;;
    esac
  done
  case "$*" in
    "api -X PATCH repos/prova/prova/issues/"*) n=${4##*/}; jq --arg b "$corpo" '.body = $b' $E/issue-$n.json > $E/t && mv $E/t $E/issue-$n.json; echo "testo $n" >> $E/azioni ;;
    "api -X POST repos/prova/prova/issues/"*"/labels"*) n=${4%/labels}; n=${n##*/}; echo "etichetta $n ${et#,}" >> $E/azioni ;;
    "api -X DELETE "*) echo "via ${4#repos/prova/prova/issues/}" >> $E/azioni ;;
    "api -X POST repos/prova/prova/issues/"*"/sub_issues"*) echo "sotto-issue" >> $E/azioni ;;
    "api -X POST repos/prova/prova/issues/"*"/comments"*) n=${4%/comments}; n=${n##*/}; echo "commento $n $(tr '\n' ' ' <<< "$corpo")" >> $E/azioni ;;
    "api -X POST repos/prova/prova/issues "*) n=$(($(cat $E/prossima 2> /dev/null || echo 300))); echo $((n + 1)) > $E/prossima
      iss "$n" "$titolo" "$corpo" "${et#,}"; echo "crea $n $titolo" >> $E/azioni; jq -r "$f" $E/issue-$n.json ;;
    "api repos/prova/prova/issues/"*) n=${2##*/}
      # $E/intanto: dopo questa lettura l'issue cambia, come se l'avesse scritta un altro giro
      if [ -e $E/intanto ]; then jq -rc "$f" $E/issue-$n.json; mv $E/intanto $E/issue-$n.json; return 0; fi
      if [ -n "$f" ]; then jq -rc "$f" $E/issue-$n.json; else cat $E/issue-$n.json; fi ;;
    "api repos/prova/prova/branches/"*) [ -e $E/ramo ] ;;
    "api repos/prova/prova/compare/"*) echo 2 ;;
    "workflow run"*) echo "avvio $*" | grep -oE -- '--ref [^ ]+ -f azione=[a-z]+ -f numero=[0-9]+' >> $E/azioni ;;
    "issue close "*) jq '.state = "closed"' $E/issue-$3.json > $E/t && mv $E/t $E/issue-$3.json; echo "chiude $3" >> $E/azioni ;;
    "pr list"*) cat $E/pr.json | { if [ -n "$f" ]; then jq -rc "$f"; else cat; fi; } ;;
    "pr create"*) echo "pr create" >> $E/azioni; echo "https://github.com/prova/prova/pull/400" ;;
    *) echo "gh non previsto: $*" >&2; return 1 ;;
  esac
}
commenti_json() { echo '[]'; }
echo '[]' > $E/pr.json
riga() { jq -r .body $E/issue-50.json | sed -n "$1p"; }

uguale "epic: il segno nel testo del task" "$(epic_di 'testo
<!-- catena:epic 50 --> altro') [$(epic_di 'niente')]" "50 []"
uguale "epic: ramo proprio, o develop se il testo lo dice" "$(epic_base 50 'x') $(epic_base 50 'x
Ramo: develop') $(epic_base 50 'Ramo: `develop`')" "epic/50 develop develop"
uguale "epic: il numero dal ramo" "$(epic_da_ramo epic/50)[$(epic_da_ramo catena/50)]" "50[]"

iss 50 "Stagione nuova" "Obiettivo: la stagione.

- [ ] Primo task
- [ ] Secondo task: con dettagli" epic
uguale "epic: senza il via non si muove" "$(epic_avanti 50)$(cat $E/azioni)" ""
iss 50 "Stagione nuova" "$(jq -r .body $E/issue-50.json)" epic,vai
uguale "epic: la prima casella diventa un'issue da dettagliare" "$(epic_avanti 50 2> /dev/null)" "analisi 300"
uguale "epic: la casella porta il numero, la seconda resta com'è" "$(riga 3)|$(riga 4)" "- [ ] #300 Primo task|- [ ] Secondo task: con dettagli"
uguale "epic: l'issue nasce con analisi e vai, il segno dell'epic e l'analisi avviata" \
  "$(jq -r '[.labels[].name] | join(",")' $E/issue-300.json) $(grep -c 'catena:epic 50' $E/issue-300.json) $(grep -c 'azione=analisi -f numero=300' $E/azioni)" "analisi,vai 1 1"
uguale "epic: la base di un suo task è il ramo dell'epic" "$(base_di "$(dati_numero 300)")" "epic/50"
: > $E/azioni
uguale "epic: finché il task è in analisi non ne nasce un altro" "$(epic_avanti 50 2> /dev/null) $(grep -c '^crea' $E/azioni)" "analisi 300 0"
iss 300 "Primo task" "dettaglio <!-- catena:epic 50 -->" task,vai
uguale "epic: dettagliato, è pronto per lo sviluppo" "$(epic_avanti 50 2> /dev/null)" "task 300"
iss 300 "Primo task" "dettaglio <!-- catena:epic 50 -->" task,vai,domanda
uguale "epic: un task che aspetta il proprietario la tiene ferma" "$(epic_avanti 50 2> /dev/null)" ""
iss 300 "Primo task" "dettaglio <!-- catena:epic 50 -->" task
: > $E/azioni
uguale "epic: a un task senza via lo dà lei" "$(epic_avanti 50 2> /dev/null) $(grep -c '^etichetta 300 vai' $E/azioni)" "task 300 1"
: > $E/azioni
uguale "epic: chiuso un task spunta la casella e crea il successivo" "$(epic_avanti 50 300 2> /dev/null)|$(riga 3)|$(riga 4)" "analisi 301|- [x] #300 Primo task|- [ ] #301 Secondo task: con dettagli"
uguale "epic: il titolo del task è il testo della casella" "$(jq -r .title $E/issue-301.json)" "Secondo task: con dettagli"
iss 301 "Secondo" "x <!-- catena:epic 50 -->" task closed
: > $E/azioni
uguale "epic: finite le caselle, senza il ramo non apre niente" "$(APP_TOKEN=finto epic_avanti 50 2> /dev/null)" ""
touch $E/ramo
uguale "epic: senza il token della App la pull request la lascia alla guardia" "$(APP_TOKEN= epic_avanti 50 2> /dev/null)$(grep -c 'pr create' $E/azioni)" "0"
uguale "epic: finite le caselle apre la pull request verso develop" "$(APP_TOKEN=finto epic_avanti 50 2> /dev/null)" "pr 400"
uguale "epic: la pull request aspetta il controllo finale (segno nota) ed è della catena" \
  "$(grep -c '^commento 400 .*catena:nota' $E/azioni) $(grep -c '^etichetta 400 catena' $E/azioni)" "1 1"
echo '[{"number":400,"headRefOid":"a","baseRefName":"develop","labels":[],"title":"t"}]' > $E/pr.json; : > $E/azioni
uguale "epic: con la pull request già aperta non ne apre un'altra" "$(APP_TOKEN=finto epic_avanti 50 2> /dev/null)$(grep -c 'pr create' $E/azioni)" "0"

iss 70 "Lunga" "- [ ] $(printf 'è%.0s' $(seq 1 300))" epic,vai; : > $E/azioni
uguale "epic: una casella lunga dà un titolo che GitHub accetta, il testo intero resta nell'issue" \
  "$(epic_avanti 70 2> /dev/null | cut -d' ' -f1) $(jq -r '.title | length <= 256' $E/issue-302.json) $(jq -r .body $E/issue-302.json | grep -c "$(printf 'è%.0s' $(seq 1 300))")" "analisi true 1"
: > $E/azioni; PREDEFINITO=develop GITHUB_REF_NAME=epic/50 avvia_analisi 300 2> /dev/null
uguale "epic: alla chiusura di una pull request il passo dopo parte dal ramo predefinito" "$(cat $E/azioni)" "--ref develop -f azione=analisi -f numero=300"
: > $E/azioni; GITHUB_REF_NAME=prova avvia_analisi 300 2> /dev/null
uguale "epic: altrimenti dal ramo di questa esecuzione" "$(cat $E/azioni)" "--ref prova -f azione=analisi -f numero=300"

iss 80 "Insieme" "- [ ] #300 Uno" epic,vai; mv $E/issue-80.json $E/intanto
iss 80 "Insieme" "- [ ] Uno" epic,vai; : > $E/azioni
uguale "epic: due giri insieme, la casella già presa da un altro non fa una seconda issue" "$(epic_avanti 80 2> /dev/null) $(grep -c '^crea' $E/azioni) $(jq -r .body $E/issue-80.json)" "task 300 0 - [ ] #300 Uno"

iss 60 "Piccola" "- [ ] #300 Uno
- [ ] #301 Due

Ramo: develop" epic,vai
iss 300 "Uno" "x" task,in-develop; : > $E/azioni
uguale "epic in develop: un task in-develop è finito, finite le caselle l'epic si chiude" \
  "$(epic_avanti 60 2> /dev/null) $(jq -r .state $E/issue-60.json) $(grep -c 'pr create' $E/azioni)" "chiusa closed 0"

