#!/usr/bin/env bash
# Le chiamate a Claude Code. Si carica con `source`, dopo comune.sh. Chi lo usa imposta MODELLO
# e PROMPT_BASE; l'ultima risposta della CLI resta in $ESITO/claude.json e ogni chiamata
# aggiunge una riga a $ESITO/consumo.tsv: turni, costo stimato della sola chiamata,
# millisecondi, token letti, di cui scritti in cache, sotto-agenti lanciati.
#
# Una sessione lunga costa: a ogni turno Claude rilegge tutto quello che c'è stato fino a lì.
# Lo rilegge dalla cache, a prezzo ridotto, anche quando la sessione continua in una chiamata
# nuova; ma più la sessione è lunga più ogni turno pesa. Per questo le chiamate sono corte
# (`turni`) e a ogni confine si stima quanto è grande il contesto: sotto `contesto_massimo`
# continua la stessa sessione, sopra si fa una tappa. L'agente aggiorna i suoi appunti
# ($ESITO/stato.md), la sessione si chiude e ne parte una nuova, che ha davanti solo le
# istruzioni, gli appunti e il checkout.
#
# Il costo: per una chiamata che continua una sessione la CLI dà il totale della sessione fino
# a lì, non quello della chiamata. In consumo.tsv va la differenza con la chiamata prima.

TURNI=$(cfg turni 60)                             # turni di una chiamata di Claude
TURNI_LANCIO=$(cfg turni_lancio 2000)             # turni di una sessione_claude, poi decide il controllo completo
SOGLIA_CONTESTO=$(cfg contesto_massimo 120000)    # contesto stimato a fine chiamata oltre cui si fa una tappa (0: mai)
CONTESTO_BASE=30000                               # il contesto di una sessione appena nata (istruzioni e strumenti), a spanne
ATTESA_MAX=$(cfg attesa_limite_minuti 0)          # minuti di attesa del limite di Claude dentro il job (0: mai)

SESSIONE=""; MODELLO=""; PROMPT_BASE=""; ATTESA_FATTA=0
# Della sessione in corso: token letti in media a turno nell'ultima chiamata, contesto stimato
# alla sua fine, costo fin qui. ULTIMA: la riga di consumo.tsv dell'ultima chiamata, per il log
LETTI_TURNO=0; CONTESTO_STIMATO=0; COSTO_SESSIONE=0; ULTIMA=""

# Gli agenti sono quelli di Claude Code del progetto, in .claude/agents/catena-<nome>.md: gli
# stessi che si usano in sessione locale. La catena li legge dal checkout del motore (il ramo
# predefinito), così valgono le istruzioni di adesso anche su un ramo di lavoro aperto da tempo.
# agente_file <nome>: il percorso. agente_modello <nome>: `modello_<nome>` di config.yml se
# c'è, altrimenti il `model` dell'intestazione del file, altrimenti sonnet
AGENTI_DIR=${AGENTI_DIR:-$MOTORE/../../.claude/agents}
agente_file() { echo "$(cd "$AGENTI_DIR" && pwd)/catena-$1.md"; }
agente_modello() {
  local m; m=$(cfg "modello_$1")
  [ -n "$m" ] || m=$(sed -n '1{/^---$/!q}; 2,/^---$/s/^model:[[:space:]]*//p' "$(agente_file "$1")" 2> /dev/null | sed -n 1p | tr -d '\r"')
  echo "${m:-sonnet}"
}

# claude_lancia <messaggio> [turni]: una chiamata della CLI; continua la sessione se c'è,
# altrimenti ne parte una nuova e le misure della sessione ripartono da zero
claude_lancia() {
  [ -n "$SESSIONE" ] || { LETTI_TURNO=0; CONTESTO_STIMATO=0; COSTO_SESSIONE=0; }
  local args=(-p "$1" --model "$MODELLO" --max-turns "${2:-$TURNI}" --output-format json --add-dir "$LAVORO"
    --allowedTools "Bash,Read,Write,Edit,NotebookEdit,Glob,Grep,WebFetch,WebSearch,Agent,TodoWrite,Skill")
  # Senza domande su nessuno strumento; da root la CLI non lo ammette e valgono gli strumenti elencati
  [ "$(id -u)" = 0 ] || args+=(--permission-mode bypassPermissions)
  [ -z "$SESSIONE" ] || args+=(--resume "$SESSIONE")
  (cd "$REPO_DIR" && claude "${args[@]}" > "$ESITO/claude.json" 2> "$LOG_DIR/claude.err")
}

