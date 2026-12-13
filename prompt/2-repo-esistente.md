# Un repository con un'impostazione precedente

Per un repository che ha già qualcosa di Claude o di un metodo precedente: `CLAUDE.md`,
`.claude/`, `.agenti/`, workflow con `claude-code-action` o `CLAUDE_CODE_OAUTH_TOKEN`, una
vecchia copia della catena (`catena-*.yml`), CI, release, tag e chiusura delle issue di una
versione precedente, script e configurazioni in `.github/`. **Si cancella tutto e si installa
da zero**, come se il repository non avesse mai avuto niente: l'unico modo di sapere che ciò
che gira è la catena di adesso. Sessione aperta nella cartella del repository, **un progetto
per sessione**.

Se il repository usa la catena v3 (`uses: nikodips-tech/catena-agenti/…@v3`), questo non è il
prompt giusto: usa `3-da-v3.md`, che tiene la configurazione del progetto.

Leggi prima `<CARTELLA>/prompt/regole-sessione.md`, poi
`<CARTELLA>/modello-repo/.catena/LEGGIMI.md`, `<CARTELLA>/docs/configurazione.md`,
`<CARTELLA>/docs/permessi.md`, `<CARTELLA>/docs/verifica.md`, `<CARTELLA>/docs/rilascio.md`.

## 1. Ricognizione (solo lettura)

Un quadro breve, che finirà nel resoconto:
- Tutto ciò che c'è di Claude: `CLAUDE.md`, `.claude/`, `.agenti/`, `.worktrees/`, altro.
- Ogni workflow in `.github/workflows`: evento, cosa fa, in quale gruppo cade (vedi passo 2).
- Ogni file in `.github/` (script, configurazioni, CODEOWNERS) e **chi lo usa** (`grep`).
- Stack, comandi, test ed e2e, Dockerfile, migrazioni, documentazione, struttura (come nel
  prompt 1).
- Su GitHub: ramo predefinito, ruleset e controlli obbligatori, etichette, environment,
  variabili e segreti (solo i nomi), PR aperte (release compresa), issue con etichette del
  vecchio metodo (`in-corso`, `domanda`, `bloccato`, priorità…), rami remoti.
- **Fermati e riferisci** se una issue è in lavorazione dal vecchio metodo (un'etichetta di
  lavoro in corso, o una PR aperta da lui): va finita o chiusa prima, a mano.
- Fermati anche se `git status` non è pulito o mancano `develop` e `master`.

## 2. Pulizia totale

Ordine obbligatorio: **prima GitHub, poi i file**, altrimenti le PR restano bloccate da
controlli obbligatori che non arrivano più.

**Si cancella**:
- `CLAUDE.md`, `.claude/`, `.agenti/`, `.worktrees/` (e le sue righe in `.gitignore`).
- Tutti i workflow di Claude e del metodo precedente: quelli con `claude-code-action` o
  `CLAUDE_CODE_OAUTH_TOKEN`, la vecchia copia della catena, CI, release, tag-master, chiusura
  delle issue, code di hotfix, reazioni alle etichette, sorveglianza. Il modello li fornisce
  tutti.
- Gli script e le configurazioni in `.github/` usati **solo** da workflow cancellati.
- Le etichette del metodo precedente (anche priorità e valutazione). Quelle standard di
  GitHub restano; quelle della catena si creano al passo F dell'installazione. Se un'etichetta
  vecchia ha lo stesso nome di una della catena (`in-corso`, `domanda`), toglila prima dalle
  issue che la portano: per la catena vorrebbe dire un lavoro in corso.

**Resta** (finché `deploy.sh` non li sostituisce, passo H dell'installazione): i workflow di
rilascio in produzione, staging e anteprima, con gli script e le configurazioni che usano, i
segreti, le variabili, l'environment `agenti`. Sono del progetto. Una PR di release aperta
resta: il nuovo `Rilascio` la riconosce dal nome del ramo (`release/x.y.z`).

Sequenza:
1. `gh workflow disable` su ogni workflow da cancellare, **tranne** quelli con lo stesso
   percorso di un file che l'installazione ricrea (`catena.yml`, `verifica.yml`,
   `rilascio.yml`, `_verifica.yml`, `_rilascio.yml`): GitHub ricorda lo stato per percorso, il
   file ricreato resterebbe disattivato e la verifica non partirebbe (`gh workflow enable` non
   funziona finché il file non torna sul ramo predefinito). Quelli si cancellano soltanto,
   nella PR di pulizia.
2. Svuota i controlli obbligatori dei ruleset `develop` e `master` (li rimetterai al passo G
   dell'installazione con i nomi nuovi). Tieni il resto dei ruleset.
3. Ramo `pulizia` da develop: cancella i file; nei workflow rimasti togli i riferimenti a
   file, etichette o workflow cancellati che potrebbero farli fallire (un `--remove-label` su
   un'etichetta che non esisterà più). PR, merge con i soli check che esistono ancora (se
   nessuno, merge diretto da admin), ramo cancellato.
4. Cancella le etichette del metodo precedente.
5. `git fetch --prune` e `git config fetch.prune true`.

Nel dubbio su un file, tienilo e scrivilo nel resoconto.

## 3. Installazione

Esegui `<CARTELLA>/prompt/installazione.md`, dal passo A al passo I. Per
`.catena/controlli.sh` parti dai comandi che la vecchia CI usava: devono restare gli stessi.
Se la vecchia CI aveva più job (lint, tipi, test, test con database, build), `controlli.sh` li
riunisce in un solo `tutto`; le immagini vanno in `build.sh`.

## 4. Resoconto

Come in `regole-sessione.md`, più: l'elenco di ciò che hai cancellato e di ciò che hai
tenuto, con il motivo.
