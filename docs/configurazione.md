# `.catena/`: la configurazione di un progetto

La cartella `.catena/` nella radice del repo dice alla catena *come* si fanno le cose del
progetto. Lo cambia solo il proprietario: è tra i file protetti per gli agenti (come `.github/`).
Esempi completi in `docs/esempi/catena-node/` e `docs/esempi/catena-php/`.

| File | Obbligatorio | A cosa serve |
|---|---|---|
| `config.yml` | sì | impostazioni: rami, container, cache, regex, modelli |
| `controlli.sh` | sì | i controlli del progetto, nel container |
| `build.sh` | no | costruisce le immagini (senza: niente immagini) |
| `deploy.sh` | no | mette online una versione (senza: niente staging né produzione) |

## Contratto degli script

**`controlli.sh [verbo]`**: la catena lo lancia nel `container` di `config.yml`, con il
repository intero montato in `/lavoro` (cwd `/lavoro`), come `sh .catena/controlli.sh <verbo>`.
Lo stesso script serve alla verifica, al developer e alla raccolta.

| Verbo | Cosa fa |
|---|---|
| `installa` | installa le dipendenze |
| `aggiorna` | dopo un cambio di manifest: aggiorna le dipendenze e riallinea il lock (con la rete) |
| `formatta` | sistema la formattazione di tutto il repository |
| `lint`, `tipi`, `test` | solo quella parte, sempre completa |
| nessuno | tutti i controlli |

Un verbo che il progetto non gestisce esce 0. Con più app o più linguaggi lo script è il posto
dove si decide cosa lanciare. Il test con un database lo avvia la catena, se `servizi` è
configurato (sotto).

**`build.sh`**: gira sul runner, in locale, **senza** token che scrivono né segreti. Costruisce
le immagini e scrive su stdout una riga `<servizio> <immagine locale>` per ognuna; il resto
dell'output va su stderr. Niente push: lo fa la catena. La versione da scrivere nelle immagini
è in `VERSIONE`: `x.y.z` per release, hotfix e produzione, `develop-<commit corto>` per lo
staging.

**`deploy.sh <staging|produzione> <versione>`** e **`deploy.sh spegni staging`**: gira sul
runner di deploy (`docs/runner.md`), nell'environment `staging` o `produzione`, solo da
develop o da un tag su master. Le immagini da usare sono nella variabile `IMMAGINI`, righe
`<servizio> <riferimento nel registry>`. Variabili e segreti (dell'environment e del
repository) sono in `VARIABILI` e `SEGRETI`, in JSON (`jq -r .NOME <<< "$SEGRETI"`). Non
costruisce.

`.catena/` è protetta: nessun agente tocca gli script. Con `applica` si può cambiare solo
`config.yml`.

## `config.yml`: formato

Un file piatto, una chiave per riga (`chiave: valore`), senza liste annidate: lo leggono script
di shell senza `yq`. I commenti con `#` dopo uno spazio vanno bene.

### Rami e piattaforma

| Chiave | Predefinito | Significato |
|---|---|---|
| `ramo_sviluppo` | `develop` | base dei `task`, ramo predefinito |
| `ramo_produzione` | `master` | base degli `hotfix` |
| `prefisso_task` / `prefisso_hotfix` | `feat` / `fix` | prefisso del commit squash per il release |
| `chiudi_issue` | `unione` | `unione`: l'issue si chiude quando la PR entra nella base. `produzione`: entrata in develop resta aperta con `in-develop` (PR e squash con `Refs #n`, non `Closes`) e la chiude il rilascio; l'avvio la rifiuta |

### Container e controlli

