#!/usr/bin/env bash
# I controlli del progetto, per l'agente e per il motore: `.catena/controlli.sh <verbo>` nel
# container di config.yml, con il repository in /lavoro. A video l'esito e poche righe; il log
# intero in LOG_DIR. Gli stessi comandi della verifica sulla pull request.
#
# Uso: controlli.sh installa | aggiorna | formatta | lint | tipi | test | tutto
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"
cd "$REPO_DIR" || exit 1
mkdir -p "$LOG_DIR"

SCRIPT=.catena/controlli.sh
[ -f "$REPO_DIR/$SCRIPT" ] || { errore "manca $SCRIPT nel progetto"; exit 1; }

# passo <verbo>: log completo su file, a video l'esito e le righe utili
passo() {
  local verbo=$1 comando="sh $SCRIPT $1" log="$LOG_DIR/$1.log" righe
  [ "$verbo" != tutto ] || comando="sh $SCRIPT"
  if esegui "$comando" > "$log" 2>&1; then echo "$verbo: OK"; return 0; fi
  echo "$verbo: FALLITO"
  righe=$(grep -E -i "$(cfg filtro_errori '^/lavoro/|error|fail|✖|×|❯|expected|received')" "$log" | head -n 40 || true)
  [ -n "$righe" ] || righe=$(tail -n 40 "$log")
  echo "$righe" | cut -c1-300
  echo "Log completo: $log"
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
  passo tutto || esito=1
  if [ -n "$servizi" ]; then docker compose -f "$servizi" down -v >> "$LOG_DIR/servizi.log" 2>&1 || true; fi
  return $esito
}

case "${1:-}" in
  installa|aggiorna|formatta) passo "$1"; esito=$?; chown_cambiati; exit $esito ;;
  lint|tipi|test) passo "$1" ;;
  tutto) tutto ;;
  *) echo "uso: controlli.sh installa | aggiorna | formatta | lint | tipi | test | tutto" >&2; exit 2 ;;
esac
