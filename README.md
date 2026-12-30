# Vertumnus – Reiche im Wandel

3D-Echtzeitstrategie, gebaut mit **Godot 4.3**: Retro-Optik, moderne Bedienung,
15 Epochen, 182 Einheiten, 24 Gebäude, 57 Forschungen und 12 Völker mit eigenen Boni.
Spielbar allein gegen Computergegner, im lokalen Netz oder per Code über das Internet mit bis zu 8 Spielern, auf Deutsch, Englisch, Französisch und Spanisch.

## Starten

### Fertiges Paket

Unter [Releases](https://github.com/Petopp/vertumnus/releases) herunterladen und entpacken. Für Windows und Mac liegt Godot schon bei.

| System | So geht es |
| --- | --- |
| Windows | `Spiel starten (Windows).bat` doppelklicken |
| Mac | `Spiel starten (Mac).command` doppelklicken; beim ersten Mal ggf. Rechtsklick und „Öffnen“ |
| Linux | [Godot 4.3 für Linux](https://godotengine.org/download/archive/4.3-stable/) (Standard, x86_64) nach `godot/linux/` entpacken, dann im Paketordner `./spiel_starten_linux.sh` ausführen |

### Aus dem Quellcode

Voraussetzung ist [Godot **4.3**](https://godotengine.org/download/archive/4.3-stable/) in der Standard-Fassung (nicht .NET). In Godot auf „Importieren“ gehen,
`project.godot` auswählen und **F5** drücken. Oder im Projektordner über die Kommandozeile:

**Windows** (Eingabeaufforderung, Pfad zur heruntergeladenen Datei anpassen)

```bat
"C:\Godot\Godot_v4.3-stable_win64.exe" --path .
```

**Linux**

```bash
chmod +x ~/Godot/Godot_v4.3-stable_linux.x86_64
~/Godot/Godot_v4.3-stable_linux.x86_64 --path .
```

**Mac**

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

Beim ersten Mal muss Godot alle Dateien importieren; das dauert einige Minuten. Startet man über die Kommandozeile, vorher einmal denselben Befehl
mit `--import` am Ende ausführen.

Entwickelt und geprüft wird auf dem Mac. Unter Windows und Linux ist diese Fassung noch nicht ausprobiert.

**Hauptmenü**

- **Schnellspiel:** sofort eine Partie mit den zuletzt benutzten Einstellungen
- **Partie einrichten:** Karte, Epochen, Teams, Computergegner und Regeln
- **Mehrspieler im eigenen Netz:** Spiel erstellen oder beitreten. Port **27100/UDP** frei, gleiche Spielversion
- **Mehrspieler über das Internet:** Der Gastgeber erstellt ein Internetspiel und gibt den Code weiter, die anderen treten mit dem Code
  bei. Am Router ist nichts einzustellen. Nötig ist ein laufender Vermittler; wie man einen eigenen betreibt, steht in
  [vermittler/README.md](vermittler/README.md)
- **Spiel laden:** gespeicherte Partie fortsetzen

## Steuerung

| Eingabe | Funktion |
| --- | --- |
| Linksklick / Ziehen | Auswählen / Rahmenauswahl (Umschalt: hinzufügen) |
| Doppelklick | alle gleichen Einheiten im Bild |
| Rechtsklick | Bewegen, Sammeln, Bauen oder Angreifen, je nach Ziel |
| Umschalt + Rechtsklick | Wegpunkte aneinanderreihen |
| F oder A + Rechtsklick | Angriffsbewegung |
| Rechtsklick auf die Übersichtskarte | Auswahl dorthin schicken |
| G / X / P | Position halten / Stopp / Patrouille |
| K | Karte selbstständig erkunden |
| U | ausgewählte Einheiten aufrüsten |
| B | Baumenü (Bürger ausgewählt) |
| R (Umschalt + R) | Gebäude vor dem Bauen drehen (andersherum) |
| H | Haupthaus |
| Punkt oder Komma | nächster freier Bürger |
| N | nächster Fund des Geologen, auf dem noch nichts gebaut ist |
| L | freie Flugzeuge auswählen und starten |
| F2 oder Strg + A | ganze Armee |
| Leertaste | zur Auswahl springen |
| Rücktaste | zum letzten Angriff auf eigene Leute springen |
| Strg + 1…9 / 1…9 | Gruppe belegen / abrufen (Belegen auch mit Alt oder Cmd) |
| 0 / Strg + 0 | alle Militäreinheiten ohne Gruppe auswählen / Auswahl aus ihrer Gruppe nehmen |
| Entf | Ausgewähltes zerstören (Mac: fn + Rücktaste) |
| Entf bei angeklicktem Vorkommen | Rohstoff oder Baum entfernen (Umschalt: gleiche Art im Umkreis) |
| WASD, Pfeiltasten, Bildrand, mittlere Maustaste | Karte verschieben |
| Q / E, Mausrad | drehen, zoomen |
| F5 | Spiel speichern (Einzelspiel oder Gastgeber) |
| F9 | Diagnoseanzeige |
| Esc, F10 oder Pause | Pausenmenü (Esc hebt zuerst Auswahl oder Baumodus auf) |

**Flugzeuge:** Rechtsklick auf den eigenen Flughafen oder einen passenden Träger landet sie. Jäger begleiten einen eigenen Bomber oder Transporthubschrauber, wenn man ihn mit Rechtsklick anklickt.

## Mehr

- [Änderungsprotokoll](docs/CHANGELOG.md)
- [Quellen und Lizenzen](CREDITS.md)
- [Lizenzen der Inhalte](ASSETS_LICENSES.md), Code: [MIT](LICENSE)
