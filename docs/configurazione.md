# `.catena/`: la configurazione di un progetto

La cartella `.catena/` nella radice del repository contiene il motore della catena (uguale in
tutti i progetti, viene dal modello) e i file che dicono *come* si fanno le cose del progetto.
Qui si parla dei secondi. Li cambia il proprietario: `CODEOWNERS` gli assegna `/.catena/`.
Esempi completi in `docs/esempi/catena-node/` e `docs/esempi/catena-php/`.

| File | Obbligatorio | A cosa serve |
|---|---|---|
| `config.yml` | sì | impostazioni: rami, container, cache, regex, agenti |
| `controlli.sh` | sì | i controlli del progetto, nel container |
| `build.sh` | no | costruisce le immagini (senza: niente immagini) |
| `deploy.sh` | no | mette online una versione (senza: niente staging né produzione) |

Il resto della cartella non è del progetto e si ricopia dal modello quando cambia
(`prompt/4-aggiorna-dal-modello.md`): `motore/`, `prove/`, `rilascio/`, `LEGGIMI.md`.

## Contratto degli script

**`controlli.sh [verbo]`**: la catena lo lancia nel `container` di `config.yml`, con il
repository intero montato in `/lavoro` (cwd `/lavoro`), come `sh .catena/controlli.sh <verbo>`.
Lo stesso script serve alla verifica delle pull request e all'agente: non possono giudicare in
modo diverso.

| Verbo | Cosa fa |
|---|---|
| `installa` | installa le dipendenze |
| `aggiorna` | dopo un cambio di manifest: aggiorna le dipendenze e riallinea il lock |
| `formatta` | sistema la formattazione di tutto il repository |
| `lint`, `tipi`, `test` | solo quella parte, sempre completa |
| nessuno | tutti i controlli |

Un verbo che il progetto non gestisce esce 0. Con più app o più linguaggi lo script è il posto
dove si decide cosa lanciare. Il test con un database lo avvia la catena, se `servizi` è
configurato (sotto).

