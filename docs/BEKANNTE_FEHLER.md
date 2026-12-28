# Bekannte Fehler und Grenzen (Stand 27.12.2026)

| Nr. | Beschreibung | Schwere | Status |
|---|---|---|---|
| F1 | Nach Wiedereinstieg **und** Laden eines Spielstands im Netz wurden Befehle des Gastes keinem Spieler mehr zugeordnet; „Attempt to call RPC with unknown peer ID“ beim Gastgeber | P1 | behoben 0.1.5 (`network_manager.gd _issue_rejoin_tokens`) |
| F2 | 8–13 fps bei ~270 sichtbaren Einheiten | P1 | behoben 0.1.5 (48 fps ruhend, 29 fps in der Schlacht) |
| F3 | Test last250 meldete 141→117 Objekte nach dem Laden | Testfehler | behoben (zu spät gezählt); Objekt-für-Objekt-Test `speicher` bestanden |
| F4 | „Lambda capture at index 0 was freed“ im Test | Testfehler | behoben (`t_mp.gd`) |
| F5 | Windows-Rechner kann nicht Gastgeber sein, wenn die Firewall Port 27100 (UDP) sperrt | Umgebung | Nutzer muss Freigabe erteilen; Mac als Gastgeber geht |
| F6 | Überschreiben eines Spielstands war nicht atomar | P2 | behoben 0.1.5: Zwischendatei, Prüfung, Umbenennen |
| F7 | Schlacht mit ~250 Einheiten im Bild ~29 fps | P2 | Ziel Version 0.2 |
| F8 | Headless-Test meldet „ObjectDB instances leaked at exit“ beim erzwungenen Testende | P3 | kein Spielfehler, beim regulären Beenden geprüft (TESTBERICHT) |
| F9 | `crowd` „Kampf findet statt“ in der Ausgangsmessung einmal fehlgeschlagen (37 von 40 übrig) | P3 | nach dem Umbau bestanden; zeitabhängiger Test, beobachten |
| F10 | Bei 5 % Paketverlust kommen bei großen Partien nur Teile vieler Zustands-Generationen an | Eigenschaft | Teile werden sofort übernommen, Entfernen zuverlässig; kein Abgleichfehler |
| F11 | Mac, Fenster: gelegentlich „Texture with GL ID … leaked 349524 bytes“ (2 Texturen 256×256) beim Programmende eines Mitspielerfensters nach Wiedereinstieg (mp pause, 1 von 2 Läufen) | P3 | Meldung des OpenGL-Treibers beim Abbau, kein Speicherverlust während des Spiels; beobachten |
| F12 | Geräusche im Spiel fast unhörbar (Dämpfung ab der Kamera) | P1 | behoben 27.12.2026, Klang noch nicht abgenommen |
| F13 | Kriegsfloß, Good Hope, Sagittarian, Steinschleuder trafen nie (Reichweite 1,6) | P1 | behoben 27.12.2026; Einheiten in alten Spielständen behalten den alten Wert |
| F14 | U-Boot hat gegen Ziele an Land nur Reichweite 1,6 | P3 | offen, möglicherweise so gewollt |
| F15 | 500–750 Einheiten: einzelne Bilder fallen auf etwa 10 fps | P2 | offen |
