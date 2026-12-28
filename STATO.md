# STATO DEL PROGETTO — App Appunti (leggere all'inizio di ogni chat)

Tenere questo file sotto 10 KB. Il passato sta in `docs/storico.md` (non rileggerlo: solo `grep`). Vincoli di design: documento del Progetto `stato-e-metodo-app-appunti.md`.

## Punto di ripresa (28/12/2026)
Ultimo IPA consegnato: a246a00 (28/12, compila 0 errori): include tocco singolo immediato, pagina bianca, condivisione di più file. DA VERIFICARE su iPad.

**Da verificare su iPad:**
- Crash (cambio modello o eliminazione di una pagina scritta): corretto in bbeac2f (`notaUndoPerso`, NSNotFound + 1), non ancora in un IPA.
- Più file dalla condivisione: il registro conferma che iPadOS ne passa UNO per volta («arrivo | da iPadOS: 1 file»). Servirebbe una Share Extension (da valutare con SideStore). Proposto intanto un comando rapido che salva nella cartella della libreria.
- Pagina bianca nuova dopo una foto: proporzioni del formato, larghezza comune. Le pagine già salvate col bordo bianco vanno eliminate e riaggiunte.
- Larghezza comune di pagine aggiunte/incollate/immagini (`allaLarghezza`; escluse ruotate con scritte, allargate, «giganti»); miniature a celle uguali.
- Tocco singolo col dito (spento di default): controllare il palmo; alternativa concordata: tre dita.
- Inserimento di più elementi insieme; «Files annotati» e sfondi modelli a scelta multipla; «Apri tutti».
- Tratti che comparivano solo dopo scrivi+annulla; annulla dopo spostamento; ricerca PDF che scorre alla parola.
- Selettore file ridisegnato (IPA 5d11c53).

**App «Tester» (binario B, `Tester.swiftpm`, `docs/motore-tester.md`):** compila, non ancora provata su iPad; taratura spessori dal «Esporta resoconto».

**Formato a segnalini** (`Appunti.swiftpm/Segnalini/`, `docs/formato-segnalini.md`): attivo per file con «segnalini» nel nome o con l'interruttore in Impostazioni (spento di default). Restano: più giri app↔Anteprima, matita/pastello/acquerello, documento lungo.

**In sospeso:** mostrare il commit installato in Impostazioni (offerto, non approvato).

## Decisioni valide
- Penne ed evidenziatori identici all'app nel PDF; evidenziatore sotto l'inchiostro; opzione «PDF senza annotazioni»; mai sovrascrivere in silenzio.
- Nessuna copia di sicurezza automatica né copia dell'originale accanto al file. Pagine ruotate: fuori dal piano.
- Motore proprio: solo completo, non ibrido con PencilKit.
- Le pagine nuove non cambiano mai proporzioni: si allinea solo la larghezza.

