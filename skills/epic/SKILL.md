---
name: epic
description: Scrive un'epic, cioè un obiettivo grande diviso in task ordinati come caselle, e la apre come issue di GitHub per la catena di agenti. Usala quando l'utente chiede "/catena:epic", "dividi questo lavoro in task", "prepara un'epic per …".
argument-hint: <l'obiettivo in poche righe>
---

# Scrivere un'epic

Obiettivo: **$ARGUMENTS**. Se è vuoto chiedilo e fermati.

Un'epic è un'issue con l'etichetta `epic`: l'obiettivo e l'elenco dei task come caselle, in
ordine, solo i titoli. Il dettaglio di ogni task lo scrive la catena quando tocca a lui,
guardando cosa hanno lasciato quelli di prima: tu non lo scrivi. Come la catena la porta
avanti è in `.catena/LEGGIMI.md` del progetto, sezione «Le epic» (o in
`${CLAUDE_PLUGIN_ROOT}/modello-repo/.catena/LEGGIMI.md`).

1. **Capisci.** Leggi i documenti del progetto che l'obiettivo tocca e, quanto basta, il
   codice: cosa esiste già e cosa manca. Per una ricerca larga usa un sottoagente `Explore`.
   Le domande di dominio o di prodotto falle all'utente tutte insieme, prima di dividere.
2. **Dividi.** Ogni task è una sessione di lavoro e una pull request: si consegna e si
   verifica da solo, e lascia il progetto funzionante. In ordine di dipendenza (dati, poi
   logica, poi interfaccia). Di solito da tre a otto: se ne servono di più proponi due epic.
   Un titolo per task che dice cosa si fa, con una frase in più solo se serve a non
   confonderlo con quello accanto.
3. **Scrivi** il testo così:

   ```
   ## Obiettivo
   Cosa deve esserci alla fine, e per chi. Decisioni già prese, cose da non fare, documenti
   da leggere.

   ## Task
   - [ ] Primo task
   - [ ] Secondo task
   ```

   I task entrano nel ramo `epic/<numero>` e alla fine in `develop` con una pull request sola.
   Se l'utente li vuole in `develop` uno alla volta, aggiungi in fondo la riga `Ramo: develop`.
4. **Mostra** l'epic all'utente e applica le sue correzioni.
5. **Apri l'issue, con il suo via**: `gh issue create` con l'etichetta `epic`.

Non mettere `vai`: lo mette il proprietario sull'epic, non sui task. Se il progetto non ha la
catena (`.catena/motore/` manca) dillo: l'epic resta un elenco da portare avanti a mano, un
task alla volta con `/catena:issue`, oppure si installa la catena con `/catena:installa`.
