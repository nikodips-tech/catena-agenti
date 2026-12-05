#!/usr/bin/env bash
# I controlli del progetto: la catena lancia `.catena/controlli.sh <verbo>` nel container di
# config.yml, con il repository montato in /lavoro. Output corto, perché finisce nel contesto
# del developer e costa token: per ogni controllo nome e OK/FALLITO e, se fallisce, al massimo
# 30 righe di errore più il percorso del log completo (in LOG_DIR, fuori dal repo).
#
# Uso: controlli.sh installa | aggiorna | formatta | lint | tipi | test | tutto
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"
cd "$REPO_DIR" || exit 1
mkdir -p "$LOG_DIR"

SCRIPT_PROGETTO=.catena/controlli.sh
[ -f "$REPO_DIR/$SCRIPT_PROGETTO" ] || { errore "manca $SCRIPT_PROGETTO nel progetto"; exit 1; }

# controlla <nome> <comando>: log completo su file, a video l'esito
controlla() {
  local nome=$1 comando=$2 log="$LOG_DIR/$1.log" righe
  if esegui "$comando" > "$log" 2>&1; then echo "$nome: OK"; return 0; fi
  echo "$nome: FALLITO"
  righe=$(grep -E -i "$(cfg filtro_errori '^/lavoro/|error|fail|✖|×|❯|\[warn\]|expected|received')" "$log" | head -n 30 || true)
  [ -n "$righe" ] || righe=$(tail -n 30 "$log")
  echo "$righe" | cut -c1-300
  echo "Log completo: $log"
  return 1
}

# passo_progetto <verbo>: un verbo di manutenzione (installa, aggiorna, formatta), con log in LOG_DIR
passo_progetto() {
  local verbo=$1 log="$LOG_DIR/$1.log"
  if esegui "sh $SCRIPT_PROGETTO $verbo" > "$log" 2>&1; then echo "$verbo: OK"; return 0; fi
  echo "$verbo: FALLITO"; tail -n 30 "$log" | cut -c1-300; echo "Log completo: $log"
  return 1
}

# tutto: i servizi (file compose di `servizi`) su prima e giù dopo, nel mezzo tutti i controlli
tutto() {
  local servizi esito=0; servizi=$(cfg servizi)
  if [ -n "$servizi" ]; then
    if ! docker compose -f "$servizi" up -d --wait > "$LOG_DIR/servizi.log" 2>&1; then
      echo "servizi: FALLITO"; tail -n 30 "$LOG_DIR/servizi.log" | cut -c1-300
      docker compose -f "$servizi" down -v >> "$LOG_DIR/servizi.log" 2>&1 || true
      return 1
    fi
  fi
  controlla tutto "sh $SCRIPT_PROGETTO" || esito=1
  if [ -n "$servizi" ]; then docker compose -f "$servizi" down -v >> "$LOG_DIR/servizi.log" 2>&1 || true; fi
  return $esito
}

case "${1:-}" in
  installa) passo_progetto installa ;;
  aggiorna) passo_progetto aggiorna; esito=$?; chown_cambiati; exit $esito ;;
  formatta) passo_progetto formatta; esito=$?; chown_cambiati; exit $esito ;;
  lint|tipi|test) controlla "$1" "sh $SCRIPT_PROGETTO $1" ;;
  tutto) tutto ;;
  *) echo "uso: controlli.sh installa | aggiorna | formatta | lint | tipi | test | tutto" >&2; exit 2 ;;
esac
