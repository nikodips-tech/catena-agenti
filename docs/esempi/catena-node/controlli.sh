#!/bin/sh
# I controlli del progetto (Node, app in app/). La catena li lancia nel container di config.yml,
# con il repository in /lavoro: li usano l'agente e la verifica. Un verbo che il progetto non ha
# esce 0.
set -eu
cd app

case "${1:-tutto}" in
  installa) npm ci --no-audit --no-fund --silent ;;
  aggiorna) npm install --no-audit --no-fund ;;
  formatta) npx prettier --write . ;;
  lint) npm run -s lint -- --quiet && npm run -s format:check ;;
  tipi) npm run -s typecheck ;;
  test) npm test -s -- --reporter=dot ;;
  tutto) sh "$0" lint && sh "$0" tipi && sh "$0" test ;;
  *) ;;
esac
