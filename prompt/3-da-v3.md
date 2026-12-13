# Un progetto che passa dalla v3 alla v4

Per un repository che usa la catena v3: `.github/workflows/sviluppo.yml`, `verifica.yml` e
`rilascio.yml` con `uses: nikodips-tech/catena-agenti/…@v3`, la cartella `.catena/` con la
configurazione del progetto. Sessione aperta nella cartella del repository, **un progetto per
sessione**.

Leggi prima `<CARTELLA>/prompt/regole-sessione.md`, poi
`<CARTELLA>/modello-repo/.catena/LEGGIMI.md`, `<CARTELLA>/docs/configurazione.md`,
`<CARTELLA>/docs/permessi.md`.

## Cosa cambia

Il perché e il confronto completo sono in `<CARTELLA>/docs/da-v3.md`. In breve:

| v3 | v4 |
|---|---|
| i workflow richiamano il repository condiviso (`uses: …@v3`) | tutto è copiato nel progetto: `catena.yml`, `verifica.yml` + `_verifica.yml`, `rilascio.yml` + `_rilascio.yml`, `.catena/motore/`, `.catena/rilascio/` |
| sei ruoli coordinati da script, sotto-task | un agente solo per issue, poi una revisione che corregge da sé |
| etichetta `auto`, etichette `turn-*` | `vai`; stati `in-corso`, `domanda`, `fermo`; `analisi` per far riscrivere un'issue |
| rami `issue-<n>` | rami `catena/<n>` |
| agenti locali `catena-team-leader`, `catena-developer`, `catena-revisore`, `catena-editor` | `catena-analisi`, `catena-sviluppo`, `catena-revisione`: gli stessi sul runner e in sessione |
| aggiornamento spostando il tag `v3` | si ricopiano i file dal modello (`4-aggiorna-dal-modello.md`) |

Restano uguali: App, environment `agenti`, `staging` e `produzione`, segreti e variabili,
ruleset e il check `verifica / verifica`, `controlli.sh`, `build.sh`, `deploy.sh`, il rilascio
(`docs/rilascio.md`).

## 1. Ricognizione (solo lettura)

- `git status` pulito, `develop` aggiornato e ramo predefinito.
- I tre workflow hanno davvero `@v3`. Se il progetto è su una versione più vecchia, o i file
  sono stati modificati rispetto al modello v3, fermati e riferisci.
- **Fermati e riferisci** se la v3 sta lavorando: un'issue con un'etichetta `turn-*` diversa
  da `turn-human`, una PR `issue-*`, `hotfix/issue-*` o `retrospettiva/issue-*` aperta,
  un'esecuzione di `Sviluppo` in corso o in coda. Va finita o chiusa prima, a mano.
- Le issue aperte con `auto`, `turn-human`, `sotto-task`, `retrospective`: elencale, servono
  al passo 4.
- Cosa c'è in `.catena/`, in `.claude/` e in `CLAUDE.md`; se `CODEOWNERS` esiste.
- Su GitHub (solo i nomi): segreti, variabili, environment, ruleset. Devono già esserci
  `CLAUDE_CODE_OAUTH_TOKEN`, l'environment `agenti` con `AGENTI_CLIENT_ID` e `AGENTI_APP_KEY`.
  Controlla i permessi dell'App contro `docs/permessi.md`: se ne manca uno, è un passo per il
  proprietario.

## 2. Prima PR: il motore, gli agenti, la configurazione

Ramo `catena-v4-file` da `develop`. Niente in `.github/workflows/`: su questa PR gira ancora
la verifica della v3, e la verifica nuova troverà i suoi script in develop solo dopo questo
merge.

Dal modello, identici:
- `.catena/motore/`, `.catena/prove/`, `.catena/rilascio/`, `.catena/LEGGIMI.md`;
- `.claude/agents/catena-analisi.md`, `catena-sviluppo.md`, `catena-revisione.md`;
- `.claude/skills/catena/SKILL.md` (sostituisce quella della v3);
- `.github/ISSUE_TEMPLATE/task.yml` (sostituisce) e `analisi.yml` (nuovo).

Si cancellano: `.claude/agents/catena-team-leader.md`, `catena-developer.md`,
`catena-revisore.md`, `catena-editor.md`.

Del progetto, da ritoccare senza riscriverli:

