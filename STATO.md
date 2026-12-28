# STATO DEL PROGETTO — App Appunti (da leggere all'inizio di ogni chat)

Aggiornato da Claude a ogni consegna. Tenere questo file CORTO (obiettivo: sotto 10 KB). I dettagli delle consegne
passate stanno in `docs/storico.md` (archivio: non rileggerlo, solo `grep` se serve il perché di una scelta).
Contesto generale e vincoli di design: istruzioni del Progetto e file `stato-e-metodo-app-appunti.md` nel Progetto.

## PUNTO DI RIPRESA (27/11/2026; aggiornato 18/12) — leggere subito dopo l'intestazione
Storico del 26–27/11 (il codice di oggi è nella sezione «SESSIONE DEL 19/12/2026» più sotto). Fino al 26/11 nessuna modifica di codice: solo prove su PDF generati da Claude in Python
(script in `prove/segnalino/`) e salvati da Cristina con Anteprima/Markup di File (iPadOS 27.2.1).

**DECISIONE (27/11): FILE UNICO CON STRATO «A SEGNALINI»** (sostituisce l'idea dei «due file»). Modello GoodNotes più un passo in più:
- Nel PDF i nostri elementi (tratti, foto, poi testi) sono DISEGNATI NELLA PAGINA come contenuto vero (linee/forme vettoriali, immagini): versione universale,
  nitida, identica ovunque, non modificabile da Anteprima o altri. Non annotazioni.
- Il blocco è racchiuso fra due testi invisibili (`3 Tr`, corpo 1): «APT-INIZIO v2 n<conteggio> p<pagina> D:<dati>» … «APT-FINE». In `D:` i dati per
  ricostruire tutto modificabile (zlib + base64).
- Riaprendo il PDF l'app trova i segnalini, controlla i conti, toglie il blocco dalla pagina e ricostruisce gli elementi modificabili (o almeno eliminabili).
  Se i conti non tornano: non tocca nulla, mostra tutto com'è e avvisa.
- I segni fatti in Anteprima restano annotazioni sue (`/Stamp` con `AAPL:AKExtras`, autore «Mobile User»): l'app li mostra e non li tocca.

**Esiti delle prove (Anteprima salva → Claude analizza il file):**
1. Etichette PDF (contenuto marcato `BDC/EMC`, Optional Content/livelli): ELIMINATE da Anteprima (riscrive tutta la pagina con Quartz). Le linee restano identiche.
2. Segnalini a testo invisibile (`3 Tr` e anche testo con `ca 0`): SOPRAVVIVONO, nell'ordine giusto; la grafica originale resta fuori dal blocco.
3. Stilografica come forma piena + dati nel segnalino (3,6 K caratteri): dati identici byte per byte. Foto JPEG 1600×1200 intera e ritagliata (clip):
   JPEG identico byte per byte (non ricompresso), ritaglio conservato con la parte nascosta, immagine salvata una sola volta.
4. Secondo salvataggio consecutivo: tutto ancora integro. Anteprima riscrive di nuovo il blocco cambiando SOLO la formattazione (a capo, `/Cs1 cs` ripetuti
   tolti) → il lettore deve interpretare gli OPERATORI, mai confrontare i byte del blocco.
5. Peso: cresce solo per lo strato di Anteprima (i suoi segni sono immagini + dati Apple: 241 KB → 649 KB → 1,17 MB); il nostro strato non cresce.
   Tratti come linee: ~60 KB contro 3,8 MB delle immagini attuali, 0,2 s.
Non verificato: Acrobat e altri programmi, reimport in GoodNotes, pagine molto piene (lunghezza massima del testo invisibile: valutare spezzarlo in più
segnalini «APT-D 1/n»), testi digitati dell'app nel blocco, PDF originali complessi (scansioni, moduli). Effetto collaterale: «APT» si trova cercando nel testo.

**Decisioni di Cristina sul resto (valide):** penne ed evidenziatori identici all'app (texture di matite/pennelli non importano; pressione non usata:
Pencil economica); evidenziatore disegnato PRIMA dell'inchiostro (il nero sotto il giallo resta nero) e negli incroci si scurisce pochissimo; opzione in
app «PDF senza annotazioni» (= togliere il blocco); se un file manca o è stato riscritto da fuori l'app avvisa e non si rompe; mai sovrascrivere in silenzio.

