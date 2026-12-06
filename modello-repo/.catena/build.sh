#!/bin/bash
# Costruisce le immagini in locale (sul runner, senza push). Su stdout una riga per immagine,
# `<servizio> <immagine locale>`; il resto dell'output va su stderr. Facoltativo: senza questo
# file la catena non costruisce immagini. La versione da scrivere nelle immagini è in
# $VERSIONE (x.y.z, o develop-<commit> per lo staging). Di esempio, da adattare.
set -euo pipefail

# docker build --build-arg APP_VERSION="$VERSIONE" -t app:locale app >&2
# echo "app app:locale"
