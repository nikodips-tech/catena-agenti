# Esempio di pull request in corsia diretta (da una sessione di Claude Code)

Ramo: `diretta/pulsante-vota-primario` → `develop`
Titolo: `fix: pulsante Vota con la variante primaria`
Etichette: `task`, `unione-automatica`

Corpo:

```
Corsia: diretta
Motivo: richiesta chiusa (decisa in sessione), un solo file, verificabile dalla CI, nessuna area delicata.

## Cosa cambia
Il pulsante "Vota" in `app/app/components/SerataVoto.vue` usa `variant="primary"` come gli altri pulsanti primari.

## Come verificare
Lint, tipi e test esistenti (nessun test nuovo: non cambia comportamento).
```

Cosa succede dopo, senza altri interventi: la verifica parte (la PR l'ha aperta il
proprietario, non un token di Actions); a verifica verde il job `unione` di `catena.yml` fa lo
squash con il titolo della PR (ha già il prefisso) e il suo numero, cancella il ramo e, se lo
staging automatico è acceso, lo aggiorna. Al primo rosso si rilanciano i soli job falliti; se la
verifica è rossa anche la seconda volta, o c'è un conflitto, arriva solo un commento: non parte
nessun agente.

Se la PR nasce da una issue, nel corpo va `Refs #n` (mai `Closes`): all'unione l'issue riceve
`in-develop` e la chiude il rilascio.

Senza `unione-automatica`, la PR resta aperta finché il proprietario non la unisce: è il modo
di dire "voglio guardarla prima".

Per un hotfix: ramo `hotfix/x.y.z` da `master` (la versione che uscirà), PR verso `master`,
etichetta `hotfix`, **senza** `unione-automatica`: in master si entra solo dopo l'approvazione
del proprietario (`docs/rilascio.md`).
