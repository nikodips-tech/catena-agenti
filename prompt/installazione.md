# Installazione della catena in un progetto

Passi comuni ai prompt 1 e 2, da eseguire dopo la loro ricognizione (e, per il 2, dopo la
pulizia). Valgono `regole-sessione.md` e i documenti della catena:
`modello-repo/.catena/LEGGIMI.md`, `docs/configurazione.md`, `docs/permessi.md`,
`docs/verifica.md`, `docs/rilascio.md`.

Installare vuol dire **copiare `<CARTELLA>/modello-repo/` nel progetto** e adattare i pochi
file che sono del progetto. Da lì in poi la catena vive nel repository: niente dipende da
altri repository.

Il risultato atteso: una issue con `vai` arriva da sola fino alla pull request unita in
`develop`, la release si prepara da sola, e il proprietario interviene solo per rispondere a
una domanda di dominio e per approvare la PR di release.

## A. Prerequisiti che richiedono le mani dell'utente

Controlla, con `gh`, tutto ciò che `docs/permessi.md` elenca in «Cosa serve in ogni
repository»: segreto `CLAUDE_CODE_OAUTH_TOKEN`, App installata sul repository con i suoi
permessi, environment `agenti` con `AGENTI_CLIENT_ID` e `AGENTI_APP_KEY` e policy dei rami con
**`develop` e `master`**, auto-merge abilitato, `develop` ramo predefinito.
Ciò che puoi fare con `gh` lo fai (policy, impostazioni); ciò che richiede lui (segreti,
creazione e installazione della App) glielo chiedi con l'elenco preciso dei comandi e **ti
fermi**. Gli environment `staging` e `produzione` (passo H) si creano solo se il progetto ha
`deploy.sh`, e solo con il via del proprietario.

## B. Due pull request, in quest'ordine

La verifica prende i suoi script da `.catena/rilascio/` del **ramo predefinito**, non dalla
pull request. Se i workflow arrivassero insieme agli script, la verifica della PR non li
troverebbe e sarebbe rossa. Quindi:

1. **PR `catena-file`** (ramo da `develop`): tutto tranne `.github/workflows/` (passi C e D).
   In develop non c'è ancora la verifica nuova: si unisce con i check che il repository ha
   già, se ne ha.
2. **PR `catena-workflow`** (ramo da `develop` aggiornato): i workflow (passo E). Su questa
   PR compare il check `verifica / verifica`; cambia solo `.github/`, quindi il job conta come
   verde senza lanciare i controlli. Poi i ruleset (passo G), poi il merge.

## C. I file

Copiati identici da `modello-repo/` (prima PR):

| File | Note |
|---|---|
| `.catena/motore/`, `.catena/prove/`, `.catena/rilascio/`, `.catena/LEGGIMI.md` | il motore, le sue prove, gli script di verifica e rilascio, la guida |
| `.claude/agents/catena-analisi.md`, `catena-sviluppo.md`, `catena-revisione.md` | gli agenti: gli stessi sul runner e in sessione |
| `.claude/skills/catena/SKILL.md` | la catena in sessione locale |
| `.github/ISSUE_TEMPLATE/task.yml`, `hotfix.yml`, `analisi.yml`, `.github/pull_request_template.md` | modelli di issue e di PR |

Copiati e adattati (prima PR):