## Come si lavora (metodo in vigore)
- Repository `gmveronesi-cloud/app-appunti`, **pubblico** (scelta dell'utente, confermata il 04/10/2026: vantaggio, minuti di compilazione gratuiti; nessun dato personale né chiave nel repository, da non inserirne mai).
  Se non è collegato alla sessione: `list_repos` → `add_repo` (access push) → clone → `register_repo_root`. Lo fa Claude, non l'utente.
- Il progetto è `Appunti.swiftpm` (una vista per file). Claude modifica i file e fa push su `main`.
- A ogni push che tocca codice, GitHub Actions (`.github/workflows/compila.yml`, macOS, Xcode più recente: 26.6) compila per
  simulatore iPad. Non parte per modifiche a `*.md`, `docs/`, `prove/`. La schermata nel simulatore si scatta solo con
  «Run workflow» a mano o con `[schermata]` nel messaggio del commit. Raggruppare più modifiche per ogni push.
- Esito: i log grezzi di GitHub NON sono raggiungibili (host bloccato dal proxy: non aggirare). Il workflow scrive
  `riassunto.txt`, `build.log` (ed eventualmente `avvio.png`) sul ramo `esiti`:
  `git fetch origin +esiti:refs/remotes/origin/esiti` (con il `+`: il ramo viene riscritto ogni volta), poi `git show origin/esiti:riassunto.txt`
  (mai checkout nella working tree). La prima riga riporta il commit compilato: controllare che sia quello appena inviato.
  Stato del run: API `api.github.com/repos/gmveronesi-cloud/app-appunti/actions/runs?head_sha=<sha>` con `$GH_TOKEN`.
- Claude corregge gli errori di compilazione da solo prima di dire all'utente di provare.
- L'utente prova SOLO con l'IPA (`Appunti.ipa`) installato con SideStore (Apple ID gratuito: rinnovo ogni 7 giorni, massimo 3 app attive).
  Swift Playgrounds NON si usa più (deciso il 27/11/2026). Il progetto resta in formato `Appunti.swiftpm`.
- Ogni consegna: due righe su cosa è cambiato e cosa provare; nessuna spiegazione del codice.
- L'utente non è sviluppatrice: passi uno alla volta, italiano semplice, dire sempre cosa non si può verificare.
- **REGOLA DI CHIUSURA (18/11/2026, deciso dall'utente)**: come ULTIMO passaggio di ogni richiesta Claude chiede soltanto «genero ipa?». Se l'utente risponde «ok»,
  Claude genera il file `Appunti.ipa` e lo consegna IN CHAT come allegato (`SendUserFile`), NON come link che rimanda a Safari. Metodo: lanciare il workflow
  «Pacchetto iPad» (`pacchetto.yml`, se serve con `runner=macos-15-intel`) sul commit appena compilato senza errori, attendere la fine, poi scaricare il ramo `ipa`
  con git (`git fetch origin +ipa:refs/remotes/origin/ipa`, poi `git show origin/ipa:Appunti.ipa > /home/claude/Appunti.ipa`; l'host raw di GitHub può essere bloccato dal proxy: non aggirare)
  e inviare il file. Dire il commit di provenienza e il peso. Senza «ok» non si genera nessun IPA. Se il file non si può consegnare, dirlo chiaramente (non ripiegare in silenzio sul link).
- **REGOLE SUI FILE DELL'UTENTE (18/11/2026, valgono per ogni modifica)**:
  1. **Nessuna modifica irreversibile sui file dell'utente** (PDF, quaderni, immagini, modelli): ogni scrittura deve poter essere annullata o recuperata. Quindi: mai sovrascrivere senza verifica
     (come già fanno `PDFCompatta`/`PDFAggiunta`: controllo strutturale e ritorno al file com'era se qualcosa non torna), scrittura atomica, dati originali conservati (`AptDati`, foto originali nascoste),
     operazioni sul documento annullabili, e nessun cancellamento definitivo senza conferma esplicita. In dubbio: conservare l'originale e chiedere.
  2. **Peso minimo e file ottimizzati**: ogni nuova funzione deve far pesare il meno possibile i file (niente dati duplicati o scarti in coda, immagini e tratti nel formato più compatto SENZA perdere qualità
     visibile né modificabilità: compressione senza perdita, PNG/JPEG ottimizzati, riuso degli oggetti) e ottimizzarli (compattazione, `alleggerisciImmagini`). Prima di consegnare, controllare l'effetto sul peso di un file
     (menu del titolo → «Peso») e dirlo all'utente insieme a cosa provare.

## Cosa non si può verificare da qui
Pencil, PencilKit, salvataggio su iCloud, selettore cartelle, fotocamera, notifiche, resa reale dell'interfaccia su iPadOS 27 (il runner ha SDK 26.5):
solo sull'iPad dell'utente. La compilazione controlla solo che il codice compili.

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
- `prove/segnalino/` — script Python per i PDF a segnalini; `prove/tester/` — esempi per il workflow Tester.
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
  I colori degli strumenti sono scelti dall'utente e non seguono il tema.
- **Impostazioni** (strumenti, pallini colore, barra, destinazione cattura) in UserDefaults.
- `Package.swift`: iOS 17.0 minimo, capability fotocamera dichiarata (serve alla scansione). Non modificare a mano oltre il necessario.

## Decisioni Editor
Fonte: `docs/mockup-editor.html`. Elenco completo delle decisioni (30/09 e successive) in `docs/storico.md`, sezione «Decisioni Editor (spostate da STATO.md il 27/11)».

## Problemi aperti
- Da verificare (07/10): scorrimento «Singolo» usa `usePageViewController` — se le tele Pencil non compaiono in quella modalità, tornare a «Continuo» e correggere; estensione su pagine ruotate non gestita;
  in vista doppia annulla/ripeti usano la cronologia di sistema, condivisa tra i due riquadri (l'ultima azione, di qualunque riquadro).
- Tastiera di sistema: era assente in Swift Playgrounds; da riverificare nell'IPA (se c'è, valutare se tenere la tastiera nostra).
- Da verificare sull'iPad (consegna del 05/10): vedi sopra; in particolare riordino pagine (drag nelle miniature), maniglie del testo, posizione barra flottante.
- Limiti noti: le miniature non mostrano i tratti non ancora salvati; il testo non si ruota (nel lazo si sposta e cambia solo la larghezza).

## Prossimi passi
Con «iniziamo con il prossimo passo»: partire dal primo punto non fatto, senza chiedere conferme.
1. Esito delle verifiche su iPad qui sopra.
2. Segnalini: completare le prove.
3. App Tester: provarla e tararla, quando richiesto.
4. Vecchie verifiche: quaderni, nuova pagina tirando oltre l'ultima, «Aggiungi pagina», finestra Esporta, Gigante ai bordi, tema scuro, esportazione dalla Libreria con intervallo pagine.
