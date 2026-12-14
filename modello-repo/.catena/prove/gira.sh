#!/usr/bin/env bash
# Lancia le prove del motore della catena in un container (servono solo Docker e la rete per
# installare jq e git). Da rilanciare dopo ogni modifica a .catena/motore o agli agenti.
#
# Uso: bash .catena/prove/gira.sh           tutte le prove; a video le rosse e il totale
#      bash .catena/prove/gira.sh -v        anche le verdi
set -euo pipefail
radice=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && { pwd -W 2> /dev/null || pwd; })
filtro='^KO|^ok=|non previsto|^manca '
[ "${1:-}" != -v ] || filtro='.'
MSYS_NO_PATHCONV=1 docker run --rm -v "$radice:/motore:ro" -v "$radice/.catena/prove:/prove:ro" node:22-bookworm-slim \
  bash -c 'apt-get update -qq > /dev/null 2>&1 && apt-get install -y -qq jq git > /dev/null 2>&1; bash /prove/prova.sh' 2>&1 \
  | { grep -E "$filtro" || true; } | tee /dev/stderr | grep -q '^ok=[0-9]* ko=0$'
