# Milestone: più task, un solo ingresso in develop

Per un lavoro nuovo in più task conviene un'**epic** (`modello-repo/.catena/LEGGIMI.md`, «Le
epic»): basta l'elenco dei task, il dettaglio di ognuno si scrive quando tocca a lui. Le
milestone restano per chi ha già tutte le issue scritte.

Una funzionalità grande, o l'avvio di un progetto, si divide in più task. I task di una
milestone di GitHub non entrano in develop uno per uno: si uniscono nel ramo
`milestone/<numero>` ed entrano in develop insieme, a milestone finita. Staging e pull request
di release partono dal push in develop, quindi lo staging arriva una volta sola, con il lavoro
completo. Un'issue senza milestone fa tutto come sempre.

Come si usa una milestone è in `.catena/LEGGIMI.md`. Qui i dettagli.

## Come si usa

1. Si crea la milestone. La descrizione dice l'obiettivo comune: l'agente la riceve insieme
   all'elenco dei task (`milestone.md` nel suo contesto).
2. Si scrivono i task nella milestone, anche alla buona con `analisi`.
3. Si mette `vai` al primo task. Quando un task è unito nel ramo della milestone, la catena
   mette `vai` al primo task aperto che non aspetta il proprietario, in ordine di numero.

## Cosa fa la catena

| Momento | Cosa succede | Chi |
|---|---|---|
| Avvio del primo task | il ramo `milestone/<n>` si crea da develop, se non c'è | `lavoro.sh`, token di Actions |
| Task | come sempre, con base `milestone/<n>`: ramo `catena/<numero>`, pull request verso il ramo della milestone, verifica, squash | `lavoro.sh`, `unione.sh`, App |
| Task unito | issue chiusa, anche con `chiudi_issue: produzione` | `chiusa.sh` |
| Task dopo | `vai` al primo task aperto senza `domanda` né `fermo`; lo avvia la guardia | `milestone_avanti` in `comune.sh` |
| Ultimo task unito | pull request `milestone/<n>` → develop, con `catena` e `task` | `milestone_avanti`, App |
| Pull request della milestone verde | merge commit in develop (i commit dei task arrivano con i loro prefissi: le note della release li trovano), ramo cancellato, milestone chiusa | `unione.sh`, `chiusa.sh` |
| Verifica rossa (al secondo tentativo: il primo rosso rilancia i job falliti) o conflitti con develop sulla pull request della milestone | riparte l'agente sul ramo della milestone: porta dentro develop, risolve, fa tornare verde | `unione.sh`, `lavoro.sh` |
| Un passaggio saltato (task dopo, o pull request finale) | lo recupera la guardia: guarda le milestone aperte che hanno già il loro ramo e nessun task in attesa del proprietario | `guardia.sh` |

Finché la milestone ha un task aperto, la pull request verso develop non si apre.

## Cosa serve nel progetto

Già nel modello:
- `verifica.yml`: `branches: [develop, master, "milestone/**", "epic/**"]`, altrimenti le pull request dei
  task verso il ramo della milestone non hanno la verifica e non si uniscono.

Nessuna regola nuova nei ruleset: il ramo della milestone lo scrivono solo la catena e l'App.
Per il merge commit in develop serve che il ruleset di develop non ammetta solo lo squash: il
modello (`docs/esempi/ruleset-develop.json`) non restringe i metodi.

## Limiti

- Un hotfix non usa la milestone: va sempre verso master.
- La catena lavora un'issue alla volta: mentre una milestone va avanti, un'altra issue con
  `vai` aspetta in coda che il task in corso finisca.
