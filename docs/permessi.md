# Permessi: chi deve poter fare cosa

## Il modello, indipendente dalla piattaforma

| Chi | Deve poter | Non deve poter |
|---|---|---|
| **Claude** (job agente) | leggere il checkout, scrivere file nel checkout, eseguire i comandi del progetto nel container (`esegui.sh`) e `controlli.sh`; il developer anche `rimuovi.sh` (cancella file normali del repo, mai protetti o e2e) | leggere issue, usare git/gh/rete, vedere token o segreti |
| **Script di esito** | leggere e scrivere issue, etichette, commenti; push sui rami `issue-*`; avviare il passo dopo | push su `develop`/`master`; unire PR |
| **Identità "App"** | aprire PR, push che fanno partire la verifica, unire PR in `develop` e, dopo l'approvazione del proprietario, in `master` | leggere o scrivere issue (non serve e così non lo fa nessuno per sbaglio) |
| **Proprietario** | mettere `auto` e `retrospective-approved`, rispondere alle domande, approvare le PR di release e di hotfix (è il suo OK al rilascio), cambiare `.github/`, `.catena/`, `CLAUDE.md`, `.claude/` | — |

Le dipendenze le cambia il developer, che non ha la rete: `controlli.sh aggiorna`
gira nel container dei controlli, con la rete, e scarica i pacchetti e riallinea il lock; la
raccolta lo rilancia se manifest o lock sono cambiati. Esegue anche gli script di installazione
dei pacchetti nuovi, prima della revisione, nel container che vede solo la cartella del progetto
e nessuna variabile del job. Claude stesso non ha rete. Dove il progetto lo permette,
`aggiorna` con `--ignore-scripts`. Il revisore giudica le dipendenze dal `manifest.diff`.

La retrospettiva (`applica`) è l'unica eccezione ai file protetti: dopo che il proprietario ha
messo `retrospective-approved` può modificare `CLAUDE.md`, `.claude/`, `.catena/config.yml`, `docs/` e
`README.md`, mai `.github/` né i file `.env`. Lo scarto di ciò che è fuori ambito lo fanno la
raccolta e, ricontrollando, lo script di esito. La sua pull request non si unisce da sola: la
unisce il proprietario dopo averla letta.

Perché due identità: su GitHub (e su quasi tutte le piattaforme) gli eventi causati dal token
automatico di un job **non fanno partire altri workflow**, per evitare cicli. La PR aperta e
il merge fatto con il token di Actions non avviano verifica, release e staging. Serve una seconda
identità, l'App.

## Realizzazione su GitHub

### Cosa serve in ogni repository

Lo verifica l'installazione (`prompt/installazione.md`, passo A) con l'account del
proprietario. Il preflight della catena ricontrolla a ogni avvio ciò che il token di Actions
può vedere: segreto di Claude, token della App, environment, configurazione, workflow della
tre file del progetto. L'auto-merge e, a seconda dei permessi, la policy dei rami li vede solo
un amministratore.

| Cosa | Dove | Nome |
|---|---|---|
| Token di Claude | Settings → Secrets → Actions | `CLAUDE_CODE_OAUTH_TOKEN` |
| App installata | Settings → GitHub Apps | la GitHub App della catena (una tua, per esempio `<account>-agenti`), con Contents e Pull requests in scrittura sul repo |
| Environment | Settings → Environments | `agenti`, deployment branch policy: `develop` **e** `master` (catena e release girano su develop, il tag su master) |
| Variabile dell'environment | nell'environment `agenti` | `AGENTI_CLIENT_ID` |
| Segreto dell'environment | nell'environment `agenti` | `AGENTI_APP_KEY` (chiave privata PEM) |
| Workflow possono aprire PR | Settings → Actions → General | "Allow GitHub Actions to create and approve pull requests" |
| Auto-merge | Settings → General → Pull Requests | "Allow auto-merge": lo usa il riporto di master in develop dopo un tag |
| Runner di deploy (facoltativo) | Settings → Variables → Actions | `CATENA_RUNNER_DEPLOY` (`docs/runner.md`) |
| Nomi degli environment (facoltativi) | Settings → Variables → Actions | `CATENA_ENV_STAGING`, `CATENA_ENV_PRODUZIONE`: se il progetto ha già environment con altri nomi (es. `production`), senza ricrearli |
| Environment del deploy | Settings → Environments | `staging` e `produzione`, con le chiavi di `deploy.sh` (sotto) |
| Configurazione | radice di `develop` | la cartella `.catena/` (`config.yml`, `controlli.sh`, e se serve `build.sh` e `deploy.sh`) |
| Workflow | `.github/workflows/` | `sviluppo.yml`, `verifica.yml`, `rilascio.yml` di `modello-repo/`, identici in tutti i progetti (il preflight segnala se differiscono) |
| Etichette | — | le crea il preflight (`preflight.sh etichette`) |
| Catena privata (facoltativo) | Secrets → Actions | `CATENA_TOKEN`: PAT in lettura sul repo della catena |

