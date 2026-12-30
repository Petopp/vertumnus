#!/usr/bin/env python3
"""Testlaeufe fuer das Projekt, auf Windows, macOS und Linux.

    python3 tests/run.py alles            alle Pruefungen ohne Fenster (etwa 45 Minuten)
    python3 tests/run.py neu todo dock    einzelne Pruefungen
    python3 tests/run.py drohnen          Drohnen: Station, Akku, Laden, Kamikaze, Abfangen, Stoersender (gut 2 Minuten)
    python3 tests/run.py treibstoff       Waffen, Ziegel, Oel, Raffinerie, Bohrinsel, Tanker; EE_TEIL=land, meer oder computer
    python3 tests/run.py bergbau          Bodenschaetze, Geologe, Grube, Bergwerk, Koehlerei, Schmelze, Computergegner
    python3 tests/run.py arbeiter         Arbeitsplaetze, Bevoelkerung, Lagergrenze, Schilder, Titelleiste (rund eine halbe Minute)
    python3 tests/run.py sammelpunkt      Sammelpunkte stehen dort, wohin geklickt wurde (rund eine halbe Minute)
    python3 tests/run.py spaet            Brot, Strom, Beton, Elektronik, Transportdrohnen; EE_TEIL=ketten, drohnen, computer oder insel
    python3 tests/run.py waren            Warenkette Holz: Huette, Saegewerk, Traeger, Computergegner (gut 3 Minuten)
    python3 tests/run.py berge_form berge Berge: Form auf 60 Karten; im Spiel Paesse, Vorkommen, Flug, Kamera, Computergegner
    python3 tests/run.py matrix           Gefechte aller Einheiten ueber die Epochen hinweg, mehrere Prozesse
    python3 tests/run.py soldaten         neue Fusssoldaten im Spiel: Modelle, Groesse, Soldatinnen, Gefecht (gut 2 Minuten)
    python3 tests/run.py lan              Netzwerkspiel: zwei Prozesse auf diesem Rechner
    python3 tests/run.py flug             Flugbewegungen, Luftkaempfe, Bomben im Fenster mit Bewegungsauswertung
    python3 tests/run.py mp_sync [N1 N3 N9 ...]   Gefecht Gastgeber/Gast unter Netzprofilen, Zustandsvergleich
    python3 tests/run.py vermittler       Vermittler fuer Internetpartien ohne Spiel pruefen (wenige Sekunden)
    python3 tests/run.py krypto           Verschluesselung der Internetpartien ohne Spiel pruefen (rund eine halbe Minute)
    python3 tests/run.py internet [menue I0 I1 ...]   Internetpartie per Code ueber einen lokalen Vermittler, auch mit Stoerungen
        (EE_GAESTE=3: mehr Gaeste; EE_SYNC_SEKUNDEN und EE_SYNC_EXTRA wie bei mp_sync)
    python3 tests/run.py lan-host [standard laden ...]        echtes LAN: dieser Rechner ist Gastgeber
    python3 tests/run.py lan-gast 192.168.0.197 [standard ...] echtes LAN: Gast, tritt der IP-Adresse bei
        (beide Seiten mit denselben Arten in derselben Reihenfolge starten; EE_FENSTER=1 zeigt das Spielfenster)
    python3 tests/run.py bilder           Tore und Sammelpunkt als Bilder (mit Fenster)
    python3 tests/run.py lobby            Lobby mit Gastgeber und Mitspieler in zwei Fenstern, mit Bildern
    python3 tests/run.py menue [erst groessen lan]   Hauptmenue mit Maus- und Tastenereignissen im Fenster
    python3 tests/run.py mp [zwei 2v2 ...]   Mehrspieler-Faelle mit mehreren Fenstern (t_mp.gd)
    python3 tests/run.py leistung 1.0:continental   Bildrate mit grosser Flotte (mit Fenster)
    python3 tests/run.py ladefaeden       Alle Modelle im Hintergrund laden, fuenfmal: stuerzt Godot dabei ab?
    python3 tests/run.py aufstieg         Epochenaufstieg ueber einer grossen Stadt: wie stark bremst er? Vollbild, rund 4 Minuten
    python3 tests/run.py bremse           Lange Partie mit einem Spiel im Vollbild: was bremst? Rund 10 Minuten; BREMSE_MARKEN=1,10,20,30
    python3 tests/run.py bildrate         Bildrate im Vollbild, Teile einzeln abgeschaltet; BILD_ZOOM=1: alle Zoomstufen mit Heer
    python3 tests/run.py langlauf         sechs Computer, 30 Spielminuten, Messwerte bei 0/5/10/20/30 min
    python3 tests/run.py phase15          Regressionstests Mehrspieler-Phase 1.5 (Teams, Schaden, Sieg, Spielstaende, Stabilitaet)
    python3 tests/run.py skripte rpc      alle Skripte laden / Netzwerkaufrufe gegen ihre Parameter pruefen
    python3 tests/run.py beenden          Programmende mit laufender Musik (mit Fenster) auf Freigabewarnungen pruefen
    python3 tests/run.py stimmen         Einheitensprache, Varianten und Sprachregler im Fenster pruefen
    python3 tests/run.py schiffe         Wasserlage, U-Boote und Traegerflug im Fenster pruefen
    python3 tests/run.py hinweise        Hinweistexte pruefen und mit echtem Mauszeiger fotografieren (Fenster)
    python3 tests/run.py start           Ruckeln messen: Programmstart, Intro, Menue, erste Spielminute (Fenster)
    python3 tests/run.py intro           Startintro, Ueberspringen und Hauptmenue im Fenster pruefen

Godot 4.3 wird ueber die Umgebungsvariable GODOT, den Suchpfad, /Applications/Godot.app
oder werkzeug/godot-win64/ gefunden. Gearbeitet wird in Kopien unter tests/_work/.
Achtung: Die Kopien teilen sich den Spielstandordner (user://) mit dem echten Spiel.
"""
import hashlib
import os
import re
import shutil
import subprocess
import time
from concurrent.futures import ThreadPoolExecutor
import sys

# Tests schreiben die gemerkten Lobby-Einstellungen des Spielers nicht um (network_manager.gd)
os.environ["EE_TEST"] = "1"
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
WORK = HERE / "_work"
OUT = WORK / "ergebnisse"

# Name -> Zeitgrenze in Sekunden
SINGLE = {"sammelpunkt": 120, "arbeiter": 200, "spaet": 900, "treibstoff": 700, "bergbau": 700, "waren": 500, "berge": 700, "werte": 60, "kampf": 400, "neu": 900, "soldaten": 300, "drohnen": 400, "todo": 1800, "dock": 1200, "play": 700, "save": 700, "crowd": 700,
          "react": 700, "gruppen": 300, "teams": 400, "phase15": 900, "phase2": 300, "speicher": 900, "zyklen": 1200, "langlauf": 2700, "heli": 700, "island": 900, "game": 1500, "stress": 2400, "pace": 2400}
ALL = ["skripte", "sammelpunkt", "modelle", "rpc", "vermittler", "krypto", "air", "phase15", "phase2", "werte", "waren", "arbeiter", "bergbau", "treibstoff", "spaet", "berge_form", "berge", "kampf", "neu", "soldaten", "drohnen", "todo", "dock", "play", "save", "crowd", "react", "gruppen", "teams", "heli", "island", "game", "stress", "speicher"]
# Name -> (Testdatei, Ersetzungen in network_manager.gd)
LAN = {
    "standard": ("t_lan2", []),
    "inseln": ("t_lan2", [(r'^var map_type := "continental"', 'var map_type := "small_islands"')]),
    "laden": ("t_lanload", []),
    "epochen": ("t_lanepoch", [(r"^var start_epoch := 1", "var start_epoch := 4"), (r"^var end_epoch := 15", "var end_epoch := 5")]),
}


