# La catena

Un agente solo porta un'issue dall'inizio alla pull request; la verifica la controlla; la
catena la unisce e passa alla prossima. Tutto il codice è in questa cartella: niente dipende da
altri repository, e la catena si corregge qui come il resto del progetto. Viene dal modello
`nikodips-tech/catena-agenti` (cartella `modello-repo/`): una correzione che vale per tutti va
riportata anche lì.

| Cosa | Dove |
|---|---|
| Eventi e permessi | `.github/workflows/catena.yml` |
| Script | `.catena/motore/` (`lavoro.sh`, `analisi.sh`, `claude.sh`, `unione.sh`, `chiusa.sh`, `guardia.sh`, `comune.sh`, `epic.sh`, `consumi.sh`) |
| Agenti | `.claude/agents/` (`catena-analisi.md`, `catena-sviluppo.md`, `catena-revisione.md`): istruzioni e modello, gli stessi in locale |
| Configurazione | `.catena/config.yml` |
| Controlli del progetto | `.catena/controlli.sh` (li usano l'agente e la verifica) |
| Prove del motore | `.catena/prove/`: `bash .catena/prove/gira.sh` dopo ogni modifica al motore o agli agenti |

## Come si usa

1. Scrivi l'issue come ti viene e metti l'etichetta `analisi` (il modello «Da analizzare» la
   mette da solo). La catena legge la richiesta e il progetto e riscrive l'issue in forma di
   task: contesto, obiettivo, criteri di accettazione, fuori ambito. Mette `task` o `bug` e
   toglie `analisi`; la tua richiesta com'era resta in fondo. Se l'issue è già scritta bene,
   questo passo si salta.
2. Leggi il task e metti l'etichetta `vai`. Se qualcosa non torna correggi tu il testo, oppure
   scrivi un commento e rimetti `analisi`. Con `analisi` e `vai` insieme lo sviluppo parte da
   solo appena il dettaglio è pronto. Per un lavoro in più task si scrive un'**epic** e il
   `vai` va su di lei (sotto, «Le epic»).
3. Se arriva una **domanda** (etichetta `domanda`), rispondi con un commento: riparte da sola.
   Le domande di dominio arrivano di preferenza dall'analisi, tutte insieme, prima del via.
4. La pull request si unisce da sola a verifica verde. Al primo rosso la catena rilancia i soli
   job falliti; se è rossa anche la seconda volta riparte l'agente. In `master` non entra niente
   senza la tua approvazione sulla pull request di release.

Un avvio a mano: workflow **Catena** → Run workflow → `lavoro` e il numero. Senza una nota non
riparte un'issue che aspetta te (`domanda`, `fermo`) né una già consegnata: lì serve la nota, o
un commento. Per dare
un'indicazione a lavoro in corso: un commento sull'issue (se è in `domanda` o `fermo` la fa
ripartire; altrimenti lo legge al prossimo lancio) o sulla pull request.

## Cosa fa

```
vai ──► LAVORO (un job): prepara ─► agente di sviluppo ─► controlli completi ─┐
                                        ▲      rossi: corregge (stessa sessione)┘
                                        │      verdi ─► revisione (corregge da sé) ─► controlli
                                        │                                   ▼
        verifica rossa / conflitti ─────┤                       PULL REQUEST (App)
                                        │                                   ▼
                                     UNIONE ◄──────────────────────── VERIFICA
                                        │ verde: squash, issue chiusa (o `in-develop`)
                                        ▼
                         prossimo task della milestone, o la sua pull request verso develop
GUARDIA (ogni 20 minuti e dopo ogni passo): riprende ciò che è fermo senza motivo
```

L'agente ha il checkout intero, git in locale, la rete e il container dei controlli. Decide da
solo il piano, scrive codice, test e documentazione, e finisce solo con i controlli completi
verdi. Poi una seconda sessione rilegge il lavoro contro l'issue e corregge ciò che trova.

La suite completa costa minuti, e dopo c'è comunque la verifica della pull request: la catena
la rilancia per conto suo una volta sola, dopo la revisione e solo se la revisione ha cambiato
qualcosa (se è rossa richiama l'agente nella stessa sessione). Formattazione e dipendenze si
sistemano sempre. Quando la revisione non c'è (una pull request da riparare, o
`revisione: no`) la rilancia dopo lo sviluppo. Con `controlli_catena: sempre` torna a
rilanciarla dopo ogni fase.

Gli agenti sono agenti di Claude Code del progetto (`.claude/agents/catena-*.md`): il file
porta le istruzioni e il modello (sviluppo su Sonnet, revisione su Opus). La catena dice solo
«sei l'agente tale, questi sono i dati» e li legge sempre dal ramo predefinito; in sessione
locale sono gli stessi, da usare per nome o con la skill `/catena`.

### Sessioni a tappe

Una sessione lunga costa: a ogni turno Claude rilegge tutto quello che c'è stato fino a lì,
quindi il conto cresce molto più in fretta dei turni. Lo rilegge dalla cache, a prezzo ridotto,
anche quando la sessione continua in una chiamata nuova; ma un turno con 180 mila token
davanti costa sei volte uno con 30 mila. La catena la tiene corta in tre modi:

- le istruzioni dicono all'agente di cercare e fare i lavori ripetitivi con dei sotto-agenti
  (leggono nel loro contesto, al principale torna il riassunto) e di leggere a pezzi;
- gli script dei comandi (`esegui.sh`, `controlli.sh`) mostrano solo le righe utili, il log
  intero resta su file;
- le chiamate durano `turni` turni (60). A ogni confine la catena stima quanto è grande il
  contesto a fine chiamata (dai token letti in media a turno: il contesto cresce, quindi la
  fine è più alta della media): sotto `contesto_massimo` (120 mila) continua la stessa
  sessione; sopra fa una **tappa**: l'agente aggiorna i suoi appunti, la sessione si chiude e
  ne parte una nuova che ha davanti solo istruzioni, appunti e checkout. Con
  `contesto_massimo: 0` le tappe sono spente.

Il costo scritto nei commenti è quello di ogni chiamata. Per una chiamata che continua una
sessione Claude Code dà il totale della sessione fino a lì: la catena scrive la differenza. Il
log del job dice, chiamata per chiamata, turni, costo, token a turno e contesto stimato.

Un task = una sessione (a tappe) = una pull request: se un task è troppo grosso, il rimedio è
scrivere due issue, non allungare la sessione.

## Quando si ferma

Solo in questi casi. Tutto il resto (errori di GitHub, job morti, verifica rossa, conflitti,
turni finiti) si riprova o si ripara da solo.

| Etichetta | Perché | Cosa fai |
|---|---|---|
| `domanda` | Manca una scelta di dominio o di prodotto che spetta a te | Rispondi con un commento |
| nessuna (commento «Pausa») | Limite di utilizzo del piano di Claude | Niente: riprende dopo il reset |
| `fermo` | `lanci_massimi` lanci senza una pull request verde | Un commento, meglio con un'indicazione |

Al limite di Claude (5 ore o settimanale) il lavoro fatto va sul ramo, il job si chiude e sul
runner non resta niente in attesa. L'ora del reset è nel commento «Pausa»: passata quella, la
guardia riavvia l'agente, che riparte dal ramo e dal suo diario. Una pausa non conta tra i lanci.
Con `attesa_limite_minuti` maggiore di 0 l'attesa si fa invece dentro il job, fino a quei
minuti: la sessione continua da dov'era, ma il runner resta occupato e, se muore, il lavoro non
ancora sul ramo si perde.

## Stato

Le etichette dicono a che punto è un'issue: `analisi` (da dettagliare: finché c'è lo sviluppo
non parte), `vai` (da fare o in lavorazione), `in-corso` (la
catena ci lavora: una alla volta), `domanda`, `fermo`; `catena` sulle pull request aperte da
lei. Il ramo di lavoro è `catena/<numero>`; la base è `develop`, o `milestone/<n>` se l'issue è
in una milestone. Il commento «Stato del lavoro» è il diario dell'agente: lo rilegge quando
riprende.

