#!/usr/bin/env bash
# Un commit vuoto dell'App su un ramo: i push del token di Actions non fanno partire la verifica
# della sua pull request, quelli dell'App sì (agente.yml, dopo i conflitti della milestone).
# Uso: rilancia.sh <ramo>. Variabili: APP_TOKEN, APP_NOME.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"
ramo=$1
ramo_checkout "$ramo" "$RAMO_SVILUPPO"
GIT_NOME="${APP_NOME:-catena-agenti}[bot]" GIT_EMAIL="${APP_NOME:-catena-agenti}[bot]@users.noreply.github.com" git_identita
git commit -q --allow-empty -m "ci: rilancia i controlli"
pf_push "$ramo"
