# I prompt da incollare in Claude Code

Quattro prompt, uno per situazione. Ognuno in una **nuova sessione** di Claude Code aperta
**nella cartella del progetto**. Sostituisci `<CARTELLA>` con il percorso di una copia locale
aggiornata di questo repository (clone o cartella estratta): da lì si leggono i documenti e si
copiano i file di `modello-repo/`. Dopo l'installazione il progetto non dipende più da questo
repository.

Con il plugin installato (README del repository, «Il plugin per Claude Code») basta
`/catena:installa`: sceglie il prompt da solo e la cartella è quella del plugin.

Tutti leggono prima `regole-sessione.md`. I prompt 1 e 2 eseguono poi `installazione.md`, che è
uguale per entrambi. Alla fine di ogni prompt c'è il resoconto.

| Il progetto | Prompt |
|---|---|
| non ha niente di Claude | 1 |
| ha `CLAUDE.md`, workflow di Claude o un metodo precedente (non la v3) | 2 |
| usa la catena v3 (`uses: …@v3`, `sviluppo.yml`) | 3 |
| ha già la catena v4 e il modello è cambiato | 4 |

## 1. Un repository nuovo

Un repository senza niente di Claude e senza workflow, o con workflow che non c'entrano con
Claude e che restano.

```
Leggi <CARTELLA>/prompt/1-repo-nuovo.md ed eseguilo in questo repository. La cartella della catena è <CARTELLA>.
```

## 2. Un repository con un'impostazione precedente

Un repository che ha già `CLAUDE.md`, `.claude/`, workflow di Claude o di un metodo precedente
(CI, release, tag, chiusura delle issue, una vecchia copia della catena). Si cancella tutto il
vecchio e si installa da zero.

```
Leggi <CARTELLA>/prompt/2-repo-esistente.md ed eseguilo in questo repository. La cartella della catena è <CARTELLA>.
```

## 3. Un progetto che passa dalla v3 alla v4

Un repository che usa la catena con `@v3`: tre workflow che richiamano il repository condiviso
e sei ruoli. Si copia il modello nel progetto, si tolgono `sviluppo.yml` e i `uses: …@v3`, si
tengono `config.yml`, `controlli.sh`, `build.sh` e `deploy.sh` del progetto, cambiano le
etichette (`auto` diventa `vai`) e gli agenti. App, environment, segreti e ruleset restano.

```
Leggi <CARTELLA>/prompt/3-da-v3.md ed eseguilo in questo repository. La cartella della catena è <CARTELLA>.
```

## 4. Aggiornare un progetto v4 dal modello

Quando il modello cambia: si ricopiano motore, prove, workflow e agenti, senza toccare i file
del progetto, e si rilanciano le prove.

```
Leggi <CARTELLA>/prompt/4-aggiorna-dal-modello.md ed eseguilo in questo repository. La cartella della catena è <CARTELLA>.
```

## Dopo

La prova vera la fai tu: una issue piccola e reale con `task`, poi `vai`. Prima su un progetto,
poi sugli altri. Come si usa la catena da lì in poi è in `.catena/LEGGIMI.md` del progetto.

Se qualcosa non va, la correzione si fa nel progetto, come per il resto del codice: il motore
ha le sue prove (`bash .catena/prove/gira.sh`). Una correzione che vale per tutti si riporta
qui, in `modello-repo/`, e gli altri progetti la prendono con il prompt 4.