**Due binari di lavoro (deciso il 27/11):**
- **A — app principale:** sistema a segnalini, prima SOLO su documenti di prova. Vedi «Prossimi passi».
- **B — app «Tester» separata** per un motore grafico nostro (stessa formula per schermo e PDF → identità 100%, ricostruzione perfetta).
  Minima: pagina bianca, penna, stilografica, evidenziatore, colore, spessore, annulla, cancella tutto; «Esporta resoconto» (punti grezzi della Pencil,
  PDF generato, tempi) e «Importa impostazioni» (parametri del motore in un file mandato da Claude, senza nuovo IPA); confronto PencilKit/motore affiancati.
  DECISIONE DI CRISTINA (19/12): NON la via di mezzo (PencilKit per scrivere + motore nostro dopo). Quando si farà, un motore NOSTRO COMPLETO, efficiente e con la latenza
  più bassa possibile, anche per scrivere. Non ora: in futuro, quando lo chiede lei.
  Limite SideStore: 3 app attive (SideStore + Appunti + Tester).

**Altro in sospeso:** mostrare il commit installato in Impostazioni e nel rapporto (offerto, non approvato); verifiche iPad sulle consegne del 19/11;
foto a 8 bit (consegnata, NON verificata: serve una foto nuova in un documento nuovo).

