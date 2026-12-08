# I prompt da incollare in Claude Code

Cinque prompt per i progetti, uno per il repository della catena. Ognuno in una **nuova
sessione** di Claude Code. Sostituisci `<CARTELLA>` con il percorso di una copia locale della
catena (clone o cartella estratta), che serve solo per leggere i documenti: i progetti usano
la catena da GitHub.

Tutti leggono prima `regole-sessione.md`; i prompt 1 e 2 eseguono poi
`installazione.md`, che è uguale per entrambi (installano la v3). Alla fine di ogni prompt il resoconto.

## 1. Un repository nuovo

Un repository senza niente di Claude e senza workflow, o con workflow che non c'entrano con
Claude e che restano. Sessione aperta **nella cartella del repository**:

```
Leggi <CARTELLA>/prompt/1-repo-nuovo.md ed eseguilo in questo repository. La cartella della catena è <CARTELLA>.
```

## 2. Un repository con un'impostazione precedente

Un repository che ha già `CLAUDE.md`, `.claude/`, workflow di Claude o di una versione
precedente del metodo (CI, release, tag, chiusura delle issue, catena copiata). Si cancella
tutto il vecchio e si installa da zero. Sessione aperta **nella cartella del repository**:

```
Leggi <CARTELLA>/prompt/2-repo-esistente.md ed eseguilo in questo repository. La cartella della catena è <CARTELLA>.
```

## 3. Un progetto che passa da v1 a v2

Un repository che usa già la catena con `@v1`. Sessione aperta **nella cartella del repository**:

```
Leggi <CARTELLA>/prompt/3-passa-a-v2.md ed eseguilo in questo repository. La cartella della catena è <CARTELLA>.
```

## 4. Un progetto che passa da v2 a v3

Un repository che usa già la catena con `@v2`: la cartella `.catena/` con gli script dei
controlli (e, se serve, di build e deploy), i tre workflow nuovi, un solo check
(`verifica / verifica`). Regole dei rami ed environment cambiano solo con il via del
proprietario. Sessione aperta **nella cartella del repository**:

```
Leggi <CARTELLA>/prompt/4-passa-a-v3.md ed eseguilo in questo repository. La cartella della catena è <CARTELLA>.
```

## 5. Allineare un progetto v3 al modello

Quando la catena cambia i workflow del modello (identici in tutti i progetti). Sessione aperta
**nella cartella del repository**:

```
Leggi <CARTELLA>/prompt/5-allinea-al-modello.md ed eseguilo in questo repository. La cartella della catena è <CARTELLA>.
```

## 0. Pubblicare la catena (una volta sola)

Serve solo se il repository della catena non esiste ancora su GitHub:

```
Leggi <CARTELLA>/prompt/0-pubblica-catena.md ed eseguilo. La cartella della catena è <CARTELLA>.
```

## Dopo

La prova vera la fai tu: una issue piccola e reale con `task`, poi `auto`. Prima su un
progetto, poi sugli altri. Se qualcosa non va, la correzione si fa nel repository della catena
e si ripubblica il tag (`README.md` della catena, sezione Versioni): nessun progetto va
ritoccato.