| File | Cosa fare |
|---|---|
| `.catena/config.yml` | togli le chiavi che non esistono più: `framework_test`, `guardiano_minuti`, `retrospettiva`, `file_protetti`, `modello_team_leader`, `modello_developer`, `modello_revisore`, `modello_editor`, `turni_<ruolo>`. Aggiungi in fondo il blocco «gli agenti» di `modello-repo/.catena/config.yml`, con i valori del modello. Tutto il resto resta com'è. Se `file_protetti` aveva un valore, scrivilo nel resoconto: la v4 non ha file protetti |
| `.catena/controlli.sh`, `build.sh`, `deploy.sh` | **non si toccano**: il contratto è lo stesso |
| `CLAUDE.md` | la sezione «Due corsie» e il paragrafo sugli agenti come in `modello-repo/CLAUDE.md` (`auto` diventa `vai`, c'è `analisi`, gli agenti nuovi). Togli i riferimenti a team leader, developer, revisore, editor, retrospettiva, file protetti. Il resto resta |
| `.claude/agents/product-owner.md` | riparti da quello del modello e riporta la sezione «Fonti» del progetto |
| `.github/CODEOWNERS` | se manca, da `modello-repo/.github/CODEOWNERS` con l'utente del proprietario; se c'è, controlla le quattro righe |
| `.claude/rules/`, `docs/` | cerca i resti della v3 (`auto`, `turn-`, team leader, sotto-task, `sviluppo.yml`) e correggili; nel dubbio elencali nel resoconto |

Lancia le prove del motore (`bash .catena/prove/gira.sh`): verdi prima di aprire la PR. Poi
PR, verifica verde, merge.

## 3. Seconda PR: i workflow

Ramo `catena-v4-workflow` da `develop` aggiornato.

- Cancella `.github/workflows/sviluppo.yml`.
- Sostituisci `verifica.yml` e `rilascio.yml` con quelli del modello: non hanno più
  `uses: …@v3`, chiamano `./.github/workflows/_verifica.yml` e `_rilascio.yml`.
- Aggiungi `_verifica.yml`, `_rilascio.yml` e `catena.yml`, identici al modello.
- Nessun `gh workflow disable`: `sviluppo.yml` sparisce con il merge, e un workflow
  disattivato resterebbe tale anche dopo.

Alla fine `grep -rn "@v3\|catena-agenti/" .github/` non deve trovare richiami al repository
condiviso (i commenti «Viene da …» nei file del modello restano).

Sulla PR il check si chiama ancora `verifica / verifica`: i ruleset non cambiano. La PR tocca
solo `.github/`, quindi il job conta come verde senza lanciare i controlli. Merge. Il push in
develop fa partire il nuovo `Rilascio`: è normale.

Se nella v3 il repository aveva modifiche proprie ai tre file, non riportarle: scrivile nel
resoconto.

## 4. Etichette

1. Crea quelle nuove (`docs/permessi.md`, «Etichette»): `vai`, `analisi`, `in-corso`,
   `domanda`, `fermo`, `catena`, `bug`; `task`, `hotfix`, `unione-automatica`, `in-develop` ci
   sono già.
2. Dalle issue aperte togli `auto` e `turn-human`. **Non mettere `vai`**: elenca nel resoconto
   le issue che avevano `auto`, il via lo ridà il proprietario. A quelle che avevano
   `turn-human` lascia un commento breve: la catena è passata alla v4, per ripartire serve
   `vai`.
3. Cancella `auto`, `turn-team-leader`, `turn-developer`, `turn-reviewer`, `turn-editor`,
   `turn-ci`, `turn-human`, `retrospective`, `retrospective-approved`.
4. `sotto-task` resta se ci sono issue aperte che la portano: la v4 le riconosce, non le
   lavora da sole e le chiude insieme all'issue madre. Se nessuna issue aperta la porta,
   cancellala.
5. `in-develop` resta sulle issue che la portano: le chiude il prossimo rilascio.

## 5. Su GitHub

- Environment, segreti, variabili e ruleset restano come sono.
- `CATENA_TOKEN`, se c'è, non serve più: serviva a leggere il repository condiviso. Dillo nel
  resoconto, lo toglie il proprietario.
- I rami remoti `issue-*` rimasti da lavori chiusi: elencali nel resoconto, non cancellarli
  se hanno commit non uniti.

## 6. Verifica finale

1. Le due PR unite in develop, rami cancellati.
2. `gh workflow list`: `Catena`, `Verifica`, `Rilascio` attivi; `Sviluppo` non c'è più.
3. `grep` nel repository: nessun `@v3`, `sviluppo.yml`, `auto` come etichetta, `turn-`,
   agenti vecchi.
4. Le prove del motore sono verdi.
5. I ruleset di `develop` e `master` chiedono solo `verifica / verifica`.
6. Non hai messo `vai` e non hai lanciato il workflow `Catena`.

La prova vera la fa l'utente: una issue piccola con `vai` (`installazione.md`, in fondo, dice
cosa guardare).

## 7. Resoconto

Come in `regole-sessione.md`, più: le chiavi tolte e aggiunte in `config.yml`, le issue che
avevano `auto` o `turn-human`, le etichette cancellate, ciò che resta da fare al proprietario
(`vai` sulle issue, `CATENA_TOKEN`, eventuali permessi dell'App).
