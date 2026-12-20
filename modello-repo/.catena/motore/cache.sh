#!/usr/bin/env bash
# La cache delle dipendenze (chiavi `cache` e `cache_chiave` di .catena/config.yml, percorsi dalla
# radice del repository), per actions/cache: in $GITHUB_OUTPUT `percorsi` (assoluti, uno per
# riga), `chiave` (prefisso + hash dei file di `cache_chiave`) e `prefisso` (per le restore-keys).
# Le stesse chiavi che usa la verifica. Senza `cache` non scrive niente e il passo si salta.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"
cd "$REPO_DIR" || exit 1
uscita=${GITHUB_OUTPUT:-/dev/stdout}

percorsi=$(cfg cache)
[ -n "$percorsi" ] || exit 0

prefisso="catena-${RUNNER_OS:-Linux}-$(printf '%s' "$percorsi" | sha256sum | cut -c1-8)-"
hash=$(for f in $(cfg cache_chiave); do
  if [ -f "$f" ]; then sha256sum "$f"; else echo "manca $f"; fi
done | sha256sum | cut -c1-16)

{
  echo "percorsi<<FINE"
  for p in $percorsi; do echo "$REPO_DIR/$p"; done
  echo "FINE"
  echo "chiave=$prefisso$hash"
  echo "prefisso=$prefisso"
} >> "$uscita"
