---
name: catena
description: Sviluppa in sessione locale una issue come farebbe la catena su GitHub (stesse istruzioni, stessi controlli) e apre la pull request, che poi si unisce da sola. Usala quando l'utente chiede "/catena", "fai girare la catena qui", "sviluppa la issue #n in locale". Non per modifiche in corsia diretta decise in sessione: quelle le fai direttamente.
---

# La catena in sessione locale

Su GitHub la catena è un agente solo che porta un'issue fino alla pull request
(`.catena/LEGGIMI.md`). Qui quel lavoro lo fai tu, in sessione, con le stesse istruzioni. Serve
quando il proprietario vuole seguire il lavoro da vicino o la catena su GitHub è ferma.

Valgono le regole di `CLAUDE.md`: mai in `master`, niente e2e, niente verifiche
dell'interfaccia. L'etichetta `vai` non la metti: farebbe partire anche la catena su GitHub.

1. **Prepara.** `git status` pulito e `develop` aggiornato, altrimenti fermati. Leggi l'issue con
   i commenti (`gh issue view <n> --comments`) e, se c'è, la descrizione della milestone.
2. **Ramo.** `catena/<n>`. La base è `epic/<e>` se l'issue è un task di un'epic (nel testo c'è
   `<!-- catena:epic <e> -->`; con `Ramo: develop` nel testo dell'epic la base è `develop`),
   `milestone/<m>` se sta in una milestone, altrimenti `develop`. Un ramo di base che manca si
   crea da `develop`.
3. **Sviluppo.** Segui le istruzioni dell'agente `catena-sviluppo`
   (`.claude/agents/catena-sviluppo.md`): piano, codice, test, documentazione. Le scelte
   tecniche sono tue; le domande di dominio o di prodotto le fai al proprietario in chat, tutte
   insieme.
4. **Controlli.** La suite completa nel container (`CLAUDE.md`, sezione Comandi) finché è verde.
5. **Revisione.** Lancia l'agente `catena-revisione` come sottoagente (non ha visto il lavoro):
   gli dai il numero dell'issue e la base, rilegge il diff e corregge ciò che trova. Poi di nuovo
   i controlli.
6. **Consegna.** Un commit solo (`feat: <titolo> (#<n>)`), push, pull request verso la base con
   le etichette `task` e `catena` e nel corpo `Refs #<n>`. Sull'issue lascia un commento che
   finisce con `<!-- catena:consegna -->`: senza quel segno l'unione non la considera pronta.

Da qui in poi fa la catena su GitHub: a verifica verde unisce, sistema l'issue e, in una
milestone, manda avanti il task dopo. Se la verifica è rossa, correggi tu sul ramo e rimetti il
commento di consegna.
