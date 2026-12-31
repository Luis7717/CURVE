# Tiro a Giro — regole del progetto

## Come lavorare con Luis
- Parla sempre in **italiano**, in modo semplice. Testi del gioco in italiano.
- Lavoro a **fasi**: alla fine di ogni fase test verdi, build, commit, push e **fermarsi** ad aspettare il giudizio sull'iPhone.
- Non dire mai "provato su iPhone": dire cosa è stato verificato e come (test in Node, schermate Puppeteer 390×844), e cosa resta da provare a Luis.

## Ramo e push
- **Dal 2026-12-11 il gioco si pubblica su `github.com/Luis7717/CURVE`** (repo pubblica creata da Luis, remote `curve`):
  push `git push curve gioco2:main` → partono le build IPA e APK (workflow su `main` e `tiro-a-giro`). Push solo
  quando Luis lo dice. Solo Android: `[solo apk]` nel messaggio dell'ultimo commit (la build IPA si salta).
- Prima viveva sul ramo **`tiro-a-giro`** di `github.com/Luis7717/SETTORE-ZERO` (remote `origin`): lì non si pubblica
  più. **Mai toccare `main` di SETTORE-ZERO** (è Settore Zero, un altro gioco).
- In locale si lavora nel worktree `C:\Users\forma\Documents\SETTORE-ZERO-gioco2`, ramo `gioco2`.

## Regole fisse
- Gioco **offline a più file** (regola cambiata il 2026-11-19: non più file unico, niente limite di 15 MB):
  `www/index.html` = codice e menu, **sotto 1 MB**; modelli, texture e audio in `www/assets/` (sorgenti in `assets/`,
  elenco in `assets/manifest.json`). **Nessun singolo file sopra i 20 MB.** `build.mjs` controlla entrambi i limiti.
- **three.js sta in `www/assets/three.min.js`** (dal 2026-11-20), non dentro `index.html`: tutto three + gli addons
  importati dal gioco (GLTFLoader, SkeletonUtils, BufferGeometryUtils), esposti come `window.__THREE` e
  `window.__THREE_ADDONS`. `index.html` lo carica con un `<script src>` normale **prima** del codice del gioco; nel
  codice si continua a scrivere `import * as THREE from 'three'` (e `three/addons/...`): in build un plugin li gira sui
  globali, in Node (test) restano il pacchetto vero. Se il file manca il gioco mostra un messaggio (`#nothree`), non
  una pagina vuota. `build.mjs` si ferma se three rientra in `index.html`; `test/unit/split-three.test.mjs` lo ricontrolla.
  Nuovi addons: basta importarli, finiscono da soli in `three.min.js`. Non è nel manifesto (è codice, non un file da scaricare).
- Ordine di caricamento (`src/assets.js`): 0) `assets/three.min.js` (sincrono, indispensabile); 1) menu subito; 2) all'ingresso in partita la tappa `match`
  (stadio, giocatori, suoni) con barra di avanzamento; 3) la tappa `music` in sottofondo. Un file che manca o fallisce
  si salta: il gioco parte lo stesso senza quel pezzo.
- Nell'app iOS i file sono serviti su schema proprio `app://localhost/` (`WKURLSchemeHandler` in `App/main.swift`).
- Schermo **verticale**, giocabile con **un dito**.
- `src/sim.js` (e `src/sim/*`) = motore puro: **nessuna dipendenza grafica**, gira in Node.
- **Ogni modifica al motore ha un test in Node** (`test/unit/*.test.mjs`).
- Squadre, giocatori e sponsor **inventati**; grafica originale, niente copiato da altri giochi.
  Modelli 3D solo CC0 / CC-BY, incorporati nel file e citati nel README.
- I salvataggi esistenti (`localStorage`, chiave **`tag_save_v1`**) devono continuare a funzionare:
  campi nuovi si aggiungono con valori predefiniti, mai rinominare o cambiare la chiave.
  Passando da `file://` ad `app://` l'origine cambia: al primo avvio l'app legge il vecchio salvataggio con
  `App/legacy.html` (messa dove stava la vecchia `index.html`) e la pagina lo copia (`src/legacy-save.js`, mai sovrascrive).
- Il motore usa solo numeri casuali con seme (`this.rnd()` / `rng32`), **mai `Math.random`**: le partite devono essere ripetibili.

## Struttura
- `src/sim.js` — punto d'ingresso del motore (ripubblica `src/sim/*`): fisica, IA, regole, partita (`Match`).
- `src/render.js` grafica three.js · `src/input.js` gesti · `src/career.js` campionato, mercato, salvataggio ·
  `src/ui.js` menu · `src/main.js` collegamento e ciclo · `src/audio.js` suoni sintetizzati.
