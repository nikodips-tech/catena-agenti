# Verifica e rilascio

Gli script che usano `verifica.yml` e `rilascio.yml`: controlli delle pull request, immagini,
release, staging, tag e produzione. Niente Claude.

Vengono dalla v3 di `nikodips-tech/catena-agenti` (tag `v3`, commit `4c37f0e`), copiati senza
modifiche: così il progetto non dipende da un altro repository. La disposizione delle cartelle è quella d'origine perché gli script si cercano tra
loro con percorsi relativi (`scripts/comune.sh`, `piattaforme/github/adattatore.sh`).

`scripts/comune.sh` e `piattaforme/github/adattatore.sh` contengono anche funzioni della catena
di agenti di prima, che qui non servono più: si possono sfoltire, con calma, dopo un rilascio
andato bene con questi file.

Come funziona il rilascio: `docs/rilascio.md` di catena-agenti. La catena di agenti sta in `.catena/motore/`.