Prima di consegnare, la catena lancia per conto suo `formatta`, poi `aggiorna` se il lavoro ha
toccato un manifest o un lock (`file_dipendenze`), poi tutti i controlli. L'agente ha anche
`esegui.sh "<comando>"`, per un comando qualsiasi nello stesso container (un test mirato,
l'installazione di un pacchetto).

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

## `config.yml`: formato

Un file piatto, una chiave per riga (`chiave: valore`), senza liste annidate: lo leggono script
di shell senza `yq`. I commenti con `#` dopo uno spazio vanno bene.

Il motore legge il file dal checkout su cui lavora e, se una chiave lì manca, da quello del
ramo predefinito. Verifica e rilascio leggono quello del commit che stanno controllando.

### Rami e issue

| Chiave | Predefinito | Significato |
|---|---|---|
| `ramo_sviluppo` | `develop` | base dei task, ramo predefinito |
| `ramo_produzione` | `master` | la produzione |
| `prefisso_task` | `feat` | prefisso del commit di unione, se il titolo non ne ha già uno: lo legge la release per il numero di versione |
| `prefisso_hotfix` | `fix` | lo stesso per gli hotfix. Oggi non ha effetto: gli hotfix non passano dalla catena (`docs/rilascio.md`) |
| `chiudi_issue` | `unione` | `unione`: l'issue si chiude quando la pull request entra in develop. `produzione`: resta aperta con `in-develop` (squash con `Refs #n`, non `Closes`) e la chiude il rilascio. I task di una milestone si chiudono sempre all'unione nel suo ramo |

### Container e controlli

| Chiave | Esempio | Significato |
|---|---|---|
| `container` | `node:22-alpine` | **obbligatoria**: l'immagine in cui girano i controlli. Anche su ghcr.io privato (`docs/verifica.md`) |
| `container_rete` | `host` | rete di `docker run` (predefinito `host`) |
| `container_opzioni` | `-e TZ=Europe/Rome` | altre opzioni di `docker run` |
| `servizi` | `docker-compose.ci.yaml` | file compose avviato sul runner prima dei controlli completi (`up -d --wait`) e spento dopo (`down -v`): per i test con un database. Vuoto = niente |
| `cache` | `.cache/npm .cache/cargo` | cartelle (dalla radice, ignorate da git) da tenere in cache; vuoto = niente cache (`docs/verifica.md`) |
| `cache_chiave` | `package-lock.json` | file il cui cambio rifà la cache |
| `migrazioni` | `app/server/db/migrations` | cartella delle migrazioni SQL, per le istruzioni distruttive; vuoto se non ce ne sono |

### Riconoscimento dei file

| Chiave | Predefinito | Significato |
|---|---|---|
| `file_test` | `\.(test\|spec)\.[^/]+$` | regex (PCRE) dei file di test, sul percorso dalla radice: la verifica ci cerca i test indeboliti |
| `file_e2e` | `(^\|/)(e2e\|e2e-screenshots)/\|playwright\.config\|\.e2e\.` | regex dei file e2e. Oggi nessun passo la applica: che gli e2e non si toccano lo dicono `CLAUDE.md` e le istruzioni dell'agente |
| `docs` | `^docs/\|^README\.md$` | regex della documentazione: una pull request che cambia solo questi file (e `.github/`) non ha verifica, e un push di sola documentazione non aggiorna lo staging |

### Agenti

Un agente solo per issue (`.catena/LEGGIMI.md`).

| Chiave | Predefinito | Significato |
|---|---|---|
| `revisione` | `si` | `si` o `no`: prima della pull request una seconda sessione rilegge il lavoro contro l'issue e corregge ciò che trova |
| `turni` | `60` | turni di una chiamata di Claude; finiti, continua la stessa sessione o fa una tappa |
| `contesto_massimo` | `120000` | contesto stimato a fine chiamata (token) oltre cui la sessione si chiude e ne parte una nuova dagli appunti (tappa). `0`: mai |
| `controlli_catena` | `revisione` | quando la catena rilancia per conto suo i controlli completi: `revisione` una volta sola, dopo la revisione e solo se ha cambiato qualcosa; `sempre` dopo ogni fase |
| `giri_controlli` | `6` | correzioni dopo controlli rossi nella stessa sessione; poi il lavoro va sul ramo e riparte una sessione nuova |
| `epic_controllo` | `si` | prima di unire in develop il ramo di un'epic, l'agente confronta il risultato con l'epic intera; `no` lo salta |
| `lanci_massimi` | `8` | lanci dell'agente su un'issue senza un via del proprietario, poi `fermo` |
| `analisi_lanci_massimi` | `3` | lo stesso tetto per l'analisi |
| `attesa_limite_minuti` | `0` | `0`: al limite di Claude il lavoro va sul ramo e il job si chiude; riprende la guardia dopo il reset. Più di 0: fino a quei minuti si aspetta dentro il job (tiene la sessione, ma occupa il runner) |
| `workflow_modificabili` | `no` | `si` solo se l'App ha il permesso Workflows: altrimenti le modifiche a `.github/workflows/` escono dal ramo e finiscono nel testo della pull request, da applicare a mano |
| `modello_sviluppo`, `modello_revisione`, `modello_analisi` | assenti | forzano il modello di un agente. Senza, vale la riga `model` del suo file in `.claude/agents/` (sviluppo `sonnet`, revisione e analisi `opus`) |

### Staging (serve `.catena/deploy.sh`)

| Chiave | Predefinito | Significato |
|---|---|---|
| `staging` | `no` | `si` o `no`: lo staging a ogni push in develop. La variabile del repository `CATENA_STAGING`, se c'è, vale al suo posto |
| `staging_url` | vuoto | indirizzi dello staging, separati da spazio: la catena li mette nella pull request di release mentre lo staging è acceso |

### Chiavi che non sono nel modello

Gli script le leggono e hanno un valore predefinito: si aggiungono solo se serve cambiarlo.

| Chiave | Predefinito | Significato |
|---|---|---|
| `file_dipendenze` | manifest e lock di npm, Composer, pip, Cargo, Go, Bundler | regex dei file il cui cambio fa lanciare `controlli.sh aggiorna` prima dei controlli completi |
| `filtro_errori` | `^/lavoro/\|error\|fail\|✖\|×\|❯\|expected\|received` | regex delle righe da mostrare quando un controllo fallisce; il log intero resta su file |

## Chiavi della v3 che non ci sono più

| Chiave v3 | Ora |
|---|---|
| `modello_team_leader`, `modello_developer`, `modello_revisore`, `modello_editor` | il modello sta nel file dell'agente; per forzarlo `modello_sviluppo`, `modello_revisione`, `modello_analisi` |
| `turni_<ruolo>` | `turni`, uguale per tutti gli agenti |
| `framework_test`, `guardiano_minuti`, `retrospettiva`, `file_protetti` | tolte: nessuno le usa più |

Un progetto che arriva dalla v3 le toglie e aggiunge il blocco degli agenti
(`prompt/3-da-v3.md`).