Comandi:
```bash
gh secret set CLAUDE_CODE_OAUTH_TOKEN -R <owner>/<repo>            # il valore lo incolla il proprietario
gh api -X PUT repos/<owner>/<repo>/environments/agenti \
  -F 'deployment_branch_policy[protected_branches]=false' \
  -F 'deployment_branch_policy[custom_branch_policies]=true'
gh api -X POST repos/<owner>/<repo>/environments/agenti/deployment-branch-policies -f name=develop -f type=branch
gh api -X POST repos/<owner>/<repo>/environments/agenti/deployment-branch-policies -f name=master -f type=branch
gh repo edit <owner>/<repo> --enable-auto-merge
gh variable set AGENTI_CLIENT_ID -e agenti -R <owner>/<repo> -b <client id>
gh secret set AGENTI_APP_KEY -e agenti -R <owner>/<repo> < chiave.pem
gh api -X PUT repos/<owner>/<repo>/actions/permissions/workflow \
  -f default_workflow_permissions=read -F can_approve_pull_request_reviews=true
```
L'installazione della App sul repository la fa il proprietario dall'interfaccia della App
(Settings → Developer settings → GitHub Apps → la tua App → Install App → repository).

### Permessi dei job

I workflow riutilizzabili ricevono i permessi del job che li chiama e possono solo ridurli:
per questo i tre file del progetto li dichiarano job per job. Dentro la catena:

| Job | Permessi | Token |
|---|---|---|
| `agente` | `contents: read`, `issues: read`, `packages: read` (il `container` su ghcr.io) | nessun `GH_TOKEN` nel passo di Claude |
| `esito`, `avvio`, `guardiano`, `pr-chiusa` | `contents: write` (solo esito e pr-chiusa), `issues: write`, `actions: write`, `pull-requests: write` | `github.token` |
| `chiusura`, `unione` | `issues: write`, `pull-requests: write`, environment `agenti` | `github.token` per le issue, App per PR, push e merge |
| `verifica` | `contents: read`, `packages: read` | `github.token` in sola lettura; esegue il codice della PR, nessun segreto |
| immagini (`build.sh`) | `contents: read` | nessun token che scrive, nessun segreto |
| pubblicazione, tag delle immagini | `contents: read`, `packages: write` | `github.token`; non eseguono niente del progetto |
| release, tag-master | environment `agenti` | l'App |
| `deploy.sh` | `contents: read`, environment `staging` o `produzione` | i segreti dell'environment; non costruisce |

