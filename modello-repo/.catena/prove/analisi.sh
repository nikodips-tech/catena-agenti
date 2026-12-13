# Prove dell'analisi e degli agenti in .claude/agents. La carica prova.sh (con `source`) dopo
# le prove di unione e chiusa: usa il gh finto eseguibile di /tmp/bin e il claude finto.

# ---- gli agenti: file e modello
( source /motore/.catena/motore/claude.sh
  uguale2() { echo "$1|$2|$3"; }
  echo "$(agente_modello sviluppo) $(agente_modello revisione) $(agente_modello analisi)" > /tmp/c/modelli
  for a in sviluppo revisione analisi; do [ -s "$(agente_file $a)" ] || echo "manca $a"; done > /tmp/c/mancano
  mkdir -p /tmp/altro/.catena; printf 'modello_sviluppo: opus\n' > /tmp/altro/.catena/config.yml
  REPO_DIR=/tmp/altro agente_modello sviluppo > /tmp/c/forzato )
uguale "agenti: sviluppo su sonnet, revisione e analisi su opus (dal file dell'agente)" "$(cat /tmp/c/modelli)" "sonnet opus opus"
uguale "agenti: i tre file ci sono" "$(cat /tmp/c/mancano)" ""
uguale "agenti: config.yml può forzare il modello" "$(cat /tmp/c/forzato)" "opus"
uguale "agenti: l'intestazione è YAML semplice (nessun «: » dentro la descrizione)" "$(grep -hE '^description: .*: ' /motore/.claude/agents/catena-*.md | wc -l)" "0"