## SESSIONE DEL 19/12/2026 — stato per ripartire (dettaglio e ragionamenti: `docs/storico.md`, sezione «Sessione del 19/12/2026»)
Ultimo commit di codice: 79d4627 (IPA 79d4627 consegnato, compila 0 errori). **Cristina ha provato TUTTO sull'iPad (19/12, ore 15:42) e funziona tutto.**
**Consegnato e VERIFICATO da Cristina (tutto «funziona»):**
1. Vassoio: X e condividi con area di tocco 44 pt.
2. Lazo su tratti vecchi: spostamento, ridimensionamento (anche molto piccolo: colore e visibilità), rotazione, spessore invariato, annulla e ripeti.
3. Vista doppia legata alla scheda (A|B → C → di nuovo A; uscita in Libreria e riapertura; chiusura e riapertura dell'app; cambio file a sinistra dal selettore).
4. Cambio strumento in un riquadro e scrittura immediata nell'altro (penna giusta al primo tratto).
5. Tastiera grande + Rinomina e Testo a tutto schermo (testo e Annulla/Salva in alto, tastiera in basso), tutto selezionato all'apertura, cursore, selezione, scorrimento, trascinamento del cursore tenendo premuto un tasto.
Nessun problema aperto sul codice. Le ricerche (PDF e selettore documento) usano ancora il campo finto della tastiera (scrive in fondo): estendere il campo vivo solo se Cristina lo chiede.
**19/12 pomeriggio — SELETTORE FILE RIDISEGNATO (commit 5658202, compila 0 errori, IPA 5658202 consegnato; DA VERIFICARE da Cristina sull'iPad):** proposta «A» scelta da Cristina (tela con le 3 proposte: claude.ai/artifact/PzEBDotUoSF9raG79RShNh). `Editor/SelettoreDocumento.swift`: Recenti = fascia orizzontale scorrevole di schede (7); sotto, elenco a tendina raccolte → sottoraccolte → cartelle → file, in un solo elenco; «Senza raccolta» per le cartelle di primo livello fuori da ogni raccolta (se non esistono raccolte le cartelle stanno a livello 0); tolto «Tutti i documenti»; tasto «chiudi tutte» accanto a «Cartelle». Memoria delle tendine: UserDefaults `selettoreTendineAperte` (chiavi `r:<idRaccolta>`, `f:<idRaccolta>|<percorso>`; una cartella in due raccolte ha tendina propria in ciascuna); al primo uso sono aperte le raccolte di primo livello. La ricerca per nome resta com'era.
**19/12 sera — ritocco (commit 5d11c53, IPA 5d11c53 consegnato; DA VERIFICARE):** parte alta in una sola riga (titolo, ricerca, Annulla); «Recenti» tornano colonna verticale a sinistra (righe sottili, TUTTI i file dal più recente, caricati scorrendo: `recentiOrdinati()`), cartelle a tendina a destra a tutta altezza (sotto 480 pt di larghezza: impilate); il tasto «chiudi tutte» è ora un interruttore: salva com'erano le tendine (`selettoreTendinePrimaDiChiudere`) e un secondo tocco le riapre come prima.
**Decisioni di Cristina del 19/12 (valide):** vista doppia per scheda con memoria lunga e salvata; niente apertura automatica dell'«ultimo file a lato»; tastiera a tutto schermo con testo in alto separato; nessuna copia di sicurezza automatica né copia dell'originale accanto al file; lavoro sulle pagine ruotate tolto dal piano; interruttore «Formato a segnalini per tutti i documenti» resta spento di default; binario B (Tester) solo con motore proprio completo, in futuro.
**Prossimi passi:** (a) aspettare nuove richieste o segnalazioni di Cristina (in caso di problema: rapporto «Diagnosi»); (b) punto 2 di «Prossimi passi» (più giri app↔Anteprima su «Segnalini», tratti a matita/pastello/acquerello, documento lungo); (c) in sospeso: mostrare il commit installato in Impostazioni e nel rapporto (offerto, non approvato).
**Metodo di lavoro valido anche per la prossima chat:** regola di chiusura «genero ipa?» (solo con «ok»/«vai» si genera: workflow `pacchetto.yml` con `workflow_dispatch` via API con header `Content-Type: application/json`, poi ramo `ipa`); esito compilazione sul ramo `esiti` (`git fetch origin +esiti:refs/remotes/origin/esiti`, `git show origin/esiti:riassunto.txt`, prima riga = commit); quando un problema non si capisce dal codice, chiedere il rapporto «Diagnosi» invece di tirare a indovinare.

## 28/12/2026 (sera) — larghezze e miniature (DA VERIFICARE su iPad)
- Causa del bianco attorno alle pagine aggiunte: `getDrawingTransform` non ingrandisce mai. Corretto in `paginaStandard`. Le pagine già salvate col bordo vanno eliminate e riaggiunte.
- `allaLarghezza`: porta una pagina alla larghezza comune insieme a tratti, foto, testi e collegamenti (apertura, «Aggiungi», incolla, pagina nuova, immagini). Escluse: ruotate con scritte, allargate, «giganti».
- Griglia pagine: celle tutte uguali (0,75), pagina centrata.
- Condivisione di più file (Files/Drive → icona app) non li aggiungeva: `Libreria/ArriviEsterni.swift` (scena `openURLContexts` + scansione cartelle Inbox). DA VERIFICARE su iPad; in diagnosi voci «arrivo».
- Pagina bianca nuova: proporzioni del formato (non della vicina), larghezza comune (segnalato da Cristina 28/12 dopo una foto).
- Tocco singolo col dito su punto libero = strumento scelto, rifatto torna indietro (`NotesModel+ToccoSingolo`, Impostazioni; spento di default). Cristina 28/12: nessun falso scatto, ma voleva il cambio immediato: tolte le attese (1 s dopo la Pencil, 0,12 s). Da verificare il palmo; alternativa concordata: tre dita.

## 28/12/2026 (pomeriggio) — DA VERIFICARE su iPad
- «Files annotati» e sfondi «Modelli creati da me»: scelta multipla. «Apri tutti» dopo condivisione: una scheda per file, davanti il primo.
- Tratti non disegnati finché non si scriveva+annullava: `forzaDisegno` dopo il caricamento (ipotesi: PencilKit non ridisegna; non riproducibile qui).
- Annulla dopo spostamento toglieva l'ultimo tratto: PencilKit avvisava del tratto dopo la fine e il passo restava aperto. Ora dal codice si usa `imposta(_:su:)`.
- Ricerca PDF: scorrimento esplicito fino alla parola (`RicercaPDF.porta`), risultato corrente arancione.

## 28/12/2026 — inserimento di più elementi insieme (DA VERIFICARE su iPad)
Causa: trascina/incolla usavano un solo «posto» (`fileTrascinato`): di più file ne restava uno; i selettori file nell'Editor permettevano un solo file; più immagini sul foglio si sovrapponevano.
Ora: selezione multipla in «Da Files»/«Aggiungi da file»; trascina e incolla raccolgono tutto (`Lotto` in MenuTenuto); SceltaPagine mostra le pagine di tutti i file (un solo annulla); più immagini a griglia;
condivisione: file omonimi diversi conservati, arrivi tardivi ripresentati. Restano a scelta singola di proposito: «Files annotati», sfondo modello pagina. «Apri ora» dopo la condivisione apre solo il primo.

## SESSIONE DEL 26/12/2026 — BINARIO B AVVIATO (app «Tester»)
Specifica approvata da Cristina e sue risposte: `docs/motore-tester.md`. Codice in `Tester.swiftpm` (bundle `it.cristina.tester`), motore proprio Metal + PDF con la stessa geometria.
Prima versione: compila, prove di geometria OK, schermata nel simulatore vista (evidenziatore a scalpello quasi uguale ad Apple). NON ancora provata sull'iPad.
Workflow: `tester.yml` (ramo `esiti-tester`; se manca il runner arm64 rilanciare), IPA `pacchetto-tester.yml` (workflow_dispatch) → ramo `ipa-tester`, file `Tester.ipa`.
Da tarare sul «Esporta resoconto» di Cristina (contiene anche larghezze e punti dei tratti Apple): spessori di stilografica e linea netta (nella demo Apple risultano più larghi,
ma la demo non è affidabile per gli spessori). Non fatto: PDF di sfondo, raddrizzamento forme.

## Come si lavora (metodo in vigore)
- Repository `gmveronesi-cloud/app-appunti`, **pubblico** (scelta di Cristina, confermata il 04/10/2026: vantaggio, minuti di compilazione gratuiti; nessun dato personale né chiave nel repository, da non inserirne mai).
  Se non è collegato alla sessione: `list_repos` → `add_repo` (access push) → clone → `register_repo_root`. Lo fa Claude, non Cristina.
- Il progetto è `Appunti.swiftpm` (una vista per file). Claude modifica i file e fa push su `main`.
- A ogni push che tocca codice, GitHub Actions (`.github/workflows/compila.yml`, macOS, Xcode più recente: 26.6) compila per
  simulatore iPad. Non parte per modifiche a `*.md`, `docs/`, `prove/`. La schermata nel simulatore si scatta solo con
  «Run workflow» a mano o con `[schermata]` nel messaggio del commit. Raggruppare più modifiche per ogni push.
- Esito: i log grezzi di GitHub NON sono raggiungibili (host bloccato dal proxy: non aggirare). Il workflow scrive
  `riassunto.txt`, `build.log` (ed eventualmente `avvio.png`) sul ramo `esiti`:
  `git fetch origin +esiti:refs/remotes/origin/esiti` (con il `+`: il ramo viene riscritto ogni volta), poi `git show origin/esiti:riassunto.txt`
  (mai checkout nella working tree). La prima riga riporta il commit compilato: controllare che sia quello appena inviato.
  Stato del run: API `api.github.com/repos/gmveronesi-cloud/app-appunti/actions/runs?head_sha=<sha>` con `$GH_TOKEN`.
- Claude corregge gli errori di compilazione da solo prima di dire a Cristina di provare.
- Cristina prova SOLO con l'IPA (`Appunti.ipa`) installato con SideStore (Apple ID gratuito: rinnovo ogni 7 giorni, massimo 3 app attive).
  Swift Playgrounds NON si usa più (deciso il 27/11/2026). Il progetto resta in formato `Appunti.swiftpm`.
- Ogni consegna: due righe su cosa è cambiato e cosa provare; nessuna spiegazione del codice.
- Cristina non è sviluppatrice: passi uno alla volta, italiano semplice, dire sempre cosa non si può verificare.
- **REGOLA DI CHIUSURA (18/11/2026, deciso da Cristina)**: come ULTIMO passaggio di ogni richiesta Claude chiede soltanto «genero ipa?». Se Cristina risponde «ok»,
  Claude genera il file `Appunti.ipa` e lo consegna IN CHAT come allegato (`SendUserFile`), NON come link che rimanda a Safari. Metodo: lanciare il workflow
  «Pacchetto iPad» (`pacchetto.yml`, se serve con `runner=macos-15-intel`) sul commit appena compilato senza errori, attendere la fine, poi scaricare il ramo `ipa`
  con git (`git fetch origin +ipa:refs/remotes/origin/ipa`, poi `git show origin/ipa:Appunti.ipa > /home/claude/Appunti.ipa`; l'host raw di GitHub può essere bloccato dal proxy: non aggirare)
  e inviare il file. Dire il commit di provenienza e il peso. Senza «ok» non si genera nessun IPA. Se il file non si può consegnare, dirlo chiaramente (non ripiegare in silenzio sul link).
- **REGOLE SUI FILE DELL'UTENTE (18/11/2026, valgono per ogni modifica)**:
  1. **Nessuna modifica irreversibile sui file di Cristina** (PDF, quaderni, immagini, modelli): ogni scrittura deve poter essere annullata o recuperata. Quindi: mai sovrascrivere senza verifica
     (come già fanno `PDFCompatta`/`PDFAggiunta`: controllo strutturale e ritorno al file com'era se qualcosa non torna), scrittura atomica, dati originali conservati (`AptDati`, foto originali nascoste),
     operazioni sul documento annullabili, e nessun cancellamento definitivo senza conferma esplicita. In dubbio: conservare l'originale e chiedere.
  2. **Peso minimo e file ottimizzati**: ogni nuova funzione deve far pesare il meno possibile i file (niente dati duplicati o scarti in coda, immagini e tratti nel formato più compatto SENZA perdere qualità
     visibile né modificabilità: compressione senza perdita, PNG/JPEG ottimizzati, riuso degli oggetti) e ottimizzarli (compattazione, `alleggerisciImmagini`). Prima di consegnare, controllare l'effetto sul peso di un file
     (menu del titolo → «Peso») e dirlo a Cristina insieme a cosa provare.


## Cosa non si può verificare da qui
Pencil, PencilKit, salvataggio su iCloud, selettore cartelle, fotocamera, notifiche, resa reale dell'interfaccia su iPadOS 27 (il runner ha SDK 26.5):
solo sull'iPad di Cristina. La compilazione controlla solo che il codice compili.

## Struttura del codice (`Appunti.swiftpm`, ~8500 righe)
Le classi grandi sono divise in estensioni `Nome+Parte.swift`: per cercare una funzione usare grep.
- `MyApp.swift` — ingresso. `Tema/Tema.swift` — `AptTema` e componenti grafici (`AptIcona`, `AptLinea`, `aptBarra`, `aptPannello`, stili pulsante).
- `Libreria/` — Libreria su cartelle reali di iCloud Drive: `AptStore` (stato) + `AptStore+Ordine` (ordinamento, barra laterale, selezione), `+Cartelle`, `+Importa` (nuovi documenti, importazioni, esportazione), `+Raccolte` (raccolte e drag & drop);
  `Modelli`, `FileSystem`, `Contenuto`, `Elementi`, `BarraLaterale`, `Fogli`, `Miniature`, `Utilita`, `LibreriaView`.
- `Editor/` — `NotesModel` (strumenti) + `+Gesti`, `+Documento` (apertura, tele, lettura tratti, aggiungi pagine), `+Salvataggio`; `EditorView`, `BarraStrumenti`, `Strumenti`, `ImpostazioniEditor`, `PDFKitView`, `PaginaTela`,
  `RicercaPDF`, `Lazo` + `+Selezione`, `+Contorno`, `+Menu`; `Forme`, `Testo`, `Immagine` + `+Cornice`, `+Gesto`, `+Menu`; `Sorgenti`, `Cattura`, `Vassoio`, `Orologio`;
  `NotesModel+Pagina` (vista, estensione, vai a pagina), `PannelloPagina` (menu estendi e finestra `···`), `VistaDoppia` (pezzi della schermata divisa),
  `NotesModel+Quaderno` (quaderno, nuova pagina, scorrimento oltre la fine, presentazione pagina Modelli), `PaginaModelli`, `ModelliArchivio`, `RitagliaModello`.
- `Tastiera/TastieraApp.swift` — tastiera nostra (nata perché Swift Playgrounds non mostrava la tastiera di sistema; da riverificare nell'IPA).
- `docs/` — `formato-segnalini.md` (progetto del nuovo salvataggio), `mockup-editor.html` (decisioni dell'Editor, fonte di design), `stile-grafico.md` e `.html` (regole grafiche), `storico.md` (archivio).
- `prove/segnalino/` — script Python delle prove del 26–27/11 (PDF a segnalini, controllo dopo Anteprima). `prove/` — prove di fattibilità Swift (tratti, immagine) già adottate nel codice; non compilate dal workflow. Tenute come riferimento.
- Stored properties delle classi divise restano nel file principale (le estensioni non possono averne): una nuova proprietà va nel file principale della classe.

## Scelte tecniche da ricordare (valgono per ogni modifica)
- **Salvataggio nel PDF (formato ATTUALE, da sostituire col formato a segnalini: vedi PUNTO DI RIPRESA)**: ogni pagina riceve annotazioni visibili in ogni lettore (ink `AptTratto`, stamp per le immagini, freeText `AptTesto`) PIÙ un'annotazione
  nascosta con i dati modificabili (`/AptDati` = PKDrawing in base64; immagini con `/AptInfo`). All'apertura le annotazioni dell'app vengono tolte dal documento
  in memoria e tutto torna modificabile. Si salva con Salva, o da solo se ci sono modifiche, al cambio/chiusura scheda e uscendo in Libreria.
- **Risoluzione tele**: la tela PencilKit di ogni pagina è `NotesModel.risoluzione` = 3× la pagina, rimpicciolita con `transform` (`PaginaTela`): tratti nitidi fino a ~3× di zoom.
  Coordinate tela = 3 × punti pagina; spessori, soglie del lazo e delle forme sono moltiplicati. Se pesa in memoria: scendere a 2.
- **Evidenziatore**: stile «Pastello» = `.marker` (predefinito dal 12/10) o «Linea netta» = `.monoline` semitrasparente; livelli: vedi «12/10» punto 3.
- **Livelli**: ordine di creazione (data del tratto / `creazione` dell'immagine). Con gomma e lazo tutti i tratti si «uniscono» nella tela; il testo sta sempre sopra.
- **Testo**: livelli `CATextLayer` vettoriali nella pila della pagina (`ImmagineControllo.ridisegna` mette insieme strati di tratti, immagini e testi per data di creazione);
  con larghezza impostata il testo è GIUSTIFICATO e riempie tutto il blocco (ultima riga a sinistra); finestra di scrittura con selettore dimensione carattere 8–96 (`FinestraTesto`);
  annotazioni freeText solo al salvataggio, con chiave `/AptInfoTesto` (larghezza, creazione). `ElementoTesto.larghezza` nil = automatica. Tastiera nostra (modo `multiriga`).
- **Interfaccia**: nessun `TextField` né tastiera di sistema; nelle viste nuove solo `AptTema` e componenti di `Tema.swift`; niente scritte piccole che spiegano l'uso.
  I colori degli strumenti sono scelti da Cristina e non seguono il tema.
- **Impostazioni** (strumenti, pallini colore, barra, destinazione cattura) in UserDefaults.
- `Package.swift`: iOS 17.0 minimo, capability fotocamera dichiarata (serve alla scansione). Non modificare a mano oltre il necessario.


## Decisioni Editor
Fonte: `docs/mockup-editor.html`. Elenco completo delle decisioni (30/09 e successive) in `docs/storico.md`, sezione «Decisioni Editor (spostate da STATO.md il 27/11)».

## Problemi aperti
- Da verificare (07/10): scorrimento «Singolo» usa `usePageViewController` — se le tele Pencil non compaiono in quella modalità, tornare a «Continuo» e correggere; estensione su pagine ruotate non gestita;
  in vista doppia annulla/ripeti usano la cronologia di sistema, condivisa tra i due riquadri (l'ultima azione, di qualunque riquadro).
- Tastiera di sistema: era assente in Swift Playgrounds; da riverificare nell'IPA (se c'è, valutare se tenere la tastiera nostra).
- Da verificare sull'iPad (consegna del 05/10): vedi sopra; in particolare riordino pagine (drag nelle miniature), maniglie del testo, posizione barra flottante.
- Limiti noti: aggiungi PDF solo in fondo al documento; le miniature non mostrano i tratti non ancora salvati; il testo non si ruota (nel lazo si sposta e cambia solo la larghezza).


## Prossimi passi
Quando Cristina scrive «iniziamo con il prossimo passo», partire dal primo punto non fatto, senza chiedere conferme.
1. **Binario A — progetto tecnico del formato a segnalini** — FATTO il 27/11: `docs/formato-segnalini.md`, APPROVATO da Cristina il 27/11
   (anche: evidenziatori uniti senza scurirsi negli incroci nel PDF; testi come testo vero Helvetica). «Prova 4» (§8: `prove/segnalino/crea4-prova.py`, controllo `analizza4.py <file> foto4.jpg`) FATTA il 27/11: tutto OK (esiti in `docs/formato-segnalini.md` §8). Prossimo: punto 2. Traccia originale: contenuto di `D:` (elementi in ordine di
   livello: tratti con strumento/colore/spessore/punti e spessori per punto; foto con id, riquadro, ritaglio, rotazione, riferimento all'immagine nel PDF;
   testi), controllo (conteggio + impronta dei dati), posizione del blocco (in fondo al contenuto della pagina, quindi sopra), come togliere il blocco
   all'apertura (PDFKit non modifica il contenuto delle pagine: serve scrittura nostra del `/Contents`, vedi `PDFLettore`/`PDFAggiunta`), compatibilità con
   i file vecchi (si leggono come oggi, passano al nuovo formato al primo salvataggio con verifica prima di sostituire).
2. **Binario A — scrittura e lettura** nell'app, attivabili solo sui documenti di prova; ciclo app → Anteprima → app più volte; poi peso e tempi.
   SCRITTO il 27/11 (commit 3bf62c2, e86d7dd; compila). Codice in `Appunti.swiftpm/Segnalini/` (SegnaliniPDF: lettura/scrittura PDF,
   SegnaliniDati: dati binari, NotesModel+Segnalini: disegno del blocco e apertura). Si attiva SOLO se il nome del file contiene
   «segnalini» (rinominare una COPIA): all'apertura copia di lavoro temporanea senza il disegno dei blocchi; al salvataggio niente
   annotazioni per tratti/foto/testi, blocco nel contenuto (completo: su tutte le pagine; per aggiunta: solo le pagine cambiate,
   foto già scritte riusate, niente compattazione). Se la copia di lavoro non riesce si salva ad annotazioni (blocchi intatti).
   Limiti noti: pagine ruotate con contenuto (errore), pagine aggiunte da altri documenti non provate. PROSSIMO: Prova 5 di Cristina
   (copia rinominata → scrivere/evidenziare/foto/testo → chiudere e riaprire → Anteprima → riaprire), poi analisi dei file rimandati.
   PROVA 5 FATTA il 27/11: OK. File rimandato (431 KB, 2 pagine, passato da Anteprima su iPad e risalvato dall'app): blocchi
   validi su entrambe le pagine, impronte giuste, foto come XObject; il disegno si vede uguale anche con un lettore esterno
   (poppler); nell'app i tratti tornano modificabili. NB: «Condividi o esporta» crea una copia nuova SENZA blocchi: per mandare
   i file di prova usare l'app File. Tolta la prova «tratti come linee» (Contorni spostato in Segnalini/Contorni.swift).
   27/11 sera: secondo file rimandato riscritto DA CAPO da Anteprima (un solo flusso, una sola xref): blocchi intatti, foto uguale
   usata due volte = un solo XObject. Corretto «Ritaglia» immagine (commit 64a0d65): la Pencil ritaglia con qualsiasi strumento,
   tele disattivate finché il ritaglio è aperto — DA VERIFICARE sull'iPad (IPA non ancora generato).
   RESTA DEL PUNTO 2: più giri app↔Anteprima sullo stesso file; documento lungo (peso e tempi); pagine aggiunte (pagine ruotate: tolte dal piano 19/12);
   «Condividi o esporta» che conservi i blocchi; tratti con trama (matita, pastello, acquerello) oggi resi come forma piena.
   Poi punto 2b: estendere il formato a tutti i documenti (passaggio dei file vecchi con verifica).
   18/12: Cristina conferma che il ritaglio con la Pencil (commit 64a0d65, IPA e516cd5) FUNZIONA. Nessun codice nuovo dopo il 28/11.
   18/12 sera: ESPORTA conserva i blocchi (commit 3e99917, IPA 139ce4b; VERIFICATO da Cristina su iPad il 19/12: «tutto bene»): nei documenti con «segnalini» nel nome,
   «Condividi o esporta» → «Con le mie annotazioni» scrive nella copia i blocchi (tratti, foto, testi) al posto delle annotazioni, numerati come nella copia,
   verificati; se la verifica fallisce l'esportazione dà errore e non consegna nulla. «Senza annotazioni» = copia senza blocchi (già così). Con una pagina
   ruotata fra quelle scelte si ripiega sulle annotazioni di sempre. PAGINE RUOTATE: non fatte di proposito: tutta l'app (tele, riquadro `cropBox`, `PDFAggiunta`)
   presuppone pagine non ruotate; oggi su pagina ruotata il salvataggio ripiega sulle annotazioni e i blocchi restano intatti. Servirebbe un lavoro su tutta l'app.
   19/12: PUNTO 2b SCRITTO (IPA 6415ce8 installato da Cristina, «funziona»): Impostazioni → «Formato a segnalini per tutti i documenti» (chiave `segnaliniTutti`,
   SPENTO di default). Il formato si decide all'apertura (`segnaliniAttivo`). Un file senza blocchi aperto con l'interruttore acceso, al primo salvataggio, si converte
   con scrittura completa (niente annotazioni vecchie miste ai blocchi). DECISIONE DI CRISTINA (19/12): NESSUNA copia dell'originale accanto al file (tolta; il backup lo
   fa lei a mano) e NESSUNA copia di sicurezza automatica. PAGINE RUOTATE: lavoro RIMOSSO dal piano (decisione di Cristina 19/12); oggi su pagina ruotata il salvataggio
   ripiega sulle annotazioni e l'esportazione pure.
   PROSSIMO PASSO (da fare in chat nuova): Cristina prova più giri app↔Anteprima su «Segnalini», tratti a matita/pastello/acquerello,
   documento lungo con «segnalini» nel nome (file mandati dall'app File). 
3. **Binario B — app Tester** (cartella separata nel repository, IPA separato, bundle id diverso), quando Cristina vuole.
4. Vecchi passi ancora validi (verifiche): quaderni, nuova pagina tirando oltre l'ultima, «Aggiungi pagina», finestra Esporta; Gigante che si allarga ai
   bordi; tema scuro schermata per schermata; esportazione dalla Libreria con intervallo pagine (da concordare).
