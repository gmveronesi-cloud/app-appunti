# Motore grafico proprio e app «Tester» — specifica (26/12/2026, approvata da Cristina)

## Risposte di Cristina
- Priorità: forma e bellezza del tratto («grafica personalizzabile ma fedele»). Riferimento: GoodNotes.
- Apple Pencil USB-C (inclinazione sì, pressione no). Mano destra. Corsivo fitto e piccolo, stampatello, note a margine, schemi/frecce.
- Stilografica: spessore da velocità e inclinazione, punte assottigliate. Nessuna lisciatura (fedele). Anticipo della punta acceso/spento.
- Evidenziatore come quello attuale. Gomma intera o parziale (interruttore). Lazo (sposta, ridimensiona).
- Colori e spessori dell'app attuale. Dita: scorrono/ingrandiscono; interruttore per scrivere col dito; tocco con due dita = annulla.
- Fogli bianco/righe/quadretti/puntini (PDF dopo). Zoom sempre variabile. Confronto a schermo diviso: Apple a sinistra, nostro a destra.
- Traguardo per entrare nell'app principale: piace almeno quanto GoodNotes e usato alcuni giorni senza problemi.

## Architettura (`Tester.swiftpm`, bundle `it.cristina.tester`)
- `Motore/Geometria.swift`: UNICA formula. Da campioni (posizione, tempo, velocità sullo schermo, inclinazione) a poligoni convessi.
  Schermo (Metal) e PDF usano gli stessi poligoni.
- Posizioni mai corrette (Catmull-Rom passa per tutti i punti); si filtra solo la velocità che decide lo spessore.
- Evidenziatore: fusione «moltiplica», una sola passata per tratto (stencil sullo schermo, un solo riempimento nel PDF).
- Compilazione: `.github/workflows/tester.yml` (prova della geometria, simulatore con tratti di esempio), esito sul ramo `esiti-tester`;
  IPA con `pacchetto-tester.yml` (solo a mano) sul ramo `ipa-tester`.
