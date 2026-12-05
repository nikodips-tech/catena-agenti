# La verifica

Ogni progetto ha `.github/workflows/verifica.yml` (`modello-repo/.github/workflows/verifica.yml`),
identico in tutti i progetti: chiama `.github/workflows/verifica.yml` della catena. Container,
servizi e cache vengono da `.catena/config.yml`; i controlli sono quelli di
`.catena/controlli.sh`, lo stesso script che usa il developer, nello stesso container: la
verifica e la catena non possono giudicare in modo diverso.

## Il check

Un solo job, `verifica`. Nelle regole dei rami è l'unico check obbligatorio: **`verifica / verifica`**
(`verifica` è il job del file del progetto, poi il job della catena).

| Passo | Cosa fa |
|---|---|
| Cosa controllare | `scripts/ci/cambi.sh`: in una PR senza codice (nessun file cambiato, o solo `docs` e `.github/`) i passi dopo si saltano e il job conta come verde. Annota anche il commit di develop su cui si verifica |
| Cache | ripristina le cartelle di `cache` (sola lettura) |
| Immagine | `scripts/immagine.sh`: scarica il `container` (login a ghcr.io col token del job, se serve) |
| Dipendenze | `controlli.sh installa`, una volta sola |
| Controlli | `scripts/controlli.sh tutto`: avvia i `servizi` (se configurati), esegue `.catena/controlli.sh` senza argomenti nel container, spegne i servizi |
| Migrazioni e test indeboliti | `scripts/ci/migrazioni.sh`: istruzioni distruttive nelle migrazioni nuove (in un `hotfix/*` bloccano) e test indeboliti (`.skip`, `.only`, `.todo`, `xit` bloccano; test cancellati o casi in meno si segnalano). Chiavi `migrazioni`, `file_test` |

Se il job fallisce, i log completi dei controlli sono nel job stesso (gruppi espandibili).
Se `cambi` non riesce il job fallisce: mai verde per errore.

## Quando gira

| Evento | Verifica |
|---|---|
| PR verso develop | sì, sul merge con il develop di quel momento (`refs/pull/N/merge`) |
| PR senza codice (solo `docs`, `.github/`, o nessun file) | saltata: il job conta come verde |
| PR di hotfix verso master | sì, e di nuovo all'approvazione (con le immagini) |
| PR di release (`release/*` verso master) | non sulla PR (`if` nel file del progetto): parte all'approvazione del proprietario, con le immagini (`docs/rilascio.md`) |
| Riporto master verso develop dopo una release | saltata (nessun file cambiato) |
| Push in develop | **no**: la verifica della PR è già "testato come unito" (sotto) |
| Avvio a mano | sì, su un ramo; input `immagini` (`si`/`no`) |

Un commit nuovo su una PR ferma la verifica del commit prima (`concurrency` nel file del
progetto).

## Unione con il controllo della base

La verifica scrive in un artifact `base` il commit di develop su cui ha controllato. A verifica
verde `unione` (`scripts/unione.sh`) guarda develop:

- **fermo su quel commit**: unisce. In develop entra esattamente ciò che è stato testato;
- **andato avanti**: aggiorna il ramo della PR con develop (push dell'App: la verifica riparte),
  lo scrive sulla PR e non unisce. Unisce solo se la verifica torna verde sul develop nuovo.

`unione` parte solo dopo le verifiche delle PR (`workflow_run` di `Verifica`, eventi
`pull_request` e `workflow_dispatch`), non dopo ogni corsa.

## Cosa può avere in più il progetto

Il file `verifica.yml` non si modifica. I controlli che il progetto ha e la catena no (gli e2e,
per esempio) restano workflow del progetto, lanciati a mano o da un evento che non è questo.
Si propongono nel resoconto della migrazione e si decide se generalizzarli
(`prompt/regole-sessione.md`). La verifica espone l'output `codice` (`si`/`no`) per chi la chiama.

## Cache delle dipendenze

Facoltativa: con `cache` in `config.yml` la verifica e il developer ripristinano quelle
cartelle prima di `installa`. La chiave è l'hash dei file di `cache_chiave`; se cambiano si
riparte dalla cache più recente.

- **Chi la scrive**: solo il job `cache` del rilascio, a ogni push in develop (se la chiave non
  esiste ancora). La verifica non gira più su develop, dove gira codice già rivisto: per questo
  la cache si salva lì. Le PR e il developer la leggono soltanto, così né il codice di una PR
  né quello dell'agente possono avvelenarla.
- **Cosa metterci**: ciò che si scarica, che npm e cargo verificano con gli hash del lockfile
  (es. `npm_config_cache` e `CARGO_HOME` puntati in `/lavoro/.cache/…` con
  `container_opzioni: -e npm_config_cache=/lavoro/.cache/npm -e CARGO_HOME=/lavoro/.cache/cargo`),
  ed eventualmente le compilazioni. **Non `node_modules`**: dopo un cambio del lockfile
  tornerebbe quello vecchio.
- I percorsi sono relativi alla radice del repository, vanno in `.gitignore` (il preflight lo
  controlla) e fuori dal lint.

## Container privato su ghcr.io

Se il `container` sta su `ghcr.io`, la verifica, la cache e il developer lo scaricano prima con
`scripts/immagine.sh`: login con il token del job, pull e logout, così le credenziali non
restano a Claude né al codice della PR. Il token legge un pacchetto privato se il repository
ha accesso (Package settings, Manage Actions access; ce l'ha già se l'immagine la pubblica un
suo workflow). Per questo i job chiedono `packages: read`; i permessi li dichiarano i file del
modello.

## Passaggio di un progetto

Il passaggio dalla CI della v2 alla verifica è in `prompt/4-passa-a-v3.md`. Sulla PR il check
si chiama `verifica / verifica` e le regole dei rami aspettano ancora i vecchi nomi: la PR è
bloccata. **Con il via esplicito del proprietario** si cambiano i `context` delle regole di
`develop` e `master` (`docs/esempi/ruleset-*.json`), poi si unisce subito. Le altre PR aperte
vanno rilanciate (un push), altrimenti aspettano per sempre i nomi vecchi.
