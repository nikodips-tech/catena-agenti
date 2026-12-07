# Il flusso, passo per passo

Chi fa cosa, con quale token, e quanto costa. `A` = token di Actions (sola lettura o scrittura
secondo il job), `App` = token della App della catena, `C` = Claude (costa token del
piano).

```
proprietario ──auto──► AVVIO (A) ──► TEAM LEADER (C opus, poi A)
                                        │ domanda ──► `turn-human` ──commento──► AVVIO
                                        │ corsia diretta ──────────────────────┐
                                        ▼ corsia completa                      │
                   ┌──► DEVELOPER (C sonnet, poi A): test, poi codice ◄── tentativo+1 (wip:)
                   │        │ fatto: feat: #n                               │ rosso ×2
                   │ prossimo sotto-task ◄──┤                                 ▼
                   │                        │ finiti        ESCALATION: TEAM LEADER (C opus)
                   │                        ▼                 riformula ──► sotto-task nuovi
                   │                 REVISORE (C opus, poi A)  bloccato ───► `turn-human`
                   └── sotto-task / rimuovi / ripristina (≤2) ◄──┤
                                                    │ approvata / riserve (PR unita lo stesso)
                                                    ▼
                                             EDITOR (C haiku, poi A) ── docs: #n
                                                    ▼
                                      CHIUSURA (App): PR ──► VERIFICA del progetto
                                                                ▼
                                 UNIONE (A + App) ◄── workflow_run ── verde e develop fermo: squash, chiudi
                                                    rosso: RIPARAZIONE ─► DEVELOPER (1 volta) ─► CHIUSURA; develop avanti: ramo aggiornato, verifica di nuovo
                                                    ▼
                                                  CODA ──► AVVIO della prossima con `auto`
GUARDIANO (ogni ora, A): issue in corso (turn-*) ferme ─► AVVIO (ripartenza)
PR CHIUSA A MANO (A): ordine sull'issue, ramo via, CODA
```

## I passi