# registra <claude.json>: il consumo della chiamata in consumo.tsv e le misure della sessione.
# - Il costo: la CLI dà il totale della sessione, quindi quello della chiamata è la differenza
#   con il totale di prima (0 per una sessione nuova). Se il totale è sceso la CLI è ripartita
#   da zero, come facevano le versioni vecchie: quel numero è già il costo della chiamata.
# - LETTI_TURNO: i token letti in media a ogni turno (nuovi e riletti dalla cache).
# - CONTESTO_STIMATO: il contesto a fine chiamata. La CLI dà solo il totale dei token letti; il
#   contesto cresce più o meno in linea retta, quindi la fine è circa due volte la media meno
#   l'inizio (la fine della chiamata prima, o CONTESTO_BASE per una sessione nuova), e mai meno
#   della media. Una media di 105k su 60 turni vuol dire un contesto arrivato a 180k.
registra() {
  local riga costo chiamata inizio=$CONTESTO_STIMATO
  ULTIMA=""
  riga=$(jq -r '[.num_turns // 0, .total_cost_usd // 0, .duration_ms // 0,
    ((.usage.input_tokens // 0) + (.usage.cache_read_input_tokens // 0) + (.usage.cache_creation_input_tokens // 0)),
    (.usage.cache_creation_input_tokens // 0), (.subagent_stats.spawned // 0)] | @tsv' "$1" 2> /dev/null) || return 0
  [ -n "$riga" ] || return 0
  costo=$(cut -f2 <<< "$riga")
  chiamata=$(LC_ALL=C awk -v c="$costo" -v p="$COSTO_SESSIONE" 'BEGIN { printf "%.6f", (c >= p ? c - p : c) }')
  COSTO_SESSIONE=$(LC_ALL=C awk -v c="$costo" -v p="$COSTO_SESSIONE" 'BEGIN { printf "%.6f", (c >= p ? c : p) }')
  riga=$(LC_ALL=C awk -F'\t' -v OFS='\t' -v c="$chiamata" '{ $2 = c; print }' <<< "$riga")
  printf '%s\n' "$riga" >> "$ESITO/consumo.tsv"
  ULTIMA=$riga
  [ "$inizio" -gt 0 ] || inizio=$CONTESTO_BASE
  LETTI_TURNO=$(awk -F'\t' '{ print ($1 > 0 ? int($4 / $1) : 0) }' <<< "$riga")
  CONTESTO_STIMATO=$((2 * LETTI_TURNO - inizio))
  [ "$CONTESTO_STIMATO" -ge "$LETTI_TURNO" ] || CONTESTO_STIMATO=$LETTI_TURNO
}

# misure: la chiamata appena registrata in una riga, per il log
misure() {
  [ -n "$ULTIMA" ] || { echo "consumo non leggibile"; return; }
  LC_ALL=C awk -F'\t' -v m="$LETTI_TURNO" -v c="$CONTESTO_STIMATO" '{
    printf "%d turni, %.2f USD, %dk token a turno (%dk scritti in cache), contesto a circa %dk", $1, $2, m / 1000, $5 / 1000, c / 1000
    if ($6 > 0) printf ", %d sotto-agenti", $6 }' <<< "$ULTIMA"
}

# lunga: la sessione in corso ha passato la soglia
lunga() { [ -n "$SESSIONE" ] && [ "$SOGLIA_CONTESTO" -gt 0 ] && [ "$CONTESTO_STIMATO" -ge "$SOGLIA_CONTESTO" ]; }

# tappa: chiude la sessione diventata lunga. Prima le fa aggiornare gli appunti (se la chiamata
# non riesce si va avanti lo stesso: il lavoro è nel checkout), poi la dimentica. Chi la chiama
# riparte da ripresa_tappa
tappa() {
  log "tappa: contesto a circa $((CONTESTO_STIMATO / 1000))k token (soglia $((SOGLIA_CONTESTO / 1000))k), la sessione riparte dagli appunti"
  claude_lancia "Questa sessione è diventata lunga e sta per essere chiusa: il lavoro continua in una sessione nuova, che non ricorda niente di questa. Aggiorna adesso $ESITO/stato.md con tutto quello che le serve per continuare senza rifare il tuo percorso: cosa è fatto, cosa manca (in ordine), le decisioni prese e il loro perché, le trappole trovate, i file e i comandi che contano. Non fare altro lavoro: scrivi il file e chiudi." 15 || true
  registra "$ESITO/claude.json"
  echo tappa >> "$ESITO/tappe"
  SESSIONE=""; LETTI_TURNO=0; CONTESTO_STIMATO=0
}
ripresa_tappa() {
  printf '%s\n\n%s' "$PROMPT_BASE" "Il lavoro è già cominciato in una sessione precedente, chiusa perché era diventata lunga (non per un errore). È nel checkout (guarda \`git status\` e \`git log\`) e gli appunti di chi lavorava sono in $ESITO/stato.md: leggili per primi e riparti da lì. Non rifare ciò che è fatto e non rileggere tutto il progetto: solo quello che serve al passo dopo."
}

# sessione_claude <messaggio>: porta avanti il lavoro finché Claude chiude il turno da solo.
# Finiti i turni di una chiamata continua la stessa sessione, o fa una tappa se è diventata
# lunga. Gli errori passeggeri si riprovano. Al limite di utilizzo di Claude il lancio si chiude
# in pausa: il lavoro va sul ramo e la guardia riprende dopo il reset. Solo con
# attesa_limite_minuti > 0 si aspetta qui dentro, e mai più di quei minuti in tutto il lancio.
# Esce con 0 (finito), 10 (pausa: l'ora della ripresa in $ESITO/pausa), 20 (errori ripetuti)
sessione_claude() {
  local msg=$1 errori=0 continua=0 codice sid sotto dopo attesa j="$ESITO/claude.json"
  # Una sessione già lunga non si riprende: il messaggio va a quella nuova
  if lunga; then
    tappa
    msg="$(ripresa_tappa)

$1"
  fi
  while :; do
    claude_lancia "$msg"; codice=$?
    sid=$(jq -r '.session_id // empty' "$j" 2> /dev/null || true)
    sotto=$(jq -r '.subtype // ""' "$j" 2> /dev/null || true)
    registra "$j"
    log "claude ($MODELLO): uscita $codice, ${sotto:-senza esito}, $(misure)"
    if [ "$codice" -eq 0 ] && [ "$sotto" = success ] && [ "$(jq -r '.is_error // false' "$j")" != true ]; then
      SESSIONE=$sid
      return 0
    fi
    if dopo=$(limite_claude "$j" "$LOG_DIR/claude.err"); then
      attesa=$((dopo - $(adesso)))
      [ "$attesa" -gt 0 ] || attesa=60
      if [ $((ATTESA_FATTA + attesa)) -gt $((ATTESA_MAX * 60)) ]; then echo "$dopo" > "$ESITO/pausa"; return 10; fi
      ATTESA_FATTA=$((ATTESA_FATTA + attesa))
      log "limite di utilizzo di Claude: aspetto fino al $(quando "$dopo")"
      while [ "$(adesso)" -lt "$dopo" ]; do sleep 300; log "…in attesa del limite ($(( (dopo - $(adesso)) / 60 )) minuti)"; done
      [ -z "$sid" ] || SESSIONE=$sid
      if [ -n "$SESSIONE" ]; then msg="Il limite di utilizzo è passato: continua da dove eri rimasto, fino in fondo."; else msg=$PROMPT_BASE; fi
      continue
    fi
    if [ "$sotto" = error_max_turns ] && [ -n "$sid" ]; then
      SESSIONE=$sid; continua=$((continua + 1))
      [ $((continua * TURNI)) -le "$TURNI_LANCIO" ] || return 0   # decide il controllo completo
      if lunga; then
        tappa
        msg=$(ripresa_tappa)
      else
        msg="Hai finito i turni di questa chiamata: continua da dove eri rimasto, fino in fondo."
      fi
      continue
    fi
    errori=$((errori + 1))
    tail -n 5 "$LOG_DIR/claude.err" >&2 || true
    jq -r '.result // empty' "$j" 2> /dev/null | head -c 600 >&2 || true
    [ "$errori" -le 5 ] || return 20
    sleep $((errori * ${PAUSA_ERRORE:-60}))
    [ -z "$sid" ] || SESSIONE=$sid
    # Due errori di fila con la stessa sessione: si riparte con una nuova, il lavoro è nel checkout
    if [ "$errori" -ge 3 ] || [ -z "$SESSIONE" ]; then
      SESSIONE=""
      msg="$PROMPT_BASE

Una sessione precedente si è interrotta per un errore tecnico: il suo lavoro è nel checkout (guarda \`git status\`, \`git log\` e, se c'è, $ESITO/stato.md) e riparti da lì."
    else
      msg="La chiamata precedente si è interrotta per un errore tecnico: continua da dove eri rimasto, fino in fondo."
    fi
  done
}

# consumo: una riga con chiamate, turni, costo stimato, minuti, token letti a turno e
# ripartenze di questo lancio. La rileggono consumo_righe (comune.sh) e consumi.sh
consumo() {
  [ -s "$ESITO/consumo.tsv" ] || { echo "consumo non disponibile"; return; }
  local r; r=$(grep -c . "$ESITO/tappe" 2> /dev/null); r=${r:-0}
  awk -F'\t' -v r="$r" 'NF { n++; t += $1; c += $2; d += $3; k += $4 }
    END { printf "%d chiamate, %d turni, %.2f USD stimati, %d min", n, t, c, d / 60000
          if (t > 0 && k > 0) printf ", %dk token a turno", k / t / 1000
          if (r > 0) printf ", %d %s", r, (r == 1 ? "ripartenza" : "ripartenze") }' "$ESITO/consumo.tsv"
}
