# La verifica

Ogni progetto ha `.github/workflows/verifica.yml` e `_verifica.yml`, copiati dal modello
(`modello-repo/.github/workflows/`). Il primo ha gli eventi, il secondo i passi; gli script
stanno in `.catena/rilascio/scripts/`. Container, servizi e cache vengono da
`.catena/config.yml`; i controlli sono quelli di `.catena/controlli.sh`, lo stesso script che
usa l'agente, nello stesso container: la verifica e la catena non possono giudicare in modo
diverso.

Il job gira il codice della pull request, ma gli script della verifica li prende dal ramo
predefinito, mai dalla pull request.

## Il check

Un solo job, `verifica`. Nelle regole dei rami è l'unico check obbligatorio:
**`verifica / verifica`** (il job di `verifica.yml`, poi quello di `_verifica.yml`).

| Passo | Cosa fa |
|---|---|
| Cosa controllare | `scripts/ci/cambi.sh`: in una pull request senza codice (nessun file cambiato, o solo `docs` e `.github/`) i passi dopo si saltano e il job conta come verde |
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
| Pull request verso develop | sì, sul merge con il develop di quel momento (`refs/pull/N/merge`) |
| Pull request di un task verso `milestone/<n>` | sì, allo stesso modo (`docs/milestone.md`) |
| Pull request senza codice (solo `docs`, `.github/`, o nessun file) | saltata: il job conta come verde |
| Pull request di hotfix verso master | sì, e di nuovo all'approvazione (con le immagini) |
| Pull request di release (`release/*` verso master) | non sulla pull request (`if` in `verifica.yml`): parte all'approvazione del proprietario, con le immagini (`docs/rilascio.md`) |
| Riporto master verso develop dopo una release | saltata (nessun file cambiato) |
| Push in develop | **no**: ogni modifica ci entra da una pull request già verificata |
| Avvio a mano | sì, su un ramo; input `immagini` (`si`/`no`) |

Un commit nuovo su una pull request ferma la verifica del commit prima (`concurrency` in
`verifica.yml`).

## Dopo la verifica: l'unione

A corsa finita parte il job `unione` di `catena.yml` (`workflow_run` di `Verifica`, eventi
`pull_request` e `workflow_dispatch`; `.catena/motore/unione.sh`). Guarda la pull request di
quel ramo:

| Pull request | Verde | Rossa | Conflitti |
|---|---|---|---|
| Della catena (etichetta `catena`) | si unisce: squash per un task, merge commit per il ramo di una milestone | al primo rosso si rilanciano i job falliti; al secondo riparte l'agente, con i log della verifica | riparte l'agente: porta la base nel ramo e li risolve |
| Diretta (`unione-automatica`, verso develop) | si unisce con uno squash | al primo rosso si rilanciano i job falliti; al secondo un commento al proprietario | un commento al proprietario |
| Altre | niente | niente | niente |

Una pull request della catena si unisce solo se il lavoro è stato consegnato: un ramo con un
lavoro a metà (pausa, controlli rossi) non si unisce neanche a verifica verde. Se la verifica
su un commit manca da più di un quarto d'ora, la catena la rilancia.

Il rilancio dei job falliti (`gh run rerun <id> --failed`) si fa una volta sola: il tentativo lo
dice GitHub (`gh run view <id> --json attempt`), niente stato da salvare. Se il rilancio non
parte si va avanti come al secondo rosso. Lo fa il token di Actions, e GitHub può non far
partire il `workflow_run` per una corsa rilanciata da quel token: l'esito lo raccoglie allora
la guardia, al giro dopo (ogni 20 minuti). Per questo la guardia guarda anche le pull request
dirette, non solo quella della catena in corso. Le pull request verso `master` non si
rilanciano: lì decide l'approvazione.

Le pull request verso master seguono un'altra strada (`docs/rilascio.md`).

## Cosa può avere in più il progetto

I file della verifica vengono dal modello: una modifica fatta nel progetto si perde alla
prossima copia, se non la si riporta nel modello. I controlli che il progetto ha e la catena no
(gli e2e, per esempio) restano workflow del progetto, lanciati a mano o da un evento che non è
questo. `_verifica.yml` espone l'output `codice` (`si`/`no`) per chi lo chiama.

## Cache delle dipendenze

Facoltativa: con `cache` in `config.yml` la verifica e il job dell'agente ripristinano quelle
cartelle prima di `installa`. La chiave è l'hash dei file di `cache_chiave`; se cambiano si
riparte dalla cache più recente.

- **Chi la scrive**: solo il job `cache` del rilascio, a ogni push in develop (se la chiave non
  esiste ancora). In develop c'è codice già rivisto: per questo la cache si salva lì. Le pull
  request e l'agente la leggono soltanto, così né il codice di una pull request né quello
  dell'agente possono avvelenarla.
- **Cosa metterci**: ciò che si scarica, che npm e cargo verificano con gli hash del lockfile
  (es. `npm_config_cache` e `CARGO_HOME` puntati in `/lavoro/.cache/…` con
  `container_opzioni: -e npm_config_cache=/lavoro/.cache/npm -e CARGO_HOME=/lavoro/.cache/cargo`),
  ed eventualmente le compilazioni. **Non `node_modules`**: dopo un cambio del lockfile
  tornerebbe quello vecchio.
- I percorsi sono relativi alla radice del repository, vanno in `.gitignore` e fuori dal lint.

## Container privato su ghcr.io

Se il `container` sta su `ghcr.io`, la verifica e il job `cache` lo scaricano prima con
`scripts/immagine.sh`: login con il token del job, pull e logout, così le credenziali non
restano al codice della pull request. Il token legge un pacchetto privato se il repository
ha accesso (Package settings, Manage Actions access; ce l'ha già se l'immagine la pubblica un
suo workflow). Per questo i job chiedono `packages: read`; i permessi li dichiarano i file del
modello.

## Passaggio di un progetto

Un progetto che arriva dalla v3 ha già il check `verifica / verifica`: i ruleset non cambiano
(`prompt/3-da-v3.md`). In un'installazione nuova, sulla prima pull request il check compare con
questo nome: solo allora si mette nelle regole di `develop` e `master`
(`docs/esempi/ruleset-*.json`). Un check richiesto che non esiste blocca ogni pull request.