Una milestone va avanti da sola: unito un task parte quello dopo, e finiti i task si apre la
pull request `milestone/<n>` verso `develop`. Se quel passaggio salta, lo recupera la guardia:
guarda le milestone che hanno già il loro ramo e nessun task in attesa di te.

## Le epic

Un'epic è un'issue con l'etichetta `epic` (modello «Epic»): l'obiettivo e l'elenco dei task
come caselle, in ordine, solo i titoli.

```
- [ ] Modello dei dati e migrazione
- [ ] API delle squadre
- [ ] Pagina delle squadre
```

Metti `vai` sull'epic, non sui task. La catena prende la prima casella vuota e ne fa
un'issue, con `analisi` e `vai`: l'analisi la dettaglia guardando l'epic e il codice com'è
in quel momento, poi parte lo sviluppo. Unito il task la casella si spunta e tocca alla
successiva. Il dettaglio di un task si scrive quindi solo quando tocca a lui, sapendo cosa
hanno lasciato quelli di prima; l'elenco lo puoi cambiare in corsa (aggiungere, togliere o
riordinare le caselle non ancora cominciate).

- **Ramo.** I task entrano in `epic/<numero>`; finite le caselle la catena apre la pull
  request verso `develop`, l'agente fa un **controllo finale** (confronta tutto il lavoro con
  l'epic e corregge ciò che manca o non torna tra un task e l'altro) e a verifica verde si
  unisce con un merge commit; l'epic si chiude. Con una riga `Ramo: develop` nel testo
  dell'epic i task entrano invece uno alla volta in `develop`, senza pull request finale. Il
  controllo finale si spegne con `epic_controllo: no`.
