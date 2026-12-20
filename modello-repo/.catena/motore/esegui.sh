#!/usr/bin/env bash
# Per l'agente: un comando del progetto nel container di config.yml (lo stesso della verifica),
# con il repository in /lavoro e la rete. Log completo in LOG_DIR/esegui-<n>.log; a video le
# ultime 80 righe (tagliate a 300 caratteri) e il percorso del log. Esce con il codice del comando.
#
# Uso: esegui.sh "<comando>"
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"
cd "$REPO_DIR" || exit 1
mkdir -p "$LOG_DIR"

comando=${1:-}
[ -n "${comando//[[:space:]]/}" ] || { echo "uso: esegui.sh \"<comando>\"" >&2; exit 2; }

n=1
while [ -e "$LOG_DIR/esegui-$n.log" ]; do n=$((n + 1)); done
log="$LOG_DIR/esegui-$n.log"

esegui "$comando" > "$log" 2>&1
codice=$?
chown_cambiati
tail -n 80 "$log" | cut -c1-300
echo "Uscita: $codice. Log completo: $log"
exit "$codice"