# ---- segni dell'analisi
commenti_json() { cat /tmp/commenti.json; }
{ c bot "analizzo <!-- catena:analisi nuovo -->"; c bot "errore <!-- catena:nota -->"; c bot "analizzo <!-- catena:analisi -->"; c bot "parto <!-- catena:lancio nuovo -->"; } | fai
uguale "lanci dell'analisi contati a parte" "$(lanci_contati 1 analisi) $(lanci_contati 1)" "2 1"
{ c bot "analizzo <!-- catena:analisi nuovo -->"; c bot "## Pausa <!-- catena:pausa riprendi=1796900000 -->"; c bot "analizzo <!-- catena:analisi -->"; } | fai
uguale "pausa superata da un'analisi" "$(pausa_fino 1)" ""
{ c capo "voglio X"; c bot "analizzo <!-- catena:analisi nuovo -->"; c bot "## Domanda

quale? <!-- catena:domanda -->"; c capo "la prima"; c bot "## Analisi pronta <!-- catena:dettagliata -->"; } | fai
uguale "ultimo segno dell'analisi" "$(ultimo_segno 1)" "dettagliata"
uguale "discussione: senza i lanci, con domande e risposte" "$(discussione_md 1 | grep -c '^### ') $(discussione_md 1 | grep -c 'analizzo')" "4 0"
unset -f commenti_json

# ---- analisi.sh come script
A=$M/analisi.sh
analizza() { : > $G/azioni; : > $G/tolte; : > $G/out; rm -f $G/corpo-nuovo.md
  PATH=/tmp/bin:$PATH GITHUB_OUTPUT=$G/out LAVORO=/tmp/rt/catena LOG_DIR=/tmp/log-c PAUSA_ERRORE=0 bash $A "$@" > $G/uscita 2>&1; }
ia() { jq -n --argjson n "$1" --arg e "$2" --arg b "$3" '{number: $n, title: "Una cosa", state: "open", body: $b, labels: ($e | split(",") | map(select(. != "") | {name: .}))}' > $G/issue-$1.json; }
echo '[]' > $G/commenti.json; echo '[{"number":300,"title":"Una cosa","labels":[]},{"number":301,"title":"Altra issue","labels":[{"name":"task"}]}]' > $G/aperte.json
E=/tmp/rt/catena/esito; CX=/tmp/rt/catena/contesto

ia 300 analisi "voglio X"
NUMERO=300 EVENTO=etichetta analizza prepara
uguale "analisi: parte con l'etichetta del proprietario" "$(cat $G/out) $(grep -c 'catena:analisi nuovo' $G/azioni)" "procedi=si 1"
uguale "analisi: il contesto ha la richiesta e le altre issue" "$(grep -c 'voglio X' $CX/issue.md) $(cat $CX/issue-aperte.md)" "1 - #301 [task] Altra issue"
uguale "analisi: la richiesta originale è messa da parte" "$(cat /tmp/rt/catena/originale.md)" "voglio X"

ia 300 task "voglio X"
NUMERO=300 EVENTO=etichetta analizza prepara
uguale "analisi: senza l'etichetta non parte" "$(cat $G/out) $(cat $G/azioni)" "procedi=no "
ia 300 analisi,domanda "voglio X"
NUMERO=300 EVENTO=dispatch analizza prepara
uguale "analisi: la guardia non scavalca una domanda" "$(cat $G/out) $(cat $G/azioni)" "procedi=no "
NUMERO=300 EVENTO=commento analizza prepara
uguale "analisi: la risposta del proprietario la fa ripartire" "$(cat $G/out) $(grep -c 'labels/domanda' $G/tolte)" "procedi=si 1"
ia 300 analisi,in-corso "voglio X"
NUMERO=300 EVENTO=etichetta analizza prepara
uguale "analisi: su un'issue già in lavorazione si toglie l'etichetta" "$(cat $G/out) $(grep -c 'labels/analisi' $G/tolte) $(grep -c 'già in lavorazione' $G/azioni)" "procedi=no 1 1"
ia 300 analisi "voglio X"
jq -n '[range(3) | {id: ., user: {login: "bot"}, created_at: "2026-12-10T08:00:00Z", body: "analizzo <!-- catena:analisi -->"}]' > $G/commenti.json
NUMERO=300 EVENTO=dispatch analizza prepara
uguale "analisi: dopo tre tentativi della guardia va in fermo" "$(cat $G/out) $(grep -c 'labels\[\]=fermo' $G/azioni) $(grep -c 'catena:fermo' $G/azioni)" "procedi=no 1 1"
echo '[]' > $G/commenti.json

# un'issue già dettagliata: l'originale è quello tra i segni
ia 300 analisi "## Contesto
dettaglio di prima

<details>
<summary>Richiesta originale</summary>

<!-- catena:originale -->
voglio X
davvero
<!-- /catena:originale -->

</details>"
NUMERO=300 EVENTO=etichetta analizza prepara
uguale "analisi: rianalisi, l'originale resta quello del proprietario" "$(tr '\n' ';' < /tmp/rt/catena/originale.md)" "voglio X;davvero;"

# l'agente: il claude finto risponde, i file li scriviamo noi al posto suo
risposta 1 success s1 12 480000; risposta 2 success s1 2 90000
rm -f /tmp/c/n /tmp/c/log; printf '## Contesto\nc\n' > $E/issue.md
analizza agente
uguale "analisi: con il dettaglio scritto l'esito è fatto" "$(cat $E/esito) $(cat /tmp/c/n) $(grep -c 'modello=opus: Sei l.agente catena-analisi' /tmp/c/log)" "fatto 1 1"
rm -f /tmp/c/n /tmp/c/log $E/issue.md
analizza agente
uguale "analisi: senza file lo richiede una volta, poi è un errore" "$(cat $E/esito) $(cat /tmp/c/n)" "errore 2"
rm -f /tmp/c/n; echo "quale delle due?" > $E/domanda.md
analizza agente
uguale "analisi: con una domanda l'esito è domanda" "$(cat $E/esito)" "domanda"
rm -f $E/domanda.md

# la consegna
ia 300 analisi "voglio X"
printf '## Contesto\nc\n\n## Obiettivo\no\n' > $E/issue.md; echo " Bug " > $E/tipo.txt; printf '\n# Titolo nuovo\n' > $E/titolo.txt; echo "Guarda la #301." > $E/nota.md; echo fatto > $E/esito
printf 'voglio X\n' > /tmp/rt/catena/originale.md
NUMERO=300 analizza consegna
uguale "consegna: issue riscritta, titolo, tipo ed etichette" "$(grep -c '^titolo Titolo nuovo$' $G/azioni) $(grep -c '^aggiornata issues/300' $G/azioni) $(grep -c 'issues/300 labels\[\]=bug' $G/azioni) $(grep -c 'labels/analisi' $G/tolte)" "1 1 1 1"
uguale "consegna: il corpo ha il dettaglio e sotto la richiesta originale" "$(tr '\n' ';' < $G/corpo-nuovo.md)" "## Contesto;c;;## Obiettivo;o;;<details>;<summary>Richiesta originale</summary>;;<!-- catena:originale -->;voglio X;<!-- /catena:originale -->;;</details>;"
uguale "consegna: il commento chiama il proprietario, porta la nota e chiede il vai" "$(grep -c '^commento ## Analisi pronta  @capo .*Guarda la #301\..*metti `vai`.*catena:dettagliata' $G/azioni)" "1"
# l'agente ha ricopiato la richiesta originale: non si raddoppia
printf '## Contesto\nc\n\n<details>\n<summary>Richiesta originale</summary>\n\nvoglio X\n</details>\n' > $E/issue.md; rm -f $E/titolo.txt $E/nota.md; echo task > $E/tipo.txt
ia 300 analisi,vai "voglio X"
NUMERO=300 analizza consegna
uguale "consegna: la richiesta originale non si raddoppia" "$(grep -c 'Richiesta originale' $G/corpo-nuovo.md) $(sed -n 3p $G/corpo-nuovo.md)" "1 "
uguale "consegna: con vai già messo lo sviluppo parte da solo" "$(grep -c 'issues/300 labels\[\]=task' $G/azioni) $(grep -c 'lo sviluppo parte da solo' $G/azioni) $(grep -c '^titolo' $G/azioni)" "1 1 0"
echo domanda > $E/esito; echo "quale delle due?" > $E/domanda.md
NUMERO=300 analizza consegna
uguale "consegna: la domanda mette l'etichetta e non tocca l'issue" "$(grep -c 'labels\[\]=domanda' $G/azioni) $(grep -c 'quale delle due.*catena:domanda' $G/azioni) $(grep -c '^aggiornata' $G/azioni)" "1 1 0"
echo pausa > $E/esito; echo 1796900300 > $E/pausa
NUMERO=300 analizza consegna
uguale "consegna: la pausa lascia l'ora della ripresa" "$(grep -c 'catena:pausa riprendi=1796900300' $G/azioni)" "1"

# ---- lo sviluppo non parte su un'issue in analisi
ia 300 vai,analisi "voglio X"
: > $G/azioni; : > $G/out
NUMERO=300 EVENTO=etichetta PATH=/tmp/bin:$PATH GITHUB_OUTPUT=$G/out LAVORO=/tmp/rt/catena LOG_DIR=/tmp/log-c bash $M/lavoro.sh prepara > $G/uscita 2>&1
uguale "lavoro: un'issue in analisi non parte e tiene il vai" "$(cat $G/out) $(cat $G/azioni)" "procedi=no "

# ---- la guardia riprende le analisi ferme
echo '[]' > $G/run-list.json
jq -n '[{number: 300, labels: [{name: "analisi"}]}, {number: 301, labels: [{name: "analisi"}, {name: "domanda"}]}, {number: 302, labels: [{name: "analisi"}, {name: "vai"}]}]' > $G/con-analisi.json
jq -n '[{number: 302, labels: [{name: "analisi"}, {name: "vai"}]}]' > $G/con-vai.json
gira $M/guardia.sh
uguale "guardia: rilancia le analisi ferme, non quelle in domanda, e non sviluppa un'issue in analisi" "$(grep -c 'azione=analisi -f numero=300' $G/azioni) $(grep -c 'numero=301' $G/azioni) $(grep -c 'azione=analisi -f numero=302' $G/azioni) $(grep -c 'azione=lavoro' $G/azioni)" "1 0 1 0"
echo '[{"databaseId":5,"displayTitle":"Catena: analisi #300"}]' > $G/run-list.json
gira $M/guardia.sh
uguale "guardia: un'analisi con l'esecuzione viva non si rilancia" "$(grep -c 'numero=300' $G/azioni) $(grep -c 'numero=302' $G/azioni)" "0 1"
jq -n '[{id: 1, user: {login: "bot"}, created_at: "2026-12-10T08:00:00Z", body: "## Pausa <!-- catena:pausa riprendi=9999999999 -->"}]' > $G/commenti.json; echo '[]' > $G/run-list.json
gira $M/guardia.sh
uguale "guardia: un'analisi in pausa per il limite aspetta" "$(grep -c 'azione=analisi' $G/azioni)" "0"
echo '[]' > $G/commenti.json; rm -f $G/con-analisi.json $G/con-vai.json

# ---- avvii doppi: un avvio senza nota non riparte ciò che aspetta il proprietario o la verifica
parti() { : > $G/azioni; : > $G/tolte; : > $G/out
  PATH=/tmp/bin:$PATH GITHUB_OUTPUT=$G/out LAVORO=/tmp/rt/catena LOG_DIR=/tmp/log-c bash $M/lavoro.sh prepara > $G/uscita 2>&1; }
ia 300 vai,in-corso,domanda "x"
NUMERO=300 EVENTO=dispatch parti
uguale "lavoro: un avvio senza nota non scavalca una domanda" "$(cat $G/out) $(cat $G/azioni) $(cat $G/tolte)" "procedi=no  "
ia 300 vai,in-corso "x"; prv catena/300 develop catena,task
jq -n '[{id: 1, user: {login: "bot"}, created_at: "2026-12-10T08:00:00Z", body: "parto <!-- catena:lancio nuovo -->"}, {id: 2, user: {login: "bot"}, created_at: "2026-12-10T09:00:00Z", body: "## Pull request pronta <!-- catena:consegna -->"}]' > $G/commenti.json
NUMERO=300 EVENTO=dispatch parti
uguale "lavoro: un avvio senza nota non riparte un lavoro già consegnato" "$(cat $G/out) $(grep -c 'già consegnata' $G/uscita) $(cat $G/azioni)" "procedi=no 1 "
echo '[]' > $G/commenti.json