### Avvio (`avvio.sh`, nessun Claude)
Eventi: `auto` del proprietario; commento del proprietario su `turn-human`; dispatch (coda,
guardiano, a mano). Rifiuti con commento: non del proprietario, sotto-task, né task né hotfix,
già in corso. PR già aperta per l'issue: non riparte. Coda: un'issue principale in corso
alla volta (l'issue in coda tiene `auto`). Preflight (`preflight.sh`). Poi la ripartenza:

| Stato trovato | Passo |
|---|---|
| nessuna `## Specifica` | team leader |
| corsia diretta, nessun `feat: #issue` sul ramo | developer (sottotask = issue) |
| corsia diretta, `feat: #issue` sul ramo, nessun sotto-task aperto, e nessun test della base toccato o revisione già fatta | chiusura |
| corsia diretta, `feat: #issue` sul ramo, con sotto-task aperti o test della base toccati senza revisione | come la corsia completa (sotto-task aperti → developer; ramo → revisore o chiusura) |
| sotto-task aperti | developer sul primo |
| nessun sotto-task aperto, ramo esistente, revisione approvata o con riserve | chiusura |
| nessun sotto-task aperto, ramo esistente, senza revisione | revisore |
| nessun sotto-task aperto, nessun ramo | team leader (si rifà la specifica) |

### Un agente (`agente.yml`, due job)
1. `agente` (A **sola lettura**): checkout della catena (al suo tag) e del progetto; `ramo.sh`
   sceglie il ramo e registra il commit di partenza; `contesto.sh` prepara i dati in file
   fuori dal repo; credenziali git tolte dal checkout; dipendenze installate (il loro output
   non entra nel contesto di Claude); `agente.sh` lancia la CLI senza nessun token di
   piattaforma nell'ambiente; `raccolta.sh` misura le modifiche rispetto al commit di
   partenza, ripristina i file protetti, gli e2e e i test bloccati dal revisore, scarta quelli fuori ambito,
   formatta (`controlli.sh formatta`, senza far entrare rumore), riallinea le dipendenze con `aggiorna` se manifest o lock sono cambiati, scrive l'artifact `esito`. La suite completa non la lancia: la fa la verifica.
2. `esito` (A scrittura): `esito-<ruolo>.sh` applica la patch, committa, pusha, commenta,
   etichetta e avvia il passo dopo con `passo` (un `workflow_dispatch` di `sviluppo.yml`
   nel progetto). Un'esecuzione annullata non arriva qui.

### Developer
Per ogni sotto-task, in TDD: prima i test, eseguiti perché falliscano, poi il codice, poi
i controlli mirati. I test della base può modificarli e cancellarli se il sotto-task cambia o
toglie il comportamento che verificano; il perché lo scrive in `note-developer.md` (la
raccolta lo sposta fuori dal repo). Lo script ripristina solo gli e2e, i file protetti e i
test che il revisore ha bloccato (riga `Test bloccati:` del sotto-task). Quelli aggiunti sul
ramo sono suoi. Con `Test: no` non scrive test. Strumenti: Read, Glob, Grep, Write, Edit, e
Bash solo su `esegui.sh`, `controlli.sh` e `rimuovi.sh`. Con `esegui.sh "<comando>"` lancia i comandi del progetto (presi dal suo `CLAUDE.md`, per esempio `pytest backend/tests/test_x.py`) nel container, senza accesso ai segreti del runner: a video solo le ultime righe, il log intero su file. Con `rimuovi.sh` cancella i file che il sotto-task
chiede di togliere (mai protetti o e2e); la cancellazione
entra nel commit e il revisore la vede nel diff. Fatto: la raccolta formatta e, se il lavoro c'è, un commit `feat: #n` che assorbe i
tentativi precedenti, con nel corpo note e test della base toccati; in corsia diretta e nelle
riparazioni, se ha toccato test della base parte il revisore invece della chiusura. Fallito (nessun file toccato, o `aggiorna` rosso): il
lavoro resta sul ramo come `wip: #n tentativo k`, il tentativo dopo riceve l'errore e
corregge. Al secondo fallimento, escalation al team leader; subito, se lo script ha ripristinato
test bloccati (il tentativo dopo rifarebbe la stessa modifica). Il revisore riceve i test
della base modificati (M) o cancellati (D) e le note, e li giudica; con `ripristina` lo script
li rimette come nella base e li blocca per i sotto-task che seguono.

**Domanda del developer.** Se la specifica o il sotto-task non reggono, il developer scrive
`domanda-developer.md` e si ferma: la raccolta la sposta fuori dalla patch (stato `domanda`),
`esito-developer.sh` tiene il lavoro fatto in `wip: #n domanda`, pubblica `## Domanda del
developer` (con `Tentativo: n`) sul sotto-task e passa al team leader. Il team leader risponde
(`## Risposta del team leader`, e il developer riparte con lo stesso tentativo), gira la domanda
al proprietario (`turn-human`) o riformula. Al massimo 2 domande per sotto-task; l'avvio, dopo
una domanda senza risposta, riparte dal team leader.

### Chiusura (`chiusura.sh`, App)
PR dal ramo alla base, aperta dall'App: la verifica parte da sola (con il token di Actions no). PR
già aperta: commit vuoto dell'App per rilanciare la verifica. Etichette sulla PR con il token di
Actions. Commento `## Pull request pronta`. Con le riserve del revisore la PR si unisce lo
stesso (task): le riserve sono in fondo al corpo della PR e il proprietario le guarda prima del
passaggio in master. Gli hotfix verso master li unisce l'App solo dopo l'approvazione del proprietario (`docs/rilascio.md`).

### Unione (`unione.sh`, App per il merge)
Solo PR con `unione-automatica` e verifica dell'ultimo commit (`docs/verifica.md`). Verde:
se develop è ancora sul commit su cui la verifica ha girato, squash con titolo
`<prefisso>: <titolo> (#issue)`, ramo cancellato, issue chiusa (con `chiudi_issue:
produzione` resta aperta con `in-develop` fino al rilascio), commento. Se develop è andato
avanti, il ramo si aggiorna (push dell'App), la verifica riparte e non si unisce. Rosso:
`## Riparazione 1` e developer sull'issue con job falliti e log; la seconda volta
`turn-human`. Se la riparazione tocca test della base, prima della chiusura parte il revisore.
Poi la coda. Verso master (release e hotfix) non serve l'etichetta: la PR si unisce, con un
merge commit, solo se la verifica è verde e il proprietario ha approvato l'ultimo commit.

### Milestone (`milestone.sh`, `conflitti`)
Un task in una milestone ha come base `milestone/<n>` invece di develop. L'avvio crea o aggiorna
il ramo; l'unione unisce il task nel ramo e mette `auto` al task dopo; con l'ultimo task, la PR
del ramo verso develop, unita con merge commit. Se develop non entra senza conflitti, l'agente
`conflitti` (`docs/milestone.md`).

### Guardiano (`guardiano.sh`)
Se nessuna esecuzione della catena è attiva: la prima issue in corso (un `turn-*` diverso da `turn-human`) senza novità da più di
`guardiano_minuti` riparte (commento "Ripresa automatica"); se nessuna è in corso, la coda.
Un'issue in pausa per il limite di Claude (ultimo commento `## Limite di Claude`) riparte
solo dopo l'ora scritta nel commento (`<!-- riprendi: epoch -->`), senza aspettare la soglia.

### Limite di utilizzo di Claude
Se Claude si ferma per il limite dell'abbonamento (`limite_claude` in `comune.sh`, dal risultato
o dallo stderr della CLI), la raccolta segna lo stato `limite` e l'esito non conta un tentativo né
un risultato non valido: commento `## Limite di Claude` con l'ora del reset (letta dal messaggio,
altrimenti fra un'ora), il turno resta (la coda non avvia altro), il guardiano riprende dopo.
Il developer salva il lavoro fatto come `wip:`. Retrospettiva e `applica` non hanno turno: il
commento dice come rilanciarle.

### Retrospettiva (`retrospettiva`, `applica`)
Dopo l'unione, se il giro ha avuto problemi (`giro_con_problemi` in `comune.sh`) e la chiave
`retrospettiva` non è `no`, parte il ruolo retrospettiva (opus, sulla base): legge la storia
dell'issue e dei sotto-task e `esito-retrospettiva.sh` pubblica `## Retrospettiva` con i consigli
per il progetto e per la catena; con consigli per il progetto mette `retrospective`. Il
proprietario mette `retrospective-approved` (l'`avvio` lo accetta solo da lui, anche su issue
chiusa): parte `applica` (sonnet) su `retrospettiva/issue-<n>`, `esito-applica.sh` committa solo
i file ammessi (`RE_APPLICA`) e la chiusura apre la PR `chore: retrospettiva di #n`, senza
`unione-automatica`. Gli errori della retrospettiva non fermano niente: un solo commento.

## Quanto costa un giro

Ordine di grandezza per un'issue media in corsia completa con tre sotto-task: un team leader
(opus), tre o quattro developer (sonnet), un revisore (opus), un editor (haiku). In corsia
diretta: un team leader breve e un developer. Il consumo di ogni passo (turni, USD, minuti) è
nel commento che il passo lascia sull'issue o sul sotto-task.

Cosa tiene bassi i token: le dipendenze installate prima di Claude; `esegui.sh` e `controlli.sh` che stampano
solo OK/FALLITO e poche righe, con il log intero su file; i tentativi che ripartono dal lavoro già fatto (`wip:`); il
diff al revisore troncato; la corsia diretta.
