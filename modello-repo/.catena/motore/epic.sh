#!/usr/bin/env bash
# Le epic. Si carica con `source` da comune.sh.
#
# Un'epic è un'issue con l'etichetta `epic`: un obiettivo e, nel testo, l'elenco dei task come
# caselle (`- [ ] Titolo del task`), in ordine. Il proprietario mette `vai` sull'epic, non sui
# task. La catena prende la prima casella vuota, ne fa un'issue (sotto-issue dell'epic, con
# `analisi` e `vai`: l'analisi la dettaglia guardando il codice com'è dopo i task di prima, poi
# parte lo sviluppo), e quando quell'issue è chiusa spunta la casella e passa alla successiva.
# Il dettaglio di un task si scrive solo quando tocca a lui.
#
# Il ramo si decide epic per epic: di suo i task entrano in `epic/<n>` e alla fine una pull
# request lo porta in develop, dopo un controllo finale dell'agente contro l'epic intera. Con
# una riga «Ramo: develop» nel testo dell'epic i task entrano uno alla volta in develop.
#
# Il legame tra un task e la sua epic è il segno `<!-- catena:epic <n> -->` nel testo del task
# (resta anche dopo l'analisi, dentro la richiesta originale).

E_EPIC=epic
ramo_epic() { echo "epic/$1"; }
epic_da_ramo() { if [[ "$1" =~ ^epic/([0-9]+)$ ]]; then echo "${BASH_REMATCH[1]}"; fi; }
# epic_di <testo di un'issue>: il numero dell'epic di cui è un task, o niente
epic_di() { grep -oE '<!-- catena:epic [0-9]+ -->' <<< "$1" | grep -oE '[0-9]+' | sed -n 1p || true; }
# epic_base <n> <testo dell'epic>: il ramo in cui entrano i suoi task
epic_base() {
  if tr -d '\r' <<< "$2" | grep -qiE "^Ramo:[[:space:]]*\`?$RAMO_SVILUPPO\`?[[:space:]]*\$"; then echo "$RAMO_SVILUPPO"; else ramo_epic "$1"; fi
}
# base_di <dati di un'issue>: la base del suo ramo di lavoro: quella della sua epic, il ramo
# della sua milestone, o develop
base_di() {
  local e m
  e=$(epic_di "$(jq -r .corpo <<< "$1")")
  if [ -n "$e" ]; then epic_base "$e" "$(gh_r api "repos/$GH_REPO/issues/$e" --jq '.body // ""')"; return; fi
  m=$(jq -r '.milestone // empty' <<< "$1")
  if [ -n "$m" ]; then ramo_milestone "$m"; else echo "$RAMO_SVILUPPO"; fi
}
# epic_md <n>: l'epic com'è adesso (obiettivo e caselle), per l'agente
epic_md() { gh_r api "repos/$GH_REPO/issues/$1" --jq '"# Epic: \(.title) (#\(.number))\n\n\(.body // "")"'; }

