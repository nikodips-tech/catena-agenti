---
name: issue
description: Sviluppa in sessione locale una issue di GitHub come farebbe la catena di agenti (piano, codice, test, controlli, revisione) e apre la pull request. Usala quando l'utente chiede "/catena:issue 12", "sviluppa la issue #12 con la catena", "fai girare la catena qui".
argument-hint: <numero dell'issue>
---

# Una issue, dalla richiesta alla pull request

Issue da sviluppare: **$ARGUMENTS**. Se manca il numero chiedilo e fermati.

Guarda prima se il progetto ha la catena installata (esiste `.catena/motore/`).

## Il progetto ha la catena

Segui la skill del progetto, `.claude/skills/catena/SKILL.md`: è la versione che il progetto ha
scelto e vince su questa. Se il file manca segui
`${CLAUDE_PLUGIN_ROOT}/modello-repo/.claude/skills/catena/SKILL.md`. Gli agenti sono quelli del
progetto (`catena-sviluppo`, `catena-revisione`).

## Il progetto non ha la catena

Fai lo stesso lavoro, senza la parte che su GitHub farebbe la catena. Leggi
`${CLAUDE_PLUGIN_ROOT}/modello-repo/.claude/skills/catena/SKILL.md` e seguilo con queste
differenze:

- **Base**: il ramo di sviluppo del progetto (`develop` se c'è, altrimenti il ramo predefinito).
  Mai lavorare direttamente sul ramo predefinito.
- **Istruzioni di sviluppo e revisione**: gli agenti di questo plugin, `catena:catena-sviluppo`
  e `catena:catena-revisione` (i testi sono in `${CLAUDE_PLUGIN_ROOT}/modello-repo/.claude/agents/`).
  Dove parlano di cartelle del contesto e degli esiti, il contesto è l'issue con i suoi
  commenti e l'esito è il lavoro sul ramo.
- **Controlli**: quelli che il progetto dichiara (`CLAUDE.md`, README, la CI in
  `.github/workflows/`): formattazione, lint, tipi, test. Se non riesci a capire quali sono,
  chiedilo una volta.
- **Consegna**: un commit, push, pull request verso la base con `Closes #<n>` nel corpo. Niente
  etichette della catena e niente commento di consegna: la pull request la unisce il
  proprietario.

Alla fine di' in una riga che la catena si può installare nel progetto con `/catena:installa`,
così le issue con `vai` si sviluppano da sole su GitHub.
