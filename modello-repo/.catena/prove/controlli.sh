# Prove di quando la catena rilancia i controlli completi (fase e agente, estratte da
# lavoro.sh). La carica prova.sh con `source`. La sessione di Claude e i controlli sono finti:
# `sessione_claude` fa ciò che dice $FA, i controlli scrivono in /tmp/k/controlli cosa è stato chiesto.
(
K=/tmp/k; rm -rf $K; mkdir -p $K/motore $K/esito $K/lavoro $K/agenti; : > $K/controlli
for f in controlli_completi ritocchi impronta fase agente; do eval "$(sed -n "/^$f() {/,/^}/p" /motore/.catena/motore/lavoro.sh)"; done
printf '#!/usr/bin/env bash\necho "$1" >> %s/controlli\n' $K > $K/motore/controlli.sh
rm -rf /tmp/kr; git clone -q /tmp/origine /tmp/kr; cd /tmp/kr; git checkout -q -B catena/9 origin/develop
MOTORE=$K/motore; REPO_DIR=/tmp/kr; ESITO=$K/esito; LAVORO=$K/lavoro; CONTESTO=$K; LOG_DIR=$K; GIRI=2; RAMO=catena/9; BASE=develop; GH_REPO=prova/prova
echo "INIZIO=$(git rev-parse HEAD); PR=" > $K/variabili; VARIABILI=$K/variabili
agente_modello() { echo sonnet; }; agente_file() { echo "$K/agenti/$1.md"; }
# la sessione finta: lo sviluppo scrive sempre un file; la revisione lo cambia solo se $REVISIONE=cambia
sessione_claude() {
  case "$PROMPT_BASE" in
    *catena-sviluppo*) echo lavoro > /tmp/kr/src/nuovo.txt ;;
    *catena-revisione*) [ "${REVISIONE:-}" != cambia ] || echo corretto > /tmp/kr/src/nuovo.txt ;;
  esac
}
conta() { grep -c "^$1\$" $K/controlli || true; }
giro() { : > $K/controlli; git -C /tmp/kr checkout -q -- src; rm -f /tmp/kr/src/nuovo.txt $K/esito/*; agente > /dev/null 2>&1; }

REVISIONE=""; giro
echo "$(conta tutto) $(cat $K/esito/esito)" > $K/r1
REVISIONE=cambia; giro
echo "$(conta tutto) $(cat $K/esito/esito)" > $K/r2
printf 'controlli_catena: sempre\n' >> /tmp/kr/.catena/config.yml
REVISIONE=""; giro
echo "$(conta tutto)" > $K/r3
git -C /tmp/kr checkout -q -- .catena/config.yml
echo "INIZIO=$(git rev-parse HEAD); PR=7" > $K/variabili
REVISIONE=""; giro
echo "$(conta tutto) $(conta formatta)" > $K/r4
)
uguale "controlli: la revisione non cambia niente, la suite completa non si rilancia" "$(cat /tmp/k/r1)" "0 fatto"
uguale "controlli: la revisione cambia qualcosa, la suite completa gira una volta" "$(cat /tmp/k/r2)" "1 fatto"
uguale "controlli: con controlli_catena sempre gira dopo ogni fase" "$(cat /tmp/k/r3)" "2"
uguale "controlli: senza revisione (pull request da riparare) gira dopo lo sviluppo" "$(cat /tmp/k/r4)" "1 1"
