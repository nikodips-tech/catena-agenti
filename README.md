# Catena di agenti

Una issue entra con l'etichetta `vai`, una pull request unita esce. In mezzo un agente solo
(Claude Code) che porta l'issue dall'inizio alla fine, su GitHub Actions: capisce cosa chiede,
scrive codice, test e documentazione, e consegna solo con i controlli del progetto verdi. Gli
script intorno a lui, senza Claude, aprono la pull request, la uniscono a verifica verde e
passano all'issue dopo.

Questo repository è il **modello**: la catena si copia dentro ogni progetto (`modello-repo/`)
e da lì in poi vive nel progetto, che non dipende da nessun altro repository. Si corregge nel
progetto come il resto del codice; una correzione che vale per tutti si riporta qui.

| Per | Leggi |
|---|---|
| Capire come funziona e come si usa | [modello-repo/.catena/LEGGIMI.md](modello-repo/.catena/LEGGIMI.md) |
| Metterla in un progetto | il plugin (`/catena:installa`, più sotto) oppure [prompt/README.md](prompt/README.md) (i prompt per Claude Code), [docs/permessi.md](docs/permessi.md), [docs/configurazione.md](docs/configurazione.md) |
| Decidere se passare dalle issue o fare la modifica direttamente | [docs/corsie.md](docs/corsie.md) |
| La verifica delle pull request (l'unico check) | [docs/verifica.md](docs/verifica.md) |
| Approvazione, staging, produzione, hotfix | [docs/rilascio.md](docs/rilascio.md) |
| Far girare i job su un runner proprio | [docs/runner.md](docs/runner.md) |
| Arrivare dalla v3 | [docs/da-v3.md](docs/da-v3.md) |

## Come lavora

1. Scrivi l'issue. Se è scritta alla buona metti `analisi`: la catena la riscrive in forma di
   task (contesto, obiettivo, criteri di accettazione, fuori ambito) e, se manca una scelta che
   spetta a te, la chiede prima di cominciare.
2. Metti `vai`. L'agente di sviluppo lavora sul ramo `catena/<numero>` con il checkout intero,
   git in locale, la rete e il container dei controlli. Finisce solo con i controlli completi
   verdi; poi una seconda sessione rilegge il lavoro contro l'issue e corregge ciò che trova.
3. La pull request si unisce da sola a verifica verde. Con la verifica rossa si rilanciano
   prima i soli job falliti (un test instabile non costa una sessione); se è rossa di nuovo, o
   c'è un conflitto, riparte l'agente.
4. Un lavoro in più task è un'**epic**: un'issue con l'elenco dei task come caselle. Metti
   `vai` sull'epic e la catena crea e dettaglia un task alla volta, quando tocca a lui; alla
   fine confronta il risultato con l'epic intera prima di portarlo in `develop`.
5. In `master` non entra niente senza la tua approvazione sulla pull request di release.

Si ferma solo in tre casi: una domanda di dominio o di prodotto (`domanda`), il limite di
utilizzo di Claude (riprende da sola dopo il reset), troppi lanci senza una pull request verde
(`fermo`). Tutto il resto si riprova o si ripara da solo.

## Il plugin per Claude Code

Questo repository è anche un plugin di Claude Code: porta in sessione gli agenti della catena e
cinque comandi. Si installa una volta, vale in ogni progetto:

```
/plugin marketplace add nikodips-tech/catena-agenti
/plugin install catena@catena-agenti
```

| Comando | Cosa fa |
|---|---|
| `/catena:installa` | mette la catena nel progetto in cui sei (o la aggiorna dal modello): sceglie da solo il prompt giusto tra quelli di [prompt/](prompt/README.md), senza clonare questo repository |
| `/catena:issue <n>` | sviluppa l'issue in sessione come farebbe la catena su GitHub: codice, test, controlli, revisione, pull request. Funziona anche in un progetto senza la catena |
| `/catena:analisi <n o testo>` | trasforma una richiesta scritta alla buona in un task dettagliato, senza scrivere codice |
| `/catena:epic <obiettivo>` | divide un obiettivo grande in task e apre l'epic |
| `/catena:mockup <n o testo>` | disegna il mockup della pagina (HTML statico, dati finti, stile del progetto); approvato, lo porta in `develop` con una pull request diretta in `docs/mockup/` e lo cita nell'issue |

Nessun comando mette `vai`: il via alla catena su GitHub resta del proprietario. Il plugin non
sostituisce la catena su GitHub Actions: serve a installarla e a fare in sessione lo stesso
lavoro quando lo si vuole seguire da vicino. Per provarlo da una copia locale:
`claude --plugin-dir <cartella di questo repository>`.

## Cosa va nel progetto

Tutto `modello-repo/`:

| Cosa | Dove | Chi lo cambia |
|---|---|---|
| Eventi, permessi e job della catena | `.github/workflows/catena.yml` | il modello |
| Verifica e rilascio | `.github/workflows/verifica.yml`, `rilascio.yml` e i loro `_verifica.yml`, `_rilascio.yml`; script in `.catena/rilascio/` | il modello |
| Il motore | `.catena/motore/` | il modello |
| Le prove del motore | `.catena/prove/` (`bash .catena/prove/gira.sh`, serve Docker) | il modello |
| Gli agenti | `.claude/agents/catena-analisi.md`, `catena-sviluppo.md`, `catena-revisione.md`: gli stessi sul runner e in sessione; skill `/catena` | il modello |
| Configurazione | `.catena/config.yml` | il progetto |
| Controlli, immagini, messa online | `.catena/controlli.sh` (obbligatorio), `.catena/build.sh`, `.catena/deploy.sh` | il progetto |
| Regole per Claude | `CLAUDE.md`, `CODEOWNERS`, modelli di issue e di pull request, `product-owner` | il progetto |
| Prodotto e dominio | `docs/prodotto/`; `docs/dominio/`, le regole numerate per area (convenzioni nel suo `README.md`) | il progetto |

Per aggiornare un progetto alla versione di oggi del modello si ricopiano i file della colonna
«il modello» ([prompt/4-aggiorna-dal-modello.md](prompt/4-aggiorna-dal-modello.md)) e si
rilanciano le prove.

## Regole fisse

- `vai` la mette solo il proprietario. Nessun agente, nessuno script (a parte i task di
  un'epic o di una milestone a cui il proprietario ha già dato il via).
- Mai in `master` da soli: la pull request verso `master` si unisce solo dopo l'approvazione
  del proprietario, a verifica verde.
- L'agente non vede segreti: nel suo ambiente c'è solo il token di Claude. Push, pull request
  e unioni li fanno gli script, dopo, con il token di una GitHub App.
- Una modifica al motore o agli agenti porta con sé la sua prova, e le prove restano verdi.

## Versioni

Questa è la v4. La v3 (repository condiviso richiamato dai progetti con `@v3`, sei ruoli) resta
al tag `v3` per i progetti che non sono ancora passati: [docs/da-v3.md](docs/da-v3.md) dice
cosa è cambiato e perché, [prompt/3-da-v3.md](prompt/3-da-v3.md) porta un progetto di qua.
