#!/usr/bin/env bash
# Approvazione del proprietario su una PR di release o di hotfix verso master: lancia la verifica
# sul ramo della PR, con le immagini (`verifica.yml`, input immagini=si); poi ci pensa `unione`.
# Controlla: revisione approvata, autore = proprietario del repository, PR dello stesso
# repository, base = ramo di produzione, ramo release/* o hotfix/*.
# Variabili: GH_TOKEN (Actions, actions: write), GH_REPO, STATO, AUTORE, PROPRIETARIO, BASE, RAMO,
# RAMO_FORK (si se la PR viene da un fork).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../comune.sh"
cd "$REPO_DIR" || exit 1
riepilogo=${GITHUB_STEP_SUMMARY:-/dev/null}

salta() { echo "Approvazione ignorata: $1." >> "$riepilogo"; log "ignorata: $1"; exit 0; }
[ "${STATO:-}" = approved ] || salta "la revisione non è un'approvazione"
[ "${AUTORE:-}" = "$PROPRIETARIO" ] || salta "non è del proprietario"
[ "${RAMO_FORK:-no}" = no ] || salta "la pull request viene da un fork"
[ "${BASE:-}" = "$RAMO_PRODUZIONE" ] || salta "la base non è $RAMO_PRODUZIONE"
case "${RAMO:-}" in release/*|hotfix/*) ;; *) salta "il ramo $RAMO non è una release né un hotfix" ;; esac

pf_workflow_avvia "$WORKFLOW_VERIFICA" --ref "$RAMO" -f immagini=si
echo "Verifica con immagini avviata su $RAMO." >> "$riepilogo"
