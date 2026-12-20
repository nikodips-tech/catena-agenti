# Ordini

Prefisso `ORD` · prossima regola: `ORD-6`

## Scopo

Come un cliente compra: dal carrello all'ordine confermato, fino alla consegna o
all'annullamento. Il pagamento è in `pagamenti.md`.

## Glossario

| Termine | In codice | Significato |
|---|---|---|
| Ordine | `Order` | Gli articoli comprati da un cliente in una volta, con indirizzo e totale |
| Riga | `OrderLine` | Un articolo dell'ordine con la sua quantità e il prezzo del momento |
| Annullamento | `cancel` | L'ordine non si spedisce più e il cliente viene rimborsato |

## Regole

- **ORD-1** Un ordine ha almeno una riga, e ogni riga una quantità da 1 a 99.
- **ORD-2** Il prezzo di una riga è quello dell'articolo alla conferma: se il catalogo cambia
  dopo, l'ordine non cambia.
- **ORD-4** Il cliente annulla un ordine finché non è spedito; dopo, solo l'assistenza.
- **ORD-5** Il totale è la somma delle righe più la spedizione, che è gratuita da 50 € in su.

## Fuori ambito

- Ordini modificati dopo la conferma: si annulla e se ne fa un altro.
- Spedizione in più indirizzi per lo stesso ordine.
