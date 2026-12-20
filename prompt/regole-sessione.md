# Regole per tutta la sessione

Valgono per ogni prompt di questa cartella. `<CARTELLA>` è la cartella della catena indicata
nel prompt che ti ha chiamato: lì stanno i documenti da leggere (`docs/`) e i file da copiare
(`modello-repo/`).

- **Git e GitHub li fai tu**: rami, commit, PR, merge, cancellazione dei rami, etichette,
  variabili, ruleset. L'utente non lancia comandi. Ciò che richiede le sue mani (segreti,
  installazione della App) glielo chiedi con un elenco preciso e ti fermi.
- **Mai in master.** Non unire niente in master e non approvare la PR di release: è il via al
  rilascio e lo dà il proprietario.
- **Niente verifiche dell'interfaccia**: niente Playwright, browser, screenshot, e2e.
- **Niente test del progetto in locale**: bastano i controlli delle PR su GitHub. Le prove
  del motore (`bash .catena/prove/gira.sh`) invece si lanciano, quando il prompt lo dice:
  girano in un container, senza toccare GitHub né consumare Claude. Serve Docker: se non c'è,
  non installarlo e scrivilo nel resoconto.
- **Risparmio di token**: non esplorare il codice dell'app. Leggi solo i file che servono al
  passo in corso (workflow, package e configurazioni, README, compose, docs). Della catena
  leggi `modello-repo/.catena/LEGGIMI.md`, `docs/configurazione.md`, `docs/permessi.md` e i
  file di `modello-repo/` che devi adattare; il resto solo se un passo lo richiede. Il motore
  (`.catena/motore/`, `.catena/prove/`, `.catena/rilascio/`) si copia, non serve leggerlo.
- **I file del modello si copiano identici.** Si adattano solo i file del progetto:
  `.catena/config.yml`, `.catena/controlli.sh`, `.catena/build.sh`, `.catena/deploy.sh`,
  `CLAUDE.md`, `.github/CODEOWNERS`, `.claude/agents/product-owner.md`, `docs/prodotto/`,
  `docs/dominio/`.
- **Gli script restano con le righe LF.** Dopo la copia controlla con `git ls-files --eol`
  che `.catena/**/*.sh` e i workflow non siano diventati CRLF.
- **Non toccare niente fuori dal repo**: `~/.claude`, plugin, altre cartelle. La cartella
  della catena si legge e non si modifica: se trovi un errore nel modello, segnalalo nel
  resoconto.
- **Non toccare** il codice dell'app, i test esistenti, i workflow di rilascio, staging,
  anteprima e CI del progetto (salvo ciò che il prompt indica), i segreti.
- **Mai l'etichetta `vai`**, mai lanciare a mano il workflow `Catena`: il via lo dà il
  proprietario.
- **Nel dubbio tieni e riferisci**, invece di cancellare.
- Ogni gruppo di modifiche al repo passa da **una PR verso develop**: controlli verdi, merge
  (squash), ramo cancellato in locale e in remoto. Un controllo obbligatorio rosso: fermati e
  riferisci. Titolo della PR con prefisso `chore:`. Su queste PR niente `unione-automatica`:
  le unisci tu.
- Attribuzione nei commit e nelle PR come da istruzioni di sistema della sessione.

## Quando fermarti subito

Fermati, scrivi il motivo e cosa servirebbe, senza improvvisare, se:

1. `git status` non è pulito all'inizio.
2. Il repo non ha i rami `develop` e `master` (o equivalenti chiari: in tal caso proponi i
   valori per `ramo_sviluppo` e `ramo_produzione` di `.catena/config.yml` e aspetta). Il ramo
   di sviluppo deve essere il ramo predefinito del repository: la catena gira da lì.
3. Il progetto non ha nessun framework di test unitari: introdurlo è una decisione dell'utente.
4. Manca un prerequisito che richiede le mani dell'utente (`docs/permessi.md`, «Cosa serve in
   ogni repository»).
5. Una modifica richiederebbe di cambiare i permessi della App della catena o la policy
   di un environment.
6. La catena sta lavorando: un'issue con `in-corso`, o un'esecuzione del workflow `Catena`
   (o, nella v3, `Sviluppo`) in corso o in coda.

## Resoconto finale (breve, a elenco)

- Cosa hai cancellato e cosa hai tenuto tra i casi dubbi.
- Controlli obbligatori finali di develop e master.
- Il contenuto di `.catena/controlli.sh` (comandi di lint, tipi, test, test con database) e
  il container.
- Controlli propri del progetto: quelli della CI che non sono tra quelli della catena (lint,
  tipi, test, test con database, build, migrazioni distruttive, test indeboliti), con cosa
  fanno e se andrebbero generalizzati. Solo una proposta da discutere con l'utente: non
  aggiungerli a `.catena/controlli.sh`.
- L'esito delle prove del motore (verdi, rosse con l'errore, non lanciate e perché).
- Stato dello staging (acceso e verde, rosso con errore, assente).
- Adattamenti fatti rispetto al modello.
- Cose strane trovate e non toccate (documentazione vecchia, commenti).
- Errori o dubbi trovati nel modello (da correggere nel suo repository).
- Cosa resta da fare all'utente.