# epic_avanti <epic> [issue appena chiusa]: manda avanti un'epic che ha il `vai`. Spunta le
# caselle dei task finiti; alla prima vuota crea l'issue se manca, o le dà il `vai`; finite le
# caselle apre la pull request del ramo dell'epic verso develop (o chiude l'epic, se i task
# sono entrati direttamente in develop). Stampa cosa ha fatto: `analisi <n>` (issue creata o
# ancora da dettagliare), `task <n>` (pronta per lo sviluppo), `pr <n>`, `chiusa`, o niente.
# Un task che aspetta il proprietario (`domanda`, `fermo`) tiene ferma l'epic.
# Variabili: APP_TOKEN per la pull request finale (senza, la apre la guardia).
epic_avanti() {
  local e=$1 chiusa=${2:-0} dati titolo ramo f="$TMP_BASE/epic-$1.md" voce="$TMP_BASE/epic-voce.md"
  local cambiato=0 ln riga k testo sdati nuova creata avanti letto adesso corpo="$TMP_BASE/corpo-epic.md"
  dati=$(dati_numero "$e") || return 1
  [ "$(jq -r .stato <<< "$dati")" = open ] || return 0
  ha_etichetta "$dati" "$E_EPIC" && ha_etichetta "$dati" "$E_VAI" || return 0
  if ha_etichetta "$dati" "$E_DOMANDA" || ha_etichetta "$dati" "$E_FERMO"; then return 0; fi
  titolo=$(jq -r .titolo <<< "$dati")
  letto=$(jq -r .corpo <<< "$dati"); tr -d '\r' <<< "$letto" > "$f"
  ramo=$(epic_base "$e" "$(cat "$f")")
  salva() { [ "$cambiato" = 0 ] || gh_r api -X PATCH "repos/$GH_REPO/issues/$e" -F "body=@$f" --silent; }

  while IFS=: read -r ln riga; do
    if [[ "$riga" =~ \[\ \][[:space:]]+#([0-9]+) ]]; then
      k=${BASH_REMATCH[1]}
      sdati=$(dati_numero "$k") || { salva; return 1; }
      # Finito: chiuso, appena chiuso (GitHub per qualche secondo lo dà ancora per aperto), o in
      # develop in attesa del rilascio
      if [ "$k" = "$chiusa" ] || [ "$(jq -r .stato <<< "$sdati")" != open ] || ha_etichetta "$sdati" "$E_IN_DEVELOP"; then
        sed -i "${ln}s/\[ \]/[x]/" "$f"; cambiato=1
        continue
      fi
      salva
      if ha_etichetta "$sdati" "$E_DOMANDA" || ha_etichetta "$sdati" "$E_FERMO"; then return 0; fi
      ha_etichetta "$sdati" "$E_VAI" || etichetta_metti "$k" "$E_VAI" || return 1
      if ha_etichetta "$sdati" "$E_ANALISI"; then echo "analisi $k"; else echo "task $k"; fi
      return 0
    fi
    # Casella senza issue: nasce adesso, da dettagliare. GitHub rifiuta i titoli oltre 256
    # caratteri: nel titolo il testo si taglia, nell'issue c'è tutto
    testo=$(sed -E 's/^[[:space:]]*[-*][[:space:]]+\[ \][[:space:]]+//' <<< "$riga")
    { printf 'Task dell'\''epic #%s «%s».\n\n%s\n\n' "$e" "$titolo" "$testo"
      printf 'Da dettagliare guardando l'\''epic e il codice com'\''è adesso, dopo i task già fatti.\n\n<!-- catena:epic %s -->\n' "$e"; } > "$voce"
    # Due passaggi insieme (la guardia e un'unione, o il via del proprietario) farebbero due
    # issue della stessa casella: se intanto il testo è cambiato si riparte da quello nuovo
    adesso=$(dati_numero "$e") || return 1
    if [ "$(jq -r .corpo <<< "$adesso")" != "$letto" ]; then epic_avanti "$e" "$chiusa"; return; fi
    creata=$(gh_r api -X POST "repos/$GH_REPO/issues" -f "title=${testo:0:200}" -F "body=@$voce" \
      -f "labels[]=$E_ANALISI" -f "labels[]=$E_VAI" --jq '"\(.number) \(.id)"') || { salva; return 1; }
    nuova=${creata%% *}
    [ -n "$nuova" ] || { salva; return 1; }
    sed -i -E "${ln}s/\[ \][[:space:]]+/[ ] #$nuova /" "$f"; cambiato=1
    salva
    gh api -X POST "repos/$GH_REPO/issues/$e/sub_issues" -F "sub_issue_id=${creata##* }" --silent > /dev/null 2>&1 || true
    log "epic $e: creata la #$nuova «$testo»"
    avvia_analisi "$nuova" > /dev/null || true
    echo "analisi $nuova"
    return 0
  done < <(grep -nE '^[[:space:]]*[-*][[:space:]]+\[ \][[:space:]]+[^[:space:]]' "$f")
  salva

  # Finite le caselle. Senza nemmeno una casella spuntata non è un'epic avviata: niente da fare
  grep -qE '^[[:space:]]*[-*][[:space:]]+\[[xX]\]' "$f" || return 0
  if [ "$ramo" = "$RAMO_SVILUPPO" ]; then
    etichetta_togli "$e" "$E_VAI"
    commenta_testo "$e" "Epic completata: tutti i task sono in \`$RAMO_SVILUPPO\`." unita
    gh_r issue close "$e" --reason completed > /dev/null || true
    echo chiusa
    return 0
  fi
  ramo_esiste "$ramo" || return 0
  [ -z "$(pr_del_ramo "$ramo")" ] || return 0
  avanti=$(gh_r api "repos/$GH_REPO/compare/$RAMO_SVILUPPO...$ramo" --jq .ahead_by) || return 1
  [ "${avanti:-0}" -gt 0 ] || return 0
  [ -n "${APP_TOKEN:-}" ] || { log "epic $e: senza il token della App la pull request la apre la guardia"; return 0; }
  { printf 'Epic #%s **%s**: tutti i task sono uniti nel ramo `%s`.\n\n' "$e" "$titolo" "$ramo"
    grep -E '^[[:space:]]*[-*][[:space:]]+\[[xX]\]' "$f" | sed -E 's/^[[:space:]]*[-*][[:space:]]+\[[xX]\][[:space:]]+/- /'
    printf '\nPrima dell'\''unione l'\''agente confronta il risultato con l'\''epic intera. A verifica verde si unisce da sola in `%s` con un merge commit e l'\''epic si chiude.\n\nAperta dalla catena.\n' "$RAMO_SVILUPPO"
  } > "$corpo"
  nuova=$(GH_TOKEN=$APP_TOKEN gh_r pr create --base "$RAMO_SVILUPPO" --head "$ramo" \
    --title "$(titolo_commit "$titolo" "$(cfg prefisso_task feat)")" --body-file "$corpo" | sed -E 's#.*/##') || return 1
  [ -n "$nuova" ] || return 1
  etichetta_metti "$nuova" "$E_PR" "$E_TASK" "$E_VAI" "$E_CORSO"
  # Con questo segno la pull request non è «consegnata»: l'unione aspetta il controllo finale
  # dell'agente, che la guardia avvia. Con epic_controllo: no si unisce a verifica verde
  if [ "$(cfg epic_controllo si)" != no ]; then
    commenta_testo "$nuova" "Catena: prima dell'unione l'agente confronta il risultato con l'epic #$e." nota
  fi
  log "epic $e: aperta la #$nuova verso $RAMO_SVILUPPO"
  echo "pr $nuova"
}
