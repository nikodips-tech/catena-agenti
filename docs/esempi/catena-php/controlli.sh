#!/bin/sh
# I controlli del progetto (Laravel, nella radice). La catena li lancia nel container di
# config.yml, con il repository in /lavoro; il database dei test lo avvia lei (`servizi`).
# Un verbo che il progetto non ha esce 0.
set -eu

case "${1:-tutto}" in
  installa) composer install --no-interaction --no-progress --prefer-dist --quiet ;;
  aggiorna) composer update --no-interaction --no-scripts --minimal-changes ;;
  formatta) vendor/bin/pint ;;
  lint) vendor/bin/pint --test ;;
  tipi) vendor/bin/phpstan analyse --no-progress --error-format=raw ;;
  test) vendor/bin/phpunit --no-progress ;;
  tutto) sh "$0" lint && sh "$0" tipi && sh "$0" test ;;
  *) ;;
esac