| File | Adattamenti |
|---|---|
| `.catena/config.yml` | `container` (obbligatorio: l'immagine in cui girano i controlli); `servizi` (file compose per i test con database, se servono); `cache` e `cache_chiave`; `file_test`, `file_e2e` secondo dove stanno davvero; `docs`; `migrazioni` (vuoto se non ce ne sono); `chiudi_issue`; `staging` e `staging_url` solo se c'è lo staging (passo H). Il blocco degli agenti resta com'è |
| `.catena/controlli.sh` | i verbi `installa`, `aggiorna`, `formatta`, `lint`, `tipi`, `test` con **gli stessi comandi** che la CI del progetto già usa, e nessun argomento = tutti. Gira nel `container`, con il repository in `/lavoro`. Un verbo che il progetto non ha esce 0. Esempi in `docs/esempi/catena-*/` |
| `.catena/build.sh`, `.catena/deploy.sh` | quelli del modello sono esempi. Si tengono, riscritti, solo se il progetto ha immagini o una messa online (passo H); altrimenti **non si copiano** |
| `CLAUDE.md` | compilato con il progetto: due righe su cos'è e lo stack, i comandi **uguali** a `.catena/controlli.sh` nella forma che si lancia nel container, i rami. In italiano, corto. Tieni le sezioni «Regole» e «Due corsie» |
| `.github/CODEOWNERS` | `@PROPRIETARIO` diventa l'utente GitHub del proprietario. Se il file esiste già, aggiungi le righe su `/.github/`, `/.catena/`, `/CLAUDE.md`, `/.claude/`: il ruleset di `master` chiede la review del code owner |
| `.claude/agents/product-owner.md` | la sezione «Fonti»: se il repo ha già visione, roadmap, glossario o simili, indica quelli al posto di `docs/prodotto/*` |
| `docs/prodotto/visione.md`, `glossario.md`, `decisioni.md` | solo se il repo non ha documenti equivalenti; la visione in tre righe dal README, gli altri come scheletro |
| `docs/dominio/README.md` | solo se il repo non ha documenti di dominio equivalenti: un dominio già scritto a modo suo resta com'è e non si rinumera. Il README si copia; `ordini.md` è un esempio e non si copia: le aree vere le scrive chi conosce il dominio |

Le cartelle di `cache` vanno in `.gitignore`. Poi lancia le prove del motore:

```bash
bash .catena/prove/gira.sh
```

Devono essere verdi (`ko=0`) prima di aprire la PR. Se sono rosse non correggere il motore:
fermati e riferisci.

## D. Regole di progetto (`.claude/rules/`)

`CLAUDE.md` resta corto e generale. Se il repository ha **aree con convenzioni diverse** (più
pacchetti, backend e frontend, più frontend), scrivi una regola per area in
`.claude/rules/<area>.md`, con il frontmatter `paths:` che la limita a quelle cartelle:
struttura della cartella, come si scrivono i test lì, cosa non si fa. Massimo 30 righe
ciascuna, ricavate da ciò che il codice e la documentazione già fanno, non inventate. Se il
repository è omogeneo, nessuna regola: dillo nel resoconto. L'agente di sviluppo le legge
insieme a `CLAUDE.md`.

## E. Workflow

Copiati identici da `modello-repo/.github/workflows/` (seconda PR):

| File | Cosa fa |
|---|---|
| `catena.yml` | eventi, permessi e job della catena (`lavoro`, `analisi`, `unione`, `chiusa`, `guardia`) |
| `verifica.yml`, `_verifica.yml` | la verifica delle PR: eventi e passi |
| `rilascio.yml`, `_rilascio.yml` | release, tag, staging, produzione: eventi e passi |

I job propri del progetto che la catena non copre (gli e2e, il mobile) stanno in **workflow
separati**, mai dentro questi file: lanciati a mano o da eventi che non sono quelli della
catena.

La messa online (staging e produzione) la fa `rilascio.yml` con `.catena/deploy.sh`. Un
workflow di rilascio che il progetto ha già non si cancella fino a quando `deploy.sh` non lo
sostituisce (passo H); se il progetto non ha niente, non creare niente.

## F. Etichette

Dodici, da creare con `gh label create` (comando in `docs/permessi.md`, «Etichette»): `vai`,
`analisi`, `epic`, `in-corso`, `domanda`, `fermo`, `catena`, `task`, `bug`, `hotfix`,
`unione-automatica`, `in-develop`. Non metterne nessuna su un'issue.

## G. Protezione dei rami

Ruleset `develop` e `master` da `docs/esempi/ruleset-*.json`, con **un solo** controllo
obbligatorio, `verifica / verifica`, come compare sulla seconda PR del passo B. Mai e2e. Se i
ruleset esistono, aggiorna solo i `context` e, in quello di `master`, `allowed_merge_methods:
["merge"]` nella regola `pull_request`: in master si entra solo con un merge commit
(`docs/rilascio.md`). In quello di `develop` i metodi non si restringono: il ramo di una
milestone entra con un merge commit. Un check richiesto che non esiste blocca ogni PR per
sempre: confronta con `gh pr checks`.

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

1. Le due PR unite in develop, la seconda con il check `verifica / verifica` verde; rami
   cancellati.
2. I ruleset richiedono solo check che la PR ha davvero prodotto.
3. `gh workflow list`: `Catena`, `Verifica`, `Rilascio` attivi; nessun altro workflow di
   Claude o di un metodo precedente. Uno disattivato: `gh workflow enable`.
4. Nessun file rimasto cita file, etichette o workflow che non esistono più (`grep`).
5. Le undici etichette esistono. Nessun ramo remoto oltre a develop, master ed eventuale
   release.
6. Le prove del motore sono verdi.
7. Non hai messo `vai` e non hai lanciato il workflow `Catena`. Il push in develop della
   seconda PR fa partire `Rilascio` da solo: è normale, e può aprire la PR di release.

La prova vera la fa l'utente: una issue piccola e reale con `task`, poi `vai`. Cosa guardare:
il commento «Catena: parto sul ramo `catena/<n>`», il commento «Stato del lavoro», il consumo
in fondo a ogni commento di fine lancio, la PR aperta dall'App con l'etichetta `catena`, che si
unisce da sola a verifica verde, la release che si apre da sola dopo l'unione e, per il primo
rilascio, l'approvazione della PR al posto del merge.
