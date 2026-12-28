#!/usr/bin/env python3
"""Baut den Paketordner Vertumnus_<version>/ mit Spiel, Godot-Laufzeiten, Installern und Quellenliste.

Aufruf: python3 -B tools/paket_bauen.py 0_3 0_2     (neue Version, Vorlage fuer die Godot-Laufzeiten)
Ein vorhandener Ordner wird nie veraendert. Aus dem Zwischenspeicher .godot kommen nur Dateien mit,
auf die eine .import-Datei verweist; Reste geloeschter Dateien bleiben draussen."""
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
GAME = ("assets", "data", "locale", "scripts", "scenes")
MAC = "/Applications/Godot.app/Contents/MacOS/Godot"
SKIP = shutil.ignore_patterns(".DS_Store", "*.tmp", "*.bak", "__pycache__", ".stfolder", "*.sync-conflict-*")

FILES = {
    "Spiel starten (Windows).bat": '''@echo off
rem Startet das Spiel mit der mitgelieferten Godot-4.3-Laufzeit
start "" "%~dp0godot\\windows\\Godot_v4.3-stable_win64.exe" --path "%~dp0spiel"
''',
    "Installieren (Windows).bat": '''@echo off
rem Kopiert das Spiel nach %LOCALAPPDATA%\\@ORDNER@ und legt eine Verknuepfung auf dem Desktop an.
rem Keine Administratorrechte noetig, keine Aenderung an Firewall oder System.
setlocal
set "ZIEL=%LOCALAPPDATA%\\@ORDNER@"
echo Kopiere das Spiel nach %ZIEL% ...
robocopy "%~dp0." "%ZIEL%" /E /NFL /NDL /NJH /NJS /NP >nul
if %ERRORLEVEL% GEQ 8 (
  echo Kopieren fehlgeschlagen.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=(New-Object -ComObject WScript.Shell).CreateShortcut([Environment]::GetFolderPath('Desktop')+'\\Vertumnus.lnk'); $s.TargetPath='%ZIEL%\\godot\\windows\\Godot_v4.3-stable_win64.exe'; $s.Arguments='--path \\"%ZIEL%\\spiel\\"'; $s.WorkingDirectory='%ZIEL%'; $s.IconLocation='%ZIEL%\\spiel\\assets\\ui\\icon\\icon.ico'; $s.Save()"
echo Fertig. Auf dem Desktop liegt jetzt "Vertumnus".
echo Beim ersten Mehrspieler-Spiel fragt Windows nach der Firewall: "Private Netzwerke" erlauben.
pause
''',
    "Deinstallieren (Windows).bat": '''@echo off
rem Entfernt die installierte Kopie und die Desktop-Verknuepfung. Spielstaende bleiben erhalten.
rmdir /S /Q "%LOCALAPPDATA%\\@ORDNER@"
powershell -NoProfile -Command "Remove-Item ([Environment]::GetFolderPath('Desktop')+'\\Vertumnus.lnk') -ErrorAction SilentlyContinue"
echo Entfernt. Spielstaende liegen weiter unter %APPDATA%\\Vertumnus\\
pause
''',
    "Spiel starten (Mac).command": '''#!/bin/bash
# Startet das Spiel mit der mitgelieferten Godot-4.3-Laufzeit
cd "$(dirname "$(readlink "$0" || echo "$0")")"
xattr -dr com.apple.quarantine godot/mac/Godot.app 2>/dev/null
open -n godot/mac/Godot.app --args --path "$PWD/spiel"
''',
    "Installieren (Mac).command": '''#!/bin/bash
# Kopiert das Spiel nach ~/Applications/@ORDNER@ und legt einen Starter auf den Schreibtisch.
# Keine Administratorrechte noetig.
cd "$(dirname "$0")"
ZIEL="$HOME/Applications/@ORDNER@"
[ "$PWD" = "$ZIEL" ] && { echo "Das Spiel ist hier schon installiert."; exit 0; }
mkdir -p "$HOME/Applications"
echo "Kopiere das Spiel nach $ZIEL ..."
rm -rf "$HOME/Applications/@ORDNER@"
ditto "$PWD" "$ZIEL" || { echo "Kopieren fehlgeschlagen."; exit 1; }
xattr -dr com.apple.quarantine "$ZIEL" 2>/dev/null
chmod +x "$ZIEL"/*.command "$ZIEL"/*.sh
ln -sf "$ZIEL/Spiel starten (Mac).command" "$HOME/Desktop/Vertumnus.command"
echo "Fertig. Auf dem Schreibtisch liegt jetzt 'Vertumnus'."
''',
    "spiel_starten_linux.sh": '''#!/bin/bash
# Linux: Godot 4.3 (Linux x86_64) liegt nicht bei. Die Datei Godot_v4.3-stable_linux.x86_64
# (kostenlos von godotengine.org) nach godot/linux/ legen, oder 'godot' (Version 4.3) im Suchpfad haben.
cd "$(dirname "$0")"
BIN="godot/linux/Godot_v4.3-stable_linux.x86_64"
[ -x "$BIN" ] || BIN="$(command -v godot)"
[ -n "$BIN" ] || { echo "Godot 4.3 fuer Linux nicht gefunden, siehe LIESMICH.txt"; exit 1; }
exec "$BIN" --path "$PWD/spiel"
''',
}


