# Aggiornare un progetto v4 dal modello

Per un repository che ha già la catena v4 (`.github/workflows/catena.yml`, `.catena/motore/`)
quando il modello è cambiato. Si ricopiano i file che vengono dal modello; i file del progetto
non si toccano. Sessione aperta nella cartella del repository, **un progetto per sessione**.

Leggi prima `<CARTELLA>/prompt/regole-sessione.md`. `<CARTELLA>` deve essere aggiornata
all'ultima versione del modello: se è un clone, controlla con `git -C <CARTELLA> status` e
`git -C <CARTELLA> log -1` e scrivi nel resoconto da quale commit hai copiato.

## Cosa si ricopia e cosa no

| Si ricopia dal modello, identico | Non si tocca (è del progetto) |
|---|---|
| `.catena/motore/` | `.catena/config.yml` |
| `.catena/prove/` | `.catena/controlli.sh` |
| `.catena/rilascio/` | `.catena/build.sh`, `.catena/deploy.sh` |
| `.catena/LEGGIMI.md` | `CLAUDE.md` |
| `.github/workflows/catena.yml`, `verifica.yml`, `_verifica.yml`, `rilascio.yml`, `_rilascio.yml` | `.github/CODEOWNERS` |
| `.claude/agents/catena-analisi.md`, `catena-sviluppo.md`, `catena-revisione.md` | `.claude/agents/product-owner.md`, `.claude/rules/`, `docs/` |
| `.claude/skills/catena/` | gli altri workflow del progetto |

I modelli di issue e di pull request (`.github/ISSUE_TEMPLATE/`,
`.github/pull_request_template.md`) non si ricopiano da soli: se sono diversi dal modello,
mostra la differenza nel resoconto e lascia decidere al proprietario.

## 1. Ricognizione (solo lettura)

- `git status` pulito, `develop` aggiornato.
- **Fermati e riferisci** se la catena sta lavorando: un'issue con `in-corso`, o
  un'esecuzione del workflow `Catena` in corso o in coda. Il motore si legge dal ramo
  predefinito a ogni job: cambiarlo a metà di un lavoro non va bene.
- Per ogni file o cartella della colonna di sinistra, confronta il progetto con il modello
  (`git diff --no-index --stat <CARTELLA>/modello-repo/<percorso> <percorso>`). Se non c'è
  nessuna differenza, non c'è niente da fare: dillo e chiudi.
- **Le correzioni fatte nel progetto.** La catena si corregge anche nel progetto: una
  differenza può essere una modifica voluta che nel modello non c'è ancora. Guarda con
  `git log --oneline -- .catena/motore .catena/prove .catena/rilascio .claude/agents
  .github/workflows` i commit del progetto su quei file dopo l'installazione o l'ultimo
  aggiornamento. Se ce ne sono, **fermati**: elenca le modifiche e chiedi al proprietario se
  sono già nel modello, se vanno riportate lì prima, o se si possono perdere.

## 2. La copia

Ramo `catena-aggiorna` da `develop`.

1. Per le cartelle (`.catena/motore/`, `.catena/prove/`, `.catena/rilascio/`,
   `.claude/skills/catena/`): cancella quella del progetto e copia quella del modello, così
   spariscono anche i file che il modello ha tolto.
2. Per i file singoli: copia sopra.
3. Agenti: se il modello ha un `catena-*.md` in più o in meno, segui il modello.
4. Workflow: se il modello ha tolto o rinominato un file tra i suoi cinque, fai lo stesso.
   Gli altri workflow del progetto restano.
5. Controlla le righe con `git ls-files --eol` (script e workflow in LF) e guarda
   `git status`: devono essere cambiati solo file della colonna di sinistra.

## 3. La configurazione, senza toccarla

Confronta le chiavi di `.catena/config.yml` del progetto con quelle di
`<CARTELLA>/modello-repo/.catena/config.yml`:

- chiavi nuove nel modello che il progetto non ha: il motore usa il valore predefinito, quindi
  non serve aggiungerle. Elencale nel resoconto con il loro significato
  (`docs/configurazione.md`);
- chiavi del progetto che il modello non ha più: elencale. Non toglierle.

Lo stesso per `CLAUDE.md` e `CODEOWNERS`: se il modello è cambiato in un punto che riguarda
tutti i progetti (le regole, le due corsie), proponi la modifica nel resoconto.

Se il modello chiede qualcosa di nuovo su GitHub (un'etichetta, una variabile, un permesso
dell'App: cerca `vars.` e `secrets.` nei workflow e confronta con `docs/permessi.md`), le
etichette creale; per il resto fermati e chiedi.

## 4. Le prove

```bash
bash .catena/prove/gira.sh
```

Devono essere verdi (`ko=0`). Se sono rosse non correggere niente nel progetto: fermati e
riporta le righe `KO`. È un errore del modello, o una differenza del progetto che le prove non
prevedono.

## 5. La pull request

PR verso `develop`, titolo `chore: catena aggiornata dal modello`, nel corpo il commit del
modello da cui hai copiato e l'elenco dei file cambiati. Verifica verde, merge (squash), ramo
cancellato.

La verifica della PR usa i workflow della PR ma gli script di `.catena/rilascio/` del ramo
predefinito, cioè quelli di prima. Se fallisce perché `_verifica.yml` nuovo chiama uno script
che in develop non c'è ancora, dividi in due PR: prima `.catena/` e `.claude/`, poi
`.github/workflows/`.

## 6. Verifica finale e resoconto

1. `git diff --no-index` tra modello e progetto, sui percorsi della colonna di sinistra: nessuna
   differenza.
2. `gh workflow list`: `Catena`, `Verifica`, `Rilascio` attivi.
3. Non hai messo `vai` e non hai lanciato il workflow `Catena`.

Resoconto come in `regole-sessione.md`, più: il commit del modello, i file cambiati, le chiavi
di configurazione nuove o sparite, le differenze nei modelli di issue e di PR, l'esito delle
prove.
