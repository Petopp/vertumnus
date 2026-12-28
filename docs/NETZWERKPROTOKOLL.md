# Netzwerkprotokoll (Version 0.1.5)

ENet über UDP, Port **27100**. Gastgeber-autoritativ: nur der Gastgeber simuliert, Gäste zeigen an und
schicken Befehle. Autoload `Net` = `scripts/net/network_manager.gd`; Spiel-RPCs liegen in `world.gd`
(Knotenpfad `/root/Main/World` o. ä. – deshalb bleiben RPC-Funktionen dort, auch nach der Modularisierung).

## Identitäten

| Begriff | Bedeutung |
|---|---|
| Netznummer (peer id) | von ENet je Verbindung vergeben; Gastgeber = 1; ändert sich beim Wiedereinstieg |
| Spielernummer (pid) | fester Platz in der Partie (`players`-Schlüssel). `Net.pid_of(sender)` übersetzt Netz → Spieler |
| Wiedereinstiegskennung | geheimer Token je Spieler (`_rejoin_token`), nie protokollieren |

## Ablauf

1. **Lobby:** Gast verbindet → `_register_player`; Plätze über `_request_slot`, Liste über `_sync_lobby`,
   Laufzeiten `_sync_pings`, Ablehnung `_rejected`/`_kicked`.
2. **Start:** Countdown `_sync_countdown` → `_start_game(config)` an alle; jede Instanz baut die Welt aus
   `config` (gleicher Seed ⇒ gleiche Karte). Danach fordert der Gast `_request_full_state` an und erhält
   `_send_full_state(nodes, entities, players)` (zuverlässig, ein Paket).
3. **Befehle (Gast → Gastgeber):** 26 RPCs `any_peer, reliable` (`_order_*_rpc`, `_request_*`). Jeder prüft
   `Net.is_host`, übersetzt den Absender mit `Net.pid_of` und ruft dieselbe Funktion wie der Gastgeber
   selbst (`_apply_move`, `_train`, …). Diese Funktionen prüfen den Besitz (Test `phase2`).
4. **Zustand (Gastgeber → Gäste):** alle 0,1 s (ab 300 Objekten 0,2 s):
   - `_sync_state(gen, index, total, teil)` unzuverlässig, Teile von ~1 000 Byte; der Gast übernimmt jeden Teil
     sofort und entfernt fehlende Objekte erst, wenn eine Generation vollständig ankam.
   - `_sync_removed(gen, ids)` zuverlässig: entfernte Objekte (verhindert späte Entfernung bei Paketverlust).
   - `_sync_player(pid, daten, gen)` zuverlässig; `_sync_nodes`, `_sync_animals`.
   - Effekte und Geschosse: `_effect_rpc`, `_spawn_projectile_rpc` (unzuverlässig, nur Darstellung).
5. **Verbindungsabbruch:** `Net` meldet `player_dropped`; Regel aus der Lobby (`config.drop_rule`):
   `ai_now` (KI sofort), `ai_60` (KI nach 60 s Echtzeit, Countdown steht bei Pause still), `pause`
   (`_net_pause_rpc`), `host` (Gastgeber entscheidet: Leiste mit „KI übernimmt jetzt / Pause / Sicherung“).
6. **Wiedereinstieg:** Gast verbindet neu, sendet Token (`_request_rejoin`) → `_rejoin_accepted` mit alter
   Spielernummer → Vollzustand. Läuft die KI für ihn, endet die Übernahme.
7. **Spielstand laden im Netz:** nur der Gastgeber (`Net.load_game`), Zuordnung alter Spielernummern zu
   anwesenden Menschen (`load_assign_dialog`, `save_game.remap`), dann `_start_game` mit `pending_load`.
8. **Spielende:** `_player_out_rpc`, `_game_result_rpc`; Teamsieg über `game_end.gd`.

## Internetpartien

Derselbe Ablauf wie im LAN, nur läuft ENet über einen Vermittler (`vermittler/`, Aufbau und Nachrichten in `vermittler/README.md`).
`scripts/net/relay_client.gd` (Kind von `Net`) spricht mit ihm.

- **Gastgeber:** `Net.host_internet` eröffnet wie im LAN und meldet einen Raum an. Der Code steht in der Lobby.
- **Gast:** `Net.join_internet(code, …)` fragt nach dem Code, bekommt einen UDP-Port und das Zertifikat der Partie.
- **Weiterleiter:** ENet spricht auf beiden Seiten nur mit `127.0.0.1`. `relay_tunnel.gd` (eigener Thread) reicht die Pakete über je einen
  Socket pro Gast an den Vermittler weiter und schickt die Ausweise, die den Router öffnen.
- **Direkte Verbindung:** Der Weiterleiter sucht für jeden Gast einen Weg am Vermittler vorbei (IPv4 und IPv6) und wechselt von selbst dorthin
  und zurück; ENet und DTLS merken nichts davon. Ablauf in `vermittler/README.md`. Stand: `Net.relay.direct_ways()`, auch in der Lobby.
- **Verschlüsselung:** Anmeldung über TLS (nur `127.0.0.1` geht für Tests ohne), Spieldaten über DTLS von Gastgeber zu Gast mit einem
  Zertifikat je Partie (`RelayClient.secure_host`, `secure_guest`). Schlägt sie fehl, gibt es keine Verbindung. Das LAN bleibt unverschlüsselt.
- **Spielfassung:** Der Vermittler lässt nur gleiche Kennungen zusammen (`Net.game_version`: `GAME_VERSION` und Prüfsumme der
  Spielwerte). `GAME_VERSION` bei jeder Änderung an Netz oder Regeln erhöhen.
- **Kompression:** nur in Internetpartien (`COMPRESSION`), sie spart rund zwei Drittel. Ein Gast kann einer Internetpartie deshalb
  nicht zusätzlich per IP-Adresse beitreten.
- **Wiedereinstieg:** mit demselben Code; statt der IP-Adresse merkt sich das Spiel `internet:CODE`.
- **Ausfall des Vermittlers:** Bricht nur die TCP-Verbindung ab, läuft die Partie weiter und der Gastgeber meldet sich zurück. Fällt der
  Vermittler ganz aus, spielen direkt Verbundene weiter, für die übrigen gilt es als Verbindungsverlust; danach bekommt der Gastgeber einen neuen Code.
- Codes und Schlüssel nie protokollieren.

## Diagnose

- `EE_SYNC=1`: Prüfsummen je Generation (`sync_check.gd`), Vergleich mit `tests/sync_vergleich.py`.
- `python3 tests/run.py mp_sync N1…N10`: lokaler Netzvermittler (`tests/netz_proxy.py`) mit Verzögerung,
  Schwankung, Verlust, Unterbrechung.
- `python3 tests/run.py internet [menue I0…I3]`: ganze Partien per Code über einen lokalen Vermittler, `vermittler`: der Dienst allein, `krypto`: die Verschlüsselung.
- Diagnoseanzeige (F9): Rolle, Mitspieler, Zustandsnummer, Laufzeit.

## Bekannte Eigenschaften

- Bei Paketverlust kommen viele Generationen nur teilweise an (N9: 5 % Verlust ⇒ nur ~9 % der Generationen
  vollständig bei 800 Objekten). Das ist kein Abgleichfehler: Teile werden sofort übernommen; nur die
  *vollständige* Generation dient dem Vergleich. Entfernen ist seit Phase 2 zusätzlich gesichert.
