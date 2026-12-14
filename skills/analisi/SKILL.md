---
name: analisi
description: Trasforma una richiesta scritta alla buona, o una issue di GitHub, in un task dettagliato (contesto, obiettivo, criteri di accettazione, fuori ambito) pronto per lo sviluppo, senza scrivere codice. Usala quando l'utente chiede "/catena:analisi", "dettaglia la issue #12", "scrivimi il task per questa idea".
argument-hint: <numero dell'issue | la richiesta in poche righe>
---

# Dettagliare una richiesta

Richiesta: **$ARGUMENTS**. Se è vuota chiedila e fermati.

1. **La richiesta.** Se è un numero, leggi l'issue con i commenti
   (`gh issue view <n> --comments`); altrimenti la richiesta è il testo.
2. **L'analisi.** Lancia come sottoagente l'agente di analisi: `catena-analisi` se il progetto
   ha il suo (`.claude/agents/catena-analisi.md`), altrimenti `catena:catena-analisi` di questo
   plugin. Nel messaggio mettigli la richiesta intera, i commenti, i titoli delle altre issue
   aperte (`gh issue list`) e, se l'issue è un task di un'epic (segno `<!-- catena:epic <n> -->`
   nel testo), il testo dell'epic. Risponde con il task, il tipo (`task` o `bug`), un titolo se
   serve, una nota o delle domande.
3. **Domande.** Se l'agente ha domande, falle all'utente tutte insieme e rilancia l'analisi
   con le risposte.
4. **Mostra.** Fai vedere all'utente il task e la nota. Le correzioni le applichi tu.
5. **Scrivi su GitHub, con il suo via.** Per un'issue esistente sostituisci il testo
   (`gh issue edit <n> --body-file`), tenendo in fondo la richiesta di prima sotto il titolo
   «Richiesta originale», e metti l'etichetta del tipo. Per una richiesta nuova apri l'issue
   (`gh issue create`) con l'etichetta del tipo. Se l'etichetta non esiste nel repository,
   lasciala stare.

Non mettere `vai` e non togliere etichette: il via allo sviluppo lo dà il proprietario, con
`vai` su GitHub o con `/catena:issue <n>` in sessione.
