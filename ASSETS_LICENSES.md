# Lizenzen der Inhalte / Asset licenses

**English summary:** The code and all self-made assets of "Vertumnus – Reiche im Wandel" are licensed under the [MIT License](LICENSE).
Third-party assets keep their own licenses: figures and sounds from 0 A.D. are CC BY-SA 3.0, nature models and most music are CC0, fonts are OFL 1.1.
AI-generated assets listed in section 3 are used with permission of the project owner's service plans, but are **not** covered by the MIT License.

Stand: 28.12.2026. Liegt in einem Ordner eine eigene Lizenzdatei, gilt für diesen Ordner die eigene Lizenzdatei.

## 1. MIT: eigener Code und eigene Inhalte

Es gilt die Datei [LICENSE](LICENSE).

| Was | Wo |
| --- | --- |
| Spielcode, Szenen, Werkzeuge, Tests | `scripts/`, `scenes/`, `tools/`, `tests/` |
| Spieldaten und Übersetzungen | `data/`, `locale/` |
| Vermittler für den Mehrspieler, Webseite | `vermittler/`, `webseite/` |
| Shader | `assets/shaders/` |
| Gebäude | `assets/buildings/` |
| Fahrzeuge, Flugzeuge, Geschütze, Drohnen, Tiere, Gerüste | `assets/vehicles/` |
| Schiffe | `assets/ships/`, ohne den Unterordner `kenney/` |
| Boden und Wasser | `assets/terrain/` |
| Bäume, Rohstoffe und Requisiten aus eigenen Skripten | `assets/models/node_*`, `prop_*`, `tree_*` und `assets/models/props/` |
| Selbst gezeichnete und aus eigenen Modellen gerenderte Symbole | Schiffe, Drohnen und 23 Zeichnungen in `assets/oberflaeche/`; die übrigen stehen in Abschnitt 3 |

## 2. Fremde Inhalte: eigene Lizenz bleibt

Diese Inhalte stehen **nicht** unter MIT.

| Was | Wo | Urheber | Lizenz |
| --- | --- | --- | --- |
| Bürger, Fußsoldaten und Berittene samt Texturen, **geändert** | `assets/models/citizen_*`, `soldier_*`, `assets/models/textures/` | © [Wildfire Games](http://www.wildfiregames.com/), aus [0 A.D.](https://github.com/0ad/0ad) | [CC BY-SA 3.0](http://creativecommons.org/licenses/by-sa/3.0/), auch für die geänderten Fassungen |
| Geräusche und Stimmen, unverändert | `assets/sounds_0ad/`, `assets/voices_0ad/` | © [Wildfire Games](http://www.wildfiregames.com/), aus 0 A.D. | [CC BY-SA 3.0](http://creativecommons.org/licenses/by-sa/3.0/) |
| Pflanzen und Steine (Stylized Nature MegaKit) | `assets/nature/` | [Quaternius](https://quaternius.com) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| Zwei Fischerboote (Watercraft Kit), angepasst | `assets/ships/kenney/` | [Kenney](https://kenney.nl/assets/watercraft-kit) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| 36 Musikstücke von opengameart.org | `assets/music/`, ohne `morgen_ueber_dem_tal.mp3` | siehe [Liste der Stücke](assets/music/QUELLEN.md) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| Schriften Gelasio und Cinzel | `assets/fonts/` | © The Gelasio Project Authors, © The Cinzel Project Authors | [SIL Open Font License 1.1](https://openfontlicense.org) |
| Engine | nicht im Quelltext enthalten, nur in fertigen Paketen | [Godot Engine](https://godotengine.org/license) | MIT, dazu Lizenzen der enthaltenen Bibliotheken |

**Änderungen an den Figuren aus 0 A.D.:** Teile verbunden, umgefärbt, Bewegungen als Posen gespeichert, Kleidung, Waffen und Ausrüstung teilweise selbst ergänzt.
Wer diese Figuren weitergibt, muss Wildfire Games nennen, die Änderungen angeben und dieselbe Lizenz verwenden.

## 3. Mit KI erzeugt: Teil des Spiels, nicht unter MIT

Der Projektinhaber hat am 28.12.2026 bestätigt, dass er die Inhalte aus ElevenLabs, Suno, ChatGPT und Meshy verwenden darf.
Sie sind Teil des Spiels, stehen aber nicht unter MIT. Wer sie außerhalb dieses Spiels nutzen will, muss die Bedingungen des jeweiligen Dienstes beachten.

| Was | Wo | Dienst |
| --- | --- | --- |
| Einheitenstimmen | `assets/unit_voices/` | ElevenLabs |
| Waffen-, Drohnen- und Lasergeräusche | `assets/sounds_elevenlabs/` | ElevenLabs |
| Alle übrigen Symbole und Knöpfe | `assets/oberflaeche/` | ElevenLabs |
| Programmsymbol | `assets/ui/icon/` | ElevenLabs |
| Menümusik „Morgen über dem Tal“ | `assets/music/morgen_ueber_dem_tal.mp3` | Suno |
| Startvideos in vier Sprachen | `assets/intro/` | ElevenLabs (Sprecher), Suno (Musik) |
| Hintergrundbilder | `assets/ui/backgrounds/` | ChatGPT (OpenAI) |
| 17 Modelle, vom Spiel nicht mehr benutzt | `assets/meshy/` | Meshy |

## Weitere Angaben

Die Namen aller Musikstücke und Urheber stehen auch in [CREDITS.md](CREDITS.md).
