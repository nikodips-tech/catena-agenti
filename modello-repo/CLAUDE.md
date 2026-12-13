# <Nome del progetto>

<Due righe: cos'è il progetto e lo stack, ricavate da README, package e compose.>

## Comandi

<I comandi come si lanciano nel container dei controlli (`container` di `.catena/config.yml`),
dalla radice del repository: la catena li esegue lì. Anche quelli mirati, per
un solo file o una sola app. La suite completa è `.catena/controlli.sh`.>

```bash
cd app && npm run lint
cd app && npm run typecheck
cd app && npm test                      # tutti
cd app && npx vitest run server/foo     # mirato
```

In locale: gli stessi dentro il container (`docker compose exec app …`).

## Rami

- `develop` è il ramo predefinito: le PR vanno lì.
- `master` è la produzione.

## Regole

- Le operazioni git e GitHub le fa Claude, non l'utente.
- Niente verifiche dell'interfaccia (Playwright, browser, screenshot) se non richieste
  esplicitamente.
- I test e2e non si scrivono e non si modificano.
- Non unire mai nulla in `master`.
- Non collegarsi ai server (ssh, scp).
- Non leggere né scrivere segreti e file `.env` veri (solo i `.example`).
- Chiedere prima di: modifiche al database che cancellano o trasformano dati; modifiche a
  `.github/workflows`; modifiche a `CLAUDE.md`, `.claude/` e `.catena/`.

## Due corsie per le modifiche

Il lavoro passa dalle issue e dalla catena di agenti (`.catena/LEGGIMI.md`: parte con
l'etichetta `vai`, che mette solo il proprietario; con `analisi` la catena riscrive prima in
forma di task un'issue scritta alla buona),
**oppure** si fa direttamente in sessione quando valgono tutte queste condizioni: la richiesta
è chiusa (nessuna decisione aperta), si consegna in una sola PR, la CI basta a verificarla,
non tocca dati esistenti, autenticazione, segreti, `.github/`, `CLAUDE.md`, `.claude/`.
Nel dubbio, issue. In corsia diretta: ramo `diretta/<slug>` da `develop`, commit con prefisso
(`feat:`, `fix:`, `docs:`, `chore:`), PR verso `develop` con etichette `task` e
`unione-automatica` (salvo richiesta di guardarla prima), corpo con `Corsia: diretta` e il
motivo. Se c'è una issue, citala con `Refs #n`, mai `Closes`: la chiude il rilascio in
produzione. Per un hotfix: da `master`, etichetta `hotfix`, senza `unione-automatica`.

Per ragionare su idee e scrivere issue: l'agente `product-owner` (`.claude/agents/`). Gli
agenti della catena stanno nella stessa cartella (`catena-analisi`, `catena-sviluppo`,
`catena-revisione`) e si usano anche in sessione, per nome o con la skill `/catena`.
