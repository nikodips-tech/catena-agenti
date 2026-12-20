# Le corsie

Una modifica entra in `develop` in due modi: da un'issue, con la catena, oppure direttamente da
una sessione di Claude Code. Una sola regola per scegliere, non un elenco di eccezioni.

## Il criterio

La catena dà tre cose: una **richiesta scritta** che resta (l'issue, se serve riscritta
dall'analisi in forma di task), un agente che lavora da solo **fino ai controlli completi
verdi**, e una **revisione con occhi nuovi** prima della pull request. Costano token e tempo.
Una modifica va in **corsia diretta** quando nessuna delle tre aggiunge qualcosa, cioè quando
valgono tutte queste condizioni:

1. **Chiusa.** Chi ha il contesto (la conversazione) sa già esattamente cosa fare: nessuna
   decisione resta aperta.
2. **Indivisibile.** Si consegna in una sola pull request, in una sola sessione.
3. **Verificabile dai controlli.** Lint, tipi e test del progetto bastano a dire che è giusta;
   chi la fa scrive i test che servono nella stessa passata.
4. **Fuori dalle aree delicate.** Non tocca dati esistenti del database, autenticazione,
   pagamenti, segreti, `.github/`, `CLAUDE.md`, `.claude/`, migrazioni distruttive.

Se una condizione manca, issue. Nel dubbio, issue. La dimensione in righe non conta: un file di
cinquanta righe chiuso e verificabile è diretto; una riga in una migrazione passa dall'issue.

## Chi decide

Chi ha il contesto in quel momento, e lo scrive:

| Dove si è | Chi decide | Cosa succede |
|---|---|---|
| Claude Code nel repository | Claude nella sessione, con il proprietario | corsia diretta: ramo, modifica, pull request con `task` e `unione-automatica`; nel corpo `Corsia: diretta` e il motivo |
| Agente `product-owner` | propone nell'issue (`Corsia proposta`) | decide il proprietario: mette `vai`, oppure chiede la modifica in sessione |
| Issue con `vai` | il proprietario, mettendo l'etichetta | la catena: un agente, i controlli, la revisione, la pull request con `catena` |

La decisione è sempre leggibile dopo: nella pull request.

Un'issue si può sviluppare anche in sessione come farebbe la catena, con la skill `/catena`
(stesse istruzioni, stessi controlli): serve quando il proprietario vuole seguire il lavoro da
vicino. Non è la corsia diretta: la pull request ha `catena` e la unisce la catena.

## Cosa resta uguale nelle due corsie

- La **verifica** e il **controllo obbligatorio** del ruleset.
- L'**unione** (job `unione` di `catena.yml`): a verifica verde, squash con il prefisso giusto,
  ramo cancellato. Vale per le pull request della catena e per quelle dirette verso `develop`
  con `unione-automatica`.
- Le issue citate con `Refs #n` da una pull request unita in `develop` ricevono `in-develop`:
  le chiude il rilascio.
- **Mai in master da soli**: una pull request verso `master` (release e hotfix) si unisce solo
  dopo l'approvazione del proprietario; `unione-automatica` lì non conta.

Cosa cambia: con la verifica rossa (anche dopo il rilancio dei job falliti, che vale per
tutte e due) o un conflitto, su una pull request della catena riparte l'agente; su una diretta
arriva solo un commento al proprietario.

## Corsia diretta: la procedura per Claude

1. Verifica il criterio ad alta voce, in una riga, e dillo al proprietario.
2. Ramo da `develop` con un nome parlante (`diretta/<slug>`); per un hotfix da `master`, con
   la versione che uscirà nel nome (`hotfix/x.y.z`: il tag la legge da lì).
3. Modifica, test che servono, controlli locali se il progetto li prevede.
4. Commit con il prefisso del release (`feat:`, `fix:`, `docs:`, `chore:`).
5. Pull request verso `develop` (o `master`) con titolo prefissato, corpo come
   `docs/esempi/pr-diretta.md`, etichetta `task` (o `hotfix`). Solo verso `develop` anche
   `unione-automatica`, se il proprietario non ha chiesto di guardarla prima. Un'issue si cita
   con `Refs #n`, mai `Closes`.
6. Niente altro: la verifica, l'unione, la release e lo staging fanno il resto. Un hotfix
   aspetta l'approvazione del proprietario (`docs/rilascio.md`).
