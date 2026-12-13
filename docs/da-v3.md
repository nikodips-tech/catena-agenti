# Dalla v3 alla v4

La v3 resta al tag `v3`: i progetti che la richiamano con `@v3` continuano a funzionare. Non
riceve più correzioni da `master`; se ne serve una si fa da un ramo che parte dal tag.

## Perché

La v3 si fermava troppo spesso per motivi tecnici: sei ruoli che si passavano il lavoro con file
di esito, Claude senza git e senza rete, tetti bassi (due tentativi, due domande, una
riparazione), file protetti. Ogni passaggio era un punto dove la catena poteva restare ferma ad
aspettare il proprietario per qualcosa che non era una sua decisione. E il repository condiviso
non evitava di toccare i progetti: a ogni cambio del contratto andavano comunque allineati uno
per uno.

## Cosa cambia

| | v3 | v4 |
|---|---|---|
| Dove sta | qui, richiamata con `uses: …@v3` | copiata nel progetto (`modello-repo/`) |
| Chi lavora | team leader, developer, revisore, editor, retrospettiva, conflitti | un agente di sviluppo, una revisione, un'analisi facoltativa prima |
| Cosa può fare l'agente | scrive file; git, rete e token agli script | checkout intero, git in locale, rete, container dei controlli; niente segreti |
| Quando si ferma | tetti bassi su tentativi, domande, riparazioni | domanda di dominio, limite di Claude, `lanci_massimi` |
| Per partire | etichetta `auto` | etichetta `vai` (e `analisi` per le issue scritte alla buona) |
| Più task insieme | milestone, tutte le issue scritte prima | epic: l'elenco dei task come caselle, ogni task dettagliato quando tocca a lui (le milestone restano) |
| Stato | etichette `turn-*`, sotto-task | `in-corso`, `domanda`, `fermo`; un task = una sessione = una pull request |
| Agenti in locale | copie sottili in `.claude/agents/` | gli stessi file che usa il runner |
| Chi sorveglia | guardiano, preflight | guardia (`guardia.sh`) |
| Consumi | per ruolo | per chiamata, con sessioni a tappe (`contesto_massimo`) |
| Aggiornare un progetto | spostare il tag `v3` | ricopiare i file del modello |
| Verifica e rilascio | workflow riutilizzabili | gli stessi, copiati (`_verifica.yml`, `_rilascio.yml`, `.catena/rilascio/`) |

Non cambia: i rami (`develop`, `master`, `release/*`, `hotfix/*`, `milestone/<n>`; in più `epic/<n>`), la verifica
come unico check, il rilascio con l'approvazione del proprietario, la corsia diretta con
`unione-automatica`, il contratto di `.catena/controlli.sh`, `build.sh` e `deploy.sh`.

## Cosa non c'è più

`agenti/`, `scripts/`, `piattaforme/` e i workflow riutilizzabili in `.github/workflows/` di
questo repository; i file protetti, la retrospettiva, il preflight, i sotto-task. Gli script
di verifica e rilascio in `.catena/rilascio/` sono quelli della v3 copiati così com'erano:
contengono ancora funzioni della catena di prima che non servono più.

## Passare un progetto

[prompt/3-da-v3.md](../prompt/3-da-v3.md).
