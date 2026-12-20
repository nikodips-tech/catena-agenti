# Regole di dominio

Come si comporta il sistema, area per area, in regole numerate. Le leggono l'analisi (per dire
cosa cambia), lo sviluppo (per scrivere il codice e aggiornarle) e la revisione (per
controllare che codice e regole dicano la stessa cosa).

## Convenzioni

- **Un file per area** (`ordini.md`, `pagamenti.md`), con un prefisso di tre lettere maiuscole
  scritto in cima e unico nel progetto. `ordini.md` è un esempio della forma (le manca `ORD-3`:
  è una regola tolta).
- **Sezioni**, in quest'ordine: Scopo, Glossario, Regole, Fuori ambito.
- **ID fisso**: ogni regola ha il prefisso dell'area e un numero (`ORD-3`). Non si rinumera e
  non si riusa: una regola tolta lascia il buco. La nuova prende il numero scritto in cima
  («prossima regola»), che poi sale di uno.
- **Una regola, un comportamento**: una o due frasi che un test può verificare. Se cambia, si
  riscrive al suo posto e tiene l'ID.
- **Al presente**: si scrive com'è il sistema adesso. Niente «prima», «d'ora in poi», date o
  numeri di issue: la cronaca la tiene git; le decisioni di prodotto e il loro perché stanno
  in `docs/prodotto/decisioni.md`.
- **Glossario**: le parole proprie dell'area. Quelle di tutto il prodotto stanno in
  `docs/prodotto/glossario.md`.
- **Fuori ambito**: ciò che il sistema non fa apposta, perché nessuno lo chieda come un buco.
- Issue, pull request, test e codice citano una regola con il suo ID.
