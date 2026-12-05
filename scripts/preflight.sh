#!/usr/bin/env bash
# Controllo iniziale della catena, senza Claude: tutto ciò che in passato si scopriva a metà
# corsa (segreto mancante, App non installata, environment assente, etichette, configurazione)
# si verifica qui, in un colpo, e si riferisce con un elenco preciso. Ciò che si può
# sistemare da soli (le etichette) si sistema.
#
# Uso: preflight.sh            → stampa i problemi, esce con 1 se ce ne sono
#      preflight.sh etichette  → crea solo le etichette mancanti (anche dalla migrazione)
# Variabili: CLAUDE_TOKEN_PRESENTE (true|false, dal workflow), APP_OK (si|no, dal workflow).
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/comune.sh"

# nome colore descrizione
etichette_catena() {
  cat <<'FINE'
task	0E8A16	Lavoro normale, va verso develop
hotfix	B60205	Correzione urgente, parte da master
sotto-task	C5DEF5	Sub-issue creata dalla catena
auto	5319E7	Avvia la catena: la mette solo il proprietario
turn-team-leader	FBCA04	Turno: il team leader (specifica, escalation)
turn-developer	FBCA04	Turno: il developer (test e codice)
turn-reviewer	FBCA04	Turno: il revisore
turn-editor	FBCA04	Turno: l'editor (documentazione)
turn-ci	FBCA04	Turno: pull request e CI
turn-human	D93F0B	Turno del proprietario: risponde con un commento o rimette auto
retrospective	BFD4F2	Retrospettiva con consigli da guardare
retrospective-approved	0E8A16	Consigli approvati: la catena li applica
unione-automatica	1D76DB	A controlli verdi la pull request si unisce da sola
FINE
  [ "$CHIUDI_ISSUE" != produzione ] || printf '%s\t0075CA\tIn develop: si chiude quando va in produzione\n' "$E_IN_DEVELOP"
}

crea_etichette() {
  local esistenti nome colore descrizione create=""
  esistenti=$(pf_etichette_repo)
  while IFS=$'\t' read -r nome colore descrizione; do
    grep -qxF -- "$nome" <<< "$esistenti" && continue
    pf_etichetta_crea "$nome" "$colore" "$descrizione" && create="$create $nome"
  done < <(etichette_catena)
  [ -z "$create" ] || log "etichette create:$create"
}

if [ "${1:-}" = etichette ]; then crea_etichette; exit 0; fi

problemi=()
crea_etichette || problemi+=("Non riesco a creare le etichette della catena (serve issues: write)")

[ "${CLAUDE_TOKEN_PRESENTE:-false}" = true ] || problemi+=("Manca il segreto \`CLAUDE_CODE_OAUTH_TOKEN\` nel repository")
[ "${APP_OK:-no}" = si ] || problemi+=("Il token della App della catena non si ottiene: controlla l'environment \`agenti\` (variabile \`AGENTI_CLIENT_ID\`, segreto \`AGENTI_APP_KEY\`, policy dei rami che ammette \`$RAMO_SVILUPPO\`) e che la App sia installata sul repository")
if pf_environment_esiste agenti; then
  # La policy dei rami deve ammettere sviluppo (catena, release) e produzione (tag-master).
  # Se il token di Actions non può leggere la policy (elenco vuoto), non si giudica: lo
  # verifica l'installazione, con l'account del proprietario
  rami=$(pf_environment_rami agenti)
  if [ -n "$rami" ]; then
    for r in "$RAMO_SVILUPPO" "$RAMO_PRODUZIONE"; do
      grep -qxF -- "$r" <<< "$rami" || problemi+=("La policy dei rami dell'environment \`agenti\` non ammette \`$r\` (docs/permessi.md)")
    done
  else
    log "policy dei rami di agenti non leggibile con questo token: non la controllo"
  fi
else
  problemi+=("Manca l'environment \`agenti\`")
fi
# L'auto-merge del repository (riporto di produzione in sviluppo) non si controlla qui: il
# campo è visibile solo agli amministratori. Lo verifica l'installazione (prompt/installazione.md)

if [ ! -f "$CONFIG" ]; then
  problemi+=("Manca \`.catena/config.yml\` nella radice di \`$RAMO_SVILUPPO\` (docs/configurazione.md)")
else
  [ -n "$(cfg container)" ] || problemi+=("\`.catena/config.yml\` non ha la chiave \`container\`: i controlli girano solo nel container")
  # La cache sta nel checkout: se git non la ignora, la raccolta la committa
  for p in $(cfg cache); do
    git -C "$REPO_DIR" check-ignore -q "$p/x" \
      || problemi+=("La cartella di cache \`$p\` (chiave \`cache\`) non è in \`.gitignore\`")
  done
fi
[ -f "$REPO_DIR/.catena/controlli.sh" ] || problemi+=("Manca \`.catena/controlli.sh\` (il contratto è in docs/configurazione.md)")

if [ "$PIATTAFORMA" = github ]; then
  # I tre workflow del progetto sono quelli del modello, senza modifiche
  for w in sviluppo.yml verifica.yml rilascio.yml; do
    if [ ! -f "$REPO_DIR/.github/workflows/$w" ]; then
      problemi+=("Manca \`.github/workflows/$w\`: ricopialo da \`modello-repo/.github/workflows/\` della catena")
    elif ! cmp -s "$REPO_DIR/.github/workflows/$w" "$CATENA/modello-repo/.github/workflows/$w"; then
      problemi+=("\`.github/workflows/$w\` è diverso dal modello della catena: ricopialo da \`modello-repo/.github/workflows/\`")
    fi
  done
  obbligatori=$(pf_controlli_obbligatori "$RAMO_SVILUPPO" | paste -sd, - || true)
  log "controlli obbligatori su $RAMO_SVILUPPO: ${obbligatori:-nessuno}"
  grep -qxF 'verifica / verifica' <<< "$(pf_controlli_obbligatori "$RAMO_SVILUPPO" || true)" \
    || problemi+=("Il check obbligatorio su \`$RAMO_SVILUPPO\` deve contenere \`verifica / verifica\` (attuali: ${obbligatori:-nessuno})")
fi

if [ "${#problemi[@]}" -gt 0 ]; then
  printf -- '- %s\n' "${problemi[@]}"
  exit 1
fi
echo "preflight: OK"