def find_godot() -> str:
    found = os.environ.get("GODOT") or shutil.which("godot") or shutil.which("godot4")
    if found:
        return found
    for path in [Path("/Applications/Godot.app/Contents/MacOS/Godot"),
                 Path.home() / "Applications/Godot.app/Contents/MacOS/Godot",
                 ROOT / "werkzeug" / "godot-win64" / "Godot_v4.3-stable_win64.exe"]:
        if path.exists() and (os.name == "nt" or path.suffix != ".exe"):
            return str(path)
    sys.exit("Godot 4.3 nicht gefunden. Pfad in der Umgebungsvariable GODOT angeben.")


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8").replace("\r\n", "\n")


def _sync_assets(copy: Path) -> None:
    """Gleicht assets/ der Arbeitskopie mit dem Projekt ab (nur geaenderte Dateien, mit Loeschen)."""
    if shutil.which("rsync"):
        # .import-Dateien nur bei anderem Inhalt anfassen: Godot aendert beim Import ihre Zeitstempel. Wuerden sie
        # zurueckgesetzt, bereitet Godot vor jedem Test alle Dateien neu auf (rund sieben Minuten).
        pair = [str(ROOT / "assets") + "/", str(copy / "assets") + "/"]
        subprocess.run(["rsync", "-a", "--delete", "--exclude=*.import"] + pair, check=False)
        subprocess.run(["rsync", "-rc", "--delete", "--include=*/", "--include=*.import", "--exclude=*"] + pair, check=False)
    else:
        # Ohne rsync (Windows): .import-Dateien ebenfalls nur bei anderem Inhalt, geloeschte Dateien auch dort entfernen
        def carry(source: str, target: str) -> str:
            if source.endswith(".import") and os.path.exists(target) and Path(source).read_bytes() == Path(target).read_bytes():
                return target
            return shutil.copy2(source, target)

        shutil.copytree(ROOT / "assets", copy / "assets", dirs_exist_ok=True, copy_function=carry)
        for old in sorted((copy / "assets").rglob("*"), reverse=True):
            if old.is_file() and not (ROOT / old.relative_to(copy)).exists():
                old.unlink()


def _import_mark(copy: Path) -> str:
    """Fingerabdruck von allem, was Godot einliest: Bilder, Modelle, Toene, Projektdatei und die Klassennamen der Skripte."""
    total = hashlib.sha256()
    for folder, folders, names in os.walk(copy / "assets"):
        folders.sort()
        for name in sorted(names):
            info = os.stat(os.path.join(folder, name))
            total.update(("%s/%s %d %d\n" % (folder, name, info.st_size, info.st_mtime_ns)).encode())
    total.update((copy / "project.godot").read_bytes())
    for script in sorted((copy / "scripts").rglob("*.gd")):
        text = read(script)
        # Nur Klassen mit Namen kennt Godot vorab; die eingehaengte Testdatei hat keinen
        if not re.search(r"^class_name ", text, flags=re.M):
            continue
        for line in re.findall(r"^(?:class_name|extends|@tool|@icon).*$", text, flags=re.M):
            total.update(("%s %s\n" % (script.relative_to(copy), line)).encode())
    return total.hexdigest()


def read_in(godot: str, copy: Path) -> None:
    """Testkopie von Godot einlesen lassen; entfaellt, wenn sich seit dem letzten Mal nichts daran geaendert hat."""
    note = copy / ".godot" / "ee_eingelesen.txt"
    if note.exists() and (copy / ".godot" / "imported").exists() and note.read_text(encoding="utf-8") == _import_mark(copy):
        return
    note.unlink(missing_ok=True)
    done = subprocess.run([godot, "--headless", "--path", str(copy), "--import"], capture_output=True, timeout=1800)
    if done.returncode == 0:
        # Erst danach merken: Das Einlesen legt selbst .import-Dateien an
        note.write_text(_import_mark(copy), encoding="utf-8")


def prepare(slot: str, test: str, godot: str, hook: str, network=()) -> Path:
    """Projektkopie auffrischen und den Test in die Welt einhaengen."""
    copy = WORK / slot
    copy.mkdir(parents=True, exist_ok=True)
    for name in ("assets", ".godot"):
        if not (copy / name).exists() and (ROOT / name).exists():
            print("kopiere", name, "(einmalig) ...", flush=True)
            shutil.copytree(ROOT / name, copy / name)
    # Neue oder geaenderte Bilder/Modelle (z. B. Hintergruende) auch in bestehende Kopien uebernehmen
    _sync_assets(copy)
    for name in ("scripts", "scenes", "data", "locale"):
        shutil.rmtree(copy / name, ignore_errors=True)
        shutil.copytree(ROOT / name, copy / name)
    shutil.copy(ROOT / "project.godot", copy / "project.godot")
    shutil.copy(HERE / (test + ".gd"), copy / "scripts" / (test + ".gd"))
    world = copy / "scripts" / "game" / "world.gd"
    pattern = r"^(\t\t(?:build_sys\.)?_build_forests\(\))$" if hook == "world" else r"^(\t(?:build_sys\.)?_build_scenery\(\))$"
    indent = "\\t\\t" if hook == "world" else "\\t"
    text, count = re.subn(pattern, r"\1\n" + indent + 'add_child(load("res://scripts/%s.gd").new())' % test, read(world), flags=re.M)
    assert count == 1, "Einhaengestelle in world.gd nicht gefunden"
    world.write_text(text, encoding="utf-8")
    net = copy / "scripts" / "net" / "network_manager.gd"
    text = read(net)
    for old, new in network:
        text, count = re.subn(old, new, text, flags=re.M)
        assert count == 1, old
    net.write_text(text, encoding="utf-8")
    read_in(godot, copy)
    return copy


def report(name: str, text: str) -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / (name + ".log")).write_text(text, encoding="utf-8")
    lines = text.splitlines()
    shown = [line for line in lines if line.startswith("T ")]
    broken = [line for line in lines if "SCRIPT ERROR" in line or "Parse Error" in line]
    for line in shown[-60:]:
        print(line[:400])
    failed = sum(1 for line in shown if line.startswith("T FEHLER"))
    # Freigabewarnungen beim Programmende werden gemeldet (nicht als Fehlschlag gezaehlt)
    leaks = [line for line in lines if "leaked at exit" in line or "still in use at exit" in line]
    if leaks:
        print("    Hinweis: %d Freigabewarnung(en) beim Beenden" % len(leaks))
    print("=== %s: %d Fehlschlaege, %d Skriptfehler (Protokoll: %s)" % (name, failed, len(broken), OUT / (name + ".log")), flush=True)
    return failed + len(broken)


def run(command, limit: int, env=None, endless: bool = False) -> str:
    """endless: Der Prozess beendet sich nicht selbst, die Zeitgrenze ist sein normales Ende."""
    try:
        done = subprocess.run(command, capture_output=True, timeout=limit, env=env)
        text = (done.stdout + done.stderr).decode("utf-8", "replace")
        # Ein Absturz mitten im Test faellt sonst nicht auf: es fehlen nur die restlichen Zeilen
        return text if done.returncode == 0 else text + "\nT FEHLER Programm endete mit Rueckgabewert %d (Absturz?)\n" % done.returncode
    except subprocess.TimeoutExpired as late:
        text = ((late.stdout or b"") + (late.stderr or b"")).decode("utf-8", "replace")
        return text if endless else text + "\nT FEHLER Zeitgrenze erreicht\n"