def cached():
    """Dateien aus .godot/imported, die zu vorhandenen Quelldateien gehoeren."""
    found = set()
    for note in (ROOT / "assets").rglob("*.import"):
        if not note.with_suffix("").exists():
            continue
        for name in re.findall(r'res://\.godot/imported/([^"]+)', note.read_text(encoding="utf-8")):
            found.add(name)
            found.add(re.sub(r"-([0-9a-f]{32})\..*$", r"-\1.md5", name))
    return found


def relay(target):
    """Vermittler fuer Internetpartien beilegen: nur Programm und Anleitung, nie Zertifikate oder Schluessel."""
    target.mkdir()
    for name in ("vermittler.py", "adressdienst.py"):
        shutil.copy2(ROOT / "vermittler" / name, target)
    # Der Abschnitt zum Pruefen braucht die Testprogramme aus dem Projekt, die nicht im Paket liegen
    guide = (ROOT / "vermittler" / "README.md").read_text(encoding="utf-8").split("\n## Prüfen")[0].rstrip() + "\n"
    (target / "README.md").write_text(guide, encoding="utf-8")
    for path in target.iterdir():
        if re.search(r"-----BEGIN [A-Z ]*PRIVATE KEY-----", path.read_text(encoding="utf-8")):
            sys.exit("Privater Schluessel in %s, Paket abgebrochen" % path.name)


def main():
    version, template = sys.argv[1:3]
    folder = "Vertumnus_" + version
    out, runtimes = ROOT / folder, next(ROOT.glob("*_" + template + "/godot"), None)
    if runtimes is None:
        sys.exit("Kein Paket %s mit Godot-Laufzeiten gefunden" % template)
    if out.exists():
        sys.exit("%s gibt es schon, nichts geaendert" % out)
    game = out / "spiel"
    game.mkdir(parents=True)
    (out / ".gdignore").touch()
    for name in GAME:
        shutil.copytree(ROOT / name, game / name, ignore=SKIP)
    for note in list((game / "assets").rglob("*.import")):
        if not note.with_suffix("").exists():
            note.unlink()
    shutil.copy2(ROOT / "project.godot", game)
    shutil.copy2(ROOT / "CREDITS.md", out)
    shutil.copy2(ROOT / "LICENSE", out)
    relay(out / "vermittler")
    cache = game / ".godot" / "imported"
    cache.mkdir(parents=True)
    names, missing = cached(), []
    for name in sorted(names):
        source = ROOT / ".godot" / "imported" / name
        if source.exists():
            shutil.copy2(source, cache)
        else:
            missing.append(name)
    print(len(names) - len(missing), "von", len(list((ROOT / ".godot/imported").iterdir())), "Zwischendateien uebernommen, fehlend:", missing[:5])
    subprocess.run(["ditto", str(runtimes), str(out / "godot")], check=True)
    for name, text in FILES.items():
        path = out / name
        text = text.replace("@ORDNER@", folder)
        path.write_bytes(text.replace("\n", "\r\n" if name.endswith(".bat") else "\n").encode("ascii"))
        path.chmod(0o644 if name.endswith(".bat") else 0o755)
    print("Import ergaenzen ...")
    log = subprocess.run([MAC, "--headless", "--path", str(game), "--import"], capture_output=True, text=True)
    print("\n".join(line for line in (log.stdout + log.stderr).splitlines() if "ERROR" in line)[:2000] or "Import ohne Fehler")
    for name in ("editor", "shader_cache"):
        shutil.rmtree(game / ".godot" / name, ignore_errors=True)
    print("fertig:", out)


if __name__ == "__main__":
    main()
