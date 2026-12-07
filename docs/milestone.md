# Milestone: più task, un solo ingresso in develop

Una funzionalità grande, o l'avvio di un progetto, si divide in più task. I task di una
milestone di GitHub non entrano in develop uno per uno: si uniscono nel ramo
`milestone/<numero>` ed entrano in develop insieme, a milestone finita. Staging e PR di
release partono dal push in develop, quindi lo staging arriva una volta sola, con il lavoro
completo. Un'issue senza milestone fa tutto come prima.

## Come si usa

1. Si crea la milestone. La descrizione dice l'obiettivo comune: la leggono i team leader dei
   suoi task.
2. Si scrivono i task (etichetta `task`) nella milestone. Possono essere già specifiche: il
   team leader allora le riprende in breve e fa solo corsia e sottotask (`agenti/team-leader.md`).
3. Si mette `auto` al primo task, o a tutti. Quando un task è unito nel ramo della milestone,
   la catena mette `auto` al prossimo task aperto della milestone. Così la milestone va avanti
   da sola, in ordine di numero.

## Cosa fa la catena

| Momento | Cosa succede | Chi |
|---|---|---|
| Avvio di un task | il ramo `milestone/<n>` si crea da develop; se c'è già e nessuna PR è aperta verso di lui, develop ci entra (merge lato server, conflitti ignorati qui) | `milestone.sh prepara`, App |
| Task | come sempre, con base `milestone/<n>`: ramo `issue-<n>`, PR verso il ramo della milestone, verifica, squash | catena |
| Task unito | issue chiusa, anche con `chiudi_issue: produzione`: il riferimento resta nella milestone | `unione.sh` |
| Prossimo task | `auto` al primo task aperto senza turno, poi la coda | `milestone.sh avanti` |
| Ultimo task unito | PR `milestone/<n>` → develop, con `task` e `unione-automatica` | `milestone.sh avanti`, App |
| PR della milestone verde | merge commit in develop (i commit dei task arrivano con i loro prefissi: le note della release li trovano), ramo cancellato, milestone chiusa | `unione.sh` |
| Develop andato avanti | il ramo si aggiorna (push dell'App, la verifica riparte), come per ogni PR | `unione.sh` |
| Aggiornamento in conflitto | l'agente `conflitti` risolve il merge di develop nel ramo | sotto |

## Conflitti

Se develop non entra nel ramo della milestone senza conflitti, `unione.sh` avvia il passo
`conflitti` e lo scrive sull'ultimo task della milestone (`## Conflitti con develop`).

1. `ramo.sh`: checkout del ramo della milestone e `git merge --no-commit` di develop, fermo sui
   conflitti; l'elenco dei file va all'agente.
2. L'agente (sonnet, `agenti/conflitti.md`) toglie i marcatori tenendo tutte e due le
   modifiche e lancia i controlli mirati. Un lock in conflitto si rigenera dal manifest.
3. `raccolta.sh` controlla che non restino marcatori. `esito-conflitti.sh` fa il merge commit
   vero (genitori: la testa del ramo e il develop unito) e lo spinge. Il job `rilancia` fa un
   commit vuoto dell'App, così la verifica della PR riparte. Poi tutto prosegue normalmente.

Claude lavora solo quando c'è un conflitto vero. Gli aggiornamenti senza conflitti li fa
GitHub. Al massimo due tentativi per milestone (`MAX_CONFLITTI`), poi la PR aspetta una
persona.

## Cosa serve nel progetto

Due righe dei modelli, già in `modello-repo/`:
- `verifica.yml`: `branches: [develop, master, "milestone/**"]`, altrimenti le PR dei task verso
  il ramo della milestone non hanno la verifica e non si uniscono;
- `sviluppo.yml`: il passo `conflitti` (nelle opzioni e nella condizione del job `agente`).
  Senza, i conflitti si segnalano sulla PR e si risolvono a mano.

Nessuna regola nuova nei ruleset: il ramo della milestone lo scrivono solo la catena e l'App.
Il merge commit in develop serve che il ruleset di develop non ammetta solo lo squash: il
modello (`docs/esempi/ruleset-develop.json`) non restringe i metodi.

## Limiti

- Un hotfix non usa la milestone: va sempre verso master.
- Un task aggiunto a una milestone già unita riapre il giro: un ramo nuovo da develop, e una
  nuova PR alla fine.
- La riparazione automatica di una verifica rossa vale per i task, non per la PR della
  milestone. Per la PR della milestone si segnala sulla PR.
