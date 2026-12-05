# Passare un progetto da v2 a v3

Per un progetto che usa già la catena con `@v2` e va portato alla `@v3`. Sessione aperta nella
cartella del repository, **un progetto per sessione**. Per un progetto ancora sulla v1 si passa
prima da `3-passa-a-v2.md`.

Leggi prima `<CARTELLA>/prompt/regole-sessione.md`, poi `<CARTELLA>/docs/configurazione.md`,
`<CARTELLA>/docs/verifica.md`, `<CARTELLA>/docs/rilascio.md`, `<CARTELLA>/docs/permessi.md`.

Cosa cambia in breve: i comandi dei controlli passano da `.catena.yml` a script del progetto
(`.catena/controlli.sh`, nel container); i quattro workflow di CI e rilascio (`ci.yml`,
`release.yml`, `tag-master.yml`, `in-develop.yml`) e `catena.yml` diventano tre file
identici in tutti i progetti; la CI è un job solo (`verifica / verifica`); il rilascio in
master parte dall'approvazione del proprietario; staging e produzione li fa la catena con
`build.sh` e `deploy.sh`.

## 1. Prima di cominciare (solo lettura)

- **Aspetta che nessuna issue sia in corso**: nessuna con `turn-*` diverso da `turn-human`,
  nessuna PR `issue-*` aperta. Se ce n'è una, fermati e riferisci: va finita prima, a mano.
- `git status` pulito, rami `develop` e `master` presenti. Una PR di release aperta va bene.
- Leggi `.catena.yml` e i workflow `ci.yml`, `release.yml`, `tag-master.yml` e quelli di
  staging e produzione del progetto: servono a ricavare gli script del passo 2.
- Elenca cosa fanno oggi il progetto per staging e per la produzione (workflow propri, script
  di deploy, variabili, segreti, environment): è la base di `build.sh` e `deploy.sh`.

## 2. Modifiche (una PR verso develop, titolo `chore:`)

**La cartella `.catena/`**
- `git mv .catena.yml .catena/config.yml`. Togli le chiavi dei comandi e delle immagini
  (`installa`, `installato_se`, `aggiorna`, `lint`, `tipi`, `test`, `test_db`, `db_avvia`,
  `db_ferma`, `formatta`, `formatta_file`, `formatta_codice`, `formatta_codice_file`,
  `cartella`, `dockerfile`, `immagini`, `staging_variabile`, `staging_valore`,
  `staging_workflow`, `staging_avvio`, `ci_nome`, `workflow_catena`). Controlla che `container`
  ci sia (ora obbligatorio). Aggiungi `servizi` (il file compose che prima avviavano
  `db_avvia`/`db_ferma`), e `staging`/`staging_url` se serve. I percorsi di `cache` sono ora
  dalla radice del repository, non dalla `cartella`.
- `.catena/controlli.sh`: dal modello, con i verbi `installa`, `aggiorna`, `formatta`, `lint`,
  `tipi`, `test` e nessun argomento = tutti. I comandi sono **gli stessi** di prima (quelli di
  `.catena.yml`, o quelli che la CI del progetto già lanciava), eseguiti dalla cartella dove
  stavano (`cartella`). `formatta` formatta tutto il repository, non solo i file passati. Il
  test con database (`test_db`) entra nel verbo `test` se la CI lo eseguiva.
- `.catena/build.sh` e `.catena/deploy.sh` **solo se** il progetto ha immagini e una messa
  online: `build.sh` costruisce le immagini in locale e scrive una riga `<servizio> <immagine>`
  per ognuna; `deploy.sh <staging|produzione> <versione>` e `deploy.sh spegni staging` fanno ciò
  che i vecchi workflow di staging e produzione facevano, leggendo le immagini da `IMMAGINI`
  (`docs/configurazione.md`). Copia la logica dei workflow esistenti, non reinventarla.

**I workflow**
- `.github/workflows/sviluppo.yml`, `verifica.yml`, `rilascio.yml`: copiati da
  `<CARTELLA>/modello-repo/.github/workflows/`, senza modifiche.
- Cancella `catena.yml`, `ci.yml`, `release.yml`, `tag-master.yml`, `in-develop.yml`. I job
  propri di `ci.yml` (e2e, mobile) passano in un workflow separato, lanciato a mano o da
  eventi che non siano quelli della catena. Se il progetto ha già un `rilascio.yml` suo, spostalo
  in un altro nome prima di copiare quello del modello.
- I workflow propri di staging e produzione si cancellano **solo** quando `deploy.sh` li
  sostituisce e il proprietario ha dato il via (passo 3): fino ad allora restano, ma non devono
  far partire due messe online per lo stesso evento (disattiva l'uno o l'altro).
- `.github/scripts/` e `.github/progetto.yml`: tieni quelli che i workflow rimasti usano; il
  resto si toglie.
- `.claude/skills/catena/SKILL.md` e `.claude/agents/catena-*.md`: dal modello.
- `CLAUDE.md`: la sezione Comandi coincide con `.catena/controlli.sh`; i comandi si lanciano
  con `esegui.sh` (dal modello). `CODEOWNERS`: `/.catena/` al posto di `/.catena.yml`.

## 3. Environment e regole dei rami: **solo con il via del proprietario**

Non toccarli da solo. Chiedi il via con l'elenco preciso, poi cambiali **dopo** la PR del
passo 2 (che resta bloccata dai vecchi check) e unisci subito:

1. Regole di `develop` e `master`: un solo check obbligatorio, `verifica / verifica`
   (`docs/esempi/ruleset-*.json`); in `master` solo merge commit.
2. Environment `staging` (ramo `develop`) e `produzione` (`master` e i tag `x.y.z`) con le
   chiavi di `deploy.sh` (spostate dai segreti del repository o dai vecchi environment;
   `docs/permessi.md`). Le chiavi le mette lui.
3. La variabile `CATENA_STAGING=si` o `staging: si`, e se serve `CATENA_RUNNER_DEPLOY`
   (`docs/runner.md`).

Poi: le altre PR aperte vanno rilanciate (un push), altrimenti aspettano per sempre i vecchi
nomi.

## 4. Dopo il merge

Gli eventi delle issue (`auto`, i commenti) usano `sviluppo.yml` del **ramo predefinito** del
repository; i passi (`workflow_dispatch`) quello di `develop`. Se il ramo predefinito non è
`develop`, il nuovo file deve arrivare anche lì prima della prossima `auto`: una PR da
`develop` al ramo predefinito, che unisce il proprietario (da ora con l'approvazione).
Fino ad allora nessuna `auto`.

## 5. Prova

Una issue piccola e reale, con `task`: **la mette il proprietario**, non tu. Cosa guardare:
una sola verifica sulla PR (`verifica / verifica`), nessuna CI sul push in develop, l'unione
dopo la verifica, la PR di release che si aggiorna senza check, e al primo rilascio
l'approvazione al posto del merge: verifica con le immagini, unione dell'App, tag, produzione.
Se qualcosa non va, la correzione si fa nella catena, non nel progetto.

Il resoconto dice cosa è cambiato, quali comandi sono finiti in `controlli.sh`, cosa è
rimasto dei workflow di staging e produzione e cosa aspetta il via del proprietario. Mai
l'etichetta `auto` da qui.
