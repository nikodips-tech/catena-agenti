# Allineare un progetto v3 al modello della catena

Da eseguire nella cartella di un progetto che usa già la catena con `@v3`, quando la catena
cambia i file del modello (`modello-repo/`) che sono identici in tutti i progetti. Prima leggi
`<CARTELLA>/prompt/regole-sessione.md`. Il proprietario ha già autorizzato con questo prompt
le modifiche ai workflow: non serve chiedere di nuovo.

## 1. Controlli

- I workflow del progetto usano `nikodips-tech/catena-agenti/...@v3`. Se usano `@v2` o prima,
  fermati: serve `4-passa-a-v3.md`.
- Parti da `develop` aggiornato (`git pull`), con l'albero pulito.

## 2. I file identici

Copia così come sono, da `<CARTELLA>/modello-repo/` al progetto:

- `.github/workflows/sviluppo.yml`
- `.github/workflows/verifica.yml`
- `.github/workflows/rilascio.yml`

Se nel progetto uno di questi file ha righe che il modello non ha, non perderle in silenzio:
scrivile nel resoconto e chiedi al proprietario prima di unire.

Gli altri file del modello (`.catena/`, `CLAUDE.md`, `.claude/`) sono del progetto: non si
copiano. Confronta però `.claude/skills/` e `.claude/agents/` con il modello e scrivi nel
resoconto cosa è diverso, senza toccarli.

## 3. Pull request

Ramo `diretta/allinea-modello`, commit `chore: workflow allineati al modello della catena`,
PR verso `develop` con etichette `task` e `unione-automatica` e corpo:

```
Corsia: diretta. File del modello della catena (v3), identici in tutti i progetti.
```

La PR tocca solo `.github/`: la verifica passa in pochi secondi e l'unione è automatica.
Aspetta che sia unita, poi `git pull` su develop e cancella il ramo locale.

## 4. Cosa resta al proprietario

Niente da configurare per queste modifiche: ruleset, environment e variabili restano come
sono. Per le milestone (`docs/milestone.md` della catena) bastano questi file.

## Resoconto

Corto: i file cambiati, il numero della PR e se è unita, le righe del progetto che il modello
non aveva (se ce n'erano), le differenze in `.claude/`.
