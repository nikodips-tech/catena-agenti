---
name: installa
description: Installa o aggiorna la catena di agenti (Claude Code su GitHub Actions) nel repository in cui è aperta la sessione, copiando il modello e adattando i file del progetto. Usala solo quando l'utente la chiede ("/catena:installa", "installa la catena in questo progetto", "aggiorna la catena dal modello").
argument-hint: "[nuovo | esistente | da-v3 | aggiorna]"
disable-model-invocation: true
---

# Installare la catena in questo progetto

La cartella della catena, quella che i prompt chiamano `<CARTELLA>`, è **`${CLAUDE_PLUGIN_ROOT}`**:
lì stanno i documenti (`docs/`), i prompt (`prompt/`) e i file da copiare (`modello-repo/`).
Si legge e non si modifica.

Richiesta dell'utente: «$ARGUMENTS» (può essere vuota).

1. Controlla che la sessione sia nella radice di un repository git con un remote su GitHub e
   che `gh` sia installato e autenticato (`gh auth status`). Se manca qualcosa dillo e fermati:
   non installare `gh` da solo.
2. Leggi `${CLAUDE_PLUGIN_ROOT}/prompt/regole-sessione.md`: vale per tutta la sessione.
3. Scegli il prompt. Se l'utente l'ha indicato usa quello; altrimenti guarda il repository:

   | Il progetto | Parola | Prompt |
   |---|---|---|
   | ha `.catena/motore/` | `aggiorna` | `prompt/4-aggiorna-dal-modello.md` |
   | ha workflow con `uses: …@v3` o `sviluppo.yml` della v3 | `da-v3` | `prompt/3-da-v3.md` |
   | ha `CLAUDE.md`, `.claude/`, workflow di Claude o di un altro metodo | `esistente` | `prompt/2-repo-esistente.md` |
   | non ha niente di Claude | `nuovo` | `prompt/1-repo-nuovo.md` |

   Di' in una riga quale hai scelto e perché. Il prompt 2 cancella l'impostazione precedente:
   prima di cancellare mostra l'elenco e aspetta il via.
4. Esegui quel prompt dall'inizio alla fine, compresi i documenti che chiede di leggere e, per
   i prompt 1 e 2, `prompt/installazione.md`.
5. Chiudi con il resoconto di `regole-sessione.md`, e con l'elenco di ciò che resta da fare
   all'utente (segreti, App di GitHub, approvazioni).

L'etichetta `vai` non la metti mai: la prova con una issue vera la fa il proprietario.