| Chiave | Esempio | Significato |
|---|---|---|
| `container` | `node:22-alpine` | **obbligatoria** (il preflight la controlla): l'immagine in cui girano i controlli. Anche su ghcr.io privato (`docs/verifica.md`) |
| `container_rete` | `host` | rete di `docker run` |
| `container_opzioni` | `-e TZ=Europe/Rome` | altre opzioni di `docker run` |
| `servizi` | `docker-compose.ci.yaml` | file compose avviato sul runner prima dei controlli (`up -d --wait`) e spento dopo (`down -v`): per i test con un database. Vuoto = niente |
| `cache` | `.cache/npm .cache/cargo` | cartelle (dalla radice, ignorate da git) da tenere in cache; vuoto = niente cache (`docs/verifica.md`) |
| `cache_chiave` | `package-lock.json` | file il cui cambio rifà la cache |
| `file_dipendenze` | `(^\|/)package\.json$` | i manifest (regex) che il revisore vede in `manifest.diff`. Predefinito: package.json, composer.json, requirements*.txt, pyproject.toml, Cargo.toml, go.mod, Gemfile |
| `filtro_errori` | `error\|fail\|✖` | regex delle righe da mostrare quando un controllo fallisce |
| `migrazioni` | `app/server/db/migrations` | cartella delle migrazioni SQL, per le istruzioni distruttive; vuoto se non ce ne sono |

### Riconoscimento dei file

| Chiave | Predefinito | Significato |
|---|---|---|
| `file_test` | `\.(test\|spec)\.[^/]+$` | regex (PCRE) dei file di test, sul percorso dalla radice |
| `file_e2e` | `(^\|/)(e2e\|e2e-screenshots)/\|playwright\.config\|\.e2e\.` | file e2e: nessun agente li tocca |
| `file_protetti` | vuoto | regex aggiuntiva di file che nessun agente può cambiare |
| `docs` | `^docs/\|^README\.md$` | regex dei file che l'editor può toccare; una PR che cambia solo questi (e `.github/`) non ha verifica |
| `framework_test` | vuoto | nome per i prompt (`Vitest`, `PHPUnit`, `pytest`…) |

### Agenti

| Chiave | Predefinito | Significato |
|---|---|---|
| `modello_team_leader`, `modello_developer`, `modello_revisore`, `modello_editor` | vedi specifica | modello per ruolo |
| `turni_<ruolo>` | vedi specifica | turni massimi per ruolo |
| `guardiano_minuti` | `90` | fermo oltre il quale il guardiano riparte |
| `retrospettiva` | `si` | `si` o `no`: dopo un giro con problemi la catena propone consigli per il progetto e per la catena (`## Retrospettiva`); quelli per il progetto si applicano solo se il proprietario mette `retrospective-approved` |

### Staging (serve `.catena/deploy.sh`)

| Chiave | Predefinito | Significato |
|---|---|---|
| `staging` | `no` | `si` o `no`: lo staging a ogni push in develop. La variabile del repository `CATENA_STAGING`, se c'è, vale al suo posto |
| `staging_url` | vuoto | indirizzi dello staging, separati da spazio: la catena li mette nella PR di release mentre lo staging è acceso |

## Chiavi tolte dalla v2

| Chiave v2 | Dove va ora |
|---|---|
| `installa`, `installato_se`, `aggiorna`, `lint`, `tipi`, `test`, `test_db` | `controlli.sh` (verbi `installa`, `aggiorna`, `lint`, `tipi`, `test`) |
| `db_avvia`, `db_ferma` | `servizi` (file compose) |
| `formatta`, `formatta_file`, `formatta_codice`, `formatta_codice_file` | `controlli.sh formatta` |
| `cartella` | il repository intero è montato in `/lavoro`: `controlli.sh` entra dove serve |
| `dockerfile`, `immagini` | `build.sh` |
| `staging_variabile`, `staging_valore`, `staging_workflow`, `staging_avvio` | `staging`, `deploy.sh`, `rilascio.yml` della catena |
| `ci_nome`, `workflow_catena` | nomi fissi dei workflow: `Sviluppo`, `Verifica`, `Rilascio` |

I percorsi di `cache` sono ora relativi alla radice del repository (prima alla `cartella`).
