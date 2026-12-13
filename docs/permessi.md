# Permessi: chi deve poter fare cosa

## Il modello

| Chi | Deve poter | Non deve poter |
|---|---|---|
| **Claude** (passo «Agente» dei job `lavoro` e `analisi`) | leggere e scrivere il checkout, usare git in locale, la rete e il container dei controlli (`esegui.sh`, `controlli.sh`) | vedere token di GitHub o segreti (nel suo ambiente c'è solo il token di Claude), fare push, aprire o unire pull request |
| **Script con il token di Actions** | leggere e scrivere issue, etichette, commenti; creare il ramo di una milestone; mettere sul ramo `catena/<n>` un lavoro a metà; avviare il passo dopo (`workflow_dispatch`) | push su `develop` e `master`; aprire e unire pull request (lo fa l'App) |
| **Script con il token dell'App** | il push che fa partire la verifica, aprire le pull request, unirle in `develop` o nel ramo di una milestone e, dopo l'approvazione del proprietario, in `master`; release, tag e riporto | scrivere in `.github/workflows/` (salvo che l'App abbia il permesso Workflows) |
| **Proprietario** | mettere `vai` e `analisi`, rispondere alle domande, approvare le pull request di release e di hotfix (è il suo via al rilascio), cambiare `.github/`, `.catena/`, `CLAUDE.md`, `.claude/` | — |

Il proprietario è l'account che possiede il repository (`github.repository_owner`): `catena.yml`
fa partire un lavoro o un'analisi solo se l'etichetta o il commento vengono da lui.

L'agente lavora in un checkout senza credenziali (`persist-credentials: false`). Il token
dell'App nasce dopo il passo dell'agente, nello stesso job: l'agente non lo vede mai. Push,
pull request e unioni li fanno gli script, dopo.

Perché due identità: su GitHub gli eventi causati dal token automatico di un job **non fanno
partire altri workflow**, per evitare cicli. Una pull request aperta o un push fatto con il
token di Actions non avviano la verifica, e un merge non avvia release e staging. Serve una
seconda identità, l'App. Fa eccezione l'avvio a mano di un workflow (`workflow_dispatch`): è
così che la catena, con il token di Actions, lancia il passo dopo e la guardia.

## Cosa serve in ogni repository

Lo controlla l'installazione (`prompt/installazione.md`, passo A) con l'account del
proprietario.

| Cosa | Dove | Nome |
|---|---|---|
| Token di Claude | Settings → Secrets → Actions | `CLAUDE_CODE_OAUTH_TOKEN` |
| App installata | Settings → GitHub Apps | una GitHub App tua (per esempio `<account>-agenti`) installata sul repository, con Contents, Pull requests e Issues in scrittura. Workflows in scrittura solo se vuoi `workflow_modificabili: si` |
| Environment | Settings → Environments | `agenti`, deployment branch policy: `develop` **e** `master` (catena e release girano su develop, il tag su master) |
| Variabile dell'environment | nell'environment `agenti` | `AGENTI_CLIENT_ID` |
| Segreto dell'environment | nell'environment `agenti` | `AGENTI_APP_KEY` (chiave privata PEM) |
| Auto-merge | Settings → General → Pull Requests | "Allow auto-merge": lo usa il riporto di master in develop dopo un tag |
| Runner (facoltativo) | Settings → Variables → Actions | `CATENA_RUNNER`, `CATENA_RUNNER_DEPLOY` (`docs/runner.md`) |
| Staging (facoltativo) | Settings → Variables → Actions | `CATENA_STAGING` (`si` o `no`): vale al posto della chiave `staging` di `config.yml` |
| Nomi degli environment (facoltativi) | Settings → Variables → Actions | `CATENA_ENV_STAGING`, `CATENA_ENV_PRODUZIONE`: se il progetto ha già environment con altri nomi (es. `production`), senza ricrearli |
| Environment del deploy | Settings → Environments | `staging` e `produzione`, con le chiavi di `deploy.sh` (sotto) |
| File della catena | radice di `develop` | tutto `modello-repo/`: workflow, `.catena/`, `.claude/`, modelli di issue e di pull request, `CODEOWNERS`, `CLAUDE.md` |
| Etichette | Issues → Labels | sotto |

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
```
L'installazione della App sul repository la fa il proprietario dall'interfaccia della App
(Settings → Developer settings → GitHub Apps → la tua App → Install App → repository).

### Etichette

| Etichetta | Dove | Chi la mette |
|---|---|---|
| `vai` | issue | il proprietario: è il via. In una milestone già avviata la catena la mette al task dopo |
| `epic` | issue | il proprietario (o il modello di issue «Epic»): i task sono le caselle del testo, il `vai` va su di lei |
| `analisi` | issue | il proprietario (o il modello di issue «Da analizzare»): la catena riscrive l'issue in forma di task |
| `in-corso` | issue | la catena: ci sta lavorando, una alla volta |
| `domanda` | issue | la catena: aspetta una risposta del proprietario |
| `fermo` | issue | la catena: troppi lanci senza una pull request verde, o pull request chiusa senza unirla |
| `catena` | pull request | la catena, sulle pull request che apre |
| `task`, `bug`, `hotfix` | issue e pull request | i modelli di issue, l'analisi (`task` o `bug`), chi apre la pull request |
| `unione-automatica` | pull request | chi apre una pull request diretta verso `develop` (`docs/corsie.md`) |
| `in-develop` | issue | la catena: entrata in `develop`, la chiude il rilascio |

Le prime sette la catena le crea da sola al primo lancio (`etichette_crea` in
`.catena/motore/comune.sh`). Le altre si creano all'installazione:

```bash
for e in vai analisi epic in-corso domanda fermo catena task bug hotfix unione-automatica in-develop; do
  gh label create "$e" -R <owner>/<repo> 2> /dev/null || true
done
```

## Permessi dei job

`catena.yml` parte senza permessi (`permissions: {}`) e li dichiara job per job.

| Job | Permessi del token di Actions | Environment e altri token |
|---|---|---|
| `lavoro` | `contents: write`, `issues: write`, `pull-requests: write`, `actions: write`, `packages: read` (il `container` su ghcr.io) | `agenti`. Passo «Agente»: solo `CLAUDE_CODE_OAUTH_TOKEN`. Passo «Consegna»: token di Actions e dell'App |
| `analisi` | `contents: read`, `issues: write`, `actions: write` | `agenti`. Passo «Agente»: solo `CLAUDE_CODE_OAUTH_TOKEN`. Niente App |
| `unione` | `contents: read`, `issues: write`, `pull-requests: write`, `actions: write` | `agenti`, l'App per unire |
| `chiusa` | come `unione` | nessun environment, niente App: l'evento di una pull request non entra in `agenti` |
| `guardia` | come `unione` | `agenti`, l'App |
| `verifica` (`_verifica.yml`) | `contents: read`, `packages: read` | esegue il codice della pull request: nessun segreto |
| immagini (`build.sh`) | `contents: read` | nessun token che scrive, nessun segreto |
| pubblicazione, tag delle immagini | `contents: read`, `packages: write` | non eseguono niente del progetto |
| release, tag (`_rilascio.yml`) | — | `agenti`, l'App |
| `deploy.sh` | `contents: read` | environment `staging` o `produzione`, con i suoi segreti; non costruisce |

`verifica.yml` e `rilascio.yml` chiamano `_verifica.yml` e `_rilascio.yml` dello stesso
repository. Un workflow chiamato riceve i permessi di chi lo chiama e può solo ridurli: per
questo i due file danno in cima l'unione dei permessi, e ogni job li restringe.

All'approvazione di una release o di un hotfix `rilascio.yml` lancia la verifica con le
immagini. L'unione in `master` la fa poi il job `unione` di `catena.yml`, al `workflow_run` di
quella corsa: l'evento della review gira su `refs/pull/N/merge` e l'environment `agenti` non lo
ammette.

## Environment `staging` e `produzione`

Le chiavi di `deploy.sh` stanno solo qui, mai nei segreti del repository: un job le riceve solo
se passa dalle regole dell'environment. Le regole sono sui rami, non sui revisori (il via al
rilascio è già l'approvazione della pull request).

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

## Ruleset

Due ruleset, `develop` e `master` (`docs/esempi/ruleset-develop.json`,
`docs/esempi/ruleset-master.json`):
- cancellazione e force push vietati;
- pull request obbligatoria con 0 approvazioni (su `master` anche la review del code owner:
  l'approvazione del proprietario alla pull request di release la soddisfa, e l'App unisce dopo
  di lei senza bypass);
- in `master` solo merge commit (`allowed_merge_methods: ["merge"]`, `docs/rilascio.md`); in
  `develop` i metodi non si restringono: i task entrano con uno squash, il ramo di una
  milestone con un merge commit;
- un solo controllo obbligatorio, **`verifica / verifica`** (`docs/verifica.md`). Mai e2e. Un
  controllo che non esiste blocca ogni pull request per sempre: la pull request di release non
  lo ha finché il proprietario non approva, ed è voluto;
- bypass per il ruolo admin.

I rami `catena/<n>` e `milestone/<n>` non hanno regole: li scrivono solo la catena e l'App.

```bash
gh api -X POST repos/<owner>/<repo>/rulesets --input docs/esempi/ruleset-develop.json
gh api repos/<owner>/<repo>/rules/branches/develop        # verifica
```

## Errori tipici

| Sintomo | Causa | Rimedio |
|---|---|---|
| Un job della catena resta fermo o è rifiutato dall'environment | la policy dei rami di `agenti` non ha `develop` e `master` | aggiungere i due rami (comandi sopra) |
| Il passo del token dell'App fallisce | manca `AGENTI_CLIENT_ID` o `AGENTI_APP_KEY` nell'environment `agenti`, l'App non è installata sul repository o non ha un permesso che il workflow chiede | sistemare environment, installazione e permessi dell'App |
| Pull request aperta ma verifica ferma | è stata aperta o aggiornata con il token di Actions | pull request e push con l'App. Su una pull request della catena in lavorazione, se la verifica manca da un quarto d'ora la rilancia la guardia |
| Le modifiche ai workflow non sono nel ramo | l'App non può scrivere in `.github/workflows/` | sono nel testo della pull request, da applicare a mano; oppure permesso Workflows all'App e `workflow_modificabili: si` |
| Con `vai` non parte niente | l'etichetta non l'ha messa il proprietario, l'issue ha ancora `analisi`, o la catena lavora su un'altra issue (parte dopo, da sola) | vedere le esecuzioni del workflow **Catena** |
| Un workflow ricreato non parte | era stato disattivato: GitHub ricorda lo stato per percorso | `gh workflow enable <file>` quando il file è sul ramo predefinito |