def single(name: str, godot: str) -> int:
    if name == "skripte":
        command = [godot, "--headless", "--path", str(ROOT), "res://tests/skripte_pruefen.tscn"]
        return report(name, run(command, 300))
    if name == "modelle":
        command = [godot, "--headless", "--path", str(ROOT), "res://tests/t_modelle.tscn"]
        return report(name, run(command, 300))
    if name == "krypto":
        done = subprocess.run([sys.executable, str(HERE / "krypto_pruefen.py"), godot, str(WORK / "krypto")], capture_output=True, text=True)
        return report("krypto", done.stdout + done.stderr)
    if name == "vermittler":
        done = subprocess.run([sys.executable, str(HERE / "vermittler_pruefen.py")], capture_output=True, text=True)
        return report(name, done.stdout + done.stderr)
    if name == "rpc":
        done = subprocess.run([sys.executable, str(HERE / "rpc_pruefen.py")], capture_output=True, text=True)
        return report(name, done.stdout + done.stderr) + done.returncode
    if name == "beenden":
        out = run([godot, "--path", str(ROOT), "--verbose", "res://tests/t_beenden.tscn"], 120)
        out += run([godot, "--headless", "--path", str(ROOT), "--verbose", "res://tests/t_beenden.tscn"], 120)
        leaks = out.count("leaked at exit") + out.count("still in use at exit")
        return report(name, out + "\nT %s Freigabewarnungen beim normalen Beenden: %d\n" % ("ok    " if leaks == 0 else "FEHLER", leaks))
    if name == "berge_form":
        return report(name, run([godot, "--headless", "--path", str(ROOT), "--script", "tests/t_berge_form.gd"], 180))
    if name == "air":
        command = [godot, "--headless", "--path", str(ROOT), "--script", "tests/t_air.gd"]
        output = run(command, 90)
        return report(name, output) + int("T ok" not in output)
    test = "t_" + name
    # EE_PLATZ=2: eigene Arbeitskopie und eigener Speicherordner, damit mehrere Einzeltests gleichzeitig laufen koennen
    place = os.environ.get("EE_PLATZ", "")
    slot = "einzel" + place
    if place and not (WORK / slot).exists() and (WORK / "einzel").exists():
        if os.name == "nt":
            shutil.copytree(WORK / "einzel", WORK / slot)
        else:
            clone = ["cp", "-cR"] if sys.platform == "darwin" else ["cp", "-R", "--reflink=auto"]
            subprocess.run(clone + [str(WORK / "einzel"), str(WORK / slot)], check=True)
    copy = prepare(slot, test, godot, "world")
    if place:
        project = copy / "project.godot"
        text = re.sub(r"^config/(use_custom_user_dir|custom_user_dir_name)=.*\n", "", read(project), flags=re.M)
        text = text.replace("[application]\n", '[application]\n\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="VertumnusTest%s"\n' % place, 1)
        project.write_text(text, encoding="utf-8")
    env = dict(os.environ)
    if name == "pace":
        env.setdefault("PACE_LEVEL", "normal")
    return report(name + env.get("EE_TEIL", ""), run([godot, "--headless", "--path", str(copy), "--", "--skirmish-test"], SINGLE[name], env))


def lan(godot: str, kinds) -> int:
    bad = 0
    for kind in kinds:
        test, network = LAN[kind]
        copy = prepare("lan", test, godot, "scenery", network)
        base = [godot, "--headless", "--path", str(copy), "--"]
        # Ausgabe des Gastgebers in eine Datei, damit er nicht an einer vollen Leitung haengt
        OUT.mkdir(parents=True, exist_ok=True)
        raw = OUT / "gastgeber.tmp"
        with raw.open("wb") as sink:
            host = subprocess.Popen(base + ["--host-test"], stdout=sink, stderr=subprocess.STDOUT)
            join = run(base + ["--join-test"], 170, endless=True)
            try:
                host.wait(timeout=40)
            except subprocess.TimeoutExpired:
                host.kill()
                host.wait()
        if "T GAST" not in join:
            join += "\nT FEHLER Gast hat nichts gemeldet\n"
        bad += report("lan_%s_host" % kind, raw.read_bytes().decode("utf-8", "replace"))
        raw.unlink()
        bad += report("lan_%s_gast" % kind, join)
    return bad


def matrix(godot: str) -> int:
    """Gefechte aller Einheiten ueber die Epochen hinweg: mehrere Prozesse aus derselben Arbeitskopie, dann Auswertung."""
    copy = prepare("einzel", "t_matrix", godot, "world",
                   [(r'^var map_type := "continental"', 'var map_type := OS.get_environment("MATRIX_KARTE")')])
    command = [godot, "--headless", "--path", str(copy), "--", "--skirmish-test"]
    # Vier Prozesse fuer Land und Luft, zwei auf der Inselkarte fuer Schiffe
    jobs = [("continental", "%d/4" % i) for i in range(4)] + [("small_islands", "%d/2" % i) for i in range(2)]
    if os.environ.get("MATRIX_PAARE"):
        jobs = [("continental", "0/1"), ("small_islands", "0/1")]
    with ThreadPoolExecutor(len(jobs)) as pool:
        logs = list(pool.map(lambda job: run(command, 1500, dict(os.environ, MATRIX_KARTE=job[0], MATRIX_TEIL=job[1])), jobs))
    sys.path.insert(0, str(HERE))
    import matrix_auswerten
    return report("matrix", "\n".join(logs) + "\n" + matrix_auswerten.text("\n".join(logs)))


# Echtes LAN mit zwei Rechnern: so lange wartet jede Seite pro Fall auf die andere
REMOTE_WAIT = 600


def _remote_kinds(names) -> list:
    kinds = list(names) or list(LAN)
    for kind in kinds:
        if kind not in LAN:
            sys.exit("Unbekannte LAN-Art: %s (moeglich: %s)" % (kind, ", ".join(LAN)))
    return kinds


def _remote_base(godot: str, kind: str, role: str) -> list:
    test, network = LAN[kind]
    # eigene Arbeitskopie je Rolle: so laufen beide Seiten zur Probe auch auf einem Rechner
    copy = prepare("lan_" + role, test, godot, "scenery", network)
    window = [] if os.environ.get("EE_FENSTER") == "1" else ["--headless"]
    return [godot] + window + ["--path", str(copy), "--"]


def lan_host(godot: str, names) -> int:
    """Echtes LAN: dieser Rechner eroeffnet je Fall ein Spiel und wartet auf den Gast."""
    bad = 0
    for kind in _remote_kinds(names):
        base = _remote_base(godot, kind, "host")
        print("--- LAN-Fall '%s': Gastgeber bereit, warte bis zu %d s auf den Gast (Port 27100) ..." % (kind, REMOTE_WAIT), flush=True)
        out = run(base + ["--host-test", "--host-wait=%d" % REMOTE_WAIT], REMOTE_WAIT + 240)
        joined = "T HOST Ende" in out if kind == "laden" else "Gegenstellen=1" in out
        if not joined:
            out += "\nT FEHLER Kein Gast verbunden\n"
        bad += report("lan_%s_host_fern" % kind, out)
    return bad


