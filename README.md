# Catena di agenti

Una issue entra con l'etichetta `auto`, una pull request unita esce. In mezzo: team leader,
developer (in TDD), revisore ed editor (Claude Code), coordinati da script senza Claude, su
GitHub Actions. Un repository solo per tutti i progetti: i flussi (sviluppo, verifica,
rilascio) sono della catena e uguali per tutti; ogni progetto ha tre file di workflow
identici e una cartella `.catena/` che dice come si fanno le cose sue.

| Per | Leggi |
|---|---|
| Capire come funziona | [docs/specifica.md](docs/specifica.md), poi [docs/flusso.md](docs/flusso.md) |
| Decidere se passare dalle issue o fare la modifica direttamente | [docs/corsie.md](docs/corsie.md) |
| Collegare un progetto | [prompt/README.md](prompt/README.md) (i prompt per Claude Code), [docs/configurazione.md](docs/configurazione.md), [docs/permessi.md](docs/permessi.md) |
| La verifica dei progetti (l'unico check) | [docs/verifica.md](docs/verifica.md) |
| Approvazione, staging, produzione, hotfix | [docs/rilascio.md](docs/rilascio.md) |
| Più task che entrano in develop insieme (milestone) | [docs/milestone.md](docs/milestone.md) |
| Far girare i job su un runner proprio | [docs/runner.md](docs/runner.md) |
| Portarla su un'altra piattaforma | [docs/portabilita.md](docs/portabilita.md) |
| Farla girare in una sessione di Claude Code | [docs/locale.md](docs/locale.md) |
| Scrivere issue buone | [agenti/product-owner.md](agenti/product-owner.md), [docs/esempi/issue-task.md](docs/esempi/issue-task.md) |

## Il progetto

| Cosa | Dove |
|---|---|
| `sviluppo.yml`, `verifica.yml`, `rilascio.yml` | `.github/workflows/`: solo eventi e `uses: …@v3`, mai modificati a mano (il preflight segnala se differiscono dal modello) |
| `.catena/config.yml` | rami, container, cache, regex, modelli (`docs/configurazione.md`) |
| `.catena/controlli.sh` | i controlli, nel container (obbligatorio) |
| `.catena/build.sh`, `.catena/deploy.sh` | immagini e messa online, se il progetto li ha |

## Struttura

```
agenti/                 prompt dei ruoli (portabili) + product owner
scripts/                logica della catena (portabile): avvio, contesto, agente, raccolta, esito-*, chiusura, unione, controlli, esegui…
scripts/ci/             la verifica: cosa controllare, cache, migrazioni e test indeboliti
scripts/rilascio/       release, tag-master, staging, immagini, pubblicazione, produzione
piattaforme/github/     adattatore: le sole funzioni che parlano con GitHub
piattaforme/gitlab/     segnaposto
.github/workflows/      workflow riutilizzabili (workflow_call), chiamati dai tre file dei progetti
modello-repo/           cosa va in ogni progetto: i tre workflow, .catena/ di esempio, CLAUDE.md, modelli di issue e PR,
                        product owner, skill /catena e agenti sottili per la sessione locale
docs/                   specifica, corsie, flusso, milestone, permessi, configurazione, verifica, rilascio, runner, portabilità, esempi
prompt/                 i prompt per installare un progetto, passarlo da v1 a v2 (3-passa-a-v2.md) o da v2 a v3 (4-passa-a-v3.md), o pubblicare la catena
```

## Versioni

I progetti richiamano i workflow con `@v3`. Una correzione alla catena si pubblica spostando
il tag:

```bash
git tag -f v3 && git push -f origin v3
```

Tutti i progetti sulla v3 la prendono alla prossima esecuzione. Un cambio incompatibile dei
tre file del progetto (etichette, passi, input, contratto di `.catena/`) è una nuova versione
maggiore: la v2 resta dov'è, per i progetti non ancora migrati, e `prompt/4-passa-a-v3.md` porta
un progetto da v2 a v3. Per bloccare un progetto a una versione, nei suoi tre file si sostituisce
`@v3` con un tag fisso (`@v3.0.0`) o uno SHA.

## Regole fisse

- `auto` la mette solo il proprietario. Nessun agente, nessuno script.
- Mai in `master` da soli: la PR verso `master` la unisce l'App solo dopo l'approvazione del
  proprietario, a verifica verde.
- Claude non ha git, gh né token. Scrive file; il resto lo fanno gli script.
- Niente copie della catena nei progetti: si corregge qui.