All'approvazione `rilascio.yml` del progetto chiama direttamente la verifica; l'unione
(environment `agenti`, l'App) la fa poi `sviluppo.yml` al `workflow_run` della corsa, perché
l'evento della review gira su `refs/pull/N/merge` e l'environment non lo ammette. Per questo il file dà in cima l'unione dei permessi di tutti i
workflow della catena che chiama, e ogni job li restringe.

### Environment `staging` e `produzione`

Le chiavi di `deploy.sh` stanno solo qui, mai nei segreti del repository: un job le riceve solo
se passa dalle regole dell'environment. Le regole sono sui rami, non sui revisori (l'OK al
rilascio è già l'approvazione della PR).

| Environment | Deployment branch policy | Chi lo usa |
|---|---|---|
| `staging` | `develop` | lo staging a ogni push in develop e l'avvio a mano |
| `produzione` | `master` **e** i tag `x.y.z` (tipo `tag`, pattern `[0-9]*.[0-9]*.[0-9]*`) | il tag creato dalla catena e la produzione a mano |

```bash
gh api -X PUT repos/<owner>/<repo>/environments/produzione \
  -F 'deployment_branch_policy[protected_branches]=false' \
  -F 'deployment_branch_policy[custom_branch_policies]=true'
gh api -X POST repos/<owner>/<repo>/environments/produzione/deployment-branch-policies -f name=master -f type=branch
gh api -X POST repos/<owner>/<repo>/environments/produzione/deployment-branch-policies -f 'name=[0-9]*.[0-9]*.[0-9]*' -f type=tag
# staging: lo stesso, con il solo ramo develop
```

Cambiare environment e segreti è una decisione del proprietario, come i ruleset.

### Ruleset

Due ruleset, `develop` e `master` (`docs/esempi/ruleset-develop.json`,
`docs/esempi/ruleset-master.json`):
- cancellazione e force push vietati;
- PR obbligatoria con 0 approvazioni (su `master` anche la review del code owner: l'approvazione
  del proprietario alla PR di release la soddisfa, e l'App unisce dopo di lei senza bypass);
- in `master` solo merge commit (`allowed_merge_methods: ["merge"]`, `docs/rilascio.md`);
- un solo controllo obbligatorio, **`verifica / verifica`** (`docs/verifica.md`). Mai e2e. Un
  controllo che non esiste blocca ogni PR per sempre: la PR di release non lo ha finché il
  proprietario non approva, ed è voluto;
- bypass per il ruolo admin.

```bash
gh api -X POST repos/<owner>/<repo>/rulesets --input docs/esempi/ruleset-develop.json
gh api repos/<owner>/<repo>/rules/branches/develop        # verifica
```

### Tabella degli errori già visti

| Sintomo | Causa | Rimedio nella catena |
|---|---|---|
| L'agente non parte: "non-human actor" | la action rifiutava gli avvii fatti dal bot | la CLI al posto della action |
| "esito.json non trovato" | permesso di scrittura ristretto a un percorso | `esito.json` nella radice, Write libero in un job in sola lettura |
| "Non sono riuscito ad aprire la pull request" | il token della App non legge le issue | issue lette con il token di Actions |
| PR aperta ma verifica ferma | gli eventi del token di Actions non avviano workflow | PR, push e merge con l'App |
| Commit assente dalla release | titolo squash senza `feat:`/`fix:` | prefisso da `titolo_squash` |
| "Il developer non ha prodotto un risultato" | `bash -e` chiudeva il passo prima dello stato | controlli dentro `if …; then` |
| Tre fallimenti su `format:check` | file scritti dall'agente non formattati | formattazione di tutto il ramo prima dei controlli |
| "ha toccato file di test" | il developer cambiava test della base | liberi, con note e giudizio del revisore; ripristinati solo quelli che il revisore ha bloccato (`test_bloccati`) |
| Molti token del developer | output completo dei controlli | riassunto corto, log su file |
| In coda per minuti senza job | rallentamento di GitHub | il guardiano riparte; le annullate non scrivono |
| Passo in errore su `--remove-label` | etichetta cancellata | `pf_etichetta_togli` ignora l'assenza, il preflight le crea |
| Team leader in errore "Broken pipe" con più sotto-task | `crea_sottotask … \| head -1` con pipefail | i numeri su file, poi `head` |
| Team leader che non parte, "esito.json non trovato" con un ramo grande | `git diff \| head -c` con pipefail: SIGPIPE, `contesto.sh` esce con 141 | `limita` legge tutto l'input dopo il taglio; niente `head` o `grep -q` in fondo a una pipe con pipefail |
| Tipi rossi tre volte su un sotto-task che toglie file | il developer non poteva cancellare file della base | `rimuovi.sh` tra gli strumenti del developer |
| Catena non trovata al checkout | repo della catena privato | pubblico, oppure `CATENA_TOKEN` |
| Chiamata al workflow riutilizzabile rifiutata | accesso ai workflow del repo della catena | repo pubblico, oppure Settings → Actions → Access |
| Team leader "riformula" fermo dopo il commento di escalation, "not a git repository" | `git fetch` in `esito-team-leader.sh` prima di entrare nel checkout | `cd "$REPO_DIR"` prima dei comandi git; gli script che usano git entrano nel checkout in cima o con `ramo_checkout` |
| Sotto-task in escalation e poi `turn-human` dopo una dipendenza nuova, `npm ci` rosso | il developer, senza rete, scriveva il manifest ma non poteva aggiornare il lock | `aggiorna` (`controlli.sh aggiorna`, nel container con la rete) rigenera il lock; la raccolta lo rilancia se manifest o lock cambiano |