def lan_guest(godot: str, args) -> int:
    """Echtes LAN: tritt je Fall dem Gastgeber unter der angegebenen IP-Adresse bei."""
    if not args or not re.match(r"^[0-9A-Za-z.:-]+$", args[0]) or args[0] in LAN:
        sys.exit("IP-Adresse des Gastgebers fehlt, z. B.: python3 tests/run.py lan-gast 192.168.0.197")
    address = args[0]
    bad = 0
    for number, kind in enumerate(_remote_kinds(args[1:])):
        if number:
            # Der Gastgeber des vorigen Falls laeuft 15 s laenger als der Gast: nicht ihm erneut beitreten
            time.sleep(30)
        base = _remote_base(godot, kind, "gast")
        print("--- LAN-Fall '%s': trete %s bei (Versuche bis zu %d s) ..." % (kind, address, REMOTE_WAIT), flush=True)
        out = run(base + ["--join-test", "--join-ip=" + address, "--join-wait=%d" % REMOTE_WAIT], REMOTE_WAIT + 240)
        if "T GAST" not in out:
            out += "\nT FEHLER Gast hat nichts gemeldet\n"
        elif kind != "laden" and "Gegenstellen=1" not in out:
            out += "\nT FEHLER Gast war nie mit dem Gastgeber verbunden\n"
        bad += report("lan_%s_gast_fern" % kind, out)
    return bad


# Netzprofile fuer den Zustandsvergleich: Werte als zusaetzliche Hin- und Rueckzeit (RTT), der Vermittler
# verzoegert jede Richtung um die Haelfte. Verlust je Richtung. Unterbrechung START:DAUER in Sekunden.
NET_PROFILES = {
    "N1": [],
    "N2": ["--delay", "15"],
    "N3": ["--delay", "40"],
    "N4": ["--delay", "75"],
    "N5": ["--delay", "125"],
    "N6": ["--delay", "20", "--jitter", "80"],
    "N7": ["--loss", "1"],
    "N8": ["--loss", "3"],
    "N9": ["--loss", "5"],
    "N10": ["--cut", "30:3"],
}


# Internetpartien: Stoerungen je Richtung zwischen Vermittler und beiden Seiten (tests/vermittler_gestoert.py)
RELAY_PROFILES = {
    "I0": [],
    "I1": ["--delay", "40", "--jitter", "40", "--loss", "2"],
    "I2": ["--delay", "75", "--jitter", "30", "--loss", "5"],
    "I3": ["--cut", "40:3"],
    # Ueber einen echten Vermittler im Internet (EE_VERMITTLER, sonst der voreingestellte), mit oeffentlichem Zertifikat
    "VPS": None,
    "VPSR": None,
    # Direkte Verbindung der beiden Seiten; D1 stoert sie mitten in der Partie (Rueckfall auf den Vermittler und zurueck).
    # Der Vermittler ist dabei absichtlich langsam, damit der Unterschied messbar ist.
    "D0": ["--delay", "150"],
    "D1": ["--delay", "150"],
}
# Alle anderen Profile pruefen den Weg ueber den Vermittler
DIRECT = {"VPS": [], "D0": [], "D1": ["--direct-cut=45:15"]}


def _relay_certificate(godot: str) -> Path:
    """Testzertifikat fuer localhost: Internetpartien laufen im Test wie im Betrieb ueber TLS."""
    sys.path.insert(0, str(HERE))
    import krypto_pruefen
    return krypto_pruefen.certificates(godot, WORK / "krypto") / "gut.crt"


def _start_relay(options, cert):
    options = options + ["--zertifikat", str(cert), "--schluessel", str(cert.with_suffix(".key"))]
    log = OUT / "vermittler.log"
    with log.open("wb") as sink:
        relay = subprocess.Popen([sys.executable, str(HERE / "vermittler_gestoert.py")] + options, stdout=sink, stderr=subprocess.STDOUT)
    _wait_text(log, "VERMITTLER bereit", 10)
    return relay, log


def _wait_text(path: Path, pattern: str, limit: float) -> str:
    end = time.time() + limit
    while time.time() < end:
        found = re.search(pattern, path.read_text(encoding="utf-8", errors="replace")) if path.exists() else None
        if found:
            return found.group(found.lastindex or 0)
        time.sleep(0.1)
    return ""


def internet(godot: str, names) -> int:
    """Internetpartien per Code ueber den Vermittler auf diesem Rechner: Bedienung ueber das Menue und Gefechte."""
    OUT.mkdir(parents=True, exist_ok=True)
    names = list(names) or ["menue"] + [name for name in RELAY_PROFILES if RELAY_PROFILES[name] is not None]
    bad = 0
    if "menue" in names:
        bad += _internet_menu(godot)
    profiles = [name for name in names if name != "menue"]
    return bad + (mp_sync(godot, profiles, RELAY_PROFILES) if profiles else 0)


def _internet_menu(godot: str) -> int:
    copies = []
    for slot in ("sync_host", "sync_gast"):
        copy = prepare(slot, "t_internet", godot, "scenery")
        # Der Test laeuft als Autoload neben dem Menue, nicht in der Welt
        shutil.copy(ROOT / "scripts" / "game" / "world.gd", copy / "scripts" / "game" / "world.gd")
        settings = copy / "project.godot"
        text = read(settings).replace('QuitGuard="', 'InternetTest="*res://scripts/t_internet.gd"\nQuitGuard="')
        assert "InternetTest" in text, "Einhaengestelle in project.godot nicht gefunden"
        settings.write_text(text, encoding="utf-8")
        copies.append(copy)
    flags = WORK / "internet_signale"
    shutil.rmtree(flags, ignore_errors=True)
    flags.mkdir(parents=True)
    cert = _relay_certificate(godot)
    relay, relay_log = _start_relay(["--trennen", "45", "--dauer", "500"], cert)
    procs = []
    for role, copy in zip(("host", "gast"), copies):
        env = dict(os.environ, EE_ROLLE=role, EE_SIGNALE=str(flags), EE_VERMITTLER="localhost:28110", EE_ZERTIFIKAT=str(cert))
        window = [] if os.environ.get("EE_FENSTER") == "1" else ["--headless"]
        procs.append(subprocess.Popen([godot] + window + ["--path", str(copy), "--", "--skip-intro"], env=env,
                                      stdout=subprocess.PIPE, stderr=subprocess.STDOUT))
    with ThreadPoolExecutor(max_workers=3) as pool:
        pool.submit(lambda: (flags / "getrennt").write_text("da") if _wait_text(relay_log, "GETRENNT", 300) else None)
        # Bekanntes Rauschen des Zeichners ohne Fenster (docs/TESTSTRATEGIE.md) nicht als Fehler zaehlen
        outputs = list(pool.map(lambda proc: _window_output(proc, 420, 'ERROR: Parameter "m" is null.'), procs))
    relay.terminate()
    relay.wait()
    return sum(report("internet_menue_" + role, text) for role, text in zip(("host", "gast"), outputs))


