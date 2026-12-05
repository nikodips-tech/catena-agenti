# Installazione della catena in un progetto

Passi comuni ai prompt 1 e 2, da eseguire dopo la loro ricognizione (e, per il 2, dopo la
pulizia). Valgono `regole-sessione.md` e i documenti della catena: `docs/specifica.md`,
`docs/configurazione.md`, `docs/permessi.md`, `docs/verifica.md`, `docs/rilascio.md`. Qui si
collega il progetto alla catena pubblicata (`nikodips-tech/catena-agenti`, tag `v3`): non si
copia niente della catena, si scrivono solo i file del progetto.

Il risultato atteso: una issue con `auto` arriva da sola fino alla pull request unita in
`develop`, la release si prepara da sola, e il proprietario interviene solo per le fermate
di `docs/specifica.md`, sezione 10 (tra queste, l'approvazione della PR di release).

I file del progetto sono tre workflow identici in tutti i progetti e la cartella `.catena/`,
che dice alla catena come si fanno le cose del progetto: controlli, immagini, messa online.

## A. Prerequisiti che richiedono le mani dell'utente

Controlla, con `gh`, tutto ciò che `docs/permessi.md` elenca in «Cosa serve in ogni
repository»: segreto `CLAUDE_CODE_OAUTH_TOKEN`, App della catena installata, environment
`agenti` con `AGENTI_CLIENT_ID` e `AGENTI_APP_KEY` e policy dei rami con **`develop` e
`master`**, "Allow GitHub Actions to create and approve pull requests", auto-merge abilitato.
Ciò che puoi fare con `gh` lo fai (policy, impostazioni); ciò che richiede lui (segreti,
installazione della App) glielo chiedi con l'elenco preciso dei comandi e **ti fermi**.
Gli environment `staging` e `produzione` (passo H) si creano solo se il progetto ha
`deploy.sh`, e solo con il via del proprietario.

## B. Il ramo e la pull request

Tutto il resto entra in develop con **una sola PR**, ramo `catena` da `develop`. Una PR sola
perché la verifica del progetto cambia insieme ai controlli obbligatori: a metà strada le PR
resterebbero bloccate. Ordine: apri la PR, aspetta che la verifica condivisa produca il suo
check, sistema i ruleset (passo G), unisci.

## C. Configurazione e istruzioni di Claude

| File | Da | Adattamenti |
|---|---|---|
| `.catena/config.yml` | `modello-repo/.catena/config.yml` | `container` (obbligatorio: l'immagine in cui girano i controlli); `servizi` (file compose per i test con database, se la verifica li vuole); `retrospettiva` (`si` predefinito); `cache` e `cache_chiave`; `file_test`, `file_e2e` secondo dove stanno davvero; `framework_test`; `docs`; `migrazioni` (vuoto se non ce ne sono); `chiudi_issue: produzione`; `staging` e `staging_url` solo se c'è lo staging (passo H) |
| `.catena/controlli.sh` | `modello-repo/.catena/controlli.sh`, esempi in `docs/esempi/catena-*/` | i verbi `installa`, `aggiorna`, `formatta`, `lint`, `tipi`, `test` con **gli stessi comandi** che la CI del progetto già usa, e nessun argomento = tutti. Gira nel `container`, con il repository in `/lavoro`. Un verbo che il progetto non ha esce 0 |
| `.catena/build.sh`, `.catena/deploy.sh` | `modello-repo/.catena/` | solo se il progetto ha immagini o una messa online (passo H); altrimenti non si creano |
| `CLAUDE.md` | `modello-repo/CLAUDE.md` | compilato con il progetto: due righe su cos'è e lo stack, i comandi **uguali** a `.catena/controlli.sh` (nella forma che il developer può lanciare con `esegui.sh`), i rami. In italiano, massimo 45 righe. Tieni la sezione «Due corsie». Non descrivere agenti o orchestratori |
| `.claude/agents/product-owner.md` | `agenti/product-owner.md` della catena | la sezione «Fonti»: se il repo ha già visione, roadmap, glossario o simili, indica quelli al posto di `docs/prodotto/*` |
| `.claude/skills/catena/SKILL.md`, `.claude/agents/catena-*.md` | `modello-repo/.claude/` | nessuno (la catena in sessione locale, `docs/locale.md`) |
| `docs/prodotto/visione.md`, `glossario.md`, `decisioni.md` | `modello-repo/docs/prodotto/` | solo se il repo non ha documenti equivalenti; la visione in tre righe dal README, gli altri come scheletro |

## D. Regole di progetto (`.claude/rules/`)

`CLAUDE.md` resta corto e generale. Se il repository ha **aree con convenzioni diverse** (più
pacchetti, backend e frontend, più frontend), scrivi una regola per area in
`.claude/rules/<area>.md`, con il frontmatter `paths:` che la limita a quelle cartelle:
struttura della cartella, come si scrivono i test lì, cosa non si fa. Massimo 30 righe
ciascuna, ricavate da ciò che il codice e la documentazione già fanno, non inventate. Se il
repository è omogeneo, nessuna regola: dillo nel resoconto. Le regole le legge anche la CLI
sul runner: gli agenti della catena le rispettano senza saperlo.

## E. Workflow

| File | Da | Adattamenti |
|---|---|---|
| `.github/workflows/sviluppo.yml`, `verifica.yml`, `rilascio.yml` | `modello-repo/.github/workflows/` | **nessuno**: identici in tutti i progetti, il preflight segnala se differiscono |
| `.github/ISSUE_TEMPLATE/task.yml`, `hotfix.yml`, `.github/pull_request_template.md` | `modello-repo/.github/` | nessuno |

I job propri del progetto che la catena non copre (gli e2e, il mobile) stanno in **workflow
separati**, mai dentro i tre file: lanciati a mano o da eventi che non sono quelli della catena.

La messa online (staging e produzione) la fa `rilascio.yml` con `.catena/deploy.sh`. Un
workflow di rilascio che il progetto ha già non si cancella fino a quando `deploy.sh` non lo
sostituisce (passo H); se il progetto non ha niente, non creare niente.

`CODEOWNERS`: se esiste, il proprietario su `/.github/`, `/.catena/`, `/CLAUDE.md`,
`/.claude/`. Se non esiste, crealo con queste righe: il ruleset di `master` chiede la review
del code owner.

## F. Etichette

Le crea il preflight della catena al primo avvio. Anticipale:
`GH_REPO=<owner>/<repo> CATENA=<CARTELLA> bash <CARTELLA>/scripts/preflight.sh etichette`
(serve Git Bash). Se non è possibile, `gh label create` dalla tabella in
`scripts/preflight.sh`. Quattordici etichette: `task`, `hotfix`, `sotto-task`, `auto`, `turn-team-leader`,
`turn-developer`, `turn-reviewer`, `turn-editor`, `turn-ci`, `turn-human`, `retrospective`,
`retrospective-approved`, `unione-automatica`, `in-develop`.

## G. Protezione dei rami

Ruleset `develop` e `master` da `docs/esempi/ruleset-*.json`, con **un solo** controllo
obbligatorio, `verifica / verifica`, come compare sulla PR del passo B. Mai e2e. Se i ruleset
esistono, aggiorna solo i `context` e, in quello di `master`, `allowed_merge_methods:
["merge"]` nella regola `pull_request`: in master si entra solo con un merge commit
(`docs/rilascio.md`). Un check richiesto che non esiste blocca ogni PR per sempre: confronta
con `gh pr checks`.

## H. Staging e produzione

Solo se il progetto ha già una messa online, o il proprietario la vuole. Ricavala da ciò che
il progetto fa oggi: `.catena/build.sh` (le immagini, una riga `<servizio> <immagine>` per
ognuna) e `.catena/deploy.sh <staging|produzione> <versione>` con `spegni staging`
(`docs/configurazione.md`). Poi, **con il via del proprietario**: gli environment `staging`
(solo `develop`) e `produzione` (`master` e i tag `x.y.z`) con le chiavi di `deploy.sh`
(`docs/permessi.md`), `staging: si` e `staging_url` in `config.yml` o la variabile
`CATENA_STAGING`. Senza `deploy.sh`, niente staging e niente produzione. Un deploy rosso non
si ripara: riporta l'errore.

## I. Verifica finale

1. La PR `catena` unita in develop con il check `verifica / verifica` verde, ramo cancellato.
2. I ruleset richiedono solo check che la PR ha davvero prodotto.
3. `gh workflow list`: `Sviluppo`, `Verifica`, `Rilascio` attivi; nessun altro workflow di
   Claude o del vecchio metodo. Uno disattivato: `gh workflow enable`.
4. Nessun file rimasto cita file, etichette o workflow che non esistono più (`grep`).
5. Le quattordici etichette esistono. Nessun ramo remoto oltre a develop, master ed eventuale release.
6. Non hai messo `auto` e non hai lanciato nessun workflow della catena.

La prova vera la fa l'utente: una issue piccola e reale con `task`, poi `auto`. Cosa guardare:
il commento `## Specifica` con la riga `Corsia:`, il consumo in ogni commento, la PR aperta
dall'App con `unione-automatica`, la release che si apre da sola dopo l'unione, e per il
primo rilascio l'approvazione della PR al posto del merge.
