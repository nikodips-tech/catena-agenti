#!/usr/bin/env bash
# Unione (niente Claude): quando la verifica finisce su un ramo con una pull request aperta.
# - Verso develop (con `unione-automatica`): verde → se develop è ancora sul commit su cui ha
#   girato la verifica (artifact `base`) squash con il prefisso giusto, ramo cancellato, issue
#   chiusa (o `in-develop` fino al rilascio, con chiudi_issue: produzione); se develop è andato
#   avanti il ramo si aggiorna (push dell'App: la verifica riparte) e non si unisce. Rossa →
#   una riparazione del developer (una volta), poi `turn-human`.
# - Verso master (release/* o hotfix/*), solo con MASTER=si (la verifica all'approvazione,
#   rilascio.yml del progetto): verde → si unisce (merge commit) solo se il
#   proprietario ha approvato l'ultimo commit e master è antenato della testa della PR.
# Alla fine avvia la coda.
# Variabili: RAMO, SHA, ESITO (success|failure|…), RUN_CI, MASTER (si|no), APP_TOKEN.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"
[ "$ESITO" != cancelled ] || exit 0

issue=$(issue_da_ramo "$RAMO")
pr=""
for base in "$RAMO_SVILUPPO" "$RAMO_PRODUZIONE"; do
  pr=$(pf_pr_aperta "$RAMO" "$base"); [ -z "$pr" ] || break
done
[ -n "$pr" ] || { log "nessuna pull request aperta per $RAMO"; exit 0; }
[ "$(jq -r .sha <<< "$pr")" = "$SHA" ] || { log "la verifica è di un commit superato"; exit 0; }
numero=$(jq -r .numero <<< "$pr"); etichette_pr=$(jq -r '.etichette | join(" ")' <<< "$pr")
# Verso develop serve l'etichetta; verso master decide l'approvazione del proprietario
if [ "$base" != "$RAMO_PRODUZIONE" ]; then
  ha "$etichette_pr" "$E_UNIONE" || { log "la PR #$numero non ha $E_UNIONE: non tocco niente"; bash "$CATENA/scripts/coda.sh"; exit 0; }
fi

tipo=task
if ha "$etichette_pr" "$E_HOTFIX" || [ "$base" = "$RAMO_PRODUZIONE" ]; then tipo=hotfix; fi

bloccato() {
  if [ -n "$issue" ]; then
    printf 'Catena, unione: %s\n\nPer ripartire rispondi con un commento o rimetti `auto`.%s' "$1" "$(riga_esecuzione)" | pf_issue_commenta "$issue" -
    fermo "$issue"
  else
    pf_pr_commenta "$numero" "Catena, unione: $1"
  fi
}

if [ "$ESITO" = success ]; then
  titolo=$(pf_pr_json "$numero" | jq -r .titolo)
  if [ "$base" = "$RAMO_PRODUZIONE" ]; then
    # Master: si unisce solo dopo la verifica all'approvazione (con le immagini), mai dopo
    # quella della PR; l'approvazione dell'ultimo commit è l'OK del proprietario al rilascio
    if [ "${MASTER:-no}" != si ]; then
      log "la PR #$numero verso $base si unisce solo dopo la verifica all'approvazione"
      bash "$CATENA/scripts/coda.sh"; exit 0
    fi
    if ! pf_pr_approvata "$numero" "$SHA"; then
      log "la PR #$numero aspetta l'approvazione del proprietario sull'ultimo commit"
      bash "$CATENA/scripts/coda.sh"; exit 0
    fi
    if ! pf_ramo_antenato "$base" "$SHA"; then
      pf_pr_commenta "$numero" "Catena, unione: \`$base\` ha commit che il ramo non ha: va riportato prima."
      bash "$CATENA/scripts/coda.sh"; exit 0
    fi
    if pf_pr_unisci "$numero" merge "$titolo"; then
      [ -z "$issue" ] || issue_unita "$issue" "$base" "Unita in \`$base\`."
    else
      bloccato "i controlli sono verdi ma non riesco a unire la pull request #$numero."
    fi
  else
    # Develop: si unisce solo ciò che è stato testato sul develop di adesso
    dir=$(mktemp -d)
    pf_ci_artifact "$RUN_CI" base "$dir" || true
    provato=$(tr -d '[:space:]' < "$dir/base" 2> /dev/null || true)
    testa=$(pf_testa_ramo "$base")
    if [ -z "$provato" ] || [ "$provato" != "$testa" ]; then
      if pf_pr_aggiorna_ramo "$numero"; then
        pf_pr_commenta "$numero" "Catena, unione: $base è andato avanti: ricontrollo."
        bash "$CATENA/scripts/coda.sh"; exit 0
      fi
      bloccato "$base è andato avanti e non riesco ad aggiornare il ramo (conflitto?): va riportato a mano."
      bash "$CATENA/scripts/coda.sh"; exit 0
    fi
    soggetto=$(titolo_squash "$titolo" "$tipo" "$issue")
    # Il riferimento all'issue nel messaggio dello squash: lo cerca il rilascio per chiuderla
    corpo=""; [ -z "$issue" ] || corpo=$(riferimento_issue "$issue" "$base")
    if pf_pr_unisci "$numero" squash "$soggetto" "$corpo"; then
      [ -z "$issue" ] || issue_unita "$issue" "$base" "Unita in \`$base\`."
    else
      bloccato "i controlli sono verdi ma non riesco a unire la pull request #$numero."
    fi
  fi
else
  falliti=$(pf_ci_falliti "$RUN_CI"); [ -n "$falliti" ] || falliti="- (esito: $ESITO)"
  riparazioni=0; [ -z "$issue" ] || riparazioni=$(conta_commenti "$issue" "$T_RIPARAZIONE")
  if [ -n "$issue" ] && [ "$riparazioni" -lt "$MAX_RIPARAZIONI" ]; then
    printf '%s %s\n\nLa verifica della pull request #%s è rossa:\n\n%s\n\nParte il developer per ripararla.\n' "$T_RIPARAZIONE" "$((riparazioni + 1))" "$numero" "$falliti" | pf_issue_commenta "$issue" -
    { echo "La verifica della pull request è rossa. Job falliti:"; echo "$falliti"; echo; echo "Ultime righe dei log:"; pf_ci_log_falliti "$RUN_CI"; } > "$TMP_BASE/nota.txt"
    passo developer "$issue" "$issue" 1 "$TMP_BASE/nota.txt"
    exit 0
  fi
  bloccato "i controlli della pull request #$numero non passano."$'\n\n'"$falliti"
fi

bash "$CATENA/scripts/coda.sh"