def mp_sync(godot: str, names, table=NET_PROFILES) -> int:
    """Gefecht Gastgeber gegen Gast (t_sync.gd) unter Netzprofilen, danach Zustandsvergleich (sync_vergleich.py)."""
    sys.path.insert(0, str(HERE))
    import sync_vergleich
    profiles = list(names) or list(table)
    # Internetpartie: beide Seiten sprechen nur mit dem Vermittler, der Gast kennt nur den Code
    by_relay = table is RELAY_PROFILES
    guests = int(os.environ.get("EE_GAESTE", "1")) if by_relay else 1
    cert = _relay_certificate(godot) if by_relay else None
    window = [] if os.environ.get("EE_FENSTER") == "1" else ["--headless"]
    seconds = int(os.environ.get("EE_SYNC_SEKUNDEN", "70"))
    bad = 0
    for profile in profiles:
        if profile not in table:
            sys.exit("Unbekanntes Netzprofil: %s (moeglich: %s)" % (profile, ", ".join(table)))
    # Einmal vorbereiten: alle Profile laufen mit demselben Stand des Spiels
    host_copy = prepare("sync_host", "t_sync", godot, "scenery")
    guest_copy = prepare("sync_gast", "t_sync", godot, "scenery")
    for profile in profiles:
        env = dict(os.environ, EE_SYNC="1")
        OUT.mkdir(parents=True, exist_ok=True)
        host_log = OUT / ("sync_%s_host.log" % profile)
        guest_log = OUT / ("sync_%s_gast.log" % profile)
        proxy = None
        port = "27100"
        remote = by_relay and table[profile] is None
        target = ["--relay=" + os.environ.get("EE_VERMITTLER", "vertumnus.petop.eu")] if remote else ["--relay=localhost:28110", "--relay-cert=%s" % cert]
        target += DIRECT.get(profile, ["--relay-only"])
        if remote:
            relay_log = None
        elif by_relay:
            proxy, relay_log = _start_relay(table[profile] + ["--dauer", str(seconds + 120)], cert)
        elif table[profile]:
            port = "27101"
            proxy = subprocess.Popen([sys.executable, str(HERE / "netz_proxy.py"), "--dauer", str(seconds + 120)] + table[profile],
                                     stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        start = time.time()
        with host_log.open("wb") as hsink, guest_log.open("wb") as gsink:
            host = subprocess.Popen([godot] + window + ["--path", str(host_copy), "--", "--host-test", "--host-wait=60",
                                     "--sync-seconds=%d" % seconds, "--sync-extra=" + os.environ.get("EE_SYNC_EXTRA", "0")]
                                    + (target + ["--host-guests=%d" % guests] if by_relay else []),
                                    stdout=hsink, stderr=subprocess.STDOUT, env=env)
            code = _wait_text(host_log, r"TESTCODE (\w+)", 40) if by_relay else ""
            way = target + ["--join-code=" + code] if by_relay else []
            # Weitere Gaeste nur fuer die Last; verglichen wird der erste
            others = [subprocess.Popen([godot] + window + ["--path", str(guest_copy), "--", "--join-test", "--join-wait=60",
                                        "--sync-seconds=%d" % (seconds - 5)] + way, stdout=subprocess.DEVNULL, stderr=subprocess.STDOUT)
                      for _ in range(guests - 1)]
            guest = subprocess.Popen([godot] + window + ["--path", str(guest_copy), "--", "--join-test", "--join-ip=127.0.0.1",
                                      "--join-port=" + port, "--join-wait=60", "--sync-seconds=%d" % (seconds - 5),
                                      "--sync-extra=" + os.environ.get("EE_SYNC_EXTRA", "0")] + way,
                                     stdout=gsink, stderr=subprocess.STDOUT, env=env)
            codes = []
            for proc in (host, guest):
                try:
                    codes.append(proc.wait(timeout=seconds + 150))
                except subprocess.TimeoutExpired:
                    proc.kill()
                    codes.append("Zeitgrenze")
            for proc in others:
                try:
                    proc.wait(timeout=30)
                except subprocess.TimeoutExpired:
                    proc.kill()
        proxy_text = ""
        if by_relay and not remote:
            proxy.terminate()
            proxy.wait()
            text = relay_log.read_text(encoding="utf-8")
            (OUT / ("internet_%s_vermittler.log" % profile)).write_text(text, encoding="utf-8")
            rates = [(int(a), int(b)) for a, b in re.findall(r"ab=(\d+) auf=(\d+)", text)]
            plain = re.findall(r"klartext=(\d+)", text)
            if not plain or plain[-1] != "0":
                bad += 1
                print("T FEHLER unverschluesselte Pakete beim Vermittler:", plain[-1:] or "keine Angabe")
            busy = sorted(a for a, _ in rates if a > 5)
            if busy:
                print("    DATEN %d Gaeste, Gastgeber zum Vermittler: Mitte %d kB/s, Spitze %d kB/s; alle Gaeste zurueck: Spitze %d kB/s"
                      % (guests, busy[len(busy) // 2], busy[-1], max(b for _, b in rates)))
        elif proxy is not None:
            proxy.terminate()
            proxy_text = proxy.communicate(timeout=10)[0].decode("utf-8", "replace")
        print("--- Netzprofil %s %s, Dauer %.0f s, Rueckgabewerte Gastgeber/Gast %s" % (profile, table[profile], time.time() - start, codes), flush=True)
        for line in proxy_text.splitlines():
            if line.startswith("PROXY Statistik"):
                print("    " + line)
        bad += report("sync_%s_host" % profile, host_log.read_text(encoding="utf-8", errors="replace") + "\nT %s Rueckgabewert %s\n" % ("ok    " if codes[0] == 0 else "FEHLER", codes[0]))
        bad += report("sync_%s_gast" % profile, guest_log.read_text(encoding="utf-8", errors="replace") + "\nT %s Rueckgabewert %s\n" % ("ok    " if codes[1] == 0 else "FEHLER", codes[1]))
        bad += sync_vergleich.compare(sync_vergleich.read(str(OUT / ("sync_%s_host.log" % profile))),
                                      sync_vergleich.read(str(OUT / ("sync_%s_gast.log" % profile))), " " + profile)
    return bad


PROFILE_CALLS = ["_simulate", "_broadcast_snapshot", "_simulate_ai", "_simulate_player", "_simulate_unit", "_simulate_building",
                 "_resolve_hits", "_separate_units", "_build_seek_grid", "_collect_dead", "_wander_animals", "_animate_visuals",
                 "_update_health_bars", "_update_selection_rings", "_rebuild_commands", "_update_selected_info", "_refresh_hud",
                 "_cull_animations", "_refresh_building_models", "_animate_animals", "_animate_fish", "_animate_flight",
                 "_update_entity_visibility", "_update_affordability", "_update_site_labels", "_update_idle_button",
                 "_check_game_end", "_reveal_props", "_update_camera", "_update_ghost", "_update_queue_row", "_update_gates",
                 "_update_animal_visibility"]


def profile(godot: str) -> int:
    """Zeitmessung der grossen Teilschritte im sichtbaren Fenster (nur in der Testkopie, t_profil.gd)."""
    copy = prepare("profil", "t_profil", godot, "world")
    _instrument(copy)
    out = run([godot, "--path", str(copy), "--resolution", "1600x900", "--position", "40,40", "--", "--skirmish-test"], 600)
    return report("profil", out)


def _instrument(copy: Path) -> None:
    """Zeitmessung um die grossen Teilschritte von world.gd der Testkopie (world.prof)."""
    world = copy / "scripts" / "game" / "world.gd"
    lines = read(world).split("\n")
    out, counter = [], 0
    names = "|".join(PROFILE_CALLS)
    # Seit 0.1.5 stehen viele Aufrufe als <modul>_sys._name(...)
    stmt = re.compile(r"^(\t+)((?:\w+_sys\.)?(?:%s)\(.*\)|fog\.(?:update_visibility|refresh)\(.*\))$" % names)
    for line in lines:
        m = stmt.match(line)
        if m:
            counter += 1
            ind, call = m.group(1), m.group(2)
            key = re.sub(r"^\w+_sys\.", "", re.match(r"[\w.]+", call).group(0))
            out.append("%svar __p%d := Time.get_ticks_usec()" % (ind, counter))
            out.append(ind + call)
            out.append('%sprof["%s"] = int(prof.get("%s", 0)) + Time.get_ticks_usec() - __p%d' % (ind, key, key, counter))
        else:
            out.append(line)
    # Zusaetzlich: Zeit zwischen den obersten Anweisungen von _process (findet Kosten ausserhalb der Messstellen)
    final, inside, src_line = [], False, 0
    for line in out:
        if line.startswith("func _process("):
            inside = True
            final.append(line)
            final.append("\tvar __z0 := Time.get_ticks_usec()")
            continue
        if inside and (line.startswith("func ") or line.startswith("@rpc") or line.startswith("const ") or line.startswith("var ")):
            inside = False
        if inside and re.match(r"^\t[^\t#]", line) and not re.match(r"^\t(elif|else)\b", line):
            src_line += 1
            final.append('\tprof["Z%03d %s"] = int(prof.get("Z%03d %s", 0)) + Time.get_ticks_usec() - __z0' % (src_line, line.strip()[:28].replace('"', "'"), src_line, line.strip()[:28].replace('"', "'")))
            final.append("\t__z0 = Time.get_ticks_usec()")
        final.append(line)
    text = "\n".join(final)
    # Nach extends/class_name einfuegen (class_name muss vor allen Mitgliedern stehen)
    if "\nclass_name GameWorld\n" in text:
        text = text.replace("\nclass_name GameWorld\n", "\nclass_name GameWorld\nvar prof := {}\n", 1)
    else:
        text = text.replace("extends Node3D\n", "extends Node3D\nvar prof := {}\n", 1)
    world.write_text(text, encoding="utf-8")
    print("Zeitmessstellen:", counter)


def frame_rate(godot: str) -> int:
    """Bildrate im Vollbild, Teile einzeln abgeschaltet (t_bildrate.gd); belegt rund eine Minute den Bildschirm."""
    copy = prepare("profil", "t_bildrate", godot, "world")
    if os.environ.get("BILD_PROFIL") == "1":
        _instrument(copy)
    return report("bildrate", run([godot, "--path", str(copy), "--", "--skirmish-test"], 180))


def brake(godot: str) -> int:
    """Lange Partie mit einem Spiel im Vollbild: was bremst? (t_bremse.gd), rund 10 Minuten."""
    copy = prepare("profil", "t_bremse", godot, "world")
    return report("bremse", run([godot, "--path", str(copy), "--", "--skirmish-test"], 2400))


def rise(godot: str) -> int:
    """Wie stark bremst ein Epochenaufstieg ueber einer grossen Stadt? Vollbild, rund 4 Minuten (t_aufstieg.gd)."""
    copy = prepare("profil", "t_aufstieg", godot, "world")
    return report("aufstieg", run([godot, "--path", str(copy), "--", "--skirmish-test"], 1500))


def load_threads(godot: str) -> int:
    """Laden im Hintergrund: alle Modelle fuenfmal in einem frischen Programm (t_ladefaeden.gd), mit Fenster."""
    copy = prepare("profil", "t_ladefaeden", godot, "world")
    return report("ladefaeden", "".join(run([godot, "--path", str(copy), "--resolution", "640x360", "-s", "res://scripts/t_ladefaeden.gd",
                                             # Nach Abstuerzen fragt macOS sonst in einem Fenster, ob es alte Fenster wieder oeffnen soll
                                             "--", "-ApplePersistenceIgnoreState", "YES"], 120) for _ in range(5)))


def flight(godot: str) -> int:
    """Flugbewegungen, Luftkaempfe und Bomben im sichtbaren Fenster (t_flug.gd), Bildfolgen in ergebnisse/flug/."""
    copy = prepare("fenster", "t_flug", godot, "world")
    OUT.mkdir(parents=True, exist_ok=True)
    out = run([godot, "--path", str(copy), "--resolution", "1600x900", "--position", "40,40", "--", "--skirmish-test"], 1200)
    if "T Fehler gesamt" not in out:
        out += "\nT FEHLER Flugtest ohne Abschlussmeldung\n"
    return report("flug", out)


def long_real(godot: str) -> int:
    """Version 0.1.5: Langlauf in Echtzeit (6 Computer, 40 Spielminuten) im sichtbaren Fenster."""
    copy = prepare("fenster", "t_langlauf", godot, "world")
    env = dict(os.environ, LANG_SPEED="1")
    out = run([godot, "--path", str(copy), "--resolution", "1600x900", "--position", "40,40", "--", "--skirmish-test"], 3600, env)
    if "T Fehler gesamt" not in out:
        out += "\nT FEHLER Langlauf ohne Abschlussmeldung\n"
    return report("langlauf_echt", out)


def pictures015(godot: str) -> int:
    """Version 0.1.5: Bildserie im Fenster nach uebergabe/version_0_1_5_bilder/."""
    copy = prepare("fenster", "t_bilder015", godot, "world")
    target = ROOT / "uebergabe" / "version_0_1_5_bilder"
    target.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, SHOTDIR=str(target))
    out = run([godot, "--path", str(copy), "--resolution", "1600x900", "--position", "40,40", "--", "--skirmish-test"], 600, env)
    if "T Fehler gesamt" not in out:
        out += "\nT FEHLER Bildserie ohne Abschlussmeldung\n"
    return report("bilder015", out)


def workshop_pictures(godot: str) -> int:
    """Alle Betriebe bei der Arbeit, zwei Aufnahmen je Betrieb, nach tests/_work/betriebsbild/."""
    copy = prepare("fenster", "t_betriebsbild", godot, "world")
    target = WORK / "betriebsbild"
    target.mkdir(parents=True, exist_ok=True)
    out = run([godot, "--path", str(copy), "--resolution", "1280x720", "--position", "40,40", "--", "--skirmish-test"], 240, dict(os.environ, SHOTDIR=str(target)))
    if "T Fehler gesamt" not in out:
        out += "\nT FEHLER Bilder ohne Abschlussmeldung\n"
    return report("betriebsbild", out)


def poses(godot: str) -> int:
    """Version 0.2: Bildfolgen Posen-Zwischenspeicher alt (EE_POSEN_AB=3) und neu (1) nach uebergabe/version_0_2_bilder/."""
    target = ROOT / "uebergabe" / "version_0_2_bilder"
    target.mkdir(parents=True, exist_ok=True)
    failed = 0
    for mode in ("3", "1"):
        copy = prepare("fenster", "t_posen", godot, "world")
        env = dict(os.environ, SHOTDIR=str(target), EE_POSEN_AB=mode)
        out = run([godot, "--path", str(copy), "--resolution", "1600x900", "--position", "40,40", "--", "--skirmish-test"], 600, env)
        if "T Fehler gesamt" not in out:
            out += "\nT FEHLER Bildfolge ohne Abschlussmeldung\n"
        failed += report("posen_ab_" + mode, out)
    return failed


def surface(godot: str) -> int:
    """Version 0.2: Lobby und Ladebildschirm bei 4:3, 16:9 und 21:9 (Bilder nach uebergabe/version_0_2_bilder/)."""
    target = ROOT / "uebergabe" / "version_0_2_bilder"
    target.mkdir(parents=True, exist_ok=True)
    failed = 0
    copy = prepare("fenster", "t_oberflaeche", godot, "world")
    for res in os.environ.get("EE_AUFLOESUNGEN", "1024x768 1280x720 1600x900 2560x1080").split():
        env = dict(os.environ, SHOTDIR=str(target), EE_AUFLOESUNG=res)
        out = run([godot, "--path", str(copy), "--resolution", res, "--position", "20,20", "--", "--skirmish-test"], 300, env)
        if "T Fehler gesamt" not in out:
            out += "\nT FEHLER Oberflaechentest ohne Abschlussmeldung\n"
        failed += report("oberflaeche_" + res, out)
    return failed


def pictures(godot: str) -> int:
    copy = prepare("fenster", "t_shot", godot, "world")
    OUT.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, SHOTDIR=str(OUT))
    return report("bilder", run([godot, "--path", str(copy), "--resolution", "1600x900", "--", "--skirmish-test"], 600, env))


def performance(godot: str, spec: str) -> int:
    scale, kind = spec.split(":")
    network = [] if float(scale) == 1.0 else [(r"^var map_scale := 1\.0$", "var map_scale := %.1f" % float(scale))]
    copy = prepare("leistung", "t_fleet", godot, "world", network)
    env = dict(os.environ, PERF_MAP=kind)
    res = os.environ.get("PERF_RES", "1600x900")
    return report("leistung_%s_%s" % (scale, kind), run([godot, "--path", str(copy), "--resolution", res, "--", "--skirmish-test"], 900, env))


def visible_copy(godot: str, slot: str, script: str, flag: str) -> Path:
    """Arbeitskopie fuer Tests im sichtbaren Fenster; der Test haengt sich bei Aufruf mit 'flag' in die Lobby."""
    copy = WORK / slot
    copy.mkdir(parents=True, exist_ok=True)
    for name in ("assets", ".godot"):
        if not (copy / name).exists() and (ROOT / name).exists():
            print("kopiere", name, "(einmalig) ...", flush=True)
            shutil.copytree(ROOT / name, copy / name)
    # Neue oder geaenderte Bilder/Modelle (z. B. Hintergruende) auch in bestehende Kopien uebernehmen
    _sync_assets(copy)
    for name in ("scripts", "scenes", "data", "locale"):
        shutil.rmtree(copy / name, ignore_errors=True)
        shutil.copytree(ROOT / name, copy / name)
    shutil.copy(ROOT / "project.godot", copy / "project.godot")
    shutil.copy(HERE / script, copy / "scripts" / script)
    menu = copy / "scripts" / "ui" / "lobby.gd"
    hook = ('\n\tif " ".join(OS.get_cmdline_user_args()).contains("%s"):'
            '\n\t\tadd_child(load("res://scripts/%s").new())') % (flag, script)
    text, count = re.subn(r"^\tLoc\.language_changed\.connect\(_on_language_changed\)$",
                          lambda m: m.group(0) + hook, read(menu), flags=re.M)
    assert count == 1, "Einhaengestelle in lobby.gd nicht gefunden"
    menu.write_text(text, encoding="utf-8")
    read_in(godot, copy)
    return copy


# Faelle fuer "mp": Anzahl Mitspieler-Fenster je Fall (siehe CASES in t_mp.gd)
MP_CASES = {"zwei": 1, "2v2": 1, "2v6": 1, "gemischt": 1, "4x2": 1, "ffa": 1, "abbruch": 2, "laden": 1, "wieder": 1, "wiederende": 1, "wiederaus": 1, "allein": 0,
            "ueber60": 1, "ueber15": 1, "pause": 2, "last250": 1, "lang30": 1,
            "ladeabbruch": 1, "kette": 1}


def _window_output(proc, timeout: int, noise: str = "still in use at exit") -> str:
    """Ausgabe jedes Fensters gleichzeitig lesen, damit kein voller Puffer das Spiel blockiert."""
    problem = ""
    try:
        out, _ = proc.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        proc.kill()
        out, _ = proc.communicate()
        problem = "Zeitgrenze"
    text = re.sub(r"\x1b\[[0-9;]*m", "", out.decode("utf-8", "replace"))
    if not problem and proc.returncode:
        problem = f"Prozessende mit Code {proc.returncode}"
    if not problem and "T Fehler gesamt " not in text:
        problem = "Test ohne Abschlussmeldung"
    if problem:
        text += f"\nT FEHLER {problem}\n"
    errors = [line for line in text.splitlines() if line.startswith("ERROR:") and "still in use at exit" not in line and noise not in line]
    if errors:
        text += f"\nT FEHLER {len(errors)} Godot-Fehlermeldungen, erste Meldung: {errors[0]}\n"
    elif any(msg in text for msg in ("Attempt to call RPC with unknown peer ID", "Invalid packet received", "Failed to get path from RPC", "ERROR: RPC -", "Method expected ")):
        text += "\nT FEHLER Netzwerkfehler im Fensterprotokoll\n"
    return text


def mp(godot: str, cases) -> int:
    """Mehrere sichtbare Godot-Fenster je Fall; Kennzeilen (T SIG) muessen bei allen gleich sein."""
    copy = visible_copy(godot, "mp", "t_mp.gd", "--mp-test")
    base = [godot, "--path", str(copy), "--resolution", "1600x900"]
    if os.environ.get("EE_VERBOSE"):
        base.insert(1, "--verbose")
    bad = 0
    for case in cases or list(MP_CASES):
        if case not in MP_CASES and not re.match(r"^last\d+$", case):
            sys.exit("Unbekannter Mehrspieler-Fall: " + case)
        roles = ["host"] + ["c%d" % (k + 1) for k in range(MP_CASES.get(case, 1))]
        procs = []
        for k, role in enumerate(roles):
            procs.append((role, subprocess.Popen(base + ["--position", "%d,%d" % (20 + 100 * k, 40 + 100 * k), "--",
                                                         "--mp-test=%s:%s" % (case, role)],
                                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)))
        with ThreadPoolExecutor(max_workers=len(procs)) as pool:
            limit = 900 + int(os.environ.get("MP_LANG_MIN", "30")) * 60 + 600 if case == "lang30" else 900
            jobs = {role: pool.submit(_window_output, proc, limit) for role, proc in procs}
            outputs = {role: job.result() for role, job in jobs.items()}
        # Gleiche Karte, gleiche Startplaetze auf allen Rechnern
        sigs = {role: [l for l in text.splitlines() if l.startswith("T SIG ")] for role, text in outputs.items()}
        host_sigs = sigs.get("host", [])
        for role, lines in sigs.items():
            if role == "host" or not lines:
                continue
            same = all(line in host_sigs for line in lines)
            outputs[role] += "\nT %s Karte und Startplaetze wie beim Gastgeber\n" % ("ok    " if same else "FEHLER")
        for role in roles:
            bad += report("mp_%s_%s" % (case, role), outputs[role])
    return bad


def lobby(godot: str) -> int:
    """Zwei sichtbare Fenster: Gastgeber richtet die Tabelle ein, Mitspieler tritt bei, dann Start."""
    copy = visible_copy(godot, "lobby", "t_lobby.gd", "--lobby-test")
    base = [godot, "--path", str(copy), "--resolution", "1600x900"]
    host = subprocess.Popen(base + ["--position", "20,40", "--", "--lobby-test=host"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    client = subprocess.Popen(base + ["--position", "120,140", "--", "--lobby-test=client"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    bad = 0
    with ThreadPoolExecutor(max_workers=2) as pool:
        jobs = {name: pool.submit(_window_output, proc, 420)
                for name, proc in (("lobby_gastgeber", host), ("lobby_mitspieler", client))}
        for name, job in jobs.items():
            bad += report(name, job.result())
    return bad


def menu(godot: str, parts) -> int:
    """Hauptmenue im sichtbaren Fenster; eigene Einstellungsdateien, die des Spielers bleiben unberuehrt."""
    copy = WORK / "menue"
    visible_copy(godot, "menue", "t_menue.gd", "--menue-test")
    script = copy / "scripts" / "main.gd"
    text, count = re.subn(r"^(\t_show_lobby\(\))\n\n\nfunc _should_show_intro", lambda m: m.group(1)
                          + '\n\tadd_child(load("res://scripts/t_menue.gd").new())\n\n\nfunc _should_show_intro', read(script), flags=re.M)
    assert count == 1, "Einhaengestelle in main.gd nicht gefunden"
    script.write_text(text, encoding="utf-8")
    target = ROOT / "uebergabe" / "hauptmenue_bilder"
    target.mkdir(parents=True, exist_ok=True)
    flags = WORK / "menue_signale"
    shutil.rmtree(flags, ignore_errors=True)
    flags.mkdir(parents=True)
    user = Path.home() / "Library/Application Support/Vertumnus"
    if sys.platform.startswith("win"):
        user = Path(os.environ["APPDATA"]) / "Vertumnus"
    elif sys.platform != "darwin":
        user = Path.home() / ".local/share/Vertumnus"
    files = ["ee_test_menue_einzel.cfg", "ee_test_menue_host.cfg", "ee_test_menue_gast.cfg", "ee_test_menue_groessen.cfg"]

    def clean():
        for name in files:
            (user / name).unlink(missing_ok=True)

    def start(part, file):
        env = dict(os.environ, EE_MENUE=part, EE_LOBBYDATEI=file, SHOTDIR=str(target), EE_MENUE_SIGNALE=str(flags))
        return subprocess.Popen([godot, "--path", str(copy), "--resolution", "1280x720", "--", "--skip-intro"], env=env,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    def first():
        # Der Neustart braucht die Einstellungsdatei des ersten Laufs, deshalb nacheinander
        return [("menue_" + step, _window_output(start(step, files[0]), 600)) for step in ("erst", "neustart")]

    # Die Teile haben eigene Einstellungsdateien und Testspielstaende und laufen gleichzeitig
    jobs = []
    clean()
    try:
        with ThreadPoolExecutor(max_workers=4) as pool:
            for part in parts or ["erst", "groessen", "lan"]:
                if part == "erst":
                    jobs.append(pool.submit(first))
                elif part == "groessen":
                    jobs.append(pool.submit(lambda: [("menue_groessen", _window_output(start("groessen", files[3]), 400))]))
                elif part == "lan":
                    jobs.append(pool.submit(lambda: [("menue_host", _window_output(start("host", files[1]), 800))]))
                    jobs.append(pool.submit(lambda: [("menue_gast", _window_output(start("gast", files[2]), 800))]))
                else:
                    sys.exit("Unbekannter Teil: " + part)
        bad = sum(report(name, text) for job in jobs for name, text in job.result())
    finally:
        clean()
    return bad


def unit_voices(godot: str) -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, EE_TEST="1", EE_VOICE_SHOTS=str(OUT))
    command = [godot, "--path", str(ROOT), "--resolution", "1280x720",
               "res://tests/t_stimmen.tscn", "--", "--skirmish-test"]
    return report("stimmen", _window_output(subprocess.Popen(
        command, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT), 180))


def ships(godot: str) -> int:
    shots = OUT / "schiffe"
    shots.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, EE_TEST="1", EE_SHIP_SHOTS=str(shots))
    command = [godot, "--path", str(ROOT), "--resolution", "1280x720",
               "res://tests/t_schiffe.tscn", "--", "--skirmish-test"]
    return report("schiffe", _window_output(subprocess.Popen(
        command, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT), 210))


def hints(godot: str) -> int:
    """Hinweistexte in vier Sprachen und echte Mauszeiger-Hinweise im Fenster, Bilder in tests/_work/ergebnisse/."""
    copy = prepare("fenster", "t_hinweise", godot, "world")
    OUT.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, SHOTDIR=str(OUT))
    out = run([godot, "--path", str(copy), "--resolution", "1600x900", "--position", "40,40", "--", "--skirmish-test"], 300, env)
    if "T Fehler gesamt" not in out:
        out += "\nT FEHLER Hinweistest ohne Abschlussmeldung\n"
    return report("hinweise", out)


def start_times(godot: str) -> int:
    """Ruckeln beim Start: erst mit leerem, dann mit gefuelltem Shader-Zwischenspeicher (eigener Speicherordner)."""
    copy = visible_copy(godot, "menue", "t_start.gd", "--start-messung")
    lobby_script = copy / "scripts" / "ui" / "lobby.gd"
    shutil.copy(ROOT / "scripts" / "ui" / "lobby.gd", lobby_script)
    folder = "VertumnusMessung_%d" % os.getpid()
    settings = copy / "project.godot"
    text = read(settings).replace('config/custom_user_dir_name="Vertumnus"', 'config/custom_user_dir_name="%s"' % folder)
    text = text.replace('QuitGuard="', 'StartMessung="*res://scripts/t_start.gd"\nQuitGuard="')
    assert folder in text and "StartMessung" in text, "Einhaengestelle in project.godot nicht gefunden"
    settings.write_text(text, encoding="utf-8")
    base = {"darwin": Path.home() / "Library" / "Application Support",
            "win32": Path(os.environ.get("APPDATA", "."))}.get(sys.platform, Path.home() / ".local" / "share")
    # Marke vorab anlegen, damit user_data.gd keine persoenlichen Spielstaende in den Messordner kopiert
    (base / folder).mkdir(parents=True)
    (base / folder / "uebernommen.txt").write_text("Messordner\n", encoding="utf-8")
    failed = 0
    for step in ("kalt", "warm"):
        proc = subprocess.Popen([godot, "--path", str(copy), "--resolution", "1600x900", "--", "--intro-test"],
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        failed += report("start_" + step, _window_output(proc, 400))
    shutil.rmtree(base / folder)
    return failed


def startup_intro(godot: str) -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, EE_TEST="1", EE_INTRO_SHOTS=str(OUT))
    command = [godot, "--path", str(ROOT), "--resolution", "1280x720",
               "res://tests/t_intro.tscn", "--", "--intro-test"]
    return report("intro", _window_output(subprocess.Popen(
        command, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT), 80))


def main() -> None:
    wanted = sys.argv[1:]
    if not wanted:
        sys.exit(__doc__)
    godot = find_godot()
    bad = 0
    if wanted[0] == "leistung":
        bad = performance(godot, wanted[1] if len(wanted) > 1 else "1.0:continental")
    elif wanted[0] == "mp":
        bad = mp(godot, wanted[1:])
    elif wanted[0] == "menue":
        bad = menu(godot, wanted[1:])
    elif wanted[0] == "mp_sync":
        bad = mp_sync(godot, wanted[1:])
    elif wanted[0] == "internet":
        bad = internet(godot, wanted[1:])
    elif wanted[0] == "lan-host":
        bad = lan_host(godot, wanted[1:])
    elif wanted[0] == "lan-gast":
        bad = lan_guest(godot, wanted[1:])
    else:
        for name in wanted:
            if name == "alles":
                bad += sum(single(each, godot) for each in ALL) + lan(godot, LAN)
            elif name == "lan":
                bad += lan(godot, LAN)
            elif name == "matrix":
                bad += matrix(godot)
            elif name == "bildrate":
                bad += frame_rate(godot)
            elif name == "bremse":
                bad += brake(godot)
            elif name == "ladefaeden":
                bad += load_threads(godot)
            elif name == "aufstieg":
                bad += rise(godot)
            elif name == "profil":
                bad += profile(godot)
            elif name == "flug":
                bad += flight(godot)
            elif name == "bilder015":
                bad += pictures015(godot)
            elif name == "betriebsbild":
                bad += workshop_pictures(godot)
            elif name == "posen":
                bad += poses(godot)
            elif name == "oberflaeche":
                bad += surface(godot)
            elif name == "langlauf_echt":
                bad += long_real(godot)
            elif name == "bilder":
                bad += pictures(godot)
            elif name == "lobby":
                bad += lobby(godot)
            elif name == "stimmen":
                bad += unit_voices(godot)
            elif name == "schiffe":
                bad += ships(godot)
            elif name == "hinweise":
                bad += hints(godot)
            elif name == "start":
                bad += start_times(godot)
            elif name == "intro":
                bad += startup_intro(godot)
            elif name in ("air", "skripte", "modelle", "rpc", "vermittler", "krypto", "beenden", "berge_form") or name in SINGLE:
                bad += single(name, godot)
            else:
                sys.exit("Unbekannt: " + name)
    print("ENDE, Auffaelligkeiten:", bad)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
