# Rilascio: approvazione, staging, produzione

I flussi vengono dal modello, uguali per tutti i progetti. Il progetto dice solo *come* si
fanno le cose sue, con `.catena/build.sh` e `.catena/deploy.sh` (`docs/configurazione.md`). Nel
progetto ci sono `.github/workflows/rilascio.yml`, con gli eventi, e `_rilascio.yml`, con i
passi; gli script stanno in `.catena/rilascio/scripts/rilascio/`. Sono quelli della v3, copiati
nel progetto. Niente Claude.

## Cosa succede, evento per evento

| Evento | Cosa fa |
|---|---|
| Push in develop | crea o aggiorna `release/x.y.z` e la PR verso master (`release.sh`); salva la cache delle dipendenze; lo staging se è acceso |
| Approvazione del proprietario sulla PR di release o di hotfix | verifica con le immagini sul ramo della PR; verde: l'App unisce in master (job `unione` di `catena.yml`) |
| Push in master | tag `x.y.z`, issue della versione chiuse, riporto in develop (`tag-master.sh`); poi rimette in pari una release già aperta |
| Push del tag `x.y.z` | le immagini della versione e `deploy.sh produzione` |
| A mano | `staging-accendi`, `staging-spegni`, `produzione` (con la versione) |

Il push in develop non fa verifiche: ogni modifica è già entrata testata come unita
(`docs/verifica.md`). Release, tag e unioni usano l'App (environment `agenti`, `secrets:
inherit`): ciò che fa l'App fa partire gli altri workflow, il token di Actions no.

## La PR di release

`release/x.y.z` verso master si aggiorna da sola a ogni push in develop, **senza verifica**: è
un'anteprima di cosa uscirebbe, con le note dai commit. In cima: le migrazioni distruttive,
le issue `in-develop` (con un commento senza risposta) e, se lo staging è acceso e `config.yml`
ha `staging_url`, gli indirizzi dello staging. Il numero: `feat` minor, `fix` patch, `!` o
`BREAKING CHANGE` major. Non si apre se master e develop hanno gli stessi file.

## Approvazione

Per il proprietario il rilascio è **approvare la PR** (di release o di hotfix), non premere
"Merge".

1. L'approvazione del proprietario (stato `approved`, PR dello stesso repository, base master,
   ramo `release/*` o `hotfix/*`) fa partire, nel `rilascio.yml` del progetto, il job `verifica`
   con le immagini. Le approvazioni di altri, o su altri rami, si ignorano.
2. La verifica gira dentro l'evento della PR (`pull_request_review`): controlla il merge della
   PR in master e dà alla PR il check `verifica / verifica`. Se il progetto ha `build.sh`,
   costruisce le immagini dalla testa della PR e le pubblica nel registry con il tag
   `sha-<testa>`. Una verifica avviata a mano sul ramo (`workflow_dispatch`) non basterebbe:
   GitHub non conta i suoi check per la PR, e le corse avviate dal token di Actions non fanno
   partire altri workflow.
3. A corsa finita, il `workflow_run` di `catena.yml` fa partire l'unione (`MASTER: si`: è
   l'unica che unisce in master), con l'esito del job `verifica / verifica`. Non sta nella
   corsa della review: lì il ref è `refs/pull/N/merge` e l'environment `agenti`, che ammette
   solo develop e master, lo rifiuta. Verde: unisce in master con un **merge commit**, solo se
   il proprietario ha approvato **l'ultimo commit** della PR e master è antenato della sua
   testa (altrimenti lo scrive sulla PR: va riportato prima). Rossa: arriva la segnalazione e
   master resta com'è. Dopo un commit nuovo sulla PR l'approvazione va rifatta.

Il merge commit non è negoziabile: con uno squash i commit di develop non risultano in master
e la release successiva li ritroverebbe tutti. Per questo le regole di master ammettono solo il
merge (`docs/esempi/ruleset-master.json`). L'unione dell'App dopo l'approvazione rispetta già
la regola "revisione del proprietario": all'App non serve il permesso di saltarla. Se uno
squash capita lo stesso, `tag-master` lo segnala e si rimedia con una PR da develop verso
master unita con merge commit.

## Tag e riporto

Il push in master (il merge dell'App) fa partire `tag-master.sh` con l'App: tag `x.y.z` (il
numero è nel nome del ramo, `release/x.y.z` o `hotfix/x.y.z`), issue citate nei commit della
versione (`Closes`, `Fixes`, `Resolves` o `Refs #n`) chiuse e senza `in-develop`, PR master
verso develop con merge automatico (il riporto dopo una release non ha file da verificare; dopo
un hotfix sì), ramo cancellato. Il push del tag fatto
dall'App fa partire la produzione. Con `chiudi_issue: produzione` anche le issue della catena
restano aperte fino a qui.

## Produzione

Sul tag `x.y.z`, che deve stare su master:

1. **Immagini**. Quelle della verifica della release (`sha-<testa della release>`, il secondo
   genitore del merge) si riusano: la catena aggiunge il tag `x.y.z` senza ricostruirle
   (`docker buildx imagetools create`). Se non ci sono (la verifica non le aveva, o è un
   avvio a mano) le costruisce dal commit del tag.
2. **Deploy**. `deploy.sh produzione x.y.z`, con `IMMAGINI` (righe `<servizio> <riferimento nel
   registry>`), sull'environment `produzione` e sul runner di deploy (`docs/runner.md`).
   Senza `.catena/deploy.sh` non si mette online niente.

Registry: `ghcr.io/<owner>/<repo>/<servizio>`, minuscolo, tag `sha-<commit completo>` e, in
produzione, `<versione>`. Accanto a ogni gruppo di immagini la catena pubblica
`catena-indice:<tag>`, un'immagine vuota con l'elenco dei servizi: serve a ritrovarli.

## Staging

A ogni push in develop, se lo staging è acceso (`staging: si` in `config.yml` o variabile del
repository `CATENA_STAGING`, che vale al suo posto) e il progetto ha `deploy.sh`:

- develop ha commit che master non ha (merge esclusi) e il push non tocca solo documentazione
  e `.github/`: `build.sh`, pubblicazione (`sha-<commit>`), `deploy.sh staging sha-<commit>`;
- develop non ha niente in più di master: `deploy.sh spegni staging`.

Più push ravvicinati: parte solo l'ultimo. `staging-accendi` e `staging-spegni` a mano
(workflow `Rilascio`, solo da develop) lo accendono o lo spengono a prescindere
dall'interruttore.

## Hotfix

Come la release, con una PR da `hotfix/*` verso master: verifica sulla PR, approvazione (che
lancia la verifica con le immagini), unione dell'App, tag, produzione, riporto in develop con la
sua verifica. In un hotfix le migrazioni distruttive bloccano la verifica.

Gli hotfix non passano ancora dalla catena: un'issue con l'etichetta `hotfix` e `vai` non
parte, e la catena lo scrive sull'issue. Un hotfix si fa in sessione (`docs/corsie.md`): ramo
`hotfix/x.y.z` da master, dove `x.y.z` è la versione che uscirà, PR verso master con
l'etichetta `hotfix`. Senza un numero di versione valido nel nome del ramo il tag non si crea.

## Sicurezza dei job

| Job | Esegue codice del progetto | Token e segreti |
|---|---|---|
| `build.sh` | sì | nessun token che scrive, nessun segreto |
| pubblicazione, tag delle immagini | no | `packages: write` |
| `deploy.sh` | sì, ma solo da develop o da un tag su master | l'environment `staging` o `produzione`, con le sue chiavi; non costruisce |
| release, tag, unione | no | l'App |

## Passaggio di un progetto

Per il rilascio, tra la v3 e la v4 cambia solo dove stanno i file: workflow e script sono nel
progetto, e l'unione in master la fa `catena.yml` (`prompt/3-da-v3.md`). Nei ruleset resta un
solo check, `verifica / verifica`, e in master solo merge commit.
