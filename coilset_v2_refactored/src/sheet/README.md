# Lamiera e stato iniziale

Il modulo conserva le strutture `Sheet` della versione 2. Non disegna finestre.

- `normalizeSheet.m`: ingresso unico per controllo, default e migrazione del
  file; restituisce lo schema canonico 3. Qui si aggiunge un nuovo campo.
- `sheetToParameters.m`: traduce lamiera e macchina nel contratto `p` del
  kernel. Le conversioni tra nomi dei campi vivono soltanto qui.
- `initialStressProfile.m`: profili parametrici autoequilibrati P2/P3/P4.
- `diagnoseInitialStress.m`: RMS, risultante e momento del profilo.
- `importStressProfile.m`: lettura CSV/TXT e ricampionamento sulle 51 fibre,
  senza correggere silenziosamente un profilo sbilanciato.
- `releaseSheetState.m`: rilascio esplicito dei vecchi stati caricati tramite
  lo stesso scarico del kernel, conservando la memoria aggiornata.
- `formatSheetSummary.m`: riepilogo testuale; non modifica la lamiera.

La pagina editor e in `src/ui/@SheetSpecApp`. Dati, unita e precedenza dello
stato sulle descrizioni sono documentati in `docs/DATA_CONTRACTS.md`.
Test: `test_sheet.m` per i dati, `test_sheet_app.m` per l'editor e
`test_live_sheet.m` per il collegamento al simulatore.
