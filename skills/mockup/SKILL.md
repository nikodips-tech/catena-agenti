---
name: mockup
description: Disegna il mockup di una pagina per un'issue o una richiesta, in HTML statico che si apre con un doppio clic, con i colori e i componenti del progetto. Approvato, lo porta in develop con una pull request diretta e lo cita nell'issue. Usala quando l'utente chiede "/catena:mockup 12", "fammi il mockup della issue #12", "disegnami la pagina del carrello".
argument-hint: <numero dell'issue | la richiesta in poche righe>
---

# Il mockup di una pagina

Richiesta: **$ARGUMENTS**. Se è vuota chiedila e fermati.

1. **La richiesta.** Se è un numero, leggi l'issue con i commenti (`gh issue view <n> --comments`);
   altrimenti la richiesta è il testo. Il file sarà `docs/mockup/<n>-<slug>.html` (senza issue,
   `docs/mockup/<slug>.html`).
2. **Il disegno.** Lancia un sotto-agente (strumento `Agent`, tipo `general-purpose`, modello
   `sonnet`). Nel messaggio mettigli la richiesta intera, i commenti, il percorso del file e le
   regole qui sotto, così come sono. Risponde con il percorso e tre righe su cosa ha disegnato.
3. **Lo guarda l'utente.** Digli quale file aprire con un doppio clic. Le correzioni le rimandi
   allo stesso sotto-agente (`SendMessage`), finché l'utente non approva.
4. **Approvato, con un'issue.** Corsia diretta (`CLAUDE.md` del progetto): ramo
   `diretta/mockup-<n>` dal ramo di sviluppo, commit `docs: mockup per #<n>`, pull request verso
   il ramo di sviluppo con le etichette `task` e `unione-automatica`, corpo con `Corsia: diretta`,
   il motivo e `Refs #<n>`, mai `Closes`. Se il progetto non ha la catena: una pull request
   normale, senza etichette. Poi aggiungi in fondo al testo dell'issue una riga
   `Mockup: docs/mockup/<n>-<slug>.html (pull request #<m>)` con `gh issue edit <n> --body-file`.
5. **Approvato, senza issue.** Il file resta in locale, non si committa. Di' che si può aprire
   l'issue con `/catena:analisi` e poi portare il mockup con `/catena:mockup <n>`.

Non mettere `vai` e non toccare altre etichette dell'issue.

## Le regole per il sotto-agente

- **Il file.** Un solo file HTML, con CSS e JavaScript dentro, senza build: si apre con un doppio
  clic. Da fuori al massimo librerie da CDN e font, nessun'altra chiamata (niente `fetch`,
  niente immagini o servizi remoti: le immagini sono SVG dentro il file o segnaposto).
- **Lo stile del progetto.** Colori, font, spaziature e componenti sono quelli del progetto:
  cercali nel codice (variabili CSS, configurazione di Tailwind, tema, libreria di componenti) e
  riusali. Niente stile inventato.
- **Se la pagina esiste** si parte dal suo codice: la si ricostruisce com'è, e solo le
  differenze chieste cambiano. Fuori dall'interfaccia un interruttore «Prima / Dopo» passa dalla
  pagina di oggi a quella nuova. Niente campi, colonne o pulsanti che nessuno ha chiesto.
- **Telefono per primo.** L'interfaccia sta in una cornice da telefono (390 px); fuori dalla
  cornice un interruttore la allarga a desktop. Gli stati vuoto, errore e caricamento ci sono
  quando contano, con un selettore fuori dalla cornice.
- **Dati finti ma realistici**, in italiano: nomi, indirizzi, importi e date plausibili. Mai dati
  veri (niente da database, dump, seed con persone vere o file `.env`). I numeri tornano: totali
  e conteggi si calcolano in JavaScript dai dati finti.
- **Le regole si mostrano, non si implementano.** Una regola di dominio si vede nello stato che
  produce (il messaggio d'errore, il pulsante spento), non con la logica vera. Il JavaScript
  serve solo a interruttori, stati e totali.
- **Le note per chi sviluppa** stanno fuori dall'interfaccia disegnata, in un riquadro accanto
  alla cornice: cosa cambia, da dove arrivano i dati, le regole che la pagina mostra (con il
  loro ID se il progetto ha `docs/dominio/`). Mai dentro la pagina.
- **Niente browser**, Playwright o screenshot: il mockup lo guarda l'utente.
- **Non tocchi** nient'altro del repository: solo il file del mockup.
