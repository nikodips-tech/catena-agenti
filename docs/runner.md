# Il runner

Tutti i job della catena girano su `ubuntu-24.04` di GitHub, salvo che il repository del
progetto abbia la variabile di Actions `CATENA_RUNNER`: le etichette del runner, in JSON.

```bash
gh variable set CATENA_RUNNER --body '["self-hosted","catena"]'   # runner proprio
gh variable delete CATENA_RUNNER                                  # di nuovo GitHub
```

I tre file del progetto non cambiano. I job propri del progetto (e2e, mobile…) scelgono il
runner da soli.

## Il runner di deploy

`deploy.sh` (staging e produzione) ha le chiavi dell'ambiente e di solito deve raggiungere la
macchina di destinazione. La variabile `CATENA_RUNNER_DEPLOY`, con lo stesso formato, sceglie un
runner solo per quei job; se manca vale `CATENA_RUNNER`, e se manca anche quella
`ubuntu-24.04`. Costruzione, verifica e pubblicazione restano su `CATENA_RUNNER`.

```bash
gh variable set CATENA_RUNNER_DEPLOY --body '["self-hosted","deploy"]'
```

## Cosa deve avere un runner proprio

- **Un ambiente nuovo per ogni job** (runner `--ephemeral` o JIT, in un container o in una
  VM buttati alla fine). Sullo stesso runner girano il codice delle PR e degli agenti e,
  dopo, job con token in scrittura: un runner che resta tra un job e l'altro può lasciare
  qualcosa al job dopo. Vale anche per quello di deploy, che ha le chiavi: lì gira solo codice
  già rivisto (develop o master).
- **Docker** dentro l'ambiente del job, senza accesso al Docker della macchina: i controlli
  girano in `docker run` (`scripts/controlli.sh`), `build.sh` costruisce le immagini,
  `servizi` usa `docker compose`, la pubblicazione usa `buildx`.
- **Runner Actions 2.334 o più recente**: i workflow scaricano la catena dal proprio commit
  (`job.workflow_sha`); con un runner più vecchio il checkout della catena fallisce.
- `git`, `gh`, `jq`, `curl`, `node` e `npm` (con un prefisso globale scrivibile: il passo
  Claude Code fa `npm install -g`), GNU `grep` (con `-P`), `coreutils`.
- Uscita verso GitHub, ghcr.io, il registry delle dipendenze e l'API di Anthropic.
