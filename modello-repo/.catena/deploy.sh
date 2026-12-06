#!/bin/bash
# Mette online una versione: `deploy.sh <staging|produzione> <versione>`, oppure
# `deploy.sh spegni staging`. Gira sul runner di deploy, con i segreti dell'environment, solo da
# develop o da master. Le immagini da usare sono in $IMMAGINI, righe `<servizio> <riferimento
# nel registry>`; variabili e segreti in $VARIABILI e $SEGRETI (JSON). Facoltativo: senza
# questo file la catena non mette online niente. Di esempio.
set -euo pipefail

if [ "${1:-}" = spegni ]; then
  echo "spegnerei lo staging"
  exit 0
fi

ambiente=${1:?uso: deploy.sh <staging|produzione> <versione>}
versione=${2:?manca la versione}
echo "metterei online $versione in $ambiente con:"
printf '%s\n' "${IMMAGINI:-}"
