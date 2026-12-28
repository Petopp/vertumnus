# Vermittler für Internetpartien

Kleiner Dienst, der Spieler von „Vertumnus – Reiche im Wandel“ über das Internet zusammenbringt. Er braucht nur Python ab 3.10,
keine weiteren Pakete. Der Rechner des Gastgebers berechnet die Partie wie im LAN; der Vermittler bringt die Spieler
zusammen und reicht die Daten weiter, solange sie keinen direkten Weg zueinander haben.
Niemand muss etwas am Router einstellen.

## Starten

```bash
python3 vermittler/vermittler.py --zertifikat fullchain.pem --schluessel privkey.pem --port 27110 --udp 27120-27319
```

Das Zertifikat muss öffentlich gültig sein (zum Beispiel von Let's Encrypt) und für den Namen gelten, den die Spieler eintragen.
Erneuerte Dateien liest der Dienst innerhalb einer Minute selbst neu ein. Beendet ein vorgeschalteter Dienst wie Traefik das TLS,
startet man stattdessen mit `--tls-davor`; diese Strecke ist dann unverschlüsselt und darf nur intern erreichbar sein. Ohne Zertifikat
läuft der Dienst sonst nur für Tests mit `--bind 127.0.0.1`.

Für direkte Verbindungen läuft daneben der Adressdienst, unter derselben Adresse. Er sagt einem Spieler, unter welcher Adresse ihn das
Internet sieht, und muss deshalb echte UDP-Absender sehen (nicht hinter Rootless Docker). Der Vermittler nennt den Spielern seinen Port:

```bash
python3 vermittler/adressdienst.py --port 27400
python3 vermittler/vermittler.py … --adressport 27400
```

Ohne Adressdienst funktioniert alles, direkte Wege gibt es dann aber nur im selben Netz oder über IPv6.

Von außen erreichbar sein müssen TCP 27110 (Räume und Codes) und der UDP-Bereich (ein Port je Gast). Im Spiel trägt man die Adresse
unter „Mehrspieler → Vermittler einstellen“ ein, zum Beispiel `spiele.example.org` oder `spiele.example.org:27110`. Alle Mitspieler
brauchen denselben Vermittler.

## Ablauf

1. Der Gastgeber öffnet eine TLS-Verbindung, meldet das Zertifikat seiner Partie an und bekommt einen Code aus sechs Zeichen. Die
   Verbindung bleibt offen.
2. Der Gast nennt den Code und die Kennung seiner Spielfassung und bekommt einen eigenen UDP-Port samt Schlüssel und das Zertifikat
   der Partie. Der Gastgeber erfährt denselben Port mit einem anderen Schlüssel.
3. Beide weisen sich an diesem Port aus. Das öffnet den Router. Danach leitet der Port zwischen genau diesen beiden Adressen weiter.
   Der Gastgeber unterscheidet die Gäste am Port, wie ENet es im LAN tut. Gast und Gastgeber verschlüsseln ihre Daten untereinander.
4. Fällt nur die TCP-Verbindung aus, läuft die Partie weiter; der Gastgeber meldet sich mit seinem Raumschlüssel zurück und
   behält den Code. Mit demselben Code steigt auch ein Gast wieder ein.

5. **Direkter Weg:** Beide fragen den Adressdienst nach ihrer Adresse von außen und tauschen über den UDP-Port alle ihre Adressen aus
   (von außen, Heimnetz, IPv6). Dann schicken sie sich gegenseitig Proben, dadurch öffnen sich beide Router. Kommt eine Antwort, gehen die
   Spieldaten direkt. Bleibt sie 1,5 Sekunden aus, läuft alles wieder über den Vermittler, und die Suche beginnt neu.

TCP-Nachrichten sind JSON, eine je Zeile, höchstens 4 kB:

| Von | Nachricht |
| --- | --- |
| Gastgeber | `{"v":2,"op":"host","game":KENNUNG,"cert":PEM}`, zum Zurückmelden zusätzlich `code` und `key`; danach `ping` und `close` |
| Gast | `{"v":2,"op":"join","code":CODE,"game":KENNUNG}` |
| Vermittler | `room` (Code, Schlüssel), `guest` (Port, Schlüssel), `gone` (Port frei), `ticket` (Port, Schlüssel, Zertifikat der Partie), `pong` |
| Vermittler | `error` mit `why`: `unknown`, `version`, `away`, `full`, `busy`, `limit`, `protocol` |

UDP-Ausweis: `VTMR`, dann `H` (Gastgeber) oder `G` (Gast), dann ein Zähler (8 Byte), dann ein Prüfwert (die ersten 16 Byte von
HMAC-SHA256 mit dem Schlüssel über alles davor und die Portnummer). Der Zähler muss steigen. Der Vermittler antwortet darauf nicht.

`guest` und `ticket` enthalten zusätzlich `pair` (gemeinsamer Schlüssel der beiden Seiten) und `echo` (Port des Adressdienstes, 0 = keiner).
Nachrichten zwischen den Spielern: `VTMR`, Art (`a` Adressen, `p` Probe, `q` Antwort mit dem Zähler der Probe), Rolle, Zähler (8 Byte), Inhalt,
Prüfwert (16 Byte, mit `pair` über alles davor). Frage an den Adressdienst: siehe `adressdienst.py`.

## Schutz

- Anmeldung nur über TLS ab Version 1.2. Das Spiel prüft das Zertifikat und fällt nie auf eine offene Verbindung zurück.
- Spieldaten sind mit DTLS vom Gastgeber bis zum Gast verschlüsselt. Schlüssel und Zertifikat gelten für eine Partie und liegen nur im
  Arbeitsspeicher des Gastgebers. Der Vermittler kann die Pakete nicht lesen.
- Ohne gültigen Ausweis wird nichts weitergeleitet. Ein mitgelesener Ausweis gilt kein zweites Mal. Auf fremde UDP-Pakete gibt es keine Antwort.
- Grenzen für Räume, Gäste, Verbindungen, Beitritte, falsche Codes und Datenmenge stehen in der Klasse `Limits`.
- Ein Code gilt, solange der Gastgeber da ist, höchstens zwölf Stunden. Ohne Gastgeber verfällt er nach zwei Minuten.
- Spielinhalte werden nicht gespeichert. Das Protokoll nennt nur Anzahlen, nie Codes, Schlüssel oder IP-Adressen.

## Grenzen, vor dem Betrieb beachten

- **Vertrauen in den Betreiber.** Der Vermittler nennt dem Gast das Zertifikat der Partie. Wer den Dienst selbst betreibt und umbaut, könnte
  es austauschen und mitlesen. Sichtbar bleiben ihm immer Codes, IP-Adressen und Datenmenge.
- **Absenderadressen.** Die Grenzen je Anschluss brauchen die echte Adresse. Hinter einem Rootless-Docker-Netz mit dem üblichen
  Portweiterleiter sieht der Dienst alle Spieler unter einer Adresse; dann gelten diese Grenzen für alle gemeinsam.
- **Adressen der Mitspieler.** Für den direkten Weg erfahren Gastgeber und Gast gegenseitig ihre IP-Adressen, auch die im Heimnetz.
- **Nicht jeder Anschluss** lässt einen direkten Weg zu, oft Mobilfunk und Anschlüsse ohne eigene IPv4-Adresse. Dann bleibt es beim Vermittler.
- **Anmeldung und Weiterleitung nur über IPv4.**

## Prüfen

`python3 tests/run.py vermittler` prüft den Dienst allein, `python3 tests/run.py krypto` die Verschlüsselung mit Mitschnitt und falschen Zertifikaten, `python3 tests/run.py internet` ganze Partien über einen
lokalen Vermittler, auch mit Verzögerung, Schwankung und Paketverlust.