- `src/assets.js` caricamento a pezzi · `src/legacy-save.js` recupero del vecchio salvataggio.
- `build.mjs` → `www/index.html` (~350 KB) + `www/assets/three.min.js` (~800 KB) + `www/assets/` (esbuild);
  `--single` incorpora anche three. `App/` involucro iOS (WKWebView + schema `app://`),
  `.github/workflows/` build IPA (copia tutta `www/` nell'app).
- Coordinate: x = larghezza (−32..32), y = lunghezza (−50..50); la squadra 0 attacca verso +y.

## Comandi
- `npm install` · `npm run build` · `npm test` (test del motore con `node:test`).
- `npm run build:single` → `dist/tiro-a-giro.html`, versione a file unico con i file incorporati, **solo per provarla nel browser**.
- `node test/loading-shot.mjs shots` → prova del caricamento a pezzi (file mancante, barra, musica, file unico).
- `node test/menu-time.mjs http 15` → tempo di apertura del menu. Le prove a schermo servono `www/` via http (`test/lib/serve.mjs`).
- `npm run balance -- 60 60 20` → umano simulato contro IA: vittorie, gol, tiri, possesso.
  **I numeri di equilibrio si misurano con questo** (non IA contro IA: nella squadra umana pressa solo il controllato).
- `node test/diag-flow.mjs 60 20 bot` → diagnosi dell'attacco: azioni, ultimi 30 m, palle perse per zona e motivo, angoli, rimesse.
- `node test/sim-test.mjs ai 12` → IA contro IA, conteggio eventi.
- Le regolazioni del motore sono costanti con nome in cima a `src/sim/ai.js`, `motion.js`, `match.js`.
  Le scelte fatte in autonomia e gli obiettivi non ancora raggiunti sono in `DECISIONI.md`.
  Il lavoro in parallelo coi subagenti (compito, modello, stato, file toccati) è in `PARALLELO.md`.
  Le novità chieste da Luis, divise in fasi, sono in `PIANO.md` (dal 2026-11-21 le novità vanno nella versione Godot).
- `npm run golden:update` → rigenera l'impronta delle partite a seme fisso (`test/fixtures/golden.json`).
  Solo quando il comportamento cambia **di proposito**; mai per far passare un refactoring.
- Prove su schermo: `node test/flow1.mjs shots`, `node test/preview-shot.mjs shots` (Puppeteer, iPhone 390×844). Chrome: variabile `CHROME`,
  predefinito `C:/Program Files/Google/Chrome/Application/chrome.exe`. Debug in pagina: `window.__G`, `__career`, `__view`, `__ui`, `__start`.

## Gesti (tutto a un dito)
- **Col pallone ogni linea è un calcio** (Luis 2026-11-22), in ogni zona del campo e non solo nei rallenty: si disegna
  dal pallone (o dal portatore); linea che finisce in porta = **tiro**, ogni altra = **passaggio** (a un compagno entro 5 m
  dalla fine o nello spazio). Niente più strada da correre né scatto lungo disegnato: il portatore si muove da solo (IA,
  `ai.gd`); col pallone il tocco e il dito tenuto non lo guidano. Restano i tasti Scatto e Dribbling dei rallenty.
- **Linea del passaggio gialla** (Luis 2026-12-08, "vorrei le linee di passaggio gialle invece che bianche quando si
  disegna"): `nastri.gd` `PASS_COLOR` = giallo del tiro; il tiro si riconosce dal mirino in porta; le linee di difesa
  disegnate restano bianche.
- **Forma del tratto** (`sim/match.gd`, `spec.tratto`): curvatura = quanto la linea si allontana dalla corda inizio-fine.
  Sotto `max(CURVE_MIN_M 1,2 m, CURVE_MIN_FRAC 15% della lunghezza)` è **dritta** = **rasoterra** (ma il passaggio dritto
  più lungo di `TRATTO_LOFT_M` 25 m o con un avversario sulla linea, `blocked`, va **alto ma dritto**, Luis 2026-11-23; passaggio rasoterra che
  arriva al compagno a `GROUND_ARRIVE` 5 m/s o si ferma dove finisce la linea nello spazio; tiro rasoterra che rotola
  fino al punto della porta; **tiro dritto alto**, Godot con `rifiniture`, Luis 2026-12-01: linea dritta che finisce in porta sopra `TIRO_ALTO_H` 0,6 m = tiro forte e dritto a quell'altezza, con l'errore di sempre, quindi traversa o alto possibili; il dito vale come tiro fino a `ALTO_FUORI` 4 m sopra la traversa e `LATO_FUORI` 5 m oltre il palo, in `gesti.gd`; la linea a schermo sale piano fino al punto mirato, test `tests/test_tiro_alto.gd`). Sopra è **curva** = **a effetto e alta**: gira dal lato della curva disegnata (la pancia del
  volo è quella della linea) e si alza scavalcando chi sta in mezzo, di più con più curva (`CURVE_T_MIN`,
  `CURVE_T_EXTRA`; tiro a giro con punto più alto `CURL_APEX_MIN..MAX`, entra all'altezza dove finisce la linea). Anche il
  cross: dritto rasoterra, curvo alto (apre il fermatempo del colpo di testa); `isCross` tolto. L'IA (senza `tratto`)
  resta come prima. **Passaggio a giro corto** (Godot, Luis 2026-11-24, con `rifiniture`): il tratto curvo fino a
  `CURVE_GROUND_M` 20 m resta **rasoterra a effetto** se la curva passa libera (`arcBlocked`); con un avversario sulla
  curva si alza e lo scavalca come prima; oltre 20 m curvo = alto. Senza rifiniture (lezioni, confronti col JS) come
  prima. Test `tests/test_passaggio_giro.gd`. Il tiro caricato è stato scartato (Luis 2026-11-22): la potenza la sceglie il gioco.
- **Di prima** (2026-11-22): mentre un nostro passaggio viaggia, dito sul compagno che lo riceverà (entro 6 m dal volo
  previsto, `PRIMA_VOLO_M`) = si disegna già il calcio dopo (passaggio o tiro, stessa forma del tratto); a dito alzato la
  linea resta **tratteggiata** (verde, gialla se tiro) sul compagno finché arriva il pallone, poi lui calcia **subito,
  senza stop** (`userQueue` / `fireQueued`, un po' meno preciso: `FIRST_SIG` + `FIRST_SIG_STAT` per punto che manca a
  100). Se il pallone lo prende un altro, cambia volo o il gioco si ferma, il calcio si annulla. Se il pallone arriva
  mentre si disegna ancora, la linea continua come un calcio normale.
- **Portatore che si muove da solo** (versione Godot, Luis 2026-11-22): il portatore della squadra umana si muove
  sempre da solo (`humanCarrierAuto` in `godot/sim/ai.gd`, opzione `portaAuto` del Match, predefinita sì; i test
  confrontati col JS la spengono): avanza nello spazio libero cercando linee di passaggio libere, entra in area se può,
  protegge palla se pressato, rallenta se non ha compagni davanti, gira intorno ai difensori e resta in campo, secondo
  lo **stile d'attacco** (contropiede punta la porta di corsa, possesso avanza piano, fasce va sulla linea laterale e in
  fondo aspetta il cross, lanci lunghi resta quasi fermo a testa alta). **Non passa e non tira mai da solo**: il dito
  sceglie passaggi e tiri, e i tasti Dribbling e Scatto nei rallenty (nel duello e nella fuga avanza piano e dritto
  come prima).
- **Rosa in alto** (Godot, Luis 2026-11-24, `scripts/menu/rosa_scelte.gd`): tre tasti uguali **Formazione** /
  **Attacco** / **Difesa** con la scelta attuale; ognuno apre un menu a comparsa (una riga di spiegazione per scelta,
  scelta attuale in giallo, si chiude toccando fuori o con la ×). "Migliori 11" tolto (resta `autoLineup`).
  **15 formazioni** in `sim/core.gd` (il menu Formazione scorre): le 4 del web (prime, identiche) + 4-5-1, 3-4-3,
  4-1-4-1 + (2026-11-26) 4-2-4, 4-3-2-1, 4-2-2-2, 4-3-3 offensivo, 4-3-3 difensivo, 4-1-2-1-2 largo + (2026-12-04)
  3-4-2-1 (tre attaccanti: due mezze punte e la punta, come il 4-3-2-1) e 3-4-1-2. **Niente difesa a 5** (Luis
  2026-12-04): il 5-3-2 è tolto, nei salvataggi (anche negli slot) diventa 3-5-2 coi titolari rifatti
  (`C.MODULI_TOLTI`, `completa`, `slotFormazioni`/`caricaSlot`). La CPU
  sorteggia come il JS tra le 4 del web (`aiMatchTeam`), poi metà squadre usa una "cugina" solo Godot
  (`FORMAZIONE_CUGINE`, `formazioneDi`, in partita con `avversarioPartita`). Test: `tests/test_formazioni.gd`.
- **Calci piazzati e capitano** (Godot, Luis 2026-11-26): nella Rosa, accanto a "Forza squadra", il tasto **Calci
  piazzati** apre un menu a comparsa con 5 scelte (Rigorista, Punizioni lontane, Punizioni vicine, Angolo destro,
  Angolo sinistro); ognuna apre la lista "Automatico" + i 10 titolari di movimento con le sotto-statistiche utili
  (`rig`; `pun`/`lon`; `pun`/`eff`/`fin`; `cro`/`eff`). Anche nella Rosa della pausa (vale subito, `cambi_partita.applica`).
  Salvataggio: campo nuovo `s.piazzati` `{rig, punL, punV, angD, angS}` = id o null (automatico, predefinito);
  `Carriera.piazzati()` toglie chi non è più in rosa, `setPiazzato(k, id)`. Motore: campo facoltativo `piazzati` della
  squadra del Match (lo mette `squadraPartita`), `SimMatch.piazzato(tm, chiave)` in `setRestart`: il scelto batte se è
  in campo (non espulso, non portiere), sennò sceglie il motore come sempre; senza campo motore identico. Punizione
  lontana = oltre `PUN_LONTANA_M` 25 m dalla porta avversaria; oltre `PUN_ZONA_M` 45 m batte il più vicino come sempre;
  angolo destro/sinistro visti da chi attacca. **Capitano = sempre il campione** (`Carriera.capitano()`): "C" gialla
  sulla sua carta e "· capitano" nel pannello; in partita **fascia gialla** sul braccio sinistro sopra il gomito
  (Luis 2026-11-27): dipinta dallo shader della divisa (`divisa.gdshader`, `FASCIA_T` del tratto spalla→gomito, bordi
  più scuri), accesa da `numero.z` + 2 (le 16 instance uniform sono tutte usate) solo per il campione della mia squadra
  (`vista.gd` `capitano()`); prova `res://scenes/partita.tscn -- --capitano`, foto `tools/foto_modelli.gd -- --fascia`. Test
  `tests/test_calci_piazzati.gd`, controllo `test_rosa_calci_piazzati`, foto `08_rosa_piazzati*`.
- **Ruoli e moduli** (Godot, Luis 2026-11-26, `godot/sim/ruoli.gd`): al posto di D/C/A ogni giocatore ha un ruolo
  specifico nel campo `ruolo` e (tranne il portiere) una seconda scelta `ruolo2`: P, TD, TS, DC (difesa), CDC mediano,
  CC, ED/ES esterno destro/sinistro, COC trequartista (centrocampo), ATT, AD/AS ala (attacco). Il vecchio `pos`
  (P/D/C/A) resta ed è il gruppo del ruolo: lo usano il motore (IA) e i confronti col JS. **Tabella dei ruoli per
  posto di ogni modulo in un posto solo: `Ruoli.POSTI`** (stesso ordine dei posti di `C.FORMATIONS`; le posizioni
  restano in `core.gd`; il 3-5-2 del gioco, due mediani bassi e trequartista alto, è in `C.FORMATIONS_GODOT`, usato solo
  dalle squadre con `"moduli": true` = `squadraPartita`/`avversarioPartita`; `C.schema(modulo)`, `C.schema_ruoli`).
  **Malus fuori ruolo** (`Ruoli.fattore` e `Ruoli.meno`, in `C.effStats(src, gruppo, ruoloPosto)` e nella valutazione): suo ruolo 1;
  **seconda scelta −2 fisso su ogni statistica e compatibili −5** (Luis 2026-12-08: "rendilo un malus fisso -2 su ogni
  statistica al posto del 95%", "e -5 sui compatibili"; `MALUS_SECONDA`/`MALUS_COMPATIBILE`, anche velocità e fisico,
  non `por`; `F_SECONDA`/`F_COMPATIBILE` = 1): la valutazione mostrata lì è quella del suo ruolo meno il malus
  (`overall_come`: prima si rifaceva coi pesi del ruolo del posto e un TD da 93 in seconda scelta ED mostrava 87);
  la formazione automatica guarda invece quanto rende coi pesi del posto (`_punti_posto`). `COMPATIBILI`: TS⇄ES, TD⇄ED, ES⇄AS, ED⇄AD, ATT⇄COC, DC⇄CDC, CC→COC ma non
  COC→CC; altra fascia 0,75; stessa linea 0,70; linea accanto 0,65; difesa⇄attacco 0,55; porta 0,6 (e `por` al massimo 25) come prima
  (Luis 2026-12-01: "abbassalo ad 80 il compatibile, la seconda scelta 95%", e gli altri giù di conseguenza; prima
  0,98 / 0,97 / 0,94 / 0,90 / 0,86 / 0,72). Badge "fuori ruolo" (`Ruoli.fuori_ruolo`): tutto tranne ruolo e seconda scelta. Chi non ha `ruolo` usa `POSPEN` come sempre.
  **Valutazione per ruolo** (`Ruoli.PESI`, sulle sotto-statistiche; `Carriera.overall`/`overallAs` la usano per chi ha
  `ruolo`, il portiere e chi non ce l'ha restano con la formula del web): `tara()` fa sì che un giocatore "generico"
  valga in media come prima, quindi valore e prezzi non si spostano. **Giocatori generati** (rosa nuova `_rosa_nuova`,
  campione `addChampion({ruolo})`, CPU e mercato `evolviCpu`): `Ruoli.modella` sposta le sotto-statistiche secondo
  `PROFILO` (terzino: velocità e cross; DC: forza e testa; ...) e poi rimette la valutazione uguale a quella del web.
  **Salvataggi vecchi** (`_ruoli_rosa` in `novita()`, `Ruoli.assegna_rosa`): statistiche intatte; i titolari prendono
  il ruolo del loro posto, gli altri quello dove valgono di più tenendo la rosa assortita; `pot` si sposta di quanto si
  sposta la valutazione. `autoLineup`/`fixLineup`/`myRating` usano i ruoli dei posti (`ruoliPosti`), poi
  `_sistema_posti` scambia i titolari finché migliora. `Carriera.ruoli = false` (solo `test_carriera.gd`) = tutto come
  il web. A schermo: sigla del ruolo su carte, Rosa ("DC · 2ª CDC", "in campo TS (fuori ruolo)"), Mercato, Statistiche
  (nome del ruolo e seconda scelta), editor del campione (12 ruoli); badge arancio sulla carta solo se fuori ruolo
  davvero (fattore sotto `F_FUORI` 0,95). **Terzini mai ali** (Luis 2026-11-27, "al massimo gli esterni"):
  terzino⇄ala (`Ruoli.VIETATI`, anche dello stesso lato) = 0,72 come difesa⇄attacco; **ma se è la sua seconda scelta
  vale come seconda scelta** (Luis 2026-12-01, "mi rimangio" il divieto: `vietato()` è falso sul posto di `ruolo2`,
  `sistema_seconda` non la cambia più; le seconde scelte generate restano quelle naturali di `SECONDE`); `autoLineup`/`fixLineup`/`schieraSani`/`_sistema_posti`
  non ce li mettono (`_punti_posto`, `PENALE_VIETATO`: solo se non c'è proprio nessun altro). Test `tests/test_ruoli.gd`.
- **Scambi trascinando** (Godot, Luis 2026-12-02: "al posto di sostituire i giocatori toccando uno e poi l'altro vorrei
  si facesse trascinandoli"): nella Rosa (anche nella pausa) il tocco sceglie un giocatore (pannello in alto) o lo
  toglie; per scambiare si trascina la carta su un'altra (`MenuCarta` segnali `presa`/`trascinata`/`lasciata`, in
  `rosa.gd` `_prendi`/`_trascina`/`_lascia` → `_scambia_con`, stesse regole di prima: cambi della partita, campione,
  infortunati). Copia della carta sopra il dito, originale sbiadita, badge verdi/rossi sulle altre, quella sotto il
  dito respira. In panchina la carta si prende solo tirandola su o giù (`MenuCarta.prende`): di lato scorre la
  panchina. Il vecchio percorso a tocchi (`_tocca`, `pick_card`) resta per prove e controlli. Controllo
  `test_rosa_trascinando_si_scambia`; prova a schermo `prova_menu.tscn -- --schermata=rosa "--azioni=tieni:x0,y0,x1,y1,ms;foto:..."`.
- **Rosa e tattica nella pausa** (Godot, Luis 2026-11-24): nelle partite della carriera (campionato, amichevole) la
  pausa e l'intervallo hanno il tasto **Rosa e tattica**: la Rosa del menu (`rosa.gd` con `{"in_partita": true, "cambi",
  "carriera"}`) si apre sopra la partita ferma, senza Aspetto, Vendi né altre schermate, con "Cambi N/5" (quanti restano)
  e **Torna alla partita**. Regole in `scripts/partita/cambi_partita.gd`: al massimo 5 sostituzioni (intervallo
  compreso), chi è uscito resta in panchina "USCITO", l'espulso non si tocca, chi entra ha energia piena; scambi tra
  titolari, formazione (gli stessi 11 nei posti nuovi, `formazione_stessi_11`) e stili liberi. Chiusa la Rosa i cambi
  vanno subito nel motore (`SimMatch.cambiaSquadra`: stesso giocatore = stesso src, posti e ruoli della formazione, stili;
  evento `sub` con `fuori`, cronaca "Cambio: entra X, esce Y") e si salvano nella carriera. **Cambi alla palla fuori**
  (Luis 2026-11-27, "per fare i cambi aspetta che la palla esca"): dalla pausa a pallone in gioco le sostituzioni
  restano in attesa (`cambi.attesa`, scritta piccola gialla "Cambio pronto" sotto il tasto della pausa,
  `hud.mostra_cambio_pronto`) e vanno nel motore con la scena alla prima interruzione (`CambiPartita.gioco_fermo`:
  ripresa non ancora battuta, anche durante la scena del battitore/raccattapalle; non col pallone in mano al portiere
  `gk`, non a rincorsa partita, non durante festa/replay del gol: lì al calcio d'inizio; `_cambi_in_attesa` in
  `gioco.gd`); con una sostituzione aspettano anche formazione e stili cambiati insieme, senza sostituzioni (o a gioco
  già fermo) vanno subito; i battitori dei piazzati subito. All'intervallo entrano subito (`_mostra_intervallo`).
  Contano subito nei 5 (`fatti` = `confermati` + `entrati_in_attesa`), "USCITO" solo chi è uscito davvero: riaperta
  la Rosa si possono disfare (chi doveva uscire rientra). Se la partita finisce prima (fischio, Esci) in partita
  non entrano più. **A fine partita tutto torna come prima** (Luis 2026-11-28: "tutto quello che modifico in partita
  non deve salvarsi, deve tornare tutto come prima della partita"): all'inizio `CambiPartita.ricorda_prima` fotografa
  titolari, modulo, stili, istruzioni e calci piazzati della carriera; al fischio finale o uscendo dalla pausa
  `ripristina` (`_perdi_cambi_in_attesa` in `gioco.gd`) li rimette e salva. Nella pausa le scelte valgono solo per
  quella partita. Prova: `--scena=cambio` (cambi a pallone
  in gioco, "Cambio pronto", 2,5 s dopo pallone fuori e scena). A Riprendi / Secondo tempo
  la **scena del cambio** (`cambio_regia.gd`, 3,4 s veri, tempo fermo, un tocco la salta): chi esce cammina verso la
  linea laterale a centrocampo, chi entra corre al suo posto, targhette ▲ verde / ▼ rossa e riquadro CAMBIO in basso,
  telecamera dal lato opposto. Non nelle lezioni, nelle prove di tiro né senza carriera. **Campione sempre titolare**
  fuori partita: nella Rosa del menu non va in panchina (`Carriera.swap`, `campioneInPanchina`), `autoLineup`/`fixLineup`
  lo tengono; in partita si può sostituire, ma `tieniCampione` lo rimette titolare a fine partita, all'avvio della
  successiva (`squadraPartita`) e al caricamento. Prove: `-- --pausa-rosa[=pausa|giocatore|formazione|cambi]`,
  `--scena=cambio` (carriera di prova su `user://prova_pausa_rosa.json`); test `tests/test_cambi_partita.gd`,
  `-s res://tests/prova_cambio.gd`, controlli in `controlli_menu.gd`.
  Il **campione non si vende** (Luis 2026-11-25): `Carriera.sell` lo rifiuta e nella Rosa ha solo il tasto Aspetto.
  Il **campione non si infortuna** (Luis 2026-11-28): gli infortuni nascono solo tra le partite (`Forma.giornata`),
  per il campione si saltano (stessi numeri casuali); `novita()` toglie quelli vecchi.
  **Energia: piena a ogni partita, cala solo in partita** (Luis 2026-12-17, prima "eliminami l'energia dei giocatori"
  nella 0.1.32, poi dal report: "La stanchezza (energia) va tolta solo dal menu rosa. Ovvero tutti i giocatori
  recuperano tutta l'energia tra una partita e l'altra. Durante la partita si stancano invece (a quello serve la
  statistica della resistenza). Così ha senso avere la panchina"): tra le partite niente forma (`s.forma` si svuota al
  caricamento, `energy0` non si mette più), tutti partono al 100%, niente barretta nella Rosa del menu. In partita
  (`sim/motion.gd` `_moveRunning`, con `rifiniture`) l'energia cala correndo, in scala con la durata: calo e recupero ×
  `FATICA_PARTITA` 300 / (2 × `halfLen`) (600 fino alla 0.1.35: nelle partite vere a fine primo tempo centrocampisti al
  36-53%, Luis 2026-12-21 "pochissima stamina"; dimezzato, nella stessa partita 82-89%) (stessa stanchezza a fine partita con tempi da 1 minuto o da 2:30), recupero
  camminando × `FATICA_RECUPERO` 0,1, Resistenza che pesa di più (`FATICA_RES_A` 1,6 − res × `FATICA_RES_B` 0,012).
  Misura (`tools/misura_stanchezza.gd -- --partite=6 --tempo=60`): a fine partita energia media 0,45 con Resistenza 45,
  0,60 con 65, 0,72 con 85 (intervallo 0,74 / 0,81 / 0,87). Con l'energia calano velocità e statistiche (`faticaStats`).
  Nella Rosa della pausa la barretta e "energia N%" tornano (`CambiPartita.leggi_energie`/`energia`, `MenuCarta.fisico`).
  Infortuni con rischio uguale per tutti (`forma.gd` `INF_BASE` 0,8% a partita). Test
  `test_in_partita_ci_si_stanca_secondo_la_resistenza`, `test_tutti_sempre_a_energia_piena`, `test_pausa_energia_del_motore`.
  **Crescita coi voti, solo a metà stagione** (Luis 2026-11-25, `scripts/carriera/crescita_voti.gd`): dopo ogni
  partita di campionato si segnano solo i voti in pagella (`voti.gd` → `s.voti`, da metà a metà; `media_voti(id)` per il
  mercato); le statistiche cambiano **solo a metà stagione** (dopo la 9ª giornata, `Carriera.metaStagione`,
  `s.metaStagione`): tutti tranne il campione +1 anno e sotto-statistiche del ruolo su/giù con la media dei voti
  (sopra 6 su, sotto giù) e l'età (giovani crescono tanto e calano poco, vecchi il contrario; da 30 anni il calo va
  anche sul fisico). **Anche gli avversari**: media dai punti a partita del girone d'andata (`s.metaCpu`), applicata
  dal girone di ritorno a ogni generazione dei loro giocatori (`evolviCpu` / `squadraCpu`, usata da mercato e
  `avversarioPartita`; +1 anno anche a loro). Riepilogo nella schermata **Metà stagione** (`scripts/menu/meta_stagione.gd`,
  da CONTINUA del dopo partita). Il campione cresce solo giocando (`crescita.gd`, dopo ogni partita) e **non invecchia**;
  a fine stagione nessuno invecchia (`endSeason` lo fa solo con `crescitaRosa`, true solo nei confronti col JS di
  `test_carriera.gd`, dove resta anche la crescita a caso dei giovani del web). Test `tests/test_crescita_voti.gd`.
  **Statistiche dettagliate** (Luis 2026-11-25, `godot/sim/sottostat.gd`): ogni grande (vel, tir, pas, dri, dif, fis,
  por) è la media delle sue sotto-statistiche nel campo `sub` del giocatore (Accelerazione/Velocità massima;
  Finalizzazione, Potenza, Tiri da lontano, Al volo e in girata, Rigori; Passaggio corto/lungo, Cross, Effetto,
  Punizioni; Agilità, Controllo palla, Dribbling, Equilibrio; Intercetti, Contrasto (+ `tes` a sé); Elevazione,
  Resistenza, Forza, Aggressività; Tuffo, Riflessi, Presa, Piazzamento). Create in `novita()` dalle grandi (somma
  esatta: valutazione e valore non cambiano) per chi non le ha; senza `sub` ogni sotto-statistica vale la sua grande
  (`Sotto.valore`). La crescita del campione e quella di metà stagione muovono le sotto-statistiche (`Sotto.muovi`
  ricalcola la grande). Nei confronti col JS `sub` si toglie (`test_carriera.gd`).
  **In partita** (Luis 2026-11-25): `C.effStats` mette in `R.Stats.sub` le sotto-statistiche col malus del ruolo
  della grande (portiere fuori ruolo al massimo 25); `st.sv(k)` = sotto-statistica (senza `sub` la grande), `st.scarto(k)`
  = quanto si scosta dalla grande (dove la formula usava un'altra grande). Contano: `vmax` velocità massima, `acc`
  accelerazione (`fis` + scarto), `fin` tiri entro `SUB_TIRO_VICINO` 18 m, `lon` oltre, `pot` velocità del tiro, `vol`
  tiri di prima/girati/al volo (e malus della girata più piccolo, `GIRATA_VOL_K`), `rig` rigori e chi li batte, `pun`
  punizioni, `pco`/`plu` passaggi fino/oltre `SUB_PASS_CORTO` 20 m, `cro` cross (angolo, alto dalla fascia verso l'area)
  e chi batte l'angolo, `eff` tratto curvo (`subCalcio`/`abilCalcio` in `match.gd`; nei tiri `eff` e `pun`, che sono di
  Passaggi, contano come `tir` + scarto); `agi` giro del corpo col pallone, `ctl` corsa
  col pallone e stop dei palloni forti, `drb` dribbling, `equ` (+ scarto `frz`) tenuta nei contrasti; `int` intercetti,
  `ctr` contrasto (raggio, furto, dribbling subito, falli); `ele` salti contesi (`tes` + scarto, `aereo`), `res`
  stanchezza, `frz` spinte (`contatti.gd`, `FRZ_SPINTA`), `agg` raggio del contrasto e falli; `tuf` tuffo (portata e
  velocità), `rif` reazione, `pre` presa, `pia` uscite sui cross (`gkContest`). Senza `sub` (o con sotto-statistiche
  uguali alle grandi) il motore è identico. `Fisico.applica` sposta anche le sotto-statistiche della grande. Test
  `tests/test_sottostat_motore.gd`; misura: `tools/controllo_gameplay.gd -- --sotto`.
  **Mercato con le squadre** (Luis 2026-11-25, `scripts/carriera/mercato_squadre.gd`, menu `mercato.gd`): si compra
  dagli 11 delle squadre della CPU (divisione e ruolo in alto; `[id squadra, indice]` di `aiMatchTeam(t, formazioneDi(t))`);
  **ricerca per ruolo** (Luis 2026-12-01): sotto DIF/CEN/ATT compaiono i ruoli del gruppo (TS DC TD; CDC CC ES ED COC;
  AS ATT AD, `Ruoli.DEL_GRUPPO`); toccandone uno la lista è prima chi ha quel ruolo, poi chi lo ha come seconda scelta,
  poi i compatibili (`Ruoli.COMPATIBILI`, mai i vietati), ognuno ordinato per valutazione in quel ruolo
  (`MercatoSquadre.per_ruolo`, `livello_ruolo`; nella riga "2ª scelta ES" / "compatibile"); POR resta un tasto solo;
  prezzo chiesto = valore ×1,4 per il migliore della squadra, ×1,15 per gli altri; offerta da −20% a +20% a passi del 5%:
  ≥ prezzo accetta, dall'85% controfferta al prezzo (si accetta), sotto rifiuta; una offerta per giocatore a giornata
  (`s.trattative`). Il comprato entra con id nuovo e la squadra lo perde per la stagione (`s.ceduti`, azzerato a fine
  stagione in `dopoPartita`): in `avversarioPartita` c'è un rimpiazzo più scarso (`rimpiazza`, dopo `aiMatchTeam` che
  resta come il JS). Dopo ogni partita di campionato (`dopoPartita` → `res.offerte`, `_rng_novita("offerte")`) una
  squadra può offrire per un mio giocatore (mai il campione): 25% a partita, di più e più soldi con `media_voti` alta;
  `s.offerte` (scadono dopo 2 giornate, al massimo 3), Accetta/Rifiuta in Mercato → Offerte (regole di `sell`,
  `motivoNonVendibile`), riga in `dopo_partita`, contatore sulla casella dell'hub. Nella Rosa "Vendi" è diventato
  **Cerca acquirenti** (`s.inVendita`: offerta sicura alla giornata dopo). Il vecchio `s.market` resta nel salvataggio
  (e `refreshMarket`/`buy` per il JS) ma non si mostra. Test `tests/test_mercato_squadre.gd`.
- **Stili di gioco** (Fase D, `godot/sim/stili.gd`): nella Rosa, tasti **Attacco** e **Difesa**: attacco (Equilibrato, Contropiede,
  Possesso, Fasce, Lanci lunghi) e difesa (Equilibrata, Pressing, Catenaccio, A uomo, Fuorigioco). Valgono per i
  compagni della CPU e per gli avversari (stile fisso per squadra, mostrato nell'hub). Campi `stileAtt`/`stileDif`
  della squadra del Match e del salvataggio; senza, motore identico a prima.
- **Duello** (portatore a 7 m da un difensore davanti, anche "per linee": vedi Scatto): visuale bassa, tempo all'8%. Si
  passa a qualunque compagno **solo disegnando** fino al compagno (il tocco sul compagno non passa più, 2026-11-20);
  oppure tasto **Dribbling** in basso. Il tasto **prenota** il dribbling (2026-11-21): sparisce e il portatore corre
  verso il difensore puntando il lato scelto; il dribbling vero (esito, giochetto) parte solo a 2 m
  dal difensore (`DRIB_NEAR`, al massimo 1,2 s dopo il tocco, `DRIB_BOOK_MAX`). **Regia del dribbling** (Godot, Luis
  2026-11-24, `scripts/partita/dribbling_regia.gd`): dal tocco alla fine il tempo resta in rallenty (40% nella corsa,
  30% nel giochetto e nel sorpasso, poi torna normale piano, `USCITA_K`), la telecamera gira di 45° intorno al
  portatore (dalla parte opposta al lato del dribbling, dal 2026-11-26), più bassa e vicina (`dribble_view` in `camfit.gd`, `_drib_step` in
  `telecamera_partita.gd`), poi torna dritta da sola; il timer del rallenty non conta. **Giochetti a velocità normale** (Luis 2026-12-12, "sposta solo la telecamera, mettile a velocità
  normale"): `TS_CORSA` e `TS_GIOCHETTO` = 1, resta solo il giro della telecamera; poi 0,8 (Luis 2026-12-13, "troppo
veloci", scelto da 5 video dal 10% al 50% più lento, "20% è perfetto"; i video si rifanno con `partita.tscn --
--scena=dribbling_ok --giochetto=ID --ts-skill=X` e `--write-movie`); i test delle gambe misurano le
  coreografie al passo del vecchio rallenty (`TS_MISURA` 0,3). Nel motore (solo con
  `rifiniture`, `dribShow` in `sim/duel.gd`): riuscito = il portatore frena davanti al difensore, finta di lato dal
  lato opposto per `DRIB_SHOW_T` 0,35 s col giochetto a schermo (difensore battuto che si butta verso la finta e
  interviene a vuoto), poi cambia direzione e scatta oltre più veloce (`p.burst`, evento `dribble_go`); fallito = frena (non gli finisce
  addosso), contrasto del difensore e portatore che inciampa (`vista.dribbling` / `vista.dribbling_go`).
  **Animazioni del dribbling** (Luis 2026-11-24, "animazioni da rivedere"; rifatte il 2026-11-26, "fanno pena", e
  di nuovo una per una il 2026-11-27): coreografie calcolate ancorate al campo (`scripts/partita/mosse/coreo.gd`):
  piedi fermi a terra finché appoggiano, passi programmati dove sarà il corpo (più un passo da solo se una gamba si
  allunga troppo), pallone mosso solo dai tocchi (a terra o in volo; il piede
  può restare "legato" al pallone: suola che lo trascina), giro del corpo per chiavi, piedi che restano fuori dal corpo
  dell'altro (`ostacolo`). **Gambe mai deformate**: il ginocchio piega sempre davanti al corpo (`GINOCCHIO_YAW`), un
  piede a terra gira sul posto col corpo (`TORSIONE_MAX`), un piede in volo non va oltre la gamba (`ALLUNGO_VOLO`) e
  non resta sospeso (`VOLO_MAX`), allo scatto (`taglia`) riparte da dov'è.
  **16 giochetti veri**, **uno per file** in `mosse/skill/<id>.gd` (`a(c, S, g)` = la finta, dura `show`;
  `b(c, S, tg)` = dallo scatto `dribble_go`), registro `mosse/coreo_skill.gd`, aiuti comuni `skill/comune.gd` (`K.`:
  `via`, `rincorsa`, `passo`, braccia), tabella `sim/skill.gd` (stesso `id`): finta di corpo, stop e via, suola,
  doppio passo, croqueta, finta di tiro, taglio secco (chop), finta e giro (Cruyff), colpo di tacco, **pedalata**
  (giri alternati del piede intorno al pallone), elastico, tunnel, veronica, elastico inverso, sombrero,
  **bicicletta** (per Luis = "rainbow": pallone portato su dietro il polpaccio e alzato col tacco sopra la testa
  propria e del difensore). Il giochetto lo **sceglie il motore** (solo con `rifiniture`, evento `dribble`: `skill`,
  `show`): più Dribbling (`drb`) = più scelta e i difficili più spesso (`Skill.scegli`; tunnel, sombrero e bicicletta
  solo col difensore davanti), con un generatore a parte (`skillRng`: la sequenza di `rnd()` e l'esito restano
  identici); ognuno dura il suo tempo prima dello scatto (`show` 0,38-0,7 s).
  **Base di 13 giochetti nuovi** (2026-11-27; il `ponte` tolto da Luis il 2026-11-28, "va via la palla": in tutto 28): `suola_via`, `finta_rientro`,
  `doppiopasso_inv`, `suola_180`, `elastico3`, `giro_tocco`, `waka`, `colpetto_giro`, `cucchiaio_finta`, `abracadabra`, `veronica_classe`,
  `tornado`: riga in `sim/skill.gd`, voce nel registro e file `skill/<id>.gd` **provvisorio** (copia di un giochetto
  simile, coi suoi numeri): da rifare uno per uno sul gesto vero; i test comuni li prendono da soli dal registro.
  **In corsa, senza fermarsi** (Luis: "si pianta prima del giochetto"): durante il giochetto il motore porta il
  portatore avanti e di lato (`av`, `lat`, `vel` × `DRIB_SHOW_V` 4,2 m/s, `dribShowSteer`), il difensore indietreggia
  davanti a lui (`DRIB_GAP` 2,6 m) e i piedi fanno passi di corsa (`appoggia_corsa`, `K.rincorsa`).
  **Pallone staccato con fisica vera** (tunnel, sombrero, bicicletta; Luis: "torna magneticamente, deve andarlo a
  prendere lui"): al calcio (`tk`) parte un pallone che si vede (`ball.finto`, `dribPallaLancia`: rasoterra tra le gambe
  del difensore o pallonetto sopra la sua testa, attrito e gravità di `C.ballPhys`), il portatore gli gira intorno e lo
  va a riprendere (`dribChaseStep`, evento `dribble_presa`); per le regole il pallone resta suo. Durante
  l'inseguimento non si aprono duello né fuga (`dribBusy`) e dopo la presa c'è un attimo di respiro (`duelCd`).
  Difensore secondo il giochetto (`coreo_dribbling.gd`): si butta sulla finta e affonda basso a vuoto, gambe larghe e
  poi si torce a guardare dietro (tunnel), guarda in su e indietreggia (sombrero, bicicletta), si copre dal tiro (finta
  di tiro). **Corpi staccati**: dal dribbling prenotato in poi il difensore resta ad almeno `DRIB_GAP` 2,6 m dal
  portatore (1,9 m nel sorpasso, 1,5 m nell'inseguimento, 2,3 m nel fallito; indietreggia lui, mai il portatore) e la
  telecamera della regia sta dalla parte opposta al lato del dribbling (45°, `GIRO`; nel **tunnel quasi dritta**,
  `GIRO_SKILL` 12°: il difensore di fronte a gambe aperte), più vicina (`DRIB_DIST` 7,5 m). Dopo lo scatto il rallenty
  dura ancora secondo il giochetto (`DOPO_SKILL`). Il **nome del giochetto** è una nota piccola in alto
  (`hud.nota`, non copre il portatore; dal 2026-12-01 dura `NOTA_MS` 1,5 s, prima 0,7 s e quasi non si vedeva).
  **Scritte della partita sempre dentro lo schermo** (Luis 2026-12-01, "scritte a metà, fuori schermo"): la Label
  della scritta grande si allargava col titolo lungo di inizio partita e non tornava stretta, così le scritte dopo
  ("Fuorigioco", "Dribbling fallito"...) restavano decentrate e tagliate; ora `big()` la rimette larga quanto lo
  schermo a ogni scritta e rimpicciolisce il carattere finché il testo entra (`dim_che_entra`, margini `BIG_MARGINE`,
  al minimo `BIG_DIM_MIN` va a capo); "Di testa!"/"Respingi!" sopra il cerchio restano dentro i bordi. Test
  `tests/test_scritte_hud.gd`. **Fallito**: affondo del difensore con l'interno del piede, il portatore cade
  su un ginocchio con una mano a terra e si rialza (`DRIB_KO_STUN` 0,6 s fermo).
  **Portatore di corsa** (`figura.gd` `_corsa_col_pallone`): busto più dritto, braccia strette che vanno a tempo con
  le gambe. I dribbling dell'IA tengono i giochetti di prima (`giochetti.gd`). **Test**: `tests/test_skill.gd` (motore,
  tabella), `tests/test_dribbling_inseguimento.gd`, `tests/test_coreo.gd` (tutti i giochetti: piedi, pallone,
  compenetrazione dei due corpi), **`tests/test_skill_<id>.gd` uno per giochetto** (la traccia in comune è
  `traccia(id)` in `test_skill_finta.gd`), `tests/test_skill_gambe.gd` (tutti i giochetti e il fallito, portatore e
  difensore: niente salti di caviglie e ginocchia da un fotogramma all'altro, gambe mai una dentro l'altra, mai
  stirate, ginocchio mai al contrario). Prove:
  `prova_vista.tscn -- --scena=dribbling_ok|dribbling_ko --seme=1 [--giochetto=ID] [--vista=lato|largo|diag|alto]`
  (da vicino, un passo del motore per fotogramma come in partita; anche
  `partita.tscn -- --scena=dribbling_ok --giochetto=ID`: la telecamera vera); misure:
  `-s res://tools/diag_gambe.gd [-- --id=ID --chi=p|o]` (gambe), `-s res://tools/diag_skill.gd -- [--ko]
  [--giochetto=ID] [--righe]` (distanze), `-s res://tools/diag_coreo.gd`.
  Esito con la stessa probabilità di prima. Prove: `--scena=dribbling|dribbling_ok|dribbling_ko`. Lato: opposto allo sbilanciamento del
  difensore, verso lo spazio libero, sempre verso il centro entro 8 m dalla linea laterale (`dribSide`); il giochetto va
  da quel lato (`e.side`) e il portatore gli passa accanto senza attraversarlo. Se il duello finisce prima (palla persa,
  passaggio, difensore lontano) la prenotazione si annulla. L'IA dribbla subito, a 3,2 m, come prima.
- **Area di tiro** (ultimi 20 m prima della porta avversaria, col pallone): tempo al 22%; linea in porta = tiro,
  ogni altra linea = passaggio (fino a un compagno entro 5 m, o nello spazio). Anche sulle rimesse il passaggio si disegna.
- **Timer del rallenty** (Godot, Luis 2026-11-23): il rallenty col pallone (duello, fuga, area di tiro) dura al massimo
  **10 secondi veri** (`RALLENTY_MAX_S` in `godot/scripts/partita/timer_rallenty.gd`), con un cerchietto bianco sopra il
  portatore che si svuota; mentre il dito disegna il timer è fermo. Scaduto senza linea né tasto, `m.userCalm` chiude
  duello/fuga e il gioco torna a velocità normale col portatore che va da solo; per lo stesso portatore duello e fuga
  non si riaprono per `CALM_CD` 4 s di partita, l'area di tiro (se è scaduta lì) finché non perde il pallone. Non nelle
  lezioni dell'allenamento né nelle prove di tiro.
- **Visuale girata col dito** (duello e area di tiro, pallone nostro): trascinare di lato partendo lontano dal portatore
  gira la telecamera intorno a lui (si afferra il campo: 150° per schermo, al massimo ±100°, `src/camuser.js`); niente
  più rotazione automatica. Il tocco breve sul campo o su un compagno lì non fa niente. Resta finché dura il rallenty
  con lo stesso portatore, poi torna dritta da sola.
  **Anche in gioco normale** (Godot, Luis 2026-11-24: "mentre corre da solo vorrei già girare la telecamera"): col
  pallone nostro in gioco, mentre il portatore corre da solo, il dito appoggiato lontano da lui e dal pallone e
  trascinato di lato gira la visuale intorno a lui (stessa soglia, sensibilità e limiti, `drag_cam_on` /
  `ball_cam_on` in `visuale_dito.gd` e `camuser.gd`); il gioco **non rallenta** e il portatore continua da solo; dal
  pallone resta il calcio disegnato (punti dello schermo → campo con la telecamera vera, quindi anche girata).
  La visuale girata resta finché lo stesso portatore ha il pallone; dopo un passaggio a un compagno resta ancora
  `CAM_USER_PASS_HOLD` 4 s finché il possesso è nostro (si vede il passaggio dopo; trascinando di nuovo resta col nuovo
  portatore), perso il possesso torna subito dritta piano (`hold_yaw` in `camuser.gd`, letto da `vista.gd`). Senza
  pallone vedi sotto. Le frecce d'aiuto dell'HUD restano solo nei rallenty.
  **Calcio d'inizio e difesa** (Luis 2026-12-02, "calcio d'inizio deve avere telecamera ruotabile", "anche quando si
  difende voglio sia ruotabile", `kickoff_cam_on` / `defense_cam_on` in `camuser.gd` e `visuale_dito.gd`): sul calcio
  d'inizio (di chiunque) dito lontano dal battitore nostro = trascinando gira la visuale (vicino = passaggio), su
  quello della CPU tutto lo schermo; in difesa (gioco in corso, possesso non nostro) il dito che parte **subito di
  lato** gira la visuale, quello **tenuto fermo** (`TENUTO_MS`) muove il controllato come prima e poi segue il dito
  anche di lato (`move_partito` in `gesti.gd`), il dito su un nostro giocatore disegna la linea come prima. Girata
  lì, alzato il dito, torna dritta piano (Luis 2026-12-04, `CAM_USER_RETURN_DIF`; prima restava girata finché si
  difendeva, `_yaw_dif` in `vista.gd`). Test in `tests/test_camuser.gd` e `tests/test_gesti.gd`. Prova:
  `res://scenes/partita.tscn -- --scena=giro|giro_linea`.
- **Scatto** (fuga, Luis 2026-11-21): si divide il campo in linee parallele alle linee di porta. Avversario a meno di
  4 m **alla pari o dietro** il portatore (non più avanti di 0,5 m verso la porta avversaria, `LEVEL_TOL`) = niente duello:
  il tempo rallenta (8%), si può **passare** disegnando (ogni linea è un passaggio, niente corsa) e il tasto in basso è **Scatto**; toccandolo il portatore si stacca (+15% di velocità per 1,2 s,
  l'avversario resta indietro e non contrasta per 0,6 s) e prosegue dritto per 14 m. Riesce sempre. Avversario **davanti**
  per linee = duello col **Dribbling** o il passaggio disegnato. L'IA dribbla come prima.
  Godot (Luis 2026-11-23, "dopo lo scatto si blocca"): con `portaAuto` e `rifiniture` la corsa dritta dura quanto lo
  scatto (1,2 s), poi il portatore torna subito alla guida automatica secondo lo stile, e la fuga non si riapre per
  `BURST_FLEE_CD` 3,5 s (prima si fermava sulla meta finché durava il comando, l'avversario lo riprendeva e la fuga
  riapriva il rallenty col portatore fermo).
  Lo stesso dopo il **dribbling riuscito** (Luis 2026-11-25, "dopo una skill il giocatore si ferma", `dribCarry` in
  `sim/duel.gd`): la corsa oltre il difensore punta `DRIB_CARRY` 6 m più avanti (niente frenata sulla meta), la guida
  automatica riparte subito, la fuga non si riapre per `BURST_FLEE_CD`; finché dura `p.burst` l'andatura automatica
  non scende sotto `AUTO_SPD`, e dopo ancora per `DRIB_SLANCIO` 2,5 s (`p.slancio`) non rallenta ad aspettare i
  compagni (se non è pressato). La regia del dribbling dopo lo scatto resta in rallenty solo `DOPO_OK` 0,12 s e torna
  normale in fretta (`USCITA_K_OK`): prima 1,3 s veri al 30% e ritorno lento, a schermo sembrava fermo ("è migliorato
  ma sembra ancora che si fermi"). Test `test_dopo_il_dribbling_riuscito_non_si_ferma`; misura in partite vere:
  `-s res://tools/diag_dopo_dribbling.gd -- --partite=3 --solo-dribbling [--righe]`.
  **Davanti ma decentrato = Scatto** (Luis 2026-12-01, "se il difensore non mi sbarra la strada vorrei avere lo scatto
  per passarlo", con `rifiniture`, `sbarra()` in `sim/duel.gd`): l'avversario più avanti per linee apre il duello solo
  se sbarra la strada; se è poco più avanti (fino a `SCATTO_AVANTI` 2,5 m) e fuori dalla linea di corsa di almeno
  `SCATTO_LATO` 1,6 m (anche dove sarà fra `SCATTO_ANTICIPO` 0,25 s, se taglia verso la strada) è una fuga col tasto
  Scatto; con un decentrato più vicino di chi sbarra la strada più avanti vince lo Scatto. **Pallone allungato**
  (Luis: "il giocatore si allunga la palla un pochino sul primo tocco"): lo Scatto stacca il pallone (`allungo`, calcio
  `"allungo"`) a velocità di scatto + `ALLUNGO_V` 3 m/s; il portatore non lo riprende prima di `ALLUNGO_T` 0,3 s e ci
  corre sopra di scatto (`allungoStep`, il controllo resta a lui), il difensore saltato no (`noP` per `BURST_SHAKE`),
  gli altri sì: chi sta subito dietro lo ruba. Circa 1,2 m più avanti del solito, ripreso dopo ~1,2 s. **Quanto si
  allunga lo decide il Controllo palla** (Luis 2026-12-02, `allungoV` in `sim/duel.gd`): `ALLUNGO_V` 3 m/s a `ctl` 60,
  `ALLUNGO_CTL_K` 0,05 m/s in meno per punto sopra (in più sotto), tra 1 e 4,5 m/s (ctl 95 ≈ 1,25, ctl 45 ≈ 3,75). Test
  `tests/test_scatto_decentrato.gd`. **Scatto verso la strada libera** (Luis 2026-12-21, report "aveva tanto spazio,
  come mai è finito contro l'avversario?", con `rifiniture`, per la persona, `burstLibero` in `sim/duel.gd`): tra il
  verso di corsa e i versi girati di 20° e 40° (`BURST_ROT`, numeri fissi) sceglie quello con la strada più libera per
  `BURST_LOOK` 10 m; dritto se nessuno sta entro `BURST_LIBERO_OK` 5 m dalla linea. Test
  `test_scatto_piega_verso_la_strada_libera`. **I compagni non corrono sul pallone allungato** (Luis 2026-12-14, report "perché il
  campione mi correva incontro? Qui doveva andare verso la porta avversaria e creare spazio"): il pallone allungato è
  senza portatore e il compagno più vicino ci correva sopra come su un pallone libero; ora finché è allungato
  (`allungoDi` in `sim/ai.gd`) la squadra non manda nessuno (`chase` nullo: lo riprende chi ha fatto lo Scatto) e per il
  cervello il portatore resta lui (`cervello.gd support`). Test `test_i_compagni_non_corrono_sul_pallone_allungato`.
  **Dopo lo Scatto non lo riprendono subito** (Luis 2026-12-04, "ci sta che lo raggiungano ma non così in fretta",
  con `portaAuto` e `rifiniture`, `SCATTO_SLANCIO` in `sim/duel.gd`): finito lo scatto, per `SCATTO_SLANCIO` 2,5 s
  (`p.dopoScatto`) la guida automatica corre ad andatura piena (`SCATTO_DOPO_SPD` 1) che scende piano ad `AUTO_SPD`, e
  non si mette a proteggere palla (prima tornava subito ad `AUTO_SPD` e, con l'avversario vicino, ad `AUTO_SPD_SHIELD`
  anche di lato o indietro). Misura nel test: raggiunto dopo ~4,5 s invece di ~3,2, andatura 6,2 m/s invece di 4,3
  (`tests/test_dopo_scatto.gd`). **Dipende dalle velocità dei due** (Luis: "se uno è nettamente più veloce questo gap
  deve ridursi o aumentare"): l'andatura è una frazione della velocità massima del portatore (`vmax`) e chi insegue
  corre con la sua; nel test (velocità 90 contro 45 e viceversa) raggiunto dopo ~6,2 s, ~4,5 s alla pari e ~2,9 s se
  il portatore è il più lento.
- La finta è stata tolta (2026-11-20).
- **Tiro da girato** (Godot, Luis 2026-11-25, con `rifiniture`, costanti `GIRATA_*` in `godot/sim/base.gd`): col corpo
  (`fx`, `fy`) girato oltre 60° rispetto al tiro il tiro è via via più debole e impreciso, al massimo da 150° in su
  (velocità ×0,45, errore ×3,5); vale per tutti, non nei calci da fermo (`launch`). La CPU girata non tira subito: si
  gira verso la porta e tira solo dopo almeno `GIRATA_ATTESA` 0,5 s col pallone (`girataAspetta` in `ai.gd`, `presaT`).
  In grafica il tiro girato oltre 90° è un piatto, non un collo pieno (`mosse/calcio_posa.gd`). Test `tests/test_girata.gd`.
- **Fischio di fine tempo** (Godot, Luis 2026-11-25, con `rifiniture`, `azioneInCorso` in `sim/match.gd`): a tempo
  scaduto col pallone in gioco entro `FISCHIO_ZONA` 25 m da una delle due porte si lascia finire l'azione; il fischio
  arriva quando il pallone esce dalla zona, il portiere lo tiene, c'è un vantaggio o il gioco si ferma (fuori, fallo,
  gol; il rigore si batte), al massimo `FISCHIO_MAX` 25 s dopo. Zona allargata alla **trequarti** (Luis 2026-12-04, "la partita finisce quando non si è dentro la 3/4 avversaria"): `FISCHIO_ZONA` 35 m, prima 25. L'orologio resta a 45'/90'. Test `tests/test_fischio.gd`.
- Calcio d'angolo: telecamera alle spalle del battitore; dito vicino al battitore = cross, lontano = trascinando si gira la visuale.
- **Punizione nostra: lontano dal battitore si gira la visuale** (Luis 2026-12-04, "a volte dalle punizioni per girare
  la telecamera il sistema pensa che la voglio passare là e disegna una linea retta fino al tocco"): sulle riprese il
  dito disegnava dal pallone dovunque si appoggiasse, tranne angolo, nostra rimessa e calcio d'inizio; ora anche la
  nostra punizione col battitore pronto (`freekick_cam_on` in `visuale_dito.gd` e `camuser.gd`, dentro
  `restart_cam_on`): dito vicino al battitore o al pallone = calcio, lontano = trascinando si gira la visuale (la
  telecamera normale gira intorno al pallone, resta girata finché si batte). Le punizioni della CPU e i rigori come
  prima. Test `test_punizione_nostra_lontano_gira_la_visuale_vicino_calcia` in `tests/test_gesti.gd`.
- **Lancio alto che il difensore respinge di testa** (Luis 2026-12-17, due report: "Perché il mio difensore non è andato
  di testa?", "Perché il mio difensore non è intervenuto?"; rigiocati coi motori della 0.1.30 e della 0.1.32): il lancio
  della CPU che dopo il rimbalzo finirebbe in porta `detectShot` lo segna come tiro (`b.shot`, per il portiere:
  `paraLancio`) e con un tiro in volo nessuno colpisce di testa (`airPlay`): il pallone è passato a 0,2-0,8 m dalla
  testa del nostro difensore e l'attaccante lo ha stoppato sotto di lui. Con `rifiniture` il lancio non è un tiro per
  gli altri (`tiroInVolo()` in `sim/base.gd`, usata da `airPlay`, `contacts`, fermatempo di `testa.gd`,
  `acrobazie.gd`). Test `test_lancio_segnato_come_tiro_il_difensore_lo_respinge_di_testa` in `tests/test_testa_contesa.gd`.
  **Tocco col colpo di testa aperto** (Luis 2026-12-19, report della 0.1.33 "Il tocco non disegnava la linea", "Touch
  non funzionante"): su quel lancio `b.shot` resta acceso e `hint` diceva "dive": il dito mandava il tuffo del portiere
  e il colpo andava all'avversario. Ora `diveWin` (`sim/parata.gd`) è falso finché un nostro ha `headWin` (non
  `lost`). Test `test_colpo_di_testa_su_un_lancio_segnato_come_tiro` in `tests/test_gesti.gd`.
- **Annullare la linea** (Luis 2026-12-17, report: "a volte avvio il passaggio ma cambio idea, tirando giù il dito come
  ho fatto io si cancella la linea"): mentre si disegna (calcio, di prima, colpo di testa, linea di difesa) il dito
  negli ultimi `ANNULLA_PX` 44 punti in basso dello schermo accende la striscia rossa "✕ Annulla" (`gesti.annulla`,
  `hud.mostra_annulla`); alzato lì niente ordine, tornando su la linea vale. Test
  `test_dito_alzato_in_fondo_allo_schermo_annulla_la_linea` in `tests/test_gesti.gd`.
- **Colpo di testa senza calcio a vuoto** (Luis 2026-12-11, "colpo di testa: il calciatore tira comunque un calcio a
  vuoto"): la figura riconosceva il colpo di testa solo dal pallone sopra `HEAD_H` 1,3 m; il motore colpisce di testa
  anche più basso (fermatempo con la linea) e lì partiva la clip del calcio. Ora `airHit` segna `p.kickTesta` (falso
  nei calci e nelle respinte di pugno), `figura.gd` e `figura_mocap.gd` lo leggono, il replay lo registra. Test
  `test_colpo_di_testa_basso_niente_calcio` in `tests/test_tiri.gd`.
- **Colpo di testa nel replay** (Luis 2026-12-09, "nei replay si vede che il giocatore non colpisce la palla di testa",
  `replay.gd` `_testa_sul_pallone`): nel motore il colpo parte col pallone fino a ~1 m dalla testa e il salto
  (`kickAnim`) comincia al contatto. `gioco.gd` passa al replay l'evento "testa" (kick `header`); nel replay il salto
  parte `TESTA_ANTICIPO` 0,3 s prima (punto più alto vicino al contatto, il salto vero non riparte) e il pallone viene
  portato piano sulla fronte (`vista.testa_di`, osso Head, `TESTA_SU`/`TESTA_AVANTI`) entro `TESTA_TIRA` 0,25 s dal
  contatto. In `figura.gd` nel replay il salto vale col pallone entro `HEAD_NEAR` 4 m. Solo replay: la partita è
  quella di prima. Test `tests/test_replay_testa.gd`; prova `--scena=testa_gol --replay=porta` (riga "replay: colpo di testa").
- **Replay del gol: si vede chi segna** (Luis 2026-12-02, "replay del goal di testa non si vede il giocatore",
  `scripts/partita/replay.gd`): fino al tiro la telecamera del replay inquadra chi ha segnato (`buffer.tiratore_prima`,
  il calciatore dell'ultimo calcio), non il pallone, poi passa al pallone in `SEGUE_DOPO` 0,5 s di gioco
  (`peso_tiratore`); nella visuale "lato" fino al tiro si avvicina a lui (`LATO_VICINO` 17 m, prima restava sulla
  linea laterale a ~35 m). Prima sul cross il pallone arrivava dalla fascia e chi colpiva di testa entrava
  nell'inquadratura stretta dello schermo verticale solo per un attimo. Prova: `res://scenes/partita.tscn --
  --scena=testa_gol --seme=1 --replay=porta|lato --schermata=DIR/r.png --ogni=0.25 --dopo=14` (cross, colpo di testa
  dato al motore, portiere fuori dai pali); test `test_replay_guarda_chi_segna_fino_al_tiro`.
  **Giochetti nel replay** (Luis 2026-12-04, "le skill si devono vedere nei replay"): le coreografie del dribbling
  partono dagli eventi `dribble` / `dribble_go` e poi vanno da sole sulle posizioni; prima il buffer registrava solo
  posizioni e stati, nessuno rimandava gli eventi e nel replay il portatore correva col clip normale. Ora `gioco.gd`
  passa gli eventi a `replay.evento` (col numero `tk.r` con cui la vista ha scelto il giochetto: `vista.dribbling(e,
  es, r)` ridà lo stesso), il buffer li tiene col tempo (`segna_evento` / `eventi_tra`, pochi: niente pose delle ossa né
  costo per fotogramma) insieme al pallone staccato del giochetto (`ball.finto`, Vector3 in ogni campione: tunnel,
  pallonetti) e il replay li rimanda alla vista quando il suo tempo li passa (`_rigioca_eventi`; coreografie azzerate
  a inizio e fine, `vista.azzera_dribbling`). Giochetto poco prima dei 2,2 s: il replay parte `SKILL_ANTICIPO` 0,35 s
  prima, fino a `PRIMA_SKILL` 4,5 s dal gol (`inizio_con_skill`); durante il giochetto va a `SKILL_LENTO` 0,5 fino a
  `SKILL_DOPO` dopo lo scatto (`finestre_skill`), e il replay può durare `DURATA_MAX_SKILL` 7 s veri. Dopo il gol si
  registra solo fino a `DOPO` 0,6 s (`replay.registra`): prima la festa del motore (3,2 s) continuava a riempire il
  buffer da 6 s e prima del gol restavano solo ~2,8 s, quindi un giochetto più indietro era già perso. Prova (righe
  "replay: rigiocato ..."): `res://scenes/partita.tscn -- --scena=dribbling_gol [--giochetto=ID] --replay=porta|lato`
  (dribbling riuscito, poi tiro a porta vuota); test `tests/test_replay_skill.gd`.
- **Rimessa laterale nostra** (Godot, Luis 2026-11-23): quando il battitore è sulla linea (`restart.sulPosto()`) la
  telecamera entra piano alle spalle del battitore, fuori dal campo, girata verso il campo e un po' verso la porta
  avversaria (`throw_view` in `camfit.gd`, `_throw_step` in `telecamera_partita.gd`), col battitore in basso al centro;
  dito vicino al battitore = passaggio, lontano = trascinando si gira la visuale (mai verso le tribune). Le
  rimesse della CPU restano con la telecamera normale.
  Luis 2026-11-24 (`riprese.gd`): il battitore (di tutte e due le squadre) aspetta col pallone sopra la testa
  `THROW_STAND` 1,2 m **oltre** la linea laterale (`throwStand`); al lancio fa i passi fino alla linea (`r.rinc`/`r.pend`,
  `THROW_STEP_SPD`) e il pallone parte da lì, dentro il campo. Con `rifiniture`, mentre si aspetta la rimessa gli altri
  restano dentro il campo (`throwRoom`, dopo `assign`): almeno `THROW_ROOM_MIN` 4,5 m dalla linea, +0,1 m per metro di
  distanza lungo la linea fino a 7 m; i compagni d'appoggio si smarcano a 8-11 m dal battitore (`offerSupport`).
  Misura: `-s res://tools/misura_rimesse.gd -- --partite=40`; prova: `--scena=fuori_lato_cpu` (rimessa della CPU).
- **Rigore con la rincorsa** (Luis 2026-12-02, "nel rigore i giocatori avversari entrano in area e si mettono davanti
  alla porta", "nel rigore metti la rincorsa", con `rifiniture`, `setRestart("penalty")` in `sim/match.gd`): finché non
  si calcia tutti (portieri a parte) restano fermi al posto fuori area dato da `setRestart` (`assign` in `sim/ai.gd`);
  il pallone è sul dischetto (`posato`) e il rigorista aspetta `PEN_RUNUP` 6 m indietro (3,5 fino al 2026-12-15, report "corsa del rigore inesistente": da dietro quasi non
  si vedeva), un po' di lato (`PEN_RUNUP_ANG`); al calcio (dito o CPU) prende la rincorsa e calcia dal pallone (`rinc`/`pend` di `riprese.gd`,
  `runupHit`). Test `tests/test_rigore_rincorsa.gd`.
- **Calcio d'inizio** (Godot, Luis 2026-11-24, opzione `rifiniture`): nel cerchio di centrocampo (9,15 m) solo il
  battitore; tutti gli altri fuori dal cerchio e nella propria metà finché il pallone non è calciato (anche dopo un gol
  e nel secondo tempo): `kickoffClear` in `godot/sim/motion.gd` (messi in campo e ogni passo dell'attesa) e bersagli
  dell'IA in `ai.gd`. Test: `tests/test_calcio_inizio.gd`. **Mai uno dietro l'altro sul bordo** (Luis 2026-12-14,
  report "al calcio d'inizio il coc corre dietro il mio"): punta e trequartista centrali venivano spinti sullo stesso
  punto del cerchio; `kickoffSparso` (motion.gd) li sposta lungo il bordo finché i compagni stanno ad almeno
  `KO_DISTANZA` 3,5 m (posizioni messe in campo e mete dell'attesa).
- **Niente doppio tocco** sui calci da fermo (2026-11-21): chi batte rimessa, angolo, punizione, rinvio, calcio d'inizio o
  rigore non può toccare il pallone finché non l'ha toccato un altro (compagno, avversario o portiere: dopo il palo il
  rigorista no, dopo la parata sì). Niente punizione indiretta: semplicemente non lo tocca (`b.dbl`, `dblBan`). La CPU
  manda sul pallone un altro e il controllo passa a lui; se dopo 6 s nessuno l'ha toccato il battitore torna libero
  (`DBL_FREE`, sicurezza). Il rilancio del portiere dalle mani non conta.
- Difesa: dito su un proprio giocatore e disegna = linea da seguire (tutti tranne il portiere); tieni premuto sul campo =
  muovi il controllato. Le linee di difesa sono lunghe al massimo 14 m (**7 m nel gioco**, Luis 2026-12-04: "riduci della metà
  la distanza di questa freccia, voglio che possano fare meno strada": `RUN_MAX_LEN_RIF` con le rifiniture,
  `runMaxLen()` in `sim/match.gd`, anche la linea a schermo in `gesti.gd`; test in `tests/test_defense.gd`); finita la linea il giocatore torna alla CPU.
  **La linea dura un tempo, non una distanza** (Luis 2026-12-17, report "il centrocampista non seguiva la linea che
  disegnavo (spariva appena fatta)" e poi "se la disegno io la linea il giocatore deve andare... farei che al posto della
  distanza sparisce dopo un tot di tempo. Calcolalo tu il migliore"; dal 2026-12-13 spariva oltre 15 m dal portatore):
  con `rifiniture` la linea dura al massimo `RUN_TTL_RIF` 2,5 s (`userRun`), poi il giocatore torna alla CPU. Misura
  (`tools/misura_linea_difesa.gd`): una linea di 7 m si fa in 1,0-1,2 s da fermi, fino a 1,9 s correndo al contrario o
  a zig-zag; 2,5 = quella più lenta +30%. Il giocatore che taglia un angolo passa al punto più avanti già più vicino
  (`_puntoSaltato`, al massimo `PATH_LOOK` metri di linea più avanti: la linea a U non salta alla fine), così non torna
  indietro a prendere i punti saltati (era l'"avanti e indietro sulla linea" del 2026-12-13). L'ultimo punto lontano dal
  pallone (oltre `RUN_FINE_PALLA_M` 3 m) vale raggiunto a `PATH_REACH`. Test in `tests/test_defense.gd`.
  Senza linea la CPU difende (2026-11-20): uno (due vicino alla nostra porta) pressa il portatore, gli altri rientrano
  dietro la palla nella loro posizione; la linea disegnata ha sempre la precedenza. Contrasto un po' "magnetico" per chi
  muove la persona; un passaggio avversario intercettato dà il possesso. La scivolata del giocatore è stata tolta. Raggio di
  intercetto = difesa del difensore contro passaggio di chi passa.
- **Linee blu che spariscono al recupero** (Luis 2026-12-02, "dopo aver ripreso palla le frecce blu devono
  sparire", con `rifiniture`, `give()` in `sim/motion.gd`): appena la squadra riprende il pallone tutte le sue linee di
  difesa finiscono, anche quella di chi l'ha preso (`followRun` la toglieva solo agli altri: la sua restava a schermo e
  tornava valida se perdeva di nuovo palla). Test `test_ripreso_il_pallone_le_linee_di_difesa_spariscono` in
  `tests/test_rifiniture.gd`.
- **Contatti e recupero palla** (Godot, Luis 2026-11-24, `godot/sim/contatti.gd`, opzione `"contatti": true` del Match
  messa dal gioco, spenta nei confronti col JS): i giocatori si spingono via morbidamente sotto `SEP_R` 0,9 m tra i centri
  (le figure ×1,25 a 0,7 m si compenetravano; chi va addosso perde la velocità verso l'altro, il portatore non viene
  spostato). Quando la persona recupera il pallone dalla CPU: protetto per `RESPIRO_PROTECT` 0,8 s e gli avversari entro
  2,5 m non contrastano per `RESPIRO_CD` 1,1 s. Passaggio della persona: chi stava entro `SHIELD_NEAR` 1,5 m dal pallone
  (o entro 2,5 m ma non sulla linea) non lo intercetta nei primi `SHIELD_D` 3 m. Misure: righe CONTATTI/RECUPERI/PASSAGGI P
  di `tools/controllo_gameplay.gd` (`--senza-contatti` per confronto); prove: `prova_vista --scena=contatto --dist=0.7`,
  `--scena=recupero` (anche nel gioco).
- **Falli** (Godot, Luis 2026-11-24, `godot/sim/falli.gd`, opzione `"falli": true` del Match messa dal gioco, spenta in
  lezioni, prove di tiro e confronti col JS): pochi, circa 2-3 a partita (tempi da 2:30). Solo sui contrasti **da dietro**
  o **di fianco un po' dietro** (il frontale resta pulito) e **in ritardo** (addosso di corsa a chi ha appena calciato);
  più falli con più velocità, meno difesa, pioggia; la squadra della persona ×0,3; il portiere mai. Usa `foulCall`
  (`motion.gd`): giallo (secondo = rosso, espulso), rigore in area (fallo in ritardo sul tiro in area: il tiro va avanti,
  rigore se non è gol), vantaggio o punizione con barriera. HUD: cartellino disegnato sopra la scritta (`hud.mostra_cartellino`); Ammonizioni/Espulsioni nel tabellino.
  Prove: `--scena=fallo|rigore|espulso`.
- **Arredo dello stadio** (Luis 2026-12-28, foto di un video su Blender "possono migliorare il mio gioco?", `scripts/stadio/
  arredo.gd`, solo grafica): tra cartelloni e tribune pista di cemento (texture e normali a codice, `materiale_cemento`,
  anche sui muri), ringhiere, striscioni e panchine coi colori delle squadre (`imposta_colori`), scalette tra i settori
  (`sulla_scaletta`: lì niente tifosi), tettoie dietro le porte aperte al centro per il maxischermo, fotografi, steward,
  cameraman. Mesh fuse coi colori nei vertici (~6 chiamate di disegno in più); le persone spariscono se la telecamera è
  oltre quella linea (`cam_dietro`) e a qualità minima. Giacche dei fotografi mai del colore di una maglia. Misura e foto:
  `-s res://tools/misura_stadio.gd -- --cartella=DIR`; test `tests/test_arredo.gd`.
- **Meteo** (2026-11-21, campo facoltativo `meteo` delle opzioni del motore, senza = come prima): **pioggia** = palla più
  veloce (attrito del rotolamento ×0,75), scivolata ×1,3 e chi perde un contrasto resta fermo ×1,25; **neve** = palla
  più lenta (×1,35). Sereno e nuvoloso non cambiano niente. Il meteo e l'ora (pomeriggio, tramonto, notte coi fari)
  si scelgono solo nella versione Godot (`godot/scripts/partita/meteo.gd`, col seme; in campionato secondo la giornata).
- **Colpo di testa controllato** (Godot, Luis 2026-11-22, `godot/sim/testa.gd`): pallone alto di un compagno (cross,
  lancio, angolo) che sta per arrivare ad altezza di testa a un nostro attaccante entro 17 m dalla porta avversaria =
  **fermatempo**: il tempo si **ferma del tutto** (niente rallenty, Luis 2026-11-23) per **4 secondi veri** (3 fino al 2026-12-02, Luis: "aggiungi 1 secondo")
  (`TESTA_FERMATEMPO_S` in `scripts/partita/fermatempo_testa.gd`; se il dito sta ancora disegnando si aspetta che lo
  alzi), visuale vicina come nel tiro (`head_view` in `camfit.gd`: chi colpisce grande in basso, la porta sopra),
  controllo a chi colpisce, come col pallone nel rallenty (dito vicino a lui = linea, lontano = trascinando gira la visuale), cerchio giallo intorno a lui che si svuota con la scritta piccola "Di testa!". Linea col dito
  verso la porta = colpo di testa lì (precisione secondo `tes`), verso un compagno o il campo = sponda; disegnata la
  linea il tempo torna normale e il colpo parte appena arriva il pallone. **Finiti i 4 secondi senza linea il pallone è perso** (`headExpire`: non si disegna più) (nessun
  compagno lo tocca: passa sopra, lo prende la difesa o il portiere). Senza fermatempo i colpi di testa restano
  automatici come prima. Il cross alto si disegna col tratto curvo. Il fermatempo si apre solo se nessun avversario
  (portiere compreso) arriva sul pallone chiaramente prima; il difensore che arriva insieme se lo contende in salto
  (chi ha già disegnato la linea ha un piccolo vantaggio, `HEAD_DUEL_EDGE`); con la linea il colpo parte anche se il
  pallone arriva un po' più basso (al volo).
  **Salto conteso** (Luis 2026-11-24, `kind` "def" / "pass" di `HeadWin`): stesso fermatempo (tempo fermo 3 s, stessa
  visuale e cerchio) anche **in difesa** sui palloni alti della CPU (cross, lanci) a più di `HEAD_DEF_ZONE` 15 m dalla
  metà campo verso la nostra porta e **sui nostri passaggi alti** (da 1,7 m in su, `HEAD_PASS_LO`) a più di
  `HEAD_PASS_ZONE` 15 m nella metà avversaria (a centrocampo il salto resta automatico come prima), ma solo se un avversario è **attaccato** a chi colpisce (`headRival`: entro `HEAD_ATT_NEAR`
  2,5 m da lui, arriva entro `HEAD_ATT_R` 1,5 m dal punto al più `HEAD_ATT_T` 0,3 s dopo di lui e non dopo il pallone)
  e il nostro **vince il salto**, deciso col seme prima di aprire (`headDuelRoll`: come `aerialDuel`, `tes` più
  anticipo). In difesa la scritta è "Respingi!" e la linea è sempre un passaggio/rinvio di testa (anche se finisce in
  porta, `headCanShoot`); sul passaggio si tira solo entro 17 m dalla porta. Passaggio di testa lungo al massimo
  `HEAD_PASS_MAX` 30 m. **Senza linea entro 4 s, o col salto perso, colpisce l'avversario** (`headGive`: lui di testa
  con la sua IA, tiro o respinta se può, altrimenti `headRivalHit` a un compagno libero più avanti; il nostro non tocca
  il pallone). Senza avversario attaccato tutto come prima: il lancio sulla fascia si controlla e si corre. I cross in
  attacco (`kind` "att") restano identici. Prove: `--scena=testa_difesa|testa_difesa_linea|testa_passaggio|
  testa_passaggio_linea|testa_fascia`; test `godot/tests/test_testa_contesa.gd`.
  **Rinvio del portiere avversario** (Luis 2026-12-08, "quando il portiere avversario rinvia non posso mai intervenire,
  se rinvia alto e il mio giocatore è in traiettoria si avvii il timer per il colpo di testa", `headRinvio` in
  `sim/testa.gd`): sul lancio alto del portiere della CPU il fermatempo "Respingi!" si apre in ogni zona del campo per
  il nostro che arriva sulla traiettoria, anche senza avversario attaccato (allora niente sorteggio del salto; senza
  linea il pallone è perso come nel cross); con un avversario attaccato resta il salto conteso. Test in
  `tests/test_testa_contesa.gd`.
  **Cross o filtrante** (Luis 2026-11-24, "l'attaccante la riceverebbe, la controllerebbe e andrebbe avanti"): il
  fermatempo "att" (e il colpo di testa automatico verso la porta, `airPlay`) vale solo sui **cross** (`headCross`):
  da angolo o punizione (`kick.rs`), partiti dalla fascia (oltre `HEAD_CROSS_X` 17 m dal centro, `kick.x0`) o che
  arrivano di traverso (più di `HEAD_CROSS_ANG` 35° dalla direzione della porta). Il lancio dritto dal centro verso la
  porta è un **filtrante**: l'attaccante lo controlla e va avanti (il salto conteso col difensore attaccato resta).
  Nel motore vale solo con l'opzione `"testa": true` (la mette il gioco; i confronti col JS restano identici).
- **Riprese senza teletrasporto** (Godot, Luis 2026-11-23, `godot/sim/riprese.gd`, opzione `"riprese": true` del Match
  messa dal gioco, spenta in allenamento/prove e nei confronti col JS): rimessa, rinvio dal fondo e angolo non hanno più
  il nero né il battitore messo sul posto. Il pallone esce e si ferma poco fuori; il battitore corre a prenderlo, si
  china, lo raccoglie e lo porta al posto (rimessa: 1-2 passi oltre la linea, dove l'ha raccolto entro 3 m dall'uscita). Rinvio e
  angolo col pallone lontano (oltre 9 m dal posto) o dietro la rete: lo prende il **raccattapalle** di quel fondo
  (`godot/sim/raccatta.gd`, due ragazzini in tuta giallo fluo, uno dietro ogni porta davanti ai cartelloni, grafica in
  `scripts/partita/raccattapalle_vista.gd`): corre al pallone sempre fuori dal campo girando intorno alla rete, si
  china, lo raccoglie, si gira e lo lancia a due mani (clip della rimessa) col pallonetto al battitore, poi torna
  camminando al posto; non è un giocatore, niente numeri casuali. Il pallone fermo non resta mai dentro la rete. La
  rimessa la va sempre a prendere il battitore. Rinvio e angolo: appoggia il pallone, fa
  2 m indietro un po' di lato e al calcio prende la rincorsa. Gli altri vanno di corsa ai loro posti; la telecamera segue
  il pallone (l'angolo entra piano nella sua visuale). Durante la scena (`restart.scena`) non si batte; un tocco la fa
  andare ×3 (`SCENA_VELOCE` in `gioco.gd`, vale anche per il raccattapalle). Rinvio e angolo vanno da soli al doppio della velocità
  (`SCENA_FONDO`, Luis 2026-11-23: metà del tempo): rimessa ~2,7 s, rinvio ~2,5 s, angolo e raccattapalle 2-4 s. Prove:
  `--scena=fuori_lato|fuori_fondo|fuori_fondo_vicino|fuori_rete|fuori_angolo`, sequenze con `--schermata=... --ogni=0.5 --dopo=6`.
  "Tutto nero" (Luis 2026-11-24): la meta del raccattapalle non sta mai dentro il rettangolo della rete
  (`raccattaFuoriRete`; prima, col pallone fermo nel fondo della rete, diventava NaN e trascinava pallone e telecamera);
  la telecamera scarta pose non finite (`posa_valida` in `telecamera_partita.gd`). Controllo a schermo spento, partite
  vere col dito finto: `-s res://tools/controllo_telecamera.gd -- --semi=4 --da=100 --nodi`; test `tests/test_nero.gd`.
  **Tiro fuori sul fondo** (Luis 2026-12-04, "i tiri fuori sembrano essere dentro, anche se escono si teletrasportano.
  Falli proseguire fino al pubblico e fai dare al raccattapalle un pallone nuovo"): la causa era la grafica
  (`vista.gd` `_dentro_la_rete` chiudeva nella rete, sotto il tetto, ogni pallone dietro la linea entro 25 cm dai pali e
  fino a 80 cm sopra la traversa, anche quello uscito; poi saltava fuori quando usciva da quel riquadro) più il motore
  (pallone fermato di colpo a `SCENE_OUT_Y` 2,2 m dietro la linea, cioè dentro il fondo della rete a schermo, e niente
  telo: il rasoterra largo verso il centro passava attraverso il lato). Ora `_dentro_la_rete` vale solo a gioco fermo
  per gol (`phase == "goal"`); nel rinvio e nell'angolo (`fondoMuri` in `riprese.gd`) il pallone uscito frena solo a
  terra, la rete lo respinge da fuori (`_netHit`: lato sui pali, tetto sopra la traversa su cui scivola dietro, fondo
  inclinato, volume allargato del raggio a schermo `NET_R`), rimbalza sui cartelloni (`BOARD_*`, a `HL + 5,5` e
  `HW + 5`, alti 0,92: più alto ci passa sopra; rimbalzato verso il campo si ferma a `LINE_GAP` 0,2 m dalla linea, mai
  dentro) e si ferma contro il pubblico (`STAND_*`, `HL + 18`, `HW + 8`). Oltre i
  cartelloni (`traPubblico`) o fermo dove il raccattapalle non arriva il raccattapalle **non va a prenderlo**: si china
  dov'è e ne prende uno nuovo (`raccattaNuovo`, `r.nuovo`, evento `palla_nuova`), poi mira e lancia come sempre (il
  pallonetto che passa sopra la rete vola più alto e più a lungo per non bucarne il tetto, `lobSopraRete`); quello
  vecchio (`pallaVecchia`, solo da vedere, `_ball_vecchio` in `vista.gd`) finisce il volo, resta laggiù e sparisce al
  calcio della ripresa. Il battitore della scena di rinvio/angolo arriva fino ai cartelloni (`largoP`, `LARGO_*` in
  `motion.gd`); la telecamera nella scena segue il pallone al più fino ai cartelloni e senza stacchi
  (`SCENA_FUORI_*`). La rimessa resta com'era. Prove: `--scena=tiro_alto|tiro_largo`; test `tests/test_tiro_fuori.gd`.
- **Retropassaggio** (Luis 2026-12-01, opzione `"retropassaggio": true` del Match messa dal gioco, `retroOn`): il
  portiere che riceve un calcio di piede o una rimessa di un compagno non lo prende in mano (niente ripresa "gk",
  `retropassaggio()` in `give()` di `sim/motion.gd`, evento `retropassaggio`, nota "Retropassaggio: solo coi piedi"
  per la mia squadra): lo gioca coi piedi (CPU: `carrierAI`; il nostro resta fermo e il passaggio lo sceglie il dito).
  Di testa sì (`Kick.testa`, messo dai colpi di testa di `testa.gd`). Test `tests/test_retropassaggio.gd`.
- **CPU che aggredisce vicino all'area** (Luis 2026-12-01, "corrono indietro e mi permettono un tiro troppo pulito",
  con `rifiniture`): col portatore della persona entro `AGGR_ZONA` 32 m dalla linea di fondo della CPU (e non oltre
  `AGGR_LARGO` 22 m dal centro) il giocatore più vicino tra lui e la porta (`blocker`, `_aggrBlocker` in `sim/ai.gd`)
  gli esce addosso di corsa davanti sulla linea verso la porta (`AGGR_GAP`), e il pressatore va di corsa. Misura:
  riga PRESSIONE SUI TIRI di `tools/controllo_gameplay.gd`.
- **CPU che pressa chi sta davanti** (Luis 2026-12-09, "i difensori restano indietro e non pressano il portatore",
  con `rifiniture`, `computeChasers` in `sim/ai.gd`): contro il portatore della persona il pressatore della CPU si
  sceglie prima tra chi sta tra lui e la porta (chi è già alle sue spalle oltre `PRESS_DIETRO_M` 1 m conta
  `PRESS_DIETRO_PEN` 9 m in più) e, se è più lontano di `PRESS_CORSA_M` 6 m, gli va incontro di corsa. Prima era
  sempre il più vicino, spesso uno già saltato che lo rincorreva da dietro. Misura col portatore che va da solo:
  pressatore alle spalle a centrocampo dal 41% al 17% delle volte, nella nostra metà dal 51% al 34%
  (`-s res://tools/misura_pressing.gd -- --partite=4 [--senza-dito]`); test `tests/test_pressing_cpu.gd`.
- **Difesa della CPU che non resta nell'area** (Luis 2026-12-10, "i difensori restano ancora troppo indietro quando
  attacco. Li vedo fermi come soldatini e poi di colpo quello di fronte parte verso il mio giocatore", con
  `rifiniture`, `sim/ai.gd`): i difensori seguivano i nostri attaccanti fin dentro l'area piccola col portatore a
  ~28 m (davanti a lui il primo a 15-20 m), e l'uscita (`blocker`) partiva solo entro `AGGR_R` 15 m e col pressatore
  non davanti di 0,5 m. Ora col portatore della persona entro `LINEA_ZONA` 40 m i difensori non scendono più di
  `LINEA_GAP` 10 m davanti a lui (`lineaAlta`, alla fine di `defend`); l'uscita parte da `AGGR_ZONA` 38 m (prima 32),
  fino a `AGGR_R` 22 m e anche col pressatore accanto (lo toglie solo se è avanti oltre `AGGR_PR_AVANTI` 1,5 m).
  Misura `-s res://tools/misura_pressing.gd -- --partite=10 [--righe]` (colonne uscita, davanti oltre 8 m, solo davanti
  al portiere).
- **Telecamera ferma mentre si disegna** (Luis 2026-12-10, "davanti alla porta il giocatore continuava a zoommare e
  dezoommare girando la telecamera e stavo tirando quindi ha disegnato una linea a caso"): nella visuale larga
  (`_wide_step` in `telecamera_partita.gd`) la porta avversaria entrava e usciva dall'inquadratura girando intorno a
  `CAM_USER_GOAL_YAW` 40° e col duello che si apriva e chiudeva; ora la scelta ha l'isteresi
  (`CU.keep_goal_isteresi`, `CAM_USER_GOAL_ISTERESI` 8°), vale anche nel duello e non cambia mentre il dito disegna;
  col dito che disegna e la visuale larga già entrata (`WIDE_FERMA_K`) l'inquadratura resta ferma. Test in
  `tests/test_camuser.gd`.
- **Rovesciata e mezza rovesciata** (Luis 2026-12-11, "i tiri al volo, rovesciata e mezza rovesciata, in base a
  posizione della palla rispetto al giocatore e una statistica", con `rifiniture`, `sim/acrobazie.gd`, strato tra
  `contatti.gd` e `motion.gd`): il colpo verso la porta su un pallone alto di un compagno (CPU `airHit`, persona col
  fermatempo `headStrike`) diventa **rovesciata** se la porta è alle spalle rispetto a dove arriva il pallone (oltre
  ~110°, `ACRO_SCHIENA_COS`) col pallone tra `ROV_LO` 1 m e `ROV_HI` 2,6 m (anche all'altezza della testa:
  `colpoAlto` la preferisce al colpo di testa), **mezza rovesciata** se la porta è di lato (oltre ~70°) col pallone tra
  1 e 1,8 m, solo entro 17 m dalla porta. Statistica: **bravura acrobatica** = Al volo e in girata (`vol`) 60% +
  Agilità (`agi`) 40% (`acroSkill`); sotto `ACRO_MIN` 55 niente acrobazie (colpo di prima). Errore `ACRO_SIG0` +
  (100 − bravura) × `ACRO_SIG_K` (rovesciata 6,4° a 90, 10,6° a 60; al volo normale 6,2° a 60), un po' meno forte;
  dopo il colpo a terra (stato "down", `ACRO_A_TERRA` 0,95 / 0,55 s, `p.acro`/`p.acroT`). Stessi numeri casuali del
  colpo al volo. Grafica: posa calcolata `scripts/partita/mosse/acrobazia.gd` (ramo `R_ACRO` di `figura.gd`, niente
  clip mocap), che parte prima del contatto con `acroPrevisto` (previsione sul volo del pallone, senza numeri
  casuali); scritta "Rovesciata!" / "Mezza rovesciata!"; nel replay (`replay_buffer.gd` registra `acro`/`acroT`).
  Prove: `prova_vista.tscn -- --scena=rovesciata|mezza --lontano=2.2` (righe "prova: ..."), `partita.tscn --
  --scena=rovesciata|mezza`; test `tests/test_acrobazie.gd`.
- **Niente rallenty quando l'avversario mi dribbla** (Luis 2026-12-11, "togli il rallenty dalle skill della cpu,
  non mi piace"): il rallenty del dribbling subito (`rallenty_dribblato.gd`, provato lo stesso giorno) è tolto; il
  dribbling della CPU va a velocità normale come prima.
- **Pesi delle statistiche** (Luis 2026-12-11, con `rifiniture`; test `tests/test_pesi_statistiche.gd`):
  **Controllo palla** = velocità col pallone × (`CTL_V0` 0,79 + `ctl` × `CTL_V_K` 0,0023), +10% da 50 a 90 (prima +4%,
  `ctlSpd` in `sim/motion.gd`); **dribbling** = Dribbling 70% + Agilità 30% (`dribbleSkill`, `DRIB_DRB_K`/`DRIB_AGI_K`
  in `sim/duel.gd`) contro il Contrasto di chi difende, sia nella riuscita sia nella voglia dell'IA di provarci;
  **riuscita minima della persona** (Luis 2026-12-20, report "Il dribling fallisce troppo spesso", "Miglioralo": 94
  contro Contrasto 87 riusciva il 58%): `dribbleChance` per la squadra umana non scende sotto `DRIB_FLOOR` 0,7 ×
  (bravura − `DRIB_FLOOR_DA` 70) / 15, cioè 70% da 85 in su; la CPU come prima (test
  `test_dribbling_bravo_della_persona_riesce_almeno_sette_su_dieci`);
  **stanchezza su tutto** (nel gioco di nuovo accesa dalla 0.1.33, vedi Energia): oltre alla velocità, tutte le statistiche (tranne velocità, accelerazione e Resistenza)
  calano con l'energia fino a `FATICA_MAX` 15% in meno all'energia minima 0,2 (`faticaStats`, `p.fatK`, riscalate a
  passi di `FATICA_PASSO`; azzerate con un cambio). La Potenza di tiro conta poco sui gol (misura
  `tools/misura_tiri_persona.gd -- N tir pot [distanza in più]`: dentro l'area da 50 a 90 circa +3-9 punti di gol, da
  fuori area +1-4).
- **Tiri da lontano della CPU** (Luis 2026-12-09, "l'avversario tira spesso da lontano al posto di cercare di
  avvicinarsi, soprattutto dalle zone centrali", con `rifiniture`, `_lontanoK` in `sim/ai.gd`): oltre `LONG_DA` 20 m
  dalla porta, con campo libero davanti (nessuno entro `LONG_FREE_M` 7 m nel cono verso la porta) la voglia di tirare
  ×`LONG_FREE_K` 0,15 (avanza); e se provare il tiro da fuori si decide una volta per pallone ricevuto (`lontanoDa` =
  `presaT`, `LONG_TRY` 12% + `LONG_TRY_LON` per punto di `lon` sopra 60; chi non lo prova ×`LONG_NO_K`): prima la
  scelta si rifaceva ogni ~0,4 s e da 22-28 m al centro tirava quasi sempre. Misura (12 partite col dito finto,
  `-s res://tools/misura_tiri_cpu.gd -- --partite=12 [--righe]`): tiri da 22-28 m da ~4,7 a 0,7 a partita, dentro
  16 m da 9 a 14. Test `tests/test_tiri_lontani_cpu.gd`.
- **Cervello dei compagni senza palla** (Luis 2026-12-03, "mi corre incontro o taglia dalla parte sbagliata. Manca
  il cervello", `godot/sim/cervello.gd`, tra `ai.gd` e `attacco.gd`, opzione `"cervello": true` del Match messa dal
  gioco tranne lezioni e prove di tiro; spenta = motore identico, confronti col JS intatti): col pallone di un compagno
  ogni giocatore di movimento rivaluta la meta ogni `CV_THINK` 0,4 s (sfasati) tra una ventina di candidati (posto e
  anello intorno, passi, smarcamento dal marcatore, taglio sul lato cieco del difensore fino alla linea del
  fuorigioco, ampiezza, appoggio) con un punteggio: chi arriva prima (velocità vere), linea libera dal portatore e dal
  prossimo (terzo uomo), minaccia, spazio, niente due compagni nello stesso spazio o sulla stessa linea, posto come
  freno, **niente corsa incontro al portatore libero** (appoggio solo se pressato `CV_PRESS` o con meno di
  `CV_FREE_OPZ` linee), niente corsa addosso a un avversario, isteresi. Mai oltre il fuorigioco finché il pallone non
  parte; col passaggio in volo chi taglia va `CV_RUN_OLTRE` 7 m oltre. Niente `rnd()` né sin/cos (1 contro 1). Pesi
  `W_*` in cima al file, regolati con partite senza schermo (numeri prima/dopo in DECISIONI.md). Misura:
  `$G --headless --path godot -s res://tools/misura_cervello.gd -- --partite=10 --seme=1 --cervello=1 [--pesi=F.json]
  [--json=F] [--modo=cpu]` (`--somma=a.json,b.json` somma più pezzi; righe: corsa incontro, coppie, stessa linea,
  linee libere, profondità, ampiezza, tagli addosso/lato palla/lato cieco, spazio alla ricezione, occasioni, xG, costo
  per passo); regolazione: `-s res://tools/allena_cervello.gd -- --cartella=C:/... --lavoratori=3 --pezzi=2
  --partite=20 --generazioni=20` (processi in parallelo, scrive `allena.log` e `migliori.json`; i pesi migliori vanno
  riprovati su semi nuovi prima di scriverli). `controllo_gameplay.gd -- --senza-cervello` per confronto. Test
  `tests/test_cervello.gd`.
- **Zone di movimento** (Luis 2026-12-04, "dai a ogni giocatore dei quadrati (ovviamente invisibili) per cui hanno dei
  massimi range di movimento... si spostano in base alle istruzioni", con le foto della griglia "Senza palla" di un
  gioco di calcio; `godot/sim/zone.gd`, tra `istruzioni_gioco.gd` e `parata.gd`, opzione `"zone": true` del Match messa
  dal gioco tranne lezioni e prove di tiro; spenta = motore identico): campo diviso in 5 corsie × 6 fasce da ~16,7 m
  (riga 0 = propria area); ogni ruolo ha la **forma** delle caselle che deve coprire **senza palla** (`CASELLE_DIF`)
  e **con la palla** (`CASELLE_ATT`), pezzi [colonne verso il centro, righe], i quinti della difesa a tre (QD/QS) la
  loro; ogni istruzione aggiunge o toglie pezzi = cambia forma e numero delle caselle (Luis: "più che un quadrato farei
  delle zone che deve coprire... le istruzioni fanno cambiare forma a questi quadrati, o anche il numero", `ISTR_ZONA`,
  Equilibrato = niente, mai senza caselle). Marca solo chi sta entro `ZONA_MARCA_M` 3 m dalle sue caselle senza palla
  (`zonaMarca` in `defend`/`humanDefend`). **Nel menu** (Rosa → giocatore → Istruzioni): in testa i due campi "Fase
  difensiva" / "Fase offensiva" con le caselle accese in verde, e ogni scelta di un'istruzione di zona ha il suo campo
  piccolo (`Scelte.campo_zone`, `_zone_di` in `rosa.gd`, `caselle_ruolo`); controllo
  `test_rosa_istruzioni_mostrano_le_zone`. Dopo `assign` la meta va nel punto più vicino delle
  caselle (`ZONA_MARGINE` 1,5 m dai bordi). Liberi: chi ha il pallone, chi la persona muove col dito o con una linea
  (finita la linea torna nelle caselle), chi va sul pallone libero, pressatori/copertura/uscita sul portatore, marcature
  sugli angoli, colpi di testa, portiere. Il pressatore si sceglie tra chi ha il portatore entro `ZONA_PRESSA_M` 6 m
  dalle sue caselle (`zonaPen` nelle scelte di `computeChasers`, `ZONA_PEN`). Ali: senza palla dalla terza fascia
  (33 m) in su; misura `-s res://tools/misura_ali.gd -- --partite=8 [--dito] [--zone=0]` (ali dei compagni in difesa:
  ~36/47/64 m dalla propria porta contro 32/43/54 di prima). **Rientro dal fuorigioco** (Luis: "vanno in area e rimangono lì in
  fuorigioco"): col pallone di un compagno chi è oltre la linea di `FUORI_OLTRE` 0,3 m torna di corsa `FUORI_RIENTRO`
  1,5 m dietro (`rientroFuorigioco`; non chi taglia apposta, `_gamble`); misura `-s res://tools/misura_fuorigioco.gd --
  --partite=6 [--zone=0] [--cpu]` (tempo vero col rallenty, come nel gioco). Test `tests/test_zone.gd`.
- **Niente fuorigioco inutili della CPU** (Luis 2026-12-06, "ho notato spesso l'avversario in fuorigioco", con
  `rifiniture`): misura (`tools/misura_fuorigioco.gd -- --partite=6`) 14 fischi alla CPU in 6 partite, quasi tutti di
  una punta già oltre la linea che andava a prendere un passaggio per un altro, o dalle sviste volute della CPU
  (`attacco.gd _misread`). Ora chi era in fuorigioco al calcio di un compagno lo lascia correre se il passaggio non era
  per lui (`lasciaFuorigioco` in `sim/motion.gd`, `Kick.mira` = spec `"per"` dei passaggi della CPU: non lo insegue in
  `computeChasers` e non lo tocca; non il controllato della persona, non i tiri respinti), la CPU non dà il filtrante a
  chi è già oltre (`passOptions`, linea del momento meno `PASS_OFF_TOL`) e le sviste sono ×`MISREAD_RIF_K` 0,3. Dopo:
  6 fischi in 6 partite (uno a partita). Test `tests/test_fuorigioco_cpu.gd`.
- **Niente rimpalli tra compagni** (Luis 2026-12-15, report "serie di rimpalli a centrocampo", con `rifiniture`,
  `MATE_PASS_T` 0,25 s in `sim/motion.gd`): un passaggio con destinatario (`Kick.mira`) non lo fermano gli altri
  compagni appena calciato (due della CPU a 0,7 m se lo fermavano a vicenda 4 volte in mezzo secondo). Test
  `tests/test_rimpalli.gd`.
- **Il destinatario va sul pallone** (Luis 2026-12-19, report "Dove va Paris?" e "il giocatore che si può inserire si
  disinteressa del pallone", con `rifiniture`, `_chaseMira` in `sim/ai.gd`, solo sui passaggi della persona, la CPU come
  prima): sul pallone libero andava solo chi ci
  arrivava prima (anche un altro da lontano) e il destinatario del passaggio (`Kick.mira`) tornava al suo posto. Ora
  va anche lui (`Chase.pm`), di corsa, nel primo punto del volo dove arriva in tempo o dove ci va più vicino (sotto
  `MIRA_ALTO_H` 1,5 m). Il controllo passa subito a lui (`_ctrlDestinatario` in `match.gd`, Luis 2026-12-21: ci andava
  ma telecamera e controllo restavano su un altro). Test `tests/test_passaggio_destinatario.gd`.
- **Portiere lontano da chi batte** (Luis 2026-12-17, report "il portiere stava andando addosso al mio giocatore che
  stava battendo la punizione", con `rifiniture`, `_gkLontanoDaRipresa` in `sim/ai.gd`): sulle nostre riprese il
  portiere andava sempre a 9 m dalla porta al centro; con la ripresa lì vicino resta a `GK_RIPRESA_M` 5 m dal pallone
  sulla linea pallone-porta. Test `test_portiere_non_va_addosso_a_chi_batte_la_punizione`.
- **Esultanza senza statua** (Luis 2026-12-15, "a fine esultanza il giocatore si blocca"): finita l'esultanza prima
  della festa del gol la figura torna sfumando (`ESCE`) a muoversi col motore (`esultanza_regia.gd`); test
  `test_finita_l_esultanza_niente_statua`. Cronaca: col vantaggio il fallo non dice più "punizione" (`Cronaca.vantaggio`).
- **Calcio d'angolo nostro con 4 in area** (Luis 2026-12-15, report "in area voglio i 2 uomini più offensivi e i 2
  migliori di testa. 4 persone in tutto", con `rifiniture`, `sim/angoli.gd`): finita la scena tutti tornavano ai posti
  della squadra. Ora `cornerOrder` (i 2 più offensivi, poi i 2 più forti di testa `tes` + `ele`, anche i centrali,
  poi gli altri) e `cornerPlace` danno a ognuno un posto fisso (`CORNER_ATT_RIF`, i primi `CORNER_AREA_N` 4 in area),
  tenuto mentre si aspetta e col cross in volo (`cornerSpot` in `assign`, `zonaLibera`). Test `tests/test_angoli_attacco.gd`.
- **Distanza sulle punizioni avversarie** (Luis 2026-12-15, report "il campione sta andando a prendere la palla ma
  sulle punizioni ci deve essere la distanza", con `rifiniture`, `distanzaRipresa` in `sim/ai.gd`): chi andava al suo
  posto passava sul pallone; ora chi è nel cerchio della ripresa esce dritto e chi lo attraverserebbe gira intorno
  (`DIST_GIRO` 1 m oltre). Non al calcio d'inizio. Test `tests/test_distanza_ripresa.gd`.
- **Rovesciata che arriva al pallone** (Luis 2026-12-15, report "quella schifezza era una rovesciata? Non ha colpito
  la palla col piede"): con pallone a 2,5 m la posa aveva il piede a 1,37 m. Ora `ROV_HI` 2,1 m (più in alto è colpo di
  testa) e la posa (`mosse/acrobazia.gd` `alza`, `PIEDE_H`, `ALZA_RESA`) alza tutto il corpo all'altezza del pallone
  (`p.acroH` del motore o `acroPrevisto().h`; registrato nel replay). Test `test_il_piede_della_rovesciata_arriva_al_pallone`.
- **Passaggi sulla corsa** (Luis 2026-12-15, report "non si riesce mai a fare un passaggio sulla corsa del giocatore
  perché la palla non ha effetto appena rimbalza e parte dritta", con `rifiniture`, `fisicaPassaggio` in
  `sim/motion.gd`): il lancio disegnato atterrava a 14 m/s e dopo il rimbalzo teneva l'80%, più veloce di chi lo
  inseguiva, e usciva. Solo per i passaggi disegnati della persona (`Kick.sulCorsa`, `Kick.curvaT`): ogni rimbalzo
  tiene `PASS_RIMB` 55%, l'effetto continua `PASS_CURVA_DOPO` 0,9 s dopo il volo (`PASS_CURVA_K` 0,6); anche nella
  previsione di chi va sul pallone (`computeChasers`). `ballPhys` resta quella del web. Test `tests/test_passaggio_sulla_corsa.gd`.
- **Niente compagni ammassati** (Luis 2026-12-15, report "4 giocatori appiccicati a centrocampo, nessuno che partecipi
  all'azione", con `rifiniture`, `_zonaSpazio` in `sim/zone.gd`): i due CC "contenimento" hanno con la palla la stessa
  casella centrale fino a 15 m oltre la metà campo, il cervello li mandava avanti e la casella li fermava sullo stesso
  punto. Ora col pallone nostro chi ha la meta a meno di `ZONA_SPAZIO` 8 m da un compagno (precedenza all'indice più
  basso, il portatore conta dov'è) ne cerca un'altra nelle sue caselle (`ZONA_DIREZIONI`, niente sin/cos per il 1
  contro 1). Partite di prova: coppie di mete a meno di 4 m da 0,13 a 0,01 a campione. Test in `tests/test_zone.gd`.
- **Festa della coppa** (Luis 2026-12-15, "nelle partite di promozione categoria metti un piccolo video della squadra
  attorno al campione, con il campione che alza la coppa (oro se primo, argento secondo, bronzo terzo). Poi man mano
  che la divisione aumenta la coppa diventa più bella ed elaborata. Fai anche scendere intorno le stelle filanti e sullo
  sfondo metti i fuochi d'artificio. Per la champions la coppa è la stessa della champions league, falla simile"):
  schermata `festa_coppa` (`scripts/menu/festa_coppa.gd`) aperta dal CONTINUA del dopo partita prima della schermata di
  sempre (`dopo`/`dopo_arg`): a fine stagione tra le prime 3 (`da_stagione`, dal `season` di `endSeason`) e con la
  finale di Champions vinta (`da_coppa`, `res.coppa.vinta`). Dura `DURATA` 7 s, un tocco la salta. Titolo CAMPIONI! /
  PROMOSSI! / "N° POSTO" / CHAMPIONS VINTA! (`dim_titolo`: più piccolo se lungo). Scena 3D `festa_coppa_3d.gd`: notte,
  campo e stadio, campione al centro che alza la coppa sopra la testa tenendola dalla base (`coreografia_coppa`; coi
  manici la base finiva sulla faccia), 7 compagni che esultano (`COMPAGNI`), telecamera che gira piano, coriandoli e
  stelle filanti (CPUParticles3D), fuochi d'artificio sopra il fondo del campo (`FUOCHI_*`). Coppe fatte a programma in
  `coppa_3d.gd`: metallo per il posto (`metallo`), forma più ricca a ogni divisione (`livello`: Terza calice semplice,
  Seconda base a gradini e manici più grandi, Prima alta con anelli e pomolo); Champions = coppa d'argento grande,
  ovale, manici enormi, base scura con fascia (simile, disegno nostro, niente loghi). Prova: `$G --path godot
  res://scenes/menu/festa_coppa.tscn -- --posto=1 --div=0 [--champions] [--schermata=FILE --dopo=3] [--tempo=S]`.
  Test `tests/test_festa_coppa.gd`, controllo `test_dopo_partita_continua_porta_alla_fine_stagione`.
- **Forza del dito** (Luis 2026-12-15: "più veloce è la linea più il tiro è potente e veloce. Ovviamente misurato sulla
  massima potenza di tiro di quel giocatore. Una sorta di 0-100%... Al momento anche ottimi tiri sembrano mozzarelle",
  con `rifiniture`): `gesti.gd forza_dito` = lunghezza della linea / tempo dal tocco al dito alzato, in schermi al
  secondo: fino a `FORZA_V0` 0,3 = 0%, da `FORZA_V1` 2 = 100% (dai report: passaggi ~1, tiri mirati 0,2-0,5); campo
  `forza` del calcio (anche di prima; registrato col comando). Motore (`launch`, `forzaDito`, `TIRO_FORZA_*`): tiro =
  velocità di prima × `TIRO_FORZA_MAX` 1,15 × da `TIRO_FORZA_MIN` 0,9 a 1 (Luis 2026-12-17, report: "per il tiro
  invece ridurre l'importanza, ovvero il 90% del dato è nelle statistiche potenza tiro, il 10% è in base alla velocità
  di tracciamento"; prima 0,5: potenza 80 da 34 a 38 m/s), a giro più forte e più basso fino a `CURL_FORTE`; passaggi
  ("mitigare la potenza di passaggio in base alla velocità di tracciamento linea"): dito lento = come prima (arriva al
  compagno), veloce = rasoterra e lancio solo per `PASS_FORZA_K` 0,5 della strada verso il più forte (rasoterra al
  massimo ~17,6 m/s invece di 24). CPU e calcio senza `forza` come prima.
  L'anteprima mentre si disegna resta quella senza forza. Test `tests/test_tiro_forza.gd`, `test_forza_del_dito_dalla_velocita_della_linea`.
- **Tiri da lontano meno precisi** (Luis 2026-12-18, report "Perché i miei avversari segnano da distanza così
  esagerate?", "dovrebbe entrarne uno ogni 10 di sti tiri non tutti", con `rifiniture`, solo in gioco, `launch` in
  `sim/match.gd`): l'errore di mira era in gradi e uguale a ogni distanza (~2°, da 20 m 0,7 m), la CPU mira a
  `SHOT_POST` dal palo e da 16-22 m segnava un tiro su due. Oltre `TIRO_LONTANO_DA` 16 m l'errore cresce di
  `TIRO_LONTANO_K` 1° per metro × (`TIRO_LONTANO_B` 1,6 − bravura × 0,01), al massimo `TIRO_LONTANO_MAX` 5° (3° e 20°
  nella 0.1.34-0.1.35: da 25 m tiri a caso, Luis 2026-12-21 "cosa cavolo è successo?"); in cambio il portiere sul tiro
  partito da oltre 16 m reagisce prima (`GK_REACT_LONTANO` 0,6 in meno da 22 m, `gkLontano` in `motion.gd`; misura 16
  partite: CPU da oltre 16 m 9 gol su 54, 17%)
  (`tiroLontanoSig`); vale anche per la persona. Misura (`tools/misura_tiri_cpu.gd -- --partite=16 [--porta]`, 32
  partite): CPU da oltre 16 m da 51% a 13% di gol; `--porta` stampa punto d'arrivo, portiere e reazione di ogni tiro.
  Test `test_tiro_da_lontano_meno_preciso` in `tests/test_tiri_lontani_cpu.gd`.
- **Pallone sotto il tetto della rete dopo il gol** (Luis 2026-12-22, report "Ha bucato la porta…", con `rifiniture`,
  `golSottoIlTetto` in `sim/match.gd`): nella fase del gol `y` si fermava al fondo ma l'altezza no e il tiro che saliva
  volava a 6,9 m attraverso il tetto; ora resta sotto `netTop`. Test in `tests/test_tiro_fuori.gd`.
- **Colpo di testa disegnato più preciso** (Luis 2026-12-22, report "Fuori? È una follia.": da 9 m errore ~9,4°),
  con `rifiniture` `HEAD_HUMAN_SIG_RIF` 0,6 invece di 0,9 (`headSig` in `sim/testa.gd`). Test in `tests/test_testa_contesa.gd`.
- **Calcio d'inizio nostro: visuale al contrario** (Luis 2026-12-15, report "la telecamera deve essere al contrario
  (la palla si passa indietro), dopo il primo passaggio la telecamera ruota lentamente e torna quella standard"):
  finché si aspetta il nostro calcio d'inizio la visuale gira a `KICKOFF_YAW` 180° (`camuser.gd kickoff_mio`), dopo il
  calcio torna dritta piano (`kickoff_ritorno`, `KICKOFF_RITORNO` 1,3: sotto 10° in ~2,2 s, prima 0,9 e ~3,2 s, Luis
  2026-12-17 "deve tornare dritta più velocemente, almeno del 30%"; il dito la ferma come sempre). `vista.gd _yaw_inizio`; il dito
  sulla visuale girata non la fa più scattare a ±100° (`drag_yaw`). Test in `tests/test_camuser.gd`.
- **Fuorigioco dai report di Luis** (2026-12-14, report della 0.1.26 rigiocati con `tools/diag_report.gd -- --file=X.partita
  --da=S --a=S [--chi=nomi]`, che stampa pallone, linea e giocatori; va rigiocato col motore di quella versione, sennò
  la partita cambia): **passaggio della persona = per qualcuno** ("passaggio per Palumbo che si è disinteressato
  dell'azione"): con `rifiniture` il calcio della persona (non il tiro) ha `Kick.mira` = il compagno più vicino alla
  fine della linea entro `MIRA_UMANA_M` 18 m (`miraUmana` in `sim/motion.gd`), così chi era in fuorigioco e riceve il
  passaggio ci va (e si fischia) invece di lasciarlo correre (`lasciaFuorigioco`). **Col passaggio in volo chi è in
  fuorigioco rientra** ("Palumbo nonostante sia in fuorigioco continua a correre in avanti"): `rientroFuorigioco` in
  `sim/zone.gd` vale anche col pallone in volo per chi era in fuorigioco al calcio e non è il destinatario (prima il
  taglio continuava `CV_RUN_OLTRE` oltre la linea, `cervello.gd`). **Viene incontro meno giù** ("il Campione era in
  fuorigioco ed è tornato indietro troppo", campione Falso 9 con Viene incontro): con `rifiniture` l'attaccante con
  Viene incontro sta `INCONTRO_DIETRO_RIF` 4 m sotto la linea (prima `INCONTRO_DIETRO` 11 m: da 8 m oltre la linea
  tornava 19 m indietro, in casa sua; `sim/istruzioni_gioco.gd`). Test in `tests/test_fuorigioco_cpu.gd`.
- **Colpo di testa sul rinvio: fermatempo poco prima del colpo** (Luis 2026-12-14, report: "a cosa serve colpire sul
  rinvio avversario se poi cambia tutto? fai che il rallenty del colpo di testa si avvii poco prima del colpo così che
  posso passarla a un giocatore"): il fermatempo del rinvio si apriva fino a 1,6 s di partita prima del colpo e,
  disegnata la linea, al colpo compagni e avversari erano altrove. Ora sul rinvio il colpo è **prenotato**
  (`headPre` in `sim/base.gd`, `_headDuel` in `sim/testa.gd`: sorteggio del salto conteso come prima, chi colpisce
  corre sul punto con `headRun`, i compagni non toccano il pallone, `headSkip`) e il fermatempo (`headWin`, evento
  `head_win`) si apre solo quando al colpo mancano `HEAD_RINVIO_FERMA` 0,5 s (`_apriHead`). Il gioco non cambia
  (legge `headWin` come prima). Cross e salti contesi come prima. Test `test_rinvio_fermatempo_poco_prima_del_colpo`
  in `tests/test_testa_contesa.gd`. **Anche sui lanci e sui cross** (Luis 2026-12-19, report "nel frattempo sono
  cambiate le posizioni dei giocatori. Non lo avevamo corretto?"): con `rifiniture` anche il salto conteso "def" e
  "pass" è prima prenotato e il fermatempo si apre a `HEAD_RINVIO_FERMA` dal colpo (prima a `HEAD_WIN_T` 1 s); il
  cross in attacco ("att") come prima. Test `test_salto_conteso_fermatempo_poco_prima_del_colpo`.
- **Compiti dei giocatori** (Luis 2026-12-06, "ti mando le immagini di ogni ruolo su FC, adattali al mio gioco", 100 foto
  dei ruoli di un gioco di calcio; `godot/sim/compiti.gd`): ogni ruolo ha 3-5 **compiti** (portiere: classico, abile coi
  piedi, fuori dai pali; terzino: Terzino, Tornante, Tornante offensivo, Falso difensore; DC: Difensore, Stopper,
  Laterale, Regista difensivo; CDC: Centromediano, d'ampiezza, Regista arretrato, Incursore, Contenimento; CC: Box to
  box, Regista arretrato, Contenimento, Regista, Mezzala; esterni: Esterno di centrocampo, Ala, Regista largo,
  Attaccante interno; COC: Regista, 10 vecchia scuola, Mezzala, Attaccante ombra; ali: Ala, Attaccante interno, Regista
  largo; ATT: Attaccante avanzato, Rapace, Falso 9, Torre) e ogni compito 1-3 **modi** (Difensivo, Bilanciato,
  Offensivo, Supporto, Costruzione manovra, Svaria, Versatile, Aggressivo, Riconquista palla, Gioco largo). Ogni modo
  ha la **forma delle zone** senza e con la palla (sostituisce `CASELLE_DIF`/`CASELLE_ATT` del ruolo in
  `zone.gd caselle_ruolo`; le istruzioni di zona la spostano ancora) e le **istruzioni** che mette quando si sceglie
  (`Carriera.setCompito`/`setCompitoPosto`: il compito rimette le tre istruzioni del posto, poi si cambiano una per
  una; "Standard" toglie solo il compito). Salvataggio: chiave `"compito"` = `"<compito>/<modo>"` nelle istruzioni del
  posto (`s.istrModuli`, niente campo nuovo); senza = Standard = motore identico. Il quinto (QD/QS) usa i compiti
  dell'esterno, il portiere ha solo le istruzioni. CPU senza compiti. Menu: Rosa → Istruzioni, in cima "Compito: ..." →
  lista dei compiti → modi con i due campi delle zone (`_voce_compito` in `rosa.gd`, `zone2` in `rosa_scelte.gd`).
  Nel menu delle istruzioni c'è anche un terzo campo, **Conduzione palla** (`CASELLE_COND`/`ISTR_COND`, `caselle_conduzione` in `zone.gd`, solo da vedere: dove porta il pallone secondo le istruzioni "Con la palla", che il motore già usa); le scelte "Con la palla" mostrano quel campo.
  **Con la palla e Fase offensiva dal compito** (Luis 2026-12-12, "non la sceglie più il giocatore ma deriva dalle
  tipologie"): nel menu delle istruzioni restano solo **Compito** e **Fase difensiva**; la spiegazione del compito
  (e di ogni modo) dice anche cosa fa con la palla e in fase offensiva (`Istr.righe_compito`, `_spiega_compito` in
  `rosa.gd`, voce con `righe` 5). `Istr.dal_compito`: quelle due istruzioni = quelle del compito (Standard =
  Equilibrato), la fase difensiva resta quella scelta (se è di mezzo prende quella del compito); usata da
  `setCompitoPosto` e una volta sola sui salvataggi (`_istr_dal_compito`, chiave nuova `s.istrCompito`, anche negli
  slot). `setIstruzione` resta per prove e test.
  **Anche la Fase difensiva dal compito** (Luis 2026-12-22, "metti la fase difensiva dentro a quella sopra. Così una
  persona usa un solo tasto per scegliere il tipo di giocatore"): nel menu delle istruzioni resta solo **Compito**
  (il portiere, senza compiti, tiene le sue tre); la spiegazione dice anche la fase difensiva. `Istr.dal_compito` mette
  tutte e tre le istruzioni del compito; i salvataggi si rifanno una volta (chiave nuova `s.istrCompitoDif`).
  Pro e contro delle schermate di FC non riportati. Test `tests/test_compiti.gd`, controllo `test_rosa_compito_scelto_dal_menu`.
- **Visuale girata in difesa che torna dritta** (Luis 2026-12-04, "in fase difensiva la visuale che sposto deve tornare
  dolcemente dritta, in fase offensiva è giusta"): in difesa, alzato il dito, la visuale torna dritta piano
  (`CAM_USER_RETURN_DIF` 1,2, `ritorno_yaw` in `camuser.gd`, `hold_yaw` non la tiene più in difesa); in attacco e sul
  calcio d'inizio come prima. Test in `tests/test_camuser.gd`.
- **Portiere della CPU sui tiri** (Luis 2026-12-01, "5 tiri 4 gol", "ho tirato male e segnato comunque", con
  `rifiniture`): reazione più corta e legata ai riflessi (`GK_REACT_R` 0,27 s − `GK_REACT_R_RIF` × `rif`, × (1,15 −
  0,3 × forza della squadra), in `detectShot` di `sim/match.gd`; prima ~0,3 s e un rasoterra da 13 m a 2 m da lui
  entrava 9 volte su 10 qualunque fosse la bravura) e tuffo che non arriva oltre `paraReachX` come il manuale
  (`_gkAutoTimed` in `sim/parata.gd`): l'angolino resta gol, il tiro vicino a lui dipende dalla bravura. Il portiere
  automatico della persona resta com'era. Misura: `-s res://tools/misura_tiri_persona.gd -- [N] [tir]`.
  **Da vicino e defilato** (Luis 2026-12-04, "davanti al portiere da solo ma defilato il portiere para sempre il tiro,
  anche a giro", "la rapidità di tuffo deve essere contestuale anche dalla distanza", con `rifiniture`, solo il
  portiere della CPU): col portatore avversario defilato (largo oltre il palo vicino diviso distanza dalla linea, da
  `GK_DEFILATO_A0` 0,36 a `GK_DEFILATO_A1` 1) resta vicino alla linea (`GK_DEFILATO_PROF` 1,5 m) e dentro il primo palo
  (`GK_DEFILATO_PALO`, `_gkDefilato` in `sim/ai.gd`): prima usciva ~4 m accanto al palo vicino, proprio sulla strada
  del tiro sul palo lontano, e lo prendeva da fermo. Il tiro che parte vicino a lui (`Shot.vicino`, 1 entro
  `GK_VICINO_NEAR` 6 m, 0 oltre `GK_VICINO_FAR` 16 m, `detectShot`): reazione +`GK_REACT_VICINO` 0,1 s (non al portiere
  già uscito oltre `GK_REACT_FUORI_DA` 3 m: lì fa da muro), tuffo più corto (`PARA_DIVE_VICINO` 35% di `paraReachX`),
  parata in tuffo più stretta (`GK_PARA_R_VICINO`, `GK_FETTA_VICINO` in `sim/motion.gd`). Da lontano e col pallone
  davanti alla porta niente cambia; il portiere automatico della persona resta com'era. Misura:
  `-s res://tools/misura_portiere_vicino.gd -- [--n=24] [--linea] [--righe] [--por=70] [--zona=defilato] [--mira=giro]`;
  test `tests/test_portiere_vicino.gd`.
- **Portiere che guarda il pallone** (Luis 2026-12-02: "il portiere è spesso girato di spalle... deve essere girato
  solo se sta tornando da un'uscita", con `rifiniture`, `gkGuardaPalla` in `sim/motion.gd`): entro `GK_GIRO_M` 16 m dal
  centro della sua porta, andando indietro o di lato (meno di `GK_AVANTI_COS` verso il campo), resta girato verso il
  pallone (la figura fa i passi all'indietro, `RETRO_V`); più lontano, tornando, si gira e corre. In partite vere era di
  spalle il 30% delle volte, ora 0% (`test_portiere_vicino_alla_porta_non_da_le_spalle` in `tests/test_portiere_lontano.gd`).
- **Portiere** (Luis 2026-11-23): **predefinito automatico** (`gkManuale` false nelle Impostazioni, chiave nuova del
  salvataggio; la vecchia `autoGk` resta ma non conta, `Carriera.portiere_auto`): para il motore di sempre, secondo
  tiro e precisione del tiratore contro la bravura del portiere (misure: `tests/parate_fasce.gd`).
  Con `parata` il portiere automatico e quello della CPU sul tiro, dopo la reazione, vanno a passi laterali e si
  tuffano solo quando al pallone mancano `PARA_LEAD` 0,45 s (o il tempo che serve alla mano), come quello manuale
  (`_gkAutoTimed`, Luis 2026-11-24: "tirando dal centrocampo il portiere si butta a terra e la palla va in rete";
  prima da 48 m ne parava 5/12, ora 12/12). **Mai prima di `PARA_DIVE_WIN` 0,7 s** (Luis 2026-11-26, "con i cross da
  lontano o tiri da lontano il portiere si butta a vuoto molto prima", `paraDiveAt` in `sim/parata.gd`): il tuffo dura
  0,8 s e se la mano chiedeva più tempo (pallone largo o fuori dai pali) partiva fino a 2 s prima e il portiere era a
  terra quando arrivava il pallone; vale anche per il manuale. **Lancio alto rilevato come tiro** (`paraLancio`: cross o
  lancio lungo, `kick.type` "loft", che finirebbe verso la porta dopo il rimbalzo): finché all'arrivo manca più di
  `PARA_DIVE_WIN` il portiere automatico e quello della CPU fanno come sul cross (`_gkSulLancio` = `gkAI` di `ai.gd`
  senza tiro: escono solo se ci arrivano prima degli attaccanti, altrimenti restano tra i pali), poi si tuffano solo se
  serve. Misura: `-s res://tools/misura_portiere.gd -- --partite=8` (partite vere, tuffi "a vuoto") e `-- --scene`;
  prove `--scena=lontano|lontano_cpu|cross_lontano`; test `tests/test_portiere_lontano.gd`. Nelle lezioni guidate
  sempre manuale. **Manuale (prova)**: sul tiro la visuale va dietro la propria porta e il tempo **si ferma** per 3 s
  veri (`scripts/partita/fermatempo_parata.gd`, `parata_regia.gd`, cerchio "Para!"), con un **bersaglio** rosso
  sulla porta (`bersaglio_tiro.gd`: ellisse che contiene il punto vero, centro spostato col seme, più grande con
  tiratore bravo e tiro forte) e la scia tratteggiata del volo fino al suo centro. Linea dal portiere al punto della
  porta = alzato il dito il tempo riparte e il portiere va verso quel punto (passi fino a `PARA_STEP`, tuffo quando
  al pallone manca `PARA_LEAD`), ma si ferma dove arriva (`PARA_DIVE_MAX` + bravura: un tiro forte nell'angolo
  lontano resta spesso gol). Finiti i 3 s senza linea fa da solo: dopo la reazione si tuffa verso il centro del
  bersaglio (tuffo `auto`, la lezione non lo conta). Motore `godot/sim/parata.gd`, opzione `"parata": true` del Match.

## Versione Godot (in costruzione)
- Cartella **`godot/`** (Godot 4.7.2-stable, GDScript, renderer Mobile, 390×844 verticale): `project.godot`,
  `export_presets.cfg` (preset `iOS` e `Windows Desktop`), `scenes/`, `scripts/`, `shaders/`, `assets/` (licenze in
  `godot/CREDITI.md`), `sim/` + `tests/` = motore in GDScript. Guida completa: `godot/README.md`.
- Coordinate: Godot X = x, Y = altezza, Z = −y (come three.js nel web), funzioni in `godot/scripts/coord.gd`.
- Comandi (G = `Godot_v4.7.2-stable_win64_console.exe`, in `C:\Users\forma\Documents\godot-tools`):
  `$G --headless --path godot --import` · `$G --headless --path godot -- --esci-dopo=4` (niente errori) ·
  `$G --path godot -- --schermata=shots/x.png --dopo=3` (anche `--vista=vicina|porta|alta`, `--senza-vsync`, `--prova-tocchi`).
- **Statistiche del giocatore "come su FIFA"** (Luis 2026-11-25, `scripts/menu/statistiche_giocatore.gd`): tasto
  **Statistiche** nel pannello del giocatore della Rosa (per tutti: il campione accanto ad Aspetto, gli altri accanto a
  "Cerca acquirenti"; non in partita) e nella scheda del Mercato. Velo con riquadro e lista che scorre: gruppi in
  2 colonne VELOCITÀ, TIRO, PASSAGGI, DRIBBLING, DIFESA (+ Colpo di testa), FISICO, il portiere con PORTIERE per primo;
  arco col valore grande e sotto-statistiche (`sim/sottostat.gd`, `Sotto.valore`) con barretta verde ≥ 70, gialla
  50-69, rossa sotto. Solo lettura. Arg di prova `{"statistiche": true}` (Rosa con `sel`, Mercato con `aperto`);
  controllo `test_statistiche_dalla_rosa_e_dal_mercato`, foto `10_rosa_statistiche*` / `12_mercato_statistiche`.
- **Modelli dei giocatori rifiniti** (Luis 2026-11-26, `scripts/partita/proporzioni.gd`): `athlete.glb` resta com'è e al
  caricamento si ritocca in posa di riposo, una volta per tutti (vertici con `Proporzioni.deforma` in
  `giocatore.gd` `_mesh_con_riposo`, ossa e pose di legame della pelle con `Proporzioni.applica`; `ATTIVE = false` =
  modello originale): spalle ×1,08 e 1,5 cm più alte, braccio ×0,97 (il polso a T resta dov'era: le pose con la IK
  sono in metri del modello), mano ×0,84 lunga e ×0,8 larga con le dita meno aperte, testa 3 cm più in basso (collo
  più corto), sedere meno sporgente, mascella più stretta, naso meno sporgente, occhi +20%. **Sopracciglia e frangia
  non si toccano** (il centro degli occhi e la testa non cambiano forma; taglio 15 uguale). Gambe uguali (piedi a
  terra come prima). Nel clip "fermo" (`IDLE_FIX_*` in `figura.gd`): braccia appena verso i fianchi e gomiti appena piegati (non di più: la mano farebbe ombra sui calzoncini),
  testa su, schiena più dritta. Stoffa: normali levigate (`Vestibilita.lisce`, messe al posto delle tangenti della mesh)
  mescolate sulla maglia (`LISCIA_LARGA` / `LISCIA_ADERENTE`) e sui calzoncini, che si staccano dalla coscia e si
  svasano (`CALZ_*`); viso con ombre e luci di rilievo (`RILIEVO*`), collo in ombra sotto il mento; capelli con
  volume (`VOLUME_*` in `capelli.gdshader`) e tagli corti più stretti ai lati e sulla nuca, attaccatura ferma (`STRETTI`, `STRINGI*` in
  `capelli.gd`). Polsi di saluto, cuore, orecchie e silenzio rimisurati (`mosse/esultanza.gd`), `MANO_PALLA` del
  portiere più su. Foto di controllo: `-s res://tools/foto_modelli.gd -- --file=CARTELLA/x.png [--corsa=5]
  [--solo=N --viste=0,1,2,3 --tile=480x720]`; test `tests/test_proporzioni.gd`.
- **Facce rifatte** (Luis 2026-12-03, "anche la grafica delle facce, cercane un po' online per prendere i dettagli";
  tutto in `shaders/divisa.gdshader`, costanti in cima): seguendo le guide di texturing della pelle (rosso su guance,
  naso, orecchie e labbra, scuro dove il viso rientra, chiaro dove sporge) il viso ha macchie leggere della pelle
  (`MACCHIE`), punta del naso e orecchie più rosse, luce sugli zigomi, narici, piega naso-labbro, riga della bocca,
  ombra sotto il labbro, labbro di sotto lucido, zona T più lucida, sopracciglia a peli; occhi con bianco mai puro
  (`OCCHIO_BIANCO`), angolo rosa verso il naso, iride più grande (`IRIDE_K` 1,32) con anello chiaro e bordo scuro,
  ombra della palpebra più forte, ciglia più spesse in fuori, palpebre color pelle (prima macchia grigia sotto
  l'occhio); bordo chiaro (`contorno`) più tenue sul viso. **Luce della pelle**: `light()` dello shader rifà lambert e
  GGX come prima, ma dove è pelle (`pelle_k`) la luce gira oltre il confine d'ombra e lo tinge di rosso (`PELLE_WRAP`,
  `PELLE_ROSSO`: finto subsurface); la stoffa resta com'era (`SPECULAR_MAT`; in `light()` `SPECULAR_AMOUNT` è quello
  della luce). Punti del viso misurati con `-s res://tools/misura_viso_punti.gd`; foto: `tools/foto_modelli.gd --
  --viste=4,5`. Ritratti dei menu rifatti (`Ritratti.VERSIONE` 4).
- **Movimenti più fluidi** (Luis 2026-12-03, "il movimento dei giocatori deve essere più fluido", solo grafica, `sim/`
  intatto; costanti in cima a `scripts/partita/figura.gd`): il corpo gira con una molla e una velocità massima (`gira()`,
  `YAW_W`, `YAW_VMAX`; teletrasporto oltre `TELETRASPORTO` 1,5 m = subito; dribbling `gira_fisso()`; `vista.gd`,
  `cambio_regia.gd` ed `esultanza_regia.gd` passano da lì); cambio di posa calcolata (calcio, scivolata, a terra, tuffo,
  testa, palla in mano...) con inerzia `INERZIA_S` 0,18 s su `OSSA_INERZIA`; pesi delle animazioni a velocità limitata
  (`SALTO_S`, `MOTO_S`, `CORSA_S`, velocità smussata `VEL_TAU`); portiere "pronto" con isteresi (`PRONTO_V_*`); corsa e
  scatto con la stessa frequenza dei passi (`FREQ_ACC`) e lo scatto allineato allo stesso piede (`sk_sprint`,
  `_fase_appoggio`); `RUN_REF` 5,5 e `SPRINT_REF` 9 (piedi che scivolano meno); clip fermo/corsa/scatto/salto cubiche
  (`clip_lisce`). Costo misurato sul PC: circa +20 µs per figura a fotogramma. Misura:
  `-s res://tools/misura_fluidita.gd -- --seme=N --secondi=90 [--bot] [--cause]`; test `tests/test_fluidita.gd`.
- **Animazioni dei calci per tipo** (Luis 2026-12-04, "migliora le animazioni di tiro, guarda dei video sui vari tipi
  di tiro"; solo grafica, `sim/` intatto): lo **stile** lo dice il calcio del motore (`mosse/calcio_posa.gd`
  `stile_calcio`: tipo, angolo, salita, effetto, altezza del pallone, ripresa): **collo** (tiro dritto, anche alto:
  busto avanti nel teso e indietro in quello che sale, braccio opposto largo), **giro** (tiro a giro: clip collo
  mescolata al 35% col piatto, `mc_mix`/`mc_clip2` in `figura_mocap.gd`, corpo aperto, busto indietro e lontano dal
  pallone, accompagnamento attraverso il corpo), **rasoterra** (piatto col busto sopra il pallone), **piatto**
  (passaggio), **lancio** (lancio e cross: busto indietro, accompagnamento un po' attraverso), **volo** (pallone tra
  0,42 e 1,3 m: anca aperta fino all'altezza del pallone, busto inclinato dall'altra parte), **rigore**; i ritocchi
  (`ritocchi`, entrano 0,28 s prima del contatto ed escono dolci) li mette `figura.gd` `_ritocchi_calcio` sopra la
  clip. **Carica** (`figura_mocap.gd` `_carica`): quando si sa che il calcio sta per partire la clip parte prima del
  contatto: dito che disegna dal pallone col portatore quasi fermo (`CARICA_V` 1,5 m/s; `gesti.gd` `carica_calcio` →
  `vista.carica`): gamba carica `CARICA_FERMA` 0,07 s prima del contatto e aspetta, al dito alzato la gamba va sul
  pallone in `FRUSTA_S` 0,02 s di gioco (inerzia solo su quella gamba, `_in_solo` in `figura.gd`); rincorsa di
  rigore, punizione e angolo (`restart.pend`) e calcio di prima (`m.queued`): velocità della clip regolata per
  arrivare al contatto col calcio (`ARRIVA_PRIMA`); di prima lo stile si prevede dal calcio in coda (`m.launch` senza numeri casuali, `_stile_previsto`). **Piede** (`_scegli_piede`): ogni calcio usa il piede dal lato dove sta il pallone (rifatto nella carica fino a `CAMBIA_PIEDE_S` 0,2 s dal contatto). **Giro del corpo** verso il bersaglio graduale (`YAW_CONTATTO` 0,35 al contatto, tutto dopo `YAW_GIRA_S` 0,25 s): il piede resta sul pallone. Calcio del motore senza carica = clip sul contatto a peso pieno,
  piede quasi sul pallone nel fotogramma in cui parte (gamba che calcia sul pallone in 2 fotogrammi, `GAMBA_CALCIO_S`, il resto in `INERZIA_CALCIO`,
  il giro del corpo dolce in `INERZIA_S`, `_in_gamba`, `_inerzia_cs`). **Piede d'appoggio piantato** (`_appoggio_calcio`, `APP_*`): da 0,12 s prima a 0,1 s dopo il contatto
  la caviglia resta dove la clip l'ha appoggiata (IK della gamba; se la gamba non ci arriva segue solo per terra, mai
  tirata su). Test `tests/test_tiri.gd` (stili, ritocchi senza salti, carica, e partite vere con lo scheletro
  nell'albero: salti di caviglie e ginocchia, ginocchio mai al contrario, piede sul pallone al calcio, piede
  d'appoggio basso e fermo; di prima il motore calcia appena il pallone entra nel raggio di controllo, la figura non
  si sposta verso il pallone: piede fino a ~0,8 m, `PIEDE_PALLA_PRIMA`); `run_tests.gd` ora parte al primo fotogramma (radice nell'albero, l'AnimationTree muove lo
  scheletro). Foto: `$G --path godot -s res://tools/foto_tiri.gd -- --cartella=DIR [--tipi=...] [--vista=lato,diag]`;
  misure delle clip: `-s res://tools/misura_calci.gd -- --clip=collo_dx`. Fonti: Lees et al. 2010 (review
  biomeccanica del calcio), Kellis & Katis 2007 (J Sports Sci Med 6:154), Alcock et al. 2012 (collo e tiro a giro),
  Langhout 2015 (fasi del collo pieno), Scurr & Hall 2009 (rigore), Katis & Kellis 2010 (esterno), Iitake & Nunome
  2025 e Sugi 2022 (al volo), manuale US Youth Soccer 2017.
- **Capelli dalle foto vere** (Luis 2026-12-03, "stesso lavoro per taglio capelli, cerchi immagini vere"; confronto con
  foto di Wikimedia Commons, `shaders/capelli.gdshader`): nei tagli corti (2, 3, 4, 5, 7, 12, 13, 16, `con_fade`) i lati e
  la nuca sfumano verso la pelle come un fade da barbiere (`FADE_*`; la cute sotto in `divisa.gdshader` `fade_cute` ha la
  stessa sfumatura), attaccatura a ciocche con le punte a cuneo invece di una riga netta (`BORDO_ROTTO`, `PUNTA_CUNEO`;
  mai nei ricci e nell'afro: dai buchi si vedrebbe lo sfondo), ciocche di colore un po' diverso (`CIOCCHE*`), ricci e afro
  con grumi in rilievo nella sagoma (`RICCI_GRUMI`, `AFRO_GRUMI` in `capelli.gd`) e ombre tra un ricciolo e l'altro
  (`RICCI_*`); 1800 triangoli al massimo (`test_capelli.gd`). Il taglio arriva allo shader nel colore dei vertici
  (`COLOR.r` × 32) e si arrotonda nel fragment (interpolato veniva 1,9999 a puntini). Ritratti `VERSIONE` 5.
- **Corporature dalle misure vere** (Luis 2026-12-03, "corporature e forma del corpo, sempre immagini vere"; studi
  antropometrici sui calciatori: quasi tutti mesomorfi magri, portieri e centrali più grossi, la testa resta uguale):
  la corporatura allarga poco la figura intera (`Fisico.SCALA_LARGHEZZA` 0,96 / 1 / 1,04, prima 0,92 / 1,09 con la
  faccia larga) e mette massa muscolare su spalle, trapezi, petto, braccia, cosce e polpacci (`massa_muscoli` in
  `divisa.gdshader`, `MASSA_*`; snello `MASSA_SNELLO` −0,6), testa, mani e piedi uguali. Passa nell'alfa del colore
  "scarpe" dell'aspetto (`Fisico.con_massa`, `MASSA_ALFA`: 1 normale, 0,75 robusto, 0,25 snello; le instance uniform
  sono tutte usate), messa in `vista.gd` e nell'anteprima del menu. Foto: `tools/foto_modelli.gd -- --righe=0,0,0
  "--fisico=1,0;1,1;1,2"`. Test `test_massa_muscolare_nell_alfa_delle_scarpe` in `tests/test_fisico.gd`.
- **Schiena e colletto** (Luis 2026-12-03, "la schiena dei giocatori, tipo una sporgenza", "il colletto a V non ti
  sembra strano?"): la schiena alta del modello sporgeva (petto profondo 28,5 cm, un atleta vero 23-25): ora resta
  `SCHIENA_K` 0,65 della sporgenza oltre `SCHIENA_Z` (`proporzioni.gd`, fino a dietro le spalle, braccia uguali; il
  ritocco del sedere parte da `q.z` e non la cancella più); misura `-s res://tools/misura_schiena.gd`. Colletto
  (`divisa.gdshader`): alla base del collo c'è un anello di triangoli irregolari dove ogni linea dipinta va a zig-zag
  (bordino "fuori fase", Luis 2026-12-03; non sono le ossa: anche nella posa a T, `foto_modelli.gd -- --riposo`): lo
  scollo sta fuori da quell'anello, davanti e sui lati più giù (`SCOLLO_GIU` 1,5 cm), dietro più su sul collo
  (`SCOLLO_DIETRO` 3 cm, cilindro `SCOLLO_R_DIETRO`); bordo del collo largo un pixel come sul busto; sulla nuca i
  triangoli della testa dipingono la maglia. **V a goccia al contrario** (Luis 2026-12-03, "falla più morbida, alzala, una sola linea col colletto
  dietro"): punta `V_FONDO` 4 cm sotto lo scollo tondo (prima 10), lati che salendo piegano dolci in su lungo il collo
  (`V_LATO`) e si uniscono al colletto dietro senza spigoli (`smin`/`smax` con `V_MORBIDO` 3 cm); girocollo e polo
  come prima. Foto: `tools/foto_modelli.gd -- --viste=7,8,9` (busto) e
  `10..13` (scollo da vicino). Ritratti `VERSIONE` 6.
- **Scarpe vere** (Luis 2026-12-04, "lo sfondo del giocatore che fa i palleggi... non ha le scarpe ma solo i piedi
  colorati"): il piede del modello è nudo, basso e a punta. `Proporzioni.deforma` alza la parte davanti a scatola
  (`SCARPA_SU` 1,6 cm, suola e caviglia ferme) e arrotonda la punta (`PUNTA_Z`, `PUNTA_K`), solo sui vertici (le ossa
  del piede restano: `deforma(p, false)` in `applica`); lo shader (`divisa.gdshader`, `SCARPA_CX`, `LACCI_*`,
  `TALLONE_Z`, `SUOLA_Y`) dipinge lacci e linguetta sul collo del piede, cuciture, bordo imbottito in alto, rinforzo
  del tallone e stacco della suola. Misura `-s res://tools/misura_piede.gd`; foto `tools/foto_modelli.gd --
  --viste=14,15,16`. Lo **sfondo del menu** ora veste il campione con l'aspetto intero come in partita (scarpe scelte,
  taglio, occhi, barba, corporatura) e lo stile della divisa: `giocatore_sfondo()` in `schermata.gd` passa `look`,
  `fisico` e `style`, `sfondo_menu.gd` `_aspetto_figura`/`_kit_figura` (prima solo pelle e capelli). Test in
  `tests/test_proporzioni.gd` e `tests/test_sfondo_menu.gd`.
- **Divisa 3D** (Luis 2026-12-28, "migliorare l'aspetto vero e proprio dei giocatori", `scripts/partita/vestiti.gd`): maglia
  e calzoncini sono pezzi 3D staccati da un corpo più asciutto (`asciuga`), non più dipinti sulla pelle; accesa per tutti
  (`--senza-vestiti` = com'era). Un taglio per ogni stile (`chiave`: maniche, colletto, larga/aderente, calzoncini
  lunghi). I 20 pezzi di stoffa e le ciocche dei capelli sono **file già pronti** (`assets/models/divise`, `ciocche`):
  cambiando `vestiti.gd`, `ciocche.gd`, `capelli.gd` o `proporzioni.gd` va rilanciato
  `$G --headless --path godot -s res://tools/cuoci_figure.gd [-- --solo=divise|ciocche]` (sennò `tests/test_vestiti.gd`
  e `test_capelli.gd` falliscono). Orlo della maglia `MAGLIA_ORLO_Y` ("un po' troppo lunga"); **cavallo basso**
  `CAVALLO_Y` (Luis 2026-12-29, dalle foto vere: a metà tra maglia e orlo, `_abbassa_cavallo`, la stoffa abbassata prende
  i pesi della coscia sennò la pelle buca). Costo sul PC con 22 figure: +13% di GPU in partita, +31% nel dribbling; mai
  provato sui telefoni. Foto: `tools/foto_modelli.gd -- --divise=maniche.collo.larga.lunghi,...`.
- **Giocatori invisibili su Android: versioni leggere degli shader** (Luis 2026-12-31, log di un telefono con Adreno 722,
  "Giocatori invisibili", "fai solo in modo che il suo telefono usi una versione più leggera"): il compilatore del telefono
  rifiuta `divisa.gdshader` (errore Vulkan -13, già dalla 0.1.33) e Godot salta il disegno. Lo stesso file ha `LIVELLO`
  0 (completo, identico a prima, iPhone e PC), 1, 2, 3 (`#if LIVELLO`, `scripts/partita/shader_livelli.gd`; anche calotta e
  ciocche, 0-1). Su Android prima del menu `prova_shader.gd` fotografa un giocatore fuori schermo e scende di livello
  finché si vede; scelta in `user://shader_livelli.json` (telefono + versione), righe SHADER nel log. Chi tocca
  `divisa.gdshader` deve tenere compilabili tutti i livelli: foto `tools/foto_modelli.gd -- --livello=N`, prova sul PC
  `$G --path godot -- --prova-shader [--shader-rotto=2]`, test `tests/test_shader_livelli.gd`.
- **Capelli, occhi e visi** (Luis 2026-12-28): calotta calcata sul cranio e chiusa sulla pelle, ciocche 3D solide per ogni
  taglio (`scripts/partita/ciocche.gd`, `shaders/capelli_ciocche.gdshader`; "proprio belli"), non disegnate da lontano;
  sei forme degli occhi con misure vere e sopracciglia a peli (`divisa.gdshader`); **16 forme del viso** scelte nella
  creazione del campione (scheda Viso), gli altri giocatori ne hanno una fissa.
- **Giochetti più fluidi e alla velocità giusta** (Luis 2026-12-28/29, "poco naturali", poi "alcune sono un po' troppo veloci
  e sembrano accelerate"): piede in volo senza fermate, falcate vere dopo lo scatto (`coreo.gd`, `skill/comune.gd`, test
  `test_fluidita_skill.gd`); velocità del tempo per giochetto `TS_SKILL` in `dribbling_regia.gd` (pedalata 0,55, veronica
  0,64...; gli altri `TS_GIOCHETTO` 0,8), scelta con `tools/misura_velocita_skill.gd`. I video per Luis si fanno con
  `partita.tscn` (velocità vera), non con `prova_vista.tscn` (va al 100%). **Tunnel** (Luis 2026-12-29, "Correggi il
  tunnel"): i due si spostavano di lato, il pallone partiva in diagonale di 42° e il portatore lo superava e tornava
  indietro; ora `lat` 0, `lean` 0 (difensore fermo), `giro` 1,9 m, `oltre` 8,5 (`sim/skill.gd`): 12°. Misura
  `tools/misura_tunnel.gd`. Ancora copie di altri: finta_rientro, doppiopasso_inv, colpetto_giro, tornado.
- **Menu, tribune e Rosa** (Luis 2026-12-28): nel menu principale logo e frase in alto, targhette sopra i pulsanti,
  sfumatura solo dietro ai testi, "PACCHETTI" al posto di "MERCATO"; tribune chiuse in testa da una parete di cemento;
  nella Rosa "C" gialla fissa accanto al nome del capitano.
- **Creazione del campione scheda per scheda** (Luis 2026-12-08): nell'editor della carriera nuova il tasto giallo
  è **Prosegui** e va alla scheda dopo (stemma: Forma, Motivo, Simbolo; campione: Viso, Capelli, Divisa, Nome,
  Esultanza); nell'ultima (Esultanza) diventa **Conferma tutto e prosegui** e parte l'allenamento guidato
  (`editor.gd` `testo_prosegui`/`_prosegui`, nodo `TastoProsegui`; `_conferma` resta il passo di modo per i test).
  Controllo `test_editor_prosegui_scheda_per_scheda`.
- **Scrittura con la tastiera del telefono** (Luis 2026-12-14, "quando bisogna scrivere nell'app fammi scrivere con
  la tastiera di sistema non con quella creata da te"): nome del campione nell'editor (scheda Nome, LineEdit
  `CampoNome`, `editor.gd scrivi_nome`: vuoto = resta il nome di prima) e problema del report (TextEdit `CampoMotivo`
  in `riquadro_report.gd`, si apre già col cursore dentro, al massimo `MOTIVO_MAX` 600 lettere). La tastiera del gioco
  (`tastiera_nome.gd`, fatta il 2026-11-27 per "se clicco Nome crasha l'app") è tolta: quel crash era la linea della
  testata (`schermata.gd`, commit cfdbaac), non il LineEdit. Controlli `test_editor_nuova_carriera_scheda_nome`,
  `test_riquadro_report_della_pausa`.
- **Istruzioni ai giocatori** (Luis 2026-11-28, `sim/istruzioni.gd` dati, `sim/istruzioni_gioco.gd` motore, strato tra
  `attacco.gd` e `parata.gd`): nella Rosa (anche nella pausa) il pannello del giocatore ha il tasto **Istruzioni**
  (puntino giallo se ne ha di cambiate) che apre le istruzioni del ruolo del suo posto. **Tre per ruolo, una per
  momento** (riordinate lo stesso giorno, Luis: "con la palla, senza palla in azione offensiva, difensivo", "nomi più
  tecnici"): **Con la palla**, **Fase offensiva**, **Fase difensiva**; ognuna con tre scelte, in mezzo sempre
  **Equilibrato** (= motore identico), ai lati due scelte opposte. Portiere: Rinvio lungo / Costruzione dal basso
  (`istrRinvio` in `aiRestart` + posti sulla rimessa dal fondo), Portiere classico / Portiere libero, Resta sulla linea /
  Uscite alte; terzini: Cerca il fondo / Conduzione interna (`istrCarryGx` CPU, `istrAutoGx` guida), Terzino bloccato /
  Sovrapposizione, Copertura della profondità / Marcatura stretta; centrali: Appoggio corto / Conduzione in avanti,
  Resta in linea / Difesa alta, marcatura; mediano: Gioco a due tocchi / Conduzione palla, Regista basso / Accompagna la
  manovra, marcatura; centrocampista: due tocchi / conduzione, Mezzala di copertura / Box to box, Mantiene la posizione /
  Pressione sul portatore; esterni: Cerca il fondo / Conduzione interna, Ampiezza / Attacca il mezzo spazio, Resta alto
  in transizione / Ripiegamento difensivo; trequartista: due tocchi / conduzione, Gioca tra le linee / Inserimento in
  area, Resta alto in transizione / Ripiega a centrocampo; ali: Cerca il fondo / Accentramento al tiro, Attende al
  limite / Attacca il secondo palo, Resta alto in transizione / Pressione sui difensori; attaccante: Gioco di sponda /
  Punta la porta, Viene incontro / Attacco della profondità (`istrGambleK`), come le ali in difesa. Le chiavi vecchie
  (`corsia`, `fascia`, `ala`, `trequarti`, `riferimento`) non esistono più: nei salvataggi si ignorano. Ogni giocatore resta nel suo posto: si sposta `anchor` (altezza e
  larghezza) e il movimento senza palla (`support`, `defend`, `istrRunBias`). **Istruzioni del posto, non del giocatore**
  (Luis 2026-11-28: "valgono sul modulo... se lo sostituisco le istruzioni restano", "solo ai giocatori in campo"):
  salvataggio `s.istrModuli` {modulo: {"<indice del posto>": {chiave: scelta}}} (`Carriera.istruzioniPosto`,
  `setIstruzionePosto`; `istruzioni(id)` = quelle del suo posto se titolare, altrimenti {}; `setIstruzione` rifiuta i
  panchinari); ogni modulo ha le sue. Il vecchio `s.istruzioni` per giocatore resta nel salvataggio e al primo avvio
  passa ai posti dei titolari del modulo attuale (`_migra_istruzioni`). Nella Rosa il tasto Istruzioni c'è solo per i
  titolari ("Istruzioni del posto · ..."). `squadraPartita` mette `istr` nella copia del giocatore,
  `cambi_partita.applica` le aggiorna nella pausa (`CAMPI_PRIMA` fotografa anche `istrModuli`).
  **5 formazioni salvate** (Luis 2026-11-28): nella Rosa (fuori partita) il tasto **Formazioni salvate ▾** apre 5 slot;
  ognuno salva modulo, stili, istruzioni dei posti, titolari e calci piazzati (`Carriera.SLOT_FORMAZIONI`,
  `slotFormazioni`, `salvaSlot`, `caricaSlot` poi `fixLineup`, `testoSlot`; campo nuovo `s.slotFormazioni`). CPU: `Istr.per_squadra` secondo i suoi stili (70% dei
  giocatori) più un po' a caso col seme (`avversarioPartita`). Senza `istr` o con Equilibrato il motore è identico
  (ganci +0 / ×1, stessa sequenza di `rnd()`). Test `tests/test_istruzioni.gd`; misura in partite vere con tutti gli stili: `-s res://tools/misura_istruzioni.gd -- --chiave=K --semi=3` (un'istruzione per processo, risultati in DECISIONI.md); foto `09_rosa_istruzioni*`
  (`prova_menu.tscn -- --tutte=DIR --solo=09_rosa`).
- **Nomi dei calciatori** (Luis 2026-11-28, "uno diverso per giocatore, prendi spunto da quelli reali",
  `scripts/carriera/nomi_calciatori.gd`): circa 800 cognomi comuni di 13 paesi (niente cognomi di campioni famosi), il
  nome è dello stesso paese del cognome; `Carriera.randomName` usa sempre due numeri casuali (sequenza del seme
  identica). Le liste corte del web (`NOMI`/`COGNOMI`) restano solo per i confronti col JS (`Carriera.nomi_web`,
  acceso da `test_carriera.gd`). I salvataggi vecchi tengono i loro nomi. Test `tests/test_nomi_calciatori.gd`.
- **Musiche dei menu** (Luis 2026-11-28, "aggiungi altre canzoni", "ne metterei una ventina", `scripts/menu/musiche.gd`):
  venti brani CC0 di Freesound (`assets/audio/music*.mp3`, crediti in `godot/CREDITI.md`), dal 2026-12-01 solo
  **morbidi da sottofondo** (Luis: "alcune sono troppo squillanti": tolte rock, 8bit, EDM, funk ecc., al loro posto
  lofi, piano, chitarra, ambient, scelte misurando brillantezza, acuti e movimento); `music.mp3` (quella di prima) è
  stata tolta (Luis 2026-12-02, "troppo rumorosa"), e anche Slow World Relax (`music_relax.mp3`, "sembra horror,
  tremolante e creepy"); il 2026-12-03 Luis ha aggiunto 9 brani più melodici scelti da una pagina d'ascolto
  (springtime, bubblegum, funhappy, cute, warmguitar, catchy, bluesky, cubana, swing) e delle vecchie ha tenuto
  solo commercial e lofibeat ("25 e 32 sì"): ora sono undici, a **mazzo** fin dall'avvio (`Musiche.mazzo`, Fisher-Yates: tutti una volta prima di ripeterne
  uno, il primo del mazzo nuovo mai uguale all'ultimo; coda `_coda` in `app.gd`). Volume per brano
  (`Musiche.VOLUME_DB`, i file vanno da -7 a -29 dBFS): tutti intorno a -21 dBFS.
  Test `tests/test_musiche.gd`.
- **Stellina del campione** (Luis 2026-11-24): quando il controllato è il campione (`src.champ`) sopra di lui c'è una
  stellina gialla (`TV.stellina()`, ×`STELLA_K` 1,1) al posto del triangolo (`vista.gd` `_aggiorna_segni`).
- **Nomi sopra i giocatori** (Luis 2026-11-26, `scripts/partita/nomi_giocatori.gd`): cognome (iniziale + cognome se
  due compagni hanno lo stesso, `nomi_brevi`) sopra la testa, bianco col contorno scuro e un filo del colore della
  maglia sotto. Disegno 2D in un solo Control (CanvasLayer `NOMI_LIVELLO` 4, sotto l'HUD), proiettato ogni
  fotogramma con `vista.world_to_screen`; niente Label3D. Grandezza coi px per metro (`DIM_MIN..DIM_MAX` 9-13 punti).
  Ordine (`scegli`): portatore e controllato (sempre, sopra triangolo/stellina; sopra il cerchietto del rallenty se
  c'è), poi chi è entro `VICINO_PALLONE` 9 m dal pallone, poi gli altri più tenui; dopo i primi, chi si sovrappone a un
  nome già scritto o copre il pallone si salta; i lontanissimi (sotto `PPM_MINIMO`) non si scrivono, nelle visuali
  molto vicine (dribbling, angolo, rimessa: `PPM_PIENO`..`PPM_SPARISCE` 40-60 px per metro) sbiadiscono. Nascosti in
  pausa, replay, scena del cambio, esultanza del campione e fermatempo di colpo di testa e parata (`_aggiorna_nomi` in
  `gioco.gd`). **Quando** (Luis 2026-11-27, modo "tutti"): solo nel **rallenty** (tempo sotto `RALLENTY_SOTTO`: duello,
  fuga, area di tiro, dribbling, dito che disegna) e solo i **miei** giocatori; in gioco normale solo il **portatore**
  (di tutte e due le squadre), pallone di nessuno = nessun nome (`_in_regola`, candidati con `team`/`portatore`).
  Impostazioni → **Nomi sopra i giocatori**: Rallenty e portatore ("tutti", predefinito) / Sempre pallone e
  controllato ("pallone": portatore e controllato sempre) / Nessuno,
  chiave `settings.nomi` ("tutti" | "pallone" | "nessuno"), passata dall'app come opzione `nomi` di `avvia()`;
  prova: `--nomi=...`. Test `tests/test_nomi.gd`.
- **Maglie di casa e trasferta** (Luis 2026-11-24, `scripts/carriera/divise.gd`, applicate in `app.gd` `_partita`):
  casa = colori della squadra, trasferta = maglia fissa per colore (`TRASFERTA`, chiara per le scure e scura per le
  chiare), **terza** maglia (`TERZA`, Luis 2026-12-14, report HOP arancio contro BOR granata: "crea 3 maglie per squadra
  con diversi colori e quando si gioca viene scelta la cromaticamente più diversa"). La squadra di casa veste quella di
  casa; l'ospite la più diversa delle sue tre (`tre`, `scelta_ospite`; prima teneva quella di casa appena superava
  `SIMILI`, e arancio contro granata, distacco 64, in campo si confondeva); se anche quella si confonde, le riserve (nera col colore della squadra, nera, bianca, blu notte, gialla, verde, viola). Conta anche il
  secondo colore (righe, maniche, calzoncini): si confondono maglie simili o due divise coi colori scambiati
  (biancorossa contro bianca a righe rosse, Luis 2026-11-25); distanza dei colori come la vede l'occhio (ΔE Lab,
  `Divise.dist`, `SIMILI` 50). **Il secondo colore conta da solo** (Luis 2026-12-15, report HOP in nera a maniche
  arancio contro MON rosso, "colori delle maglie simili ancora"): `distacco` = il più piccolo tra maglia-maglia e
  secondo colore di una contro maglia dell'altra (prima solo i due colori scambiati insieme). In campionato fuori casa l'ospite sono io. Niente campi nuovi nel
  salvataggio. Test `tests/test_divise.gd`.
- I **Momenti chiave** sono stati tolti (Luis 2026-11-23): resta solo la partita intera. Il campo `settings.momenti` dei
  salvataggi vecchi resta ma non conta più.
- **Esultanze del campione** (15, `scripts/partita/mosse/esultanza.gd`, Luis 2026-11-25 "falle giuste"): oltre a
  braccia e gambe con la IK, ora si gira anche la **mano** (`mano(lato, t, dita, palmo, peso)`: le dita del modello non si
  piegano, conta dove puntano e dove guarda il palmo; `hq`/`hw` in `figura.applica_mossa`). Saluto con mano tesa e dritta
  alla tempia, cuore con le punte che si toccano, braccia conserte vere, mani dietro le orecchie, mano di taglio sulla
  bocca, mano sulla pancia nell'inchino. Prova: `-s res://tests/foto_esultanze.gd -- --busto|--zoom=2 --guarda=1.8
  --solo=saluto`; misure: `-s res://tools/misura_esultanza.gd -- --id=saluto --t=2`; test `tests/test_esultanze.gd`.
- **Lezione Colpo di testa** (Luis 2026-12-08, "aggiungi nei tutorial iniziali il colpo di testa", `allenamento.gd`
  id `testa`, dopo i tiri): cross di un compagno dalla fascia verso l'attaccante in area (avversari lontani e fermi),
  fermatempo "Di testa!" del gioco, linea guida dalla testa al palo lontano; riuscita = colpo di testa guidato in porta;
  Riprova con la sponda, col tempo finito senza linea, palla persa/fuori o cross che non apre il fermatempo. Solo col
  motore del gioco (`needsOpt` `headCtl`: opzione "testa"). Test in `tests/test_allenamento.gd`; bot `bot_allenamento.gd`.
- **Tutorial della partita: chi sbaglia rifà la prova** (Luis 2026-12-04, "se si sbaglia fai ricominciare quel pezzo
  del tutorial; al momento va avanti all'infinito finché non lo si fa o la palla esce"; `scripts/partita/allenamento.gd`
  `_sbaglio`/`_calcio_sbagliato`): calcio del tipo sbagliato (dritto/curvo, passaggio al posto del tiro e viceversa,
  calcio nelle lezioni Dribbling e Scatto), passaggio giusto che non arriva a un compagno entro `DOPO_CALCIO` 4 s,
  palla persa o fuori, dribbling fallito, gol o tiro della CPU senza la linea del portiere (`DOPO_TIRO_CPU`) = riquadro
  rosso "Riprova: ..." col perché (`SBAGLIO_*`, `allenamento_hud.text(..., male)`) per `ERRORE_PAUSA` 1,8 s, poi la
  **stessa prova** da capo (le prove già fatte restano). Senza tentativi resta `STEP_TIMEOUT` 16 s. **Passaggio a
  effetto più lungo**: il portatore parte 27-30 m dal compagno (prima 17-20 m: col motore del gioco il tratto curvo
  sotto `CURVE_GROUND_M` 20 m che gira libero resta rasoterra, e anche seguendo la guida la lezione non valeva). Test
  in `tests/test_allenamento.gd`. **Sfocatura intorno alla prova** (Luis 2026-12-04, "anche in questi tutorial metterei
  il focus su quello che bisogna fare sfocando leggermente il resto", `scripts/partita/foco_allenamento.gd`, stesso
  shader del velo dei menu ma più leggero, `SFOCA`/`GRIGIO`/`LUCE`): nitido solo un rettangolo smussato intorno ai punti
  di `allenamento.punti_foco()` (portatore, compagno, avversario, porta, pallone in volo) e alla linea guida, che li
  insegue piano (`SEGUI`); spenta su scheda, "Bravo!" e "Riprova". Non prende tocchi; sta nello strato dei nomi sopra di
  loro (`_crea_foco` in `gioco.gd`), quindi riquadro, linea guida e tasti restano nitidi. Nella lezione Recupera palla il
  difensore parte a 6 m (linea di difesa più corta, sotto).
- Allenamento libero (tiri/punizioni/rigori a punti, record nel campo `prove` del salvataggio): `scripts/partita/prove_tiro*.gd`, menu `scripts/menu/allenamento_libero.gd`, prova `-- --prove=tiri --bot`.
- **Cori diversi da partita a partita** (Luis 2026-12-09, "aumenta i tipi di cori e sfondi sonori alle partite così
  che siano differenti da una all'altra"): sei cori sintetizzati da noi (`tools/cori_sintesi.gd` `TIPI`: classico,
  olè, battimani con "hey!", tamburi, inno lento, saltello; melodie originali, vocali o/a/e, battimani, tamburo della
  curva, grida), file `assets/audio/cori.wav` (identico a prima) e `cori_2..6.wav` da `tools/genera_cori.gd`. In
  partita `AudioPartita.scegli(seme)` (in `gioco.gd`, dopo il derby): gruppo di `CORI_PER_PARTITA` 3 cori (4 nel
  derby) cantati a turno, a ogni coro il prossimo con dissolvenza `CORI_CAMBIO` 2,5 s (due lettori); stadio più o
  meno pieno (`PIENO` ×0,75-1,25 su pubblico e cori, pieno nel derby), timbro del pubblico (`FOLLA_PITCH` 0,9-1,1),
  cori più o meno frequenti (`OGNI_K`). Stessa partita = stessi suoni. Test `tests/test_cori_partita.gd`.
- **Report della partita** (Luis 2026-12-13: "metto in pausa, scrivo report, salva gli ultimi 10 secondi con video e
  tutte le informazioni che ti servono, quindi tocchi... e poi mi fa inserire in una casellina il testo"). Nelle partite
  di campionato e amichevoli (non 1 contro 1, lezioni, prove, `--scena`) girano due registratori:
  **`scripts/partita/report_video.gd`** (`ReportVideo`, figlio di `gioco.gd`): mentre si gioca (non in pausa) tiene gli
  ultimi `DURATA` 10 s veri di **video** (copia dello schermo a `LARGO` 288 px in una SubViewport, tocchi disegnati
  sopra, `FPS` 12, letta dalla GPU senza aspettarla con `texture_get_data_async`, JPEG fatto da un thread; costo
  misurato sul PC 0,03 ms a fotogramma, scritto anche nel report) e un **diario** coi tempi: tocchi (giù, trascina, su,
  posizione in punti), eventi del motore (`_eventi`), comandi al motore (`registrazione.al_comando`) e lo stato alla
  pausa (`stato_partita`). `salva_avi` scrive un **AVI MJPEG** (`ReportVideo.Avi.mjpeg`; i compiti di `WorkerThreadPool` si aspettano tutti, `_chiudi_compiti`: senza, dalla 0.1.26
  alla 0.1.29 la memoria cresceva di ~8 MB al secondo e su iPhone il gioco si chiudeva dopo qualche minuto, Luis
  2026-12-15 "il gioco dopo un po' di tempo crasha"; test `test_video_compiti_dei_thread_aspettati`; si apre sul PC con VLC o il
  lettore di Windows, non sull'iPhone). **`scripts/partita/registrazione.gd`** (`RegistrazionePartita`): opzioni della
  partita, durata di ogni passo del motore, fotogrammi (passi, velocità del tempo, secondi veri) e ogni comando col
  passo prima del quale è arrivato (dito: `ComandiRegistrati` davanti a `gesti.out`; `gioco.gd` `_registra`: calm,
  sprint, dribble, expire, secondo, piazzati, cambia, cambio_fine; cambi da `cambi_partita.gd` `registra_motore`, chi
  resta in campo col posto, `comando_cambia`), impronta ogni 60 passi: serve a rigiocare la partita uguale sul PC.
  **Ogni nuovo comando dato al motore da fuori `sim/` va registrato**, sennò il rigioco non torna. Nel **menu di pausa**
  il tasto **Report** (`hud.mostra_pausa(..., report)`, sotto "Report salvati: N"; si può fare più volte) apre
  `scripts/partita/riquadro_report.gd` (`RiquadroReport`): spiegazione, casella **IL PROBLEMA** (tastiera del telefono,
  fino a 600 lettere: cosa è successo, perché, cosa dovrebbe succedere), SALVA REPORT,
  Annulla. Salva in `user://report/` `report_AAAAMMGG_HHMMSS` `.avi` (video), `.txt` (il problema, info, diario),
  `.partita` (zstd, la partita fin lì) e `.png` (schermo prima della pausa). Su iPhone la cartella si vede nell'app File
  (`user_data/accessible_from_files_app` e iTunes sharing nel preset iOS). Sul PC: `$G --path godot
  res://scenes/partita.tscn -- --rivedi=FILE.partita [--righe] [--esci-a-fine] [--tutta | --ultimi=S]` salta agli
  ultimi 10 s (`fotogramma_ultimi`, `salta_a`) e li rigioca (avviso "la partita non torna uguale dal passo N" se iPhone
  e PC fanno i conti in virgola diversi). Prove: `-- --bot --report-a=S[,S2]` (pausa, Report, Salva, Riprendi; con la
  finestra c'è anche il video) o `--salva-report=DIR` a fine partita. Test `tests/test_registrazione.gd` (rigioco, AVI,
  diario), controllo `test_riquadro_report_della_pausa`.
- **Report salvati ed esportazione** (Luis 2026-12-14: "dammi un tasto nel gioco per esportare tutti i report...
  nella stessa schermata posso cancellarli o esportarli... anche singoli"; su iPhone 15.2 con TrollStore la cartella
  dell'app non compare nell'app File anche se l'IPA ha `UIFileSharingEnabled` e `LSSupportsOpeningDocumentsInPlace`,
  e Godot su iOS non ha la finestra "salva in"): Impostazioni → **Report salvati (N)** → `scripts/menu/report_salvati.gd`
  (`indietro` = impostazioni): un riquadro per report (data, partita, il problema, MB) con **Elimina**, in alto
  **Esporta tutti** ed **Elimina tutti** (secondo tocco = conferma). File: `scripts/partita/report_archivio.gd`
  (`ReportArchivio.elenco/elimina/elimina_tutti/zip`: un report = i file `report_*` con lo stesso nome, legge il
  problema dal `.txt` nuovo e da quello della 0.1.25). Esporta = `scripts/rete/server_report.gd` (`ServerReport`,
  porta `PORTA` 47280, acceso solo con la schermata aperta): dal PC sulla stessa Wi-Fi `http://<ip>:47280` = pagina
  coi report, `/tutti.zip` (senza ricomprimere), `/f/<file>`, `/elenco.json`; solo file `report_*` della cartella,
  a pezzi da 256 KB a fotogramma; indirizzi a schermo da `ReteLan.miei_ip`, "File scaricati: N". Per prenderli io:
  `curl -o tutti.zip http://<ip>:47280/tutti.zip`. Test `tests/test_report_archivio.gd` (client HTTP vero su
  127.0.0.1), controllo `test_report_salvati_elimina_ed_esporta`. Ogni riga mostra la **versione** del gioco del
  report (prima riga del `.txt`, "CURVE 0.1.26 · ...": Luis 2026-12-14, "così da non ricevere report di cose già
  fixate"; i report di versioni più vecchie dell'ultima pubblicata possono riguardare cose già sistemate).
- **Invio automatico dei report al PC** (Luis 2026-12-14, "puoi fare in modo che te li manda in automatico a te?"):
  sul PC `node tools/ricevi_report.mjs` (HTTP 47290, ricerca UDP 47291; scrive in `report_ricevuti/` del progetto,
  fuori da git; solo nomi `report_*.(txt|avi|partita|png)`, al massimo 40 MB; scrive la prima riga del `.txt` con la
  versione). Nel gioco `scripts/rete/invio_report.gd` (`InvioReport.di(tree)`, nodo sulla radice): all'avvio
  (`app.gd`), dopo ogni report salvato (`gioco.gd _salva_report`), aprendo Report salvati e ogni `RIPROVA_S` 180 s
  cerca il PC (ultimo trovato in `user://report_pc.txt`, poi "CURVE-REPORT?" a tutti, poi gli indirizzi della rete a
  gruppi di 32 con GET `/ciao`) e manda con PUT i file non ancora arrivati (`user://report_inviati.json`, nome →
  byte). In Report salvati: riga di stato con Riprova e "✓ Arrivato al PC" per report. Spento senza schermo (test).
  **A inizio lavoro guardare `report_ricevuti/`**: lì arrivano i report di Luis. Lo stato alla pausa nel `.txt` ha
  la linea del fuorigioco, modulo e stili delle due squadre e tutti i 22 giocatori (posizione, velocità, meta, stato,
  compito e istruzioni del posto: `ReportVideo.posizioni`; Luis 2026-12-14, "devi sapere se il giocatore fa un movimento
  sensato per le istruzioni oppure no"). Le istruzioni ci sono anche nel `.partita` (`p.src.istr`). Il
  `.partita` si rigioca uguale solo col motore della sua versione (prima riga del `.txt`): con un motore cambiato
  `--rivedi` avvisa "non torna uguale"; per rigiocarlo usare un worktree temporaneo al commit di quella versione. Prova col ricevitore acceso:
  `$G --headless --path godot -s res://tools/prova_invio_report.gd -- --da=CARTELLA [--modo=udp|giro]`.
- **Log dell'app** (Luis 2026-12-17: "mettimi nelle impostazioni in fondo un pulsante per scaricare il log, così da capire
  cosa succede dentro le app, se si bloccano, se crashano e perché"; un amico su Android ha lag e poi crash):
  `scripts/diario_app.gd` (`DiarioApp`, figlio di App, spento senza schermo tranne con `--diario`) scrive subito su disco
  `user://diario/sessione_*.txt` (ultime 6): telefono, schermate, inizio/fine partita, ogni 5 s FPS, fotogramma più lento,
  scatti e memoria (su Android anche quella del processo), errori (`Logger`), sottofondo, poca memoria e i blocchi oltre
  `BLOCCO_S` 3 s (thread a parte). `testo()` mette in cima come è finita ogni sessione (`come_finita`) e su Android 11+ il
  motivo dato dal sistema (`ApplicationExitInfo`, mai provato su un telefono). Impostazioni → **Scarica il log**
  (`scripts/menu/scarica_log.gd`): finestra di sistema su Android e PC; su iPhone diventa un report (arriva al PC) e va
  negli appunti. I testi del diario non si traducono (`estrai.gd` `SALTA_FILE`, `_segna(`). Test `tests/test_diario_app.gd`.
- Meteo e ora della partita: `scripts/partita/meteo.gd` (prove: `--meteo=sereno|nuvoloso|pioggia|neve`, `--ora=giorno|tramonto|notte`).
- **Maniche lunghe d'inverno** (Luis 2026-12-03): nelle giornate d'inverno del campionato (`Meteo.inverno`: la fascia
  in mezzo, `PROB_INVERNO`) e con la neve (anche in amichevole) tutti giocano con le maniche lunghe, anche chi ha
  maniche corte o canotta: campo `inverno` di `Meteo.scegli`/`per_partita` → `vista.maniche_lunghe` (messo da
  `gioco.gd` prima di `setup`) → `_kit_di`. Solo grafica, il salvataggio non cambia. Prova `--inverno`; test in
  `tests/test_meteo.gd`.
- **Tempo da 1 minuto** (Luis 2026-12-02, "mettimelo fisso a 1 minuto"): le carriere nuove partono con un tempo da
  1:00 e i salvataggi vecchi passano a 1:00 una volta sola (`Carriera.tempo1min`, chiave nuova `s.tempo1min`, in
  `novita()`); poi la durata scelta nelle Impostazioni resta. Nei confronti col JS (`test_carriera.gd`) resta il 2:30
  del web. Test `test_tempo_fisso_a_un_minuto` in `tests/test_carriera_b.gd`.
- **Nome del gioco: CURVE** (Luis 2026-12-03, "CURVE: One-Finger Football", prima "Tiro a Giro 3D"): nome dell'app sotto l'icona "CURVE" (`config/name` in `godot/project.godot`, `product_name` Windows, `package/name` Android), logo del menu "CUR" + "VE" gialla con "ONE-FINGER FOOTBALL" sotto (`principale.gd` `logo()`, anche nella nuova carriera), cartellone e maxischermo dello stadio, pacchetti. Bundle id, ramo, release e nome del file IPA restano quelli di prima; la squadra predefinita resta "FC Tiro a Giro" (confronti col JS). **Icona** disegnata a 1024 in `godot/tools/icona.svg` (scia del tiro a giro che forma una C dal tocco del dito al pallone all'incrocio, notte allo stadio; pallone vero a pentagoni ed esagoni proiettati sulla sfera, Luis 2026-12-03 "migliora solo la palla"; porta in prospettiva con rete su fondo, tetto e lati e pali con ombra, "anche la porta disegnala meglio"; dalla 0.1.10 C spessa e luminosa, "da piccola si vede meno bene"; dalla 0.1.11 porta vista di fronte che riempie l'icona, "i pali fossero i bordi e la parte superiore la traversa", pallone all'incrocio alto a destra visto da davanti, scia che cambia colore lungo il giro: giallo dal dito, verde chiaro, azzurro, viola al pallone), PNG con `--script res://tools/genera_icona.gd`.
- **Video a premio per i crediti** (Luis 2026-12-03, "non voglio il banner fisso, voglio solo le pubblicità per fare crediti", "magari 2" al giorno, "mettilo sotto Gioca, sopra gli obiettivi"; il banner fisso provato prima è stato tolto): logica `scripts/carriera/video_premio.gd` (`VideoPremio`: `MAX_GIORNO` 2 al giorno con la data del telefono, `rimasti`, `guardato`; premio secondo la divisione, Luis 2026-12-13: `CREDITI_DIV` Prima 400, Seconda 200, Terza 100, come la scala degli incassi `DIV_INCOME`, `crediti(s)`), chiave nuova del salvataggio `s.videoPremio` {giorno, visti}. Nell'hub il tasto "Guarda un video" sta sotto la carta della partita (GIOCA) e sopra Obiettivi (`_tasto_video` in `hub.gd`; finiti = spento, "Torna domani"); il video è una **prova** (velo nero, conto alla rovescia di `DURATA_PROVA` 5 s, non si salta) e poi la riga gialla "Video guardato: +100 crediti". La rete vera (AdMob "rewarded", consenso GDPR, richiesta di tracciamento di Apple) va collegata solo per l'App Store e chiamerà `guardato()` a video finito. Test `tests/test_video_premio.gd`.
- **Crediti con soldi veri** (Luis 2026-12-03, "metti anche l'acquisto di crediti con soldi veri, bilanciati";
  logica `scripts/carriera/acquisti.gd`, `Acquisti`): sei confezioni `PRODOTTI` (id `crediti_1..6`, 0,99-49,99 €,
  500 crediti per euro + bonus fino a +50%), tasto "Compra crediti" in Pacchetti sotto i crediti (primo tocco sul
  prezzo = conferma, secondo = compra). Per ora **PROVA** (`PROVA` true, scritta a schermo, nessun pagamento,
  crediti subito); il negozio vero (StoreKit / Google Play Billing, consumabili) chiamerà `accredita(c, id, tid)` a
  pagamento confermato (la stessa transazione non accredita due volte). Chiave nuova `s.acquisti` {fatti, crediti}.
  **Probabilità dei pacchetti** ("metti le probabilità dei pacchetti"): `Pacchetti.probabilita(tipo)` (dalle fasce
  dell'estrazione: rarità di ogni carta, almeno un argento/oro/fuoriclasse, assicurato), tasto "Probabilità" in
  ogni riquadro del negozio. Test `tests/test_acquisti.gd`; foto `prova_menu.tscn -- --schermata=pacchetti`
  con arg `{"probabilita": "oro"}` / `{"crediti": true}`.
- **Viola del logo sul colpo di testa** (Luis 2026-12-04, "il viola stona un pochino, rimetterei l'azzurro... non
  voglio abbandonare l'idea di inserirlo... pensavo ai colpi di testa"): le linee di difesa tornano azzurre
  (`DIF_COLOR` = `RUN_COLOR`, quella che si disegna bianca come prima; viola solo nella 0.1.12-0.1.13); il viola
  #b84dff va al fermatempo di testa: cerchio "Di testa!"/"Respingi!" (`cerchio_testa.gd` `COLORE`, quello della
  parata resta giallo `COLORE_PARA`) e linea disegnata finché c'è il colpo di testa nostro (`nastri.gd`
  `TESTA_COLOR`, `vista.show_path` con `m.headWin.team == me`). La scritta "Di testa!"/"Respingi!" è bianca col bordo
  viola (`TESTO_BIANCO`, `BORDO_VIOLA`; Luis 2026-12-19, nei video viola sul prato si leggeva male).
- **Lingue** (Luis 2026-12-03, "fallo multilingua non solo inglese e italiano"): italiano, inglese, spagnolo,
  francese, tedesco, portoghese (Brasile), giapponese, coreano, cinese semplificato. I testi nel codice restano in
  italiano e fanno da chiave (gettext): traduzioni in `godot/lingue/<codice>.po`, registrate in `project.godot`
  (`internationalization/locale/translations`, riserva `it`). Label e Button traducono da soli il loro testo; i testi
  composti passano da `Lingua.t()` sul modello prima di riempirlo (`Lingua.t("%s venduto!") % nome`, mai
  `Lingua.t(a + b)`), così anche `draw_string`, `U.ricco`/`U.bb`/`U.sezione` e `hud.big` (tradotti dentro).
  Mai `Lingua.t` su chiavi, nomi di nodi, id o testi salvati. `scripts/lingua/lingua.gd` (`Lingua`): lingua del
  telefono (sconosciuta = inglese) o Impostazioni → Lingua (chiave nuova `settings.lingua`, "" = telefono),
  `--lingua=CODICE` per le prove, separatore delle migliaia (`Lingua.migliaia`, usato da `MenuDati.fmt_money`).
  Testo nuovo: `$G --headless --path godot --script res://tools/estrai_testi.gd` rigenera `lingue/testi.pot`
  (`scripts/lingua/estrai.gd` sceglie le stringhe visibili), poi la traduzione in tutti i `.po`;
  `tests/test_lingue.gd` fallisce se un testo manca in una lingua o ha segnaposto diversi. I test girano sempre in
  italiano (`Lingua.forzata`). Controllo a schermo: `prova_menu.tscn -- --tutte=DIR --lingua=en` scrive le righe
  NON TRADOTTO. Cognomi che erano anche parole del menu (Ricci, Testa, Stella...) tolti dai nomi generati.
- **Numero della versione** (Luis 2026-12-01): ogni nuova build alza la versione di uno (0.1.0 → 0.1.1 → 0.1.2 ...):
  `config/version` in `godot/project.godot` e `application/short_version` (+1 anche `application/version`) del preset
  iOS in `godot/export_presets.cfg` e `version/name` (+1 anche `version/code`) del preset Android, sempre uguali
  (`tests/test_versione.gd`); si legge in fondo alle Impostazioni.
- **Pacchetti al posto del mercato** (Luis 2026-12-01, "metti il mercato da parte (tienilo tu ma non farlo
  apparire)... coi crediti si aprono i pacchetti coi giocatori", "animazioni fighe e lunghe, più forte il giocatore
  più animato. Un po' stile fut", "i giocatori poi si possono solo scartare per crediti, in base al livello"):
  crediti = soldi della carriera (**niente stipendi**, Luis 2026-12-05: incasso di ogni partita × `INCASSO_SENZA_STIPENDI` [0,945, 0,9, 0,78] per Prima/Seconda/Terza, netto a stagione uguale a prima; `Carriera.stipendi` true solo nei confronti col JS; test `test_niente_stipendi_e_incasso_ribilanciato`; `s.money`, a schermo "1.250 crediti" con `MenuDati.fmt_money`; `Carriera.fmtMoney`
  resta quella del web per i confronti). Logica `scripts/carriera/pacchetti.gd`: pacchetti Benvenuto (gratis, uno
  solo, 5 giocatori), Bronzo 120, Argento 450, Oro 1500, Campioni 4500, Weekend 8000 solo sabato e domenica (prezzi più distanti, Luis 2026-12-11; prima 350 / 900 / 2500 / 4000) (fasce di valutazione `F_*`); i giocatori
  nascono come quelli della rosa nuova (`genPlayer` + `_nasce`) portati alla valutazione estratta, con seme
  (`semeB` + numero del pacchetto). Rarità bronzo ≤64, argento ≤74, oro ≤84, fuoriclasse 85+. Scarto =
  10 × 1,12^(valutazione − 50) crediti (molto meno del prezzo medio). Salvataggio: chiave nuova `s.pacchetti`
  {aperti, benvenuto, attesa: {tipo, giocatori}} (il pacchetto aperto e non finito resta). Menu
  `scripts/menu/pacchetti.gd` (casella Pacchetti nell'hub al posto del Mercato): negozio, poi carte con Tieni
  (rosa senza massimo, vedi Carte infinite) / Scarta (due tocchi), Tieni tutti / Scarta tutti; carta grande `carta_fut.gd`
  (`MenuCartaFut`); animazione `apertura_pacchetto.gd` (pacchetto che si scuote col bagliore del migliore, poi un
  giocatore alla volta: bronzo gira, argento raggi e riflesso, oro walkout con tre indizi — nazione con la
  bandierina (`Nazioni.di`), ruolo, valutazione — e carta che cade, fuoriclasse più lungo viola e oro con fuochi e
  scritta FUORICLASSE; un tocco salta alla carta, "Salta" alla fine). Nella Rosa "Scarta +N" al posto di "Cerca
  acquirenti". Mercato con le squadre nascosto con `Pacchetti.MERCATO_VISIBILE` false (niente offerte dopo le
  partite; codice e schermata `mercato` restano). Test `tests/test_pacchetti.gd`, controllo
  `test_pacchetti_apri_tieni_scarta`, foto `tools/foto_pacchetto.gd -- --cartella=DIR --ovr=88`.
  **Novità della notte del 2026-12-01** (Luis: "dopo il 10mo pack di ogni tipologia si trova un giocatore
  assicurato forte", "all'accesso giornaliero dai dei crediti", "si può trovare lo stesso giocatore... si potenzia se
  lo trovi doppio"): ogni `OGNI` 10 pacchetti dello stesso tipo uno è **assicurato** (bronzo 70+, argento 75+, oro 80+,
  campioni 85+, weekend 90+; `mancano()`, scritta sotto il riquadro, segno `p.assicurato`). I giocatori vengono da un
  **catalogo** fisso per seme (`giocatore(c, ovr, k)`, `cid` "ovr:k"): lo stesso può riuscire; il **doppione** non va
  in rosa ma la **potenzia** (`DOPPI_LIVELLI`: 1 doppione +1, 3 +3, 6 +5 valutazione, `potenzia`, `stato_carta`), al
  massimo si scarta. **Bonus giornaliero** (`accesso`): 60 crediti +15 per giorno di fila, al massimo 150, stato in
  `s.pacchetti.accesso`, riga nell'hub. Equilibrio: `tools/bilancio_crediti.gd` (righe in DECISIONI.md).
- **Nazionalità e carte infinite** (Luis 2026-12-04, "invece che dire Europa dell'est nelle buste dagli una
  nazionalità. Anche in rosa", "rendili infiniti... un pulsante che fa lo switch tra rosa, panchina e inventario"):
  **nazione** vera dal nome (`scripts/carriera/nazioni.gd`: 54 nazioni `NAZIONI`; cognomi tipici `DEL_COGNOME`, poi
  la nazione del paese della lista dei nomi `DEL_PAESE`, Silva = Portogallo o Brasile secondo il cognome; nome fuori
  dalle liste, salvataggi coi nomi del web o campione col nome scritto = `RISERVA` Italia; niente campo nuovo, sempre
  la stessa per lo stesso giocatore). **Il campione** ha la sua (Luis 2026-12-04, "parte in automatico della nazionalità del telefono ma si può cambiare quando si crea il personaggio"): campo nuovo `naz` (vale prima del nome, `Nazioni.di`), predefinito `Nazioni.dal_telefono()` (`OS.get_locale()`: paese, poi lingua, poi Italia), scelta nell'editor (scheda Nome, tasto `TastoNazione` → elenco con le bandiere `MenuNazioni`, `Carriera.setNazione`), tenuto da Ricomincia da capo; i campioni dei salvataggi vecchi restano col nome. Bandiere disegnate (`scripts/menu/bandiera.gd`, `MenuBandiera`), nel walkout
  dei pacchetti, sulla carta della Rosa (in alto a destra), nel pannello e nelle Statistiche. **Carte infinite**:
  `Carriera.rosaInfinita` (falso solo nei confronti col JS = rosa al massimo 24 come il web) toglie `SQUAD_MAX`
  (`rosaPiena()`); la **panchina** sono al massimo `PANCHINA_MAX` 12 convocati (come in Serie A), chiave nuova
  `s.panchina` (id; salvataggi vecchi: un portiere di riserva e i migliori, `_panchina_predefinita`), gli altri in
  **Tribuna** (`tribuna()`). `bench()` = la panchina: in partita (`squadraPartita`, cambi della pausa) entrano solo
  loro; chi esce dal campo prende il posto in panchina di chi entra (`_panchina_dopo`), i nuovi (pacchetti, mercato,
  `nuovoInRosa`) vanno in panchina se c'è posto, sennò in tribuna; `convoca`, `mandaInTribuna`, `scambiaRiserve`;
  `CambiPartita` fotografa anche la panchina. Nella Rosa il tasto **TastoVista** in basso a sinistra del campo
  (meta guida "vista") passa tra **Rosa** (campo, sotto la panchina) e **Riserve** (Luis 2026-12-09: la tribuna si
  chiama Riserve a schermo, nel codice resta `tribuna`; griglia che scorre, carte prese tirandole di lato,
  `in_griglia`, sotto la panchina). Nelle Riserve, toccato un giocatore, il tasto **Aggiungi alla rosa**
  (`TastoAggiungi`, `_aggiungi_alla_rosa`) riapre la Rosa con titolari e panchina illuminati (`da_riserve`,
  `_illuminato`, non il campione); in alto la riserva con Annulla (e "In panchina" se c'è posto); toccato uno, il
  confronto delle statistiche col tasto **Sostituisci** (`_sostituisci` → `Carriera.sostituisciConRiserva`: prende il
  suo posto in campo o in panchina, chi esce va tra le riserve; campione e infortunati come sempre). Trascinando si
  scambiano ancora panchina ⇄ riserve; uno della panchina ha il tasto "Nelle riserve". Nella pausa solo Titolari e
  Panchina. Test `tests/test_nazioni.gd`, `tests/test_rosa_infinita.gd`, controllo
  `test_rosa_tasto_vista_panchina_e_tribuna`.
- **Alle riserve e posto vuoto** (Luis 2026-12-11, "manda alle riserve. Poi rimane lo spazio vuoto... non si può
  uscire dalla rosa finché non ci sono tutti i giocatori... si apre il foglio delle riserve con tutti i giocatori che
  possono giocare in quel ruolo"): nella Rosa (non nella pausa) il pannello di un titolare ha **Alle riserve**
  (`TastoAlleRiserve`, quattro tasti stretti che vanno a capo; il campione no): `Carriera.mandaAlleRiserve` mette
  `null` nel suo posto di `s.lineup` (energia intatta). In campo il **posto vuoto** (`PostoVuoto<i>`, bordo giallo,
  + e ruolo, respira); toccato apre la lista `posto:<i>` (`_mostra_menu`): tutti i non titolari sani (panchina e
  riserve, `candidatiPosto`) a gruppi Ruolo principale / Seconda scelta / Compatibili / Altri ruoli (`livelloPosto`),
  ognuno dalla valutazione più alta in quel posto (`overallAs`), voto a destra; scelto = `riempiPosto`. Con una
  riserva già presa con Aggiungi il posto vuoto la mette lì. Finché c'è un posto vuoto la Rosa non si lascia
  (`vai` → `_manca_qualcuno`, scritta in alto). Se il gioco si chiude col posto vuoto, al caricamento `fixLineup` lo
  riempie col migliore. Test `tests/test_posto_vuoto.gd`, controllo `test_rosa_alle_riserve_e_posto_vuoto`.
- **Seconde scelte secondo la rarità** (Luis 2026-12-11, "i bronzo non hanno seconde scelte, gli argento una", "agli oro dai 3 ruoli (uno principale 2 seconda
  posizione)", "ai campioni [i viola] dai 4 ruoli, in modo sensato... ci sta che un td faccia ed, ad, ts"): le carte
  dei pacchetti bronzo non hanno seconda scelta (`nSeconde` 0, `sistema_seconda` non ne rimette), argento 1, oro 2,
  fuoriclasse 3 (`Pacchetti.SECONDE_RARITA`, `Ruoli.SECONDE_CARTE`,
  `Ruoli.dai_seconde`, seme `"seconde"`): `ruolo2` = la prima, campo nuovo facoltativo `seconde` = le altre.
  `Ruoli.seconde_di`/`e_seconda` le valgono tutte (malus fisso −2, mai vietate, livello 1 nel posto vuoto e nel
  mercato); a schermo "DC · 2ª CDC/TD" (`MenuDati.ruolo2_testo`). Test `test_seconde_scelte_secondo_la_rarita`.
- **Tipi di giocatore** (Luis 2026-12-11, "statistiche più credibili: profili per tipo di giocatore"; niente dati
  copiati da altri giochi): `Ruoli.TIPI` in `sim/ruoli.gd`, 3-4 tipi per ruolo di movimento (terzino di spinta /
  difensivo / di costruzione; marcatore, centrale di regia, centrale veloce, torre difensiva; incontrista, regista
  basso, mediano di copertura; box to box, regista, mezzala d'inserimento; esterno di corsa, crossatore, esterno di
  qualità; rifinitore, trequartista goleador, fantasista; ala veloce, dribblatore, ala goleadora; bomber d'area, punta
  veloce, prima punta, seconda punta; fasce sinistre = destre). `modella(p, r, r2, tipo)`: dopo `PROFILO` somma gli
  spostamenti del tipo (punti forti e deboli netti), poi rimette la valutazione dov'era (con la rifinitura un punto
  alla volta): forza, valore e prezzi uguali. Tipo scelto con un seme a parte (`"tipo"` in `_nasce`, `"tipocpu"` in
  `evolviCpu`): le altre sequenze non cambiano. Campo nuovo facoltativo `tipo` del giocatore (`Ruoli.tipo_di`: ""
  senza tipo o con un altro ruolo); portiere e salvataggi vecchi senza tipo. **Il campione lo sceglie** (Luis
  2026-12-11, "aggiungi quelle tipologie alla scelta del personaggio", per l'ATT "boa" = Prima punta, "joker" =
  Seconda punta, "finalizzatore" = Punta veloce): editor, scheda Nome, sotto i ruoli (`_pannello_tipo`,
  `TipiCampione`, un tasto per tipo con 2 punti forti e 2 deboli, `Ruoli.punti_tipo`; cambiato ruolo torna il primo;
  `addChampion({tipo})`, Ricomincia da capo lo tiene). **Si cambia dal menu Aspetto** (Luis 2026-12-11, "si
  aggiungilo"): scheda **Ruolo** (`SCHEDA_RUOLO`, solo campione di movimento, senza il portiere) con ruoli e tipi;
  al Salva, solo se ruolo o tipo sono cambiati (`ruolo0`/`tipo0`: niente tipo messo di nascosto ai campioni senza),
  `Carriera.setRuoloCampione` → `Ruoli.cambia_ruolo`: toglie gli spostamenti di ruolo e tipo vecchi (`PROFILO`,
  `TIPI`, e `GENERICO`/`TES_GRUPPO` se cambia la linea), mette i nuovi, valutazione nel ruolo nuovo uguale a quella
  di prima, seconda scelta rifatta; mai da o verso la porta. Controllo `test_aspetto_ruolo_e_tipo_del_campione`. Scritto in giallo sotto il ruolo nelle Statistiche
  (`TipoGiocatore`). Test `tests/test_tipi_giocatore.gd`, controllo `test_editor_tipo_del_campione`.
  **Giocatori già in rosa** (Luis 2026-12-12, "aggiusta anche i giocatori già presenti"): una volta sola
  (`_tipi_rosa` in `novita()`, chiave nuova `s.tipiRosa`) chi non ha un tipo prende quello più vicino alle sue
  statistiche (`Ruoli.tipo_adatto`, poi `cambia_ruolo` sullo stesso ruolo: valutazione uguale) e chi non ha già le
  seconde dei pacchetti nuovi (`seconde`/`nSeconde`) le prende secondo la rarità (`_seconde_rarita`); anche la rosa
  di una carriera nuova segue la rarità. Il campione no. Test `test_rosa_di_prima_prende_tipi_e_seconde`.
- **Scritte in alto dei menu** (Luis 2026-12-11, "in alto e della dimensione del testo, con un contorno giallo,
  rettangolare e con gli angoli belli arrotondati"): `toast()` → `_mostra_flash` in `schermata.gd`: riquadro scuro
  col bordo giallo di 2 px e raggio 16 (variante `Flash` del tema, poi `tools/crea_tema.gd` rigenera
  `assets/tema/tema.tres`), grande quanto il testo e a capo tra le parole (`righe_flash`). Prima il paragrafo nasceva
  largo 10 px e il riquadro giallo pieno diventava alto quanto lo schermo. Nella Rosa, tra le Riserve, il tasto
  giallo **Aggiungi** ha il carattere pieno come Sostituisci (`_tasto_stretto` copia i riquadri solo quando il tasto
  è sullo schermo). Controlli `test_scritta_in_alto_grande_quanto_il_testo`, `test_rosa_tasto_vista_panchina_e_tribuna`.
- **Obiettivi** (Luis 2026-12-02, "obiettivi giornalieri che ti danno crediti", "obiettivi per tutto il gioco, dai
  più bassi ai più alti... tipo fai 3 assist con il tuo COC"; logica `scripts/carriera/obiettivi.gd`, schermata
  `scripts/menu/obiettivi.gd`, casella larga nell'hub sopra le otto): **3 giornalieri** al giorno (data del telefono)
  dal mazzo `GIORNALIERI`, scelti col seme della carriera e della data (stessi tutto il giorno, chiavi diverse),
  crediti appena fatti, `BONUS_TUTTI` 100 per tutti e tre; **traguardi** a scale (`TRAGUARDI`: partite, vittorie,
  gol, gol del campione, assist, porta inviolata, goleade, triplette, gol di testa, assist dei COC, gol degli ATT, dei
  difensori, assist delle fasce, dribbling, recuperi, parate, pacchetti aperti, promozioni, Prima Divisione,
  Champions), soglie e crediti crescenti. Contano le partite della carriera non abbandonate (campionato, Champions,
  amichevole): `App._fine_partita` → `Obiettivi.dopo_partita(carriera, esito, res)` (conteggi dal tabellino di
  `conta_giocatori.gd`, che ora segna anche `ruolo` del posto e `gol_testa`), completati in `ultimo_esito.obiettivi`
  e nella carta "Obiettivi completati" del dopo partita; i pacchetti aperti si controllano entrando nell'hub
  (`controlla`). Salvataggio: chiave nuova `s.obiettivi` {giorno, oggi, fatti, tutti, totali, presi}. Test
  `tests/test_obiettivi.gd`, controllo `test_obiettivi_hub_schermata_e_dopo_partita`.
- **Guida dei menu** (Luis 2026-12-04, "la prima volta che si fanno le cose metti un tutorial... per ogni cosa da
  cliccare cerchiala in giallo, la scritta in alto, se le cose cerchiate sono in alto in basso"): dopo il tutorial
  della partita, nella casa la guida indica **prima GIOCA** (Luis 2026-12-08, "prima dei menu fai fare la prima partita,
  poi tutti gli altri alla fine del match"), poi al ritorno una voce alla volta (`scripts/menu/guida.gd` `HUB`: Rosa, Pacchetti,
  Obiettivi, Classifica, Calendario, Amichevole, Allenamento libero, 1 contro 1, Impostazioni da toccare; Come si gioca,
  video e un ultimo GIOCA con "Avanti"). **Pacchetti col benvenuto** (`PASSI_BENVENUTO`, `pacchetti.gd passi_guida`):
  la guida fa aprire il pacchetto gratis (passo da toccare, terzo campo vero: `_guida_schermata` preme il bersaglio e
  aspetta `guida_occupata`, l'animazione), poi spiega la carta (valutazione, ruolo, rarità, sei statistiche), apre
  **Statistiche** (tasto nuovo sotto ogni carta uscita) e le richiude con "Avanti" (`dopo_passo_guida`), Tieni,
  Scarta e fa toccare **Tieni tutti**; toccata la voce si entra e la prima volta parte la guida di quella
  schermata (`PASSI`, poi il tasto ‹ da toccare). Velo `velo_guida.gd`: intorno al bersaglio tutto leggermente
  sfocato, spento e più scuro (`shaders/velo_guida.gdshader`: mipmap dello schermo, `sfoca`, `grigio`, `luce`),
  rettangolo giallo ad angoli smussati che respira, riquadro della scritta in alto o in basso (`scegli_in_basso`),
  "Salta la guida" e "Avanti". **Si fa solo la cosa spiegata** (Luis: "non si può cliccare altrove"): passi da
  leggere solo con "Avanti", quelli da fare solo toccando dentro il giallo; un tocco altrove fa saltellare la scritta. Aggancio in
  `schermata.gd` (`_avvia_guida` dopo l'entrata, `nome_guida()` ridefinibile: niente nella Rosa della pausa, in
  Pacchetti con un pacchetto da finire, in 1 contro 1 fuori dalla scelta; bersagli = nodi col meta `"guida"`,
  `trova_guida`; scorre finché il bersaglio sta a metà). Stato nella chiave nuova `s.guida` {hub, viste, spenta}
  (anche i salvataggi vecchi la vedono una volta; Ricomincia da capo la tiene); Impostazioni → **Rivedi la guida**.
  Spenta in `run_tests.gd` e `prova_menu.gd` (`GuidaMenu.abilitata`; `--guida` la accende per le foto). Test
  `tests/test_guida_menu.gd`, controlli `test_guida_*` (ogni passo trova il suo bersaglio, velo e tocchi).
- **Ritratti 3D nei menu** (Luis 2026-12-02, "un'immagine a 45 gradi del modello in game al posto delle facce
  semplici"): `scripts/menu/ritratti.gd` (nodo `Ritratti` sulla radice) fotografa il modello della partita (Figura)
  fermo, girato di `ANGOLO` 45°, testa e spalle (`CAM`), con la maglia della squadra e lo stile della divisa, in una
  SubViewport fuori schermo: una foto alla volta in coda, tenuta in memoria e su disco (`user://ritratti/<chiave>.png`,
  chiave = aspetto + colori + stile + `VERSIONE`: alzarla se cambia l'inquadratura). `MenuFaccia.disegna_ritratto`
  la disegna nel tondo col fondo della squadra (carte della Rosa `carta.ritratto`, pannelli, statistiche) o intera
  (carte FUT dei pacchetti); finché non è pronta resta la faccina SVG. Headless (test) spento.
- **Il campione cresce con gli obiettivi del ruolo** (Luis 2026-12-22, "Il campione deve crescere ad obiettivi non
  più dopo ogni partita. Ovviamente devono essere obiettivi incrementali e concordi con il ruolo",
  `scripts/carriera/crescita_obiettivi.gd`): ogni ruolo ha 3-5 scale (`SCALE`: punta gol/tiri in porta/testa/dribbling/
  scatti, centrale contrasti/intercetti/testa/partite senza gol subiti/passaggi, portiere parate/inviolate/passaggi...);
  il livello n chiede passo × n(n+1)/2 (1, 3, 6, 10... volte `CONTI` passo) e dà +1 alle sue sotto-statistiche. Dopo
  la partita (`dopoPartita`, al posto di `crescita.gd`) si sommano i conteggi del campione; in Obiettivi la sezione
  **Il tuo campione** (prossima soglia, livello, statistiche che salgono), nel dopo partita "Obiettivo del campione".
  Chiave nuova `s.crescitaCampione` {totali, livelli}. Test in `tests/test_carriera_b.gd`.
- **Solo il campione cresce** (Luis 2026-12-01, "solo il protagonista da adesso in poi sale di livello dopo le
  partite"): `Carriera.soloCampione` true = la metà stagione non cambia più né fa invecchiare la mia rosa (gli
  avversari sì); il campione cresce dopo ogni partita come prima. Test in `tests/test_crescita_voti.gd`.
- **Ricomincia da capo** (Luis 2026-12-01, "restartare da capo senza dover rifare personaggio e squadra"):
  Impostazioni → "Ricomincia da capo" (doppia conferma) → `Carriera.ricomincia()`: carriera nuova con lo stesso club,
  maglie, stemma, impostazioni e lo stesso campione (aspetto, ruolo, numero, esultanza), statistiche da capo.
  Luis 2026-12-02 ("deve cancellare tutto quello che si è giocato... come fare nuova carriera", "in pratica salto il
  tutorial"): rosa, crediti, pacchetti, obiettivi, storia e record da zero, statistiche del campione da capo, poi
  dritti all'hub senza tutorial (`tutDone` vero). Test `test_ricomincia_da_capo` in `tests/test_champions.gd`.
- **Livelli delle divisioni** (Luis 2026-12-09, "nella seconda divisione aumenta il livello delle squadre verso una
  media di 70-75, per la prima 80-85, per la champions 90-95"): forza delle squadre del computer `DIV_LVL_GODOT`
  Prima 80-85, Seconda 70-75, Terza 50-60 come prima (`Carriera.divLvl`; `livelliGodot` false solo nei confronti col
  JS = `DIV_LVL` del web 70-82 / 60-70 / 50-60); squadre inedite della Champions `OSPITI_LVL` 90-95 (prima 84-90).
  Salvataggi vecchi rialzati una volta (`_rialza_livelli` in `novita()`, chiave nuova `s.livelliDiv`: ogni squadra
  tiene il suo posto nella fascia, anche le inedite della Champions in corso). Test `tests/test_livelli_divisioni.gd`.
- **10 squadre per divisione** (Luis 2026-12-11, "riduci il numero di squadre a campionato a 10"; dal 2026-12-01
  erano 20): `Carriera.nSquadre` 10, 18 giornate, 2 promosse e 2 retrocesse (`promossi(n)`), obiettivi della
  dirigenza, premi, meteo e calendario in scala. La Champions non dipende più dal numero di squadre
  (`Carriera.champions`, false solo nei confronti col JS). I salvataggi a 20 finiscono la stagione così e a fine
  stagione si stringono (`_adatta_divisioni` → `_stringi_divisioni`: escono le squadre col livello più lontano da
  quello della divisione, mai la mia né quelle della Champions; restano in `s.teams`); quelli a 10 di prima del
  2026-12-01 restano a 10 (`_allarga_divisioni` resta per un nSquadre più grande). Test `tests/test_champions.gd`.
- **Champions** (Luis 2026-12-01, `scripts/carriera/champions.gd`): chi chiude la Prima Divisione tra i primi 3
  gioca la stagione dopo la Champions con le altre due delle prime 3 e 5 squadre inedite forti (84-90): girone di
  sola andata (7 turni sparsi tra le giornate, `dopo()`) e finale tra le prime due (pareggio = rigori simulati).
  `nextMatch` dà prima il turno di Champions, `finishMatch` lo registra senza far avanzare il campionato. Incasso
  ×1,5, coppa 5000, finale persa 1500. Scheda Champions nella Classifica, riga nell'hub. Stato `s.champions`, storia
  `s.coppe` (chiavi solo Godot, tolte nei confronti col JS). Numeri casuali propri (il campionato resta identico).
- **1 contro 1 in Wi-Fi** (Luis 2026-12-01, "1v1 local", "tutto anche il multiplayer"; scelte sue: solo Wi-Fi, con la
  propria rosa): casella "1 contro 1" nell'hub → `scripts/menu/uno_contro_uno.gd`: **Crea la sfida** (server ENet
  porta 47271, annuncio UDP broadcast sulla 47272, indirizzi a schermo) o **Entra in una sfida** (elenco delle sfide
  trovate o indirizzo scritto col tastierino del gioco). Collegamento `scripts/rete/rete_lan.gd` (nodo `ReteLan` sulla
  radice, `di()`): accordo `ciao` (versione, squadra di chi entra, controllata con `squadra_valida`) → `via` (opzioni
  della partita fatte da chi ospita, `App.opzioni_uno_contro_uno`: sua squadra in casa, sua durata, seme) → tutti e
  due `App.gioca_uno_contro_uno(opz, me)` (0 chi ospita, 1 chi entra). La partita è in **lockstep**
  (`scripts/rete/lockstep.gd`): stesse opzioni e stesso seme, turni fissi da 1/60 s, ogni comando del dito vale 6
  turni dopo (`RITARDO`) su tutti e due i telefoni, si avanza solo con la "cornice" dell'altro, velocità = la più lenta
  delle due (chi rallenta col dito rallenta anche l'altro), impronta della partita ogni 2 s (`desync`). In
  `gioco.gd` (`ls`): `human` per tutte e due le squadre, portieri automatici, `gesti.out = ls.comandi()`,
  calm/sprint/dribble/expire passano da `ls.comando`; niente pausa (solo "Esci dalla sfida": l'altro vince a
  tavolino 3-0), intervallo da solo dopo 5 s, festa e replay del gol uguali per tutti (`ls.trattieni`), scritta "In
  attesa dell'avversario...", avversario uscito = vittoria. A fine partita niente carriera. iOS:
  `NSLocalNetworkUsageDescription` nel plist; Android: permessi di rete. Prove: `tests/test_lockstep.gd` (due partite
  in memoria), `-s res://tools/prova_rete.gd` (ENet vero su 127.0.0.1, partita intera), `res://scenes/partita.tscn --
  --rete-prova [--me=1] --bot --veloce --esci-a-fine` (partita vera con un "altro telefono" ombra). Mai provato su
  due telefoni veri.
- **1 contro 1 su internet con Epic** (Luis 2026-12-28, "Ok proviamo a metterlo in gioco", `scripts/rete/rete_epic.gd`,
  figlio di `rete_lan.gd`: stessi segnali e `manda`/`chiudi`, menu e partita non cambiano): tasti **Trova avversario** e
  **Gioca con un amico** (codice di 6 cifre) in 1 contro 1. Epic Online Services tramite il plugin EOSG 3.1.0 (GitHub
  `3ddelano/epic-online-services-godot`), identità anonima, stanza ("lobby") da 2 e collegamento diretto; messaggi spezzati
  da 1000 byte. **Fuori da git, solo sul PC di Luis**: `godot/addons/epic-online-services-godot/` (solo le librerie
  Windows), `godot/override.cfg` (accende gli autoload del plugin) e le chiavi in `Documenti/epic_chiavi.txt` (mai
  stamparle né metterle nel progetto: la repo è pubblica). Senza, `ReteEpic.disponibile` è falso e i tasti non compaiono:
  il codice del gioco non usa mai le classi del plugin. **Non nelle build dei telefoni finché Luis non ha gli account
  sviluppatore Apple e Google** (contratto Epic, punto 9.1). Si incontrano solo stessa versione e stesso sistema
  (`gioco()`). Ritardo dei comandi misurato all'inizio (12 ping, `ritardo_per`, 6-24 turni, `opz.ritardo`; Wi-Fi sempre
  6); `ReteLan.dati_sani` scarta i dati strani dell'altro telefono. Portale Epic: prodotto Curve, policy
  `curve-giocatori` (solo Lobbies), client `curve-app`. Prova vera con due processi: `tools/prova_epic.gd` (istruzioni in
  testa al file); test `tests/test_rete_epic.gd`.
- **APK Android** (Luis 2026-12-01, "prova a farlo"): preset `Android` in `godot/export_presets.cfg` (solo arm64,
  senza Gradle, pacchetto `it.tiroagiro.godot`), workflow `.github/workflows/tiro-a-giro-godot-apk.yml` (Linux,
  JDK 17, SDK 35, push su `tiro-a-giro` che tocca `godot/**` o `android/**`) → release **`tiro-a-giro-godot-apk`**,
  `TiroAGiro3D.apk`. Firmato con la chiave di prova `android/debug.keystore` (password pubblica "android", alias
  `androiddebugkey`): sempre la stessa, così la versione nuova si installa sopra la vecchia; per il Play Store
  servirebbe una chiave vera nei segreti di GitHub. Mai provato su un telefono Android.
- Build: workflow `.github/workflows/tiro-a-giro-godot-ipa.yml` (push su `tiro-a-giro` che tocca `godot/**`) →
  release **`tiro-a-giro-godot-ipa`**, `TiroAGiroGodot-<versione>.ipa` (versione nel nome dal 2026-12-02: l'app GitHub riapriva la copia vecchia col nome uguale), bundle `it.tiroagiro.godot` ("Tiro a Giro 3D"), iOS 15+,
  chip A12+. Il workflow dell'IPA web parte solo a mano (Luis 2026-11-27: serve solo la build Godot).