- **Domande.** Arrivano sul task, dalla sua analisi. Un task in `domanda` o `fermo` tiene
  ferma la sua epic finché non rispondi.
- **Fermarla.** Togli `vai` dall'epic: il task in corso finisce, il successivo non parte.
- Il legame tra un task e l'epic è il segno `<!-- catena:epic <n> -->` nel testo del task (e
  la sotto-issue su GitHub): un'issue scritta a mano entra in un'epic mettendo quel segno nel
  suo testo e `#numero` nella casella.

Le **milestone** funzionano ancora come prima (`vai` al primo task, gli altri in ordine di
numero, ramo `milestone/<n>`), per chi ha già tutte le issue scritte.

## L'analisi

L'analisi è un lancio a parte (`analisi.sh`, agente `catena-analisi` su Opus): non tocca il
codice, non apre pull request e non entra nella coda dello sviluppo, quindi gira anche mentre
la catena lavora su un'altra issue. Guarda il codice di `develop`, o del ramo della milestone
se l'issue ne ha una già avviata. Si ferma negli stessi tre casi dello sviluppo (domanda,
limite di Claude, tetto di tre tentativi), e la guardia la riprende allo stesso modo.

## Le altre pull request

L'unione guarda anche due tipi di pull request che non nascono da un'issue con `vai`:

- **Dirette** (un lavoro fatto in sessione, etichetta `unione-automatica`, verso `develop`): a
  verifica verde si uniscono con uno squash. Se la verifica è rossa (anche dopo il rilancio dei
  job falliti) o c'è un conflitto la catena ti avvisa con un commento e non fa altro: non parte
  nessun agente.
- **Release e hotfix verso `master`** (rami `release/*` e `hotfix/*`): si uniscono, con un
  merge commit, solo dopo la verifica con le immagini che parte alla tua approvazione, e solo
  se l'approvazione è sull'ultimo commit. Il resto del rilascio (tag, produzione, riporto in
  `develop`) è in `docs/rilascio.md` di catena-agenti.

Una pull request unita in `develop` segna `in-develop` le issue che cita con «Refs #n»: le
chiude il rilascio. Se chiudi senza unire una pull request della catena, l'issue (o
l'epic) va in `fermo`: la catena non riapre da sola un lavoro che hai scartato.

## Consumi

Ogni commento di fine lancio chiude con chiamate, turni, costo stimato e minuti di Claude, più
i token letti in media a turno (la misura di quanto è stata lunga la sessione) e le ripartenze
dagli appunti, se ce ne sono; il commento di unione porta il totale dell'issue. Il costo è la stima di Claude Code ai prezzi
delle API: con l'abbonamento non è una spesa e non sono i crediti del piano, ma tra un'issue e
l'altra si confronta. Per la tabella, dal computer:

```bash
bash .catena/motore/consumi.sh milestone 1     # oppure: consumi.sh 118 121
```

Legge anche i commenti della catena di prima (colonna `catena`: `prima`, `nuova`, `mista`).

## Modificare la catena

Il motore ha le sue prove in `.catena/prove/`: girano in un container, con un `gh` e un
`claude` finti, senza toccare GitHub né consumare Claude. Si lanciano dal computer con
`bash .catena/prove/gira.sh` (serve Docker) e vanno tenute verdi: una modifica al motore o agli
agenti porta con sé la sua prova. La verifica della pull request non le lancia.

## Cosa non fa

- Non scrive in `.github/workflows/`: l'App non ne ha il permesso. Le modifiche che servono
  finiscono nel testo della pull request, da applicare a mano (`workflow_modificabili`).
- Non vede segreti: nell'ambiente dell'agente c'è solo il token di Claude. Push, pull request e
  unioni li fanno gli script, dopo.
- Non unisce in `master` e non rilascia: restano `rilascio.yml` e la tua approvazione.
- Gli hotfix verso `master` non passano ancora da qui.
