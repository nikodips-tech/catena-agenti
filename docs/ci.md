# La CI condivisa

Ogni progetto ha un `.github/workflows/ci.yml` di poche righe
(`modello-repo/.github/workflows/ci.yml`) che chiama `.github/workflows/ci.yml` della catena.
Comandi, container e immagini vengono da `.catena.yml`, e i controlli girano con
`scripts/controlli.sh`, lo stesso del developer: la CI e la catena non possono giudicare in
modo diverso.

## I check

| Check | Cosa fa | Chiavi |
|---|---|---|
| `ci / cambi` | decide cosa controllare: in una PR senza codice (nessun file cambiato, o solo `docs` e `.github/`) gli altri si saltano | `docs` |
| `ci / lint`, `ci / tipi`, `ci / test`, `ci / test-db` | `controlli.sh install` e il controllo, nel container; non configurato → job saltato | `lint`, `tipi`, `test`, `test_db` (+ `db_avvia`, `db_ferma`), `container`, `cartella`, `installa` |
| `ci / build <servizio>` | costruisce ogni immagine (solo in locale, niente push) | `dockerfile` o `immagini` |
| `ci / migrazioni` | istruzioni distruttive nelle migrazioni nuove (in un `hotfix/*` bloccano) e test indeboliti: `.skip`, `.only`, `.todo`, `xit` bloccano; test cancellati o casi in meno si segnalano | `migrazioni`, `file_test` |

`ci` è il nome del job nel wrapper. I nomi sono fissi: il ruleset li richiede così. Un job
saltato con `if` conta come verde per il ruleset, purché il suo nome sia fisso: per questo
i controlli sono quattro job e non una matrice. `build` ha la matrice delle immagini, e
saltato perderebbe il nome: senza codice parte e salta i passi. Se `cambi` non riesce, gli
altri girano e falliscono, mai verdi per errore.

Il wrapper può avere job propri (gli e2e, solo a mano). L'output `codice` (`si`/`no`) dice
se la PR cambia codice:

```yaml
  e2e:
    needs: ci
    if: github.event_name == 'workflow_dispatch' && inputs.e2e == 'si' && needs.ci.outputs.codice == 'si'
```

## Quando gira

Una modifica passa da una CI completa sulla sua PR e una dopo l'unione in develop; le altre
PR del rilascio non rifanno i controlli.

| Evento | CI | Perché |
|---|---|---|
| PR verso develop (o hotfix verso master) | completa | il controllo della modifica |
| PR senza codice: solo `docs`, `.github/`, o nessun file (il riporto master → develop) | job saltati | non c'è nulla da controllare; dopo l'unione il push in develop rifà tutto |
| push in develop | sempre completa | develop come risulta dopo l'unione, la cache, e i check della PR di release |
| PR di release (`release/*` → master) | non parte (`if` nel wrapper) | `release/x.y.z` punta allo stesso commit di develop, che ha già i check del push: il ruleset di master li vede |

Il push in develop non si salta mai, neanche senza codice: un commit con gli stessi file di
uno rosso, o di uno la cui CI è stata fermata, risulterebbe verde senza controlli, e la PR di
release lo erediterebbe. Un nuovo push in develop ferma la CI di quello prima
(`concurrency` del wrapper): la release si sposta sempre sull'ultimo.

Per questo il wrapper deve avere insieme `push: branches: [develop]` e l'`if` sui rami
`release/*`: con l'`if` e senza push la PR di release resterebbe in attesa dei check.

## Cache delle dipendenze

Facoltativa: con `cache` in `.catena.yml` i job `lint`, `tipi`, `test` e il developer
ripristinano quelle cartelle prima di `installa`. La chiave è l'hash dei file di
`cache_chiave`; se cambiano si riparte dalla cache più recente.

- **Chi la scrive**: solo il job `test`, e solo fuori dalle pull request (push o avvio a mano
  su `develop`), dove gira codice già rivisto. Le PR e il developer la leggono soltanto, così
  né il codice di una PR né quello dell'agente possono avvelenarla. Per averla, il wrapper
  del progetto ha `push: branches: [develop]` agli eventi (come nel modello).
- **Cosa metterci**: ciò che si scarica, che npm e cargo verificano con gli hash del
  lockfile (es. `npm_config_cache` e `CARGO_HOME` puntati in `/lavoro/.cache/…` con
  `container_opzioni: -e npm_config_cache=/lavoro/.cache/npm -e CARGO_HOME=/lavoro/.cache/cargo`),
  ed eventualmente le compilazioni (`target`). **Non `node_modules`**: dopo un cambio del
  lockfile tornerebbe quello vecchio e `installato_se` salterebbe `installa`.
- Le cartelle vanno in `.gitignore` (il preflight lo controlla) e fuori dal lint.

## Container privato su ghcr.io

Se il `container` sta su `ghcr.io`, i job `lint`, `tipi`, `test`, `test-db` e il developer
lo scaricano prima con `scripts/immagine.sh`: login con il token del job, pull e logout, così
le credenziali non restano a Claude né al codice della PR. Il token legge un pacchetto privato
se il repository ha accesso (Package settings → Manage Actions access; ce l'ha già se
l'immagine la pubblica un suo workflow). Per questo i job chiedono `packages: read`, e il
wrapper deve concederlo: in `ci.yml` in cima e in `catena.yml` nel job `agente`, come nel
modello.

Controlli che un progetto ha e la CI condivisa no: si propongono nel resoconto della
migrazione e si decide se generalizzarli (`prompt/regole-sessione.md`).

## Passaggio di un progetto alla CI condivisa

1. La catena con la CI condivisa è in `v2`.
2. PR nel progetto: `.catena.yml` con `dockerfile`/`immagini` e `migrazioni`; `ci.yml`
   sostituito dal wrapper, più i job propri. Gli script in `.github/scripts/` si tolgono
   solo se nessun altro workflow li usa (la release usa `migrazioni-distruttive.sh` finché
   non passa anche lei alla catena).
3. Sulla PR i check si chiamano `ci / …` e il ruleset aspetta ancora i vecchi nomi: la PR è
   bloccata. **Con il via esplicito del proprietario** si cambiano i `context` dei ruleset
   `develop` e `master` (`docs/esempi/ruleset-*.json`), poi si unisce subito.
4. Le altre PR aperte vanno rilanciate (un push o `gh workflow run`), altrimenti aspettano
   per sempre i nomi vecchi.
