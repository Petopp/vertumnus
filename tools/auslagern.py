#!/usr/bin/env python3
"""Funktionen kontrolliert aus scripts/game/world.gd in ein eigenes Modul verschieben (Version 0.1.5).

Aufruf (aus dem Projektordner):
    python3 tools/auslagern.py <projektordner> <modul.gd> <Klassenname> <Weltvariable> <funktion> [<funktion> ...]
    Optionen: --pruefen   nichts schreiben, nur Bericht
              --konst NAME  Konstante mit ins Modul nehmen (Welt greift dann ueber <Klassenname>.NAME zu)

Das Modul ist eine RefCounted-Klasse mit `var w: GameWorld`. In verschobenen Funktionen werden alle
Verweise auf Mitglieder der Welt (Funktionen, Variablen, Konstanten, geerbte Node-Methoden) zu `w.<name>`.
In world.gd werden Aufrufe der verschobenen Funktionen zu `<Weltvariable>.<name>(`.
Funktionen, die von ausserhalb (andere Skripte, Tests) als `<etwas>._name` aufgerufen werden, behalten in
world.gd einen einzeiligen Uebergang mit gleicher Signatur, damit KI, Spielstand und Tests weiter laufen.
RPC-Funktionen (@rpc) werden nie verschoben. Abbruch bei Namenskonflikten (lokale Variable = Weltmitglied).
"""
import re
import sys
from pathlib import Path

NODE_API = {
    "add_child", "remove_child", "get_tree", "get_viewport", "get_window", "get_node", "get_node_or_null",
    "has_node", "is_inside_tree", "set_process", "is_processing", "get_children", "multiplayer", "rpc", "rpc_id",
    "create_tween", "queue_free", "is_queued_for_deletion", "get_world_3d", "set_meta", "get_meta", "has_meta",
    "emit_signal", "is_node_ready", "find_child", "find_children", "get_parent", "global_position",
    "global_transform", "position", "rotation", "transform", "name", "visible", "set_physics_process",
    "propagate_call", "get_instance_id", "is_instance_valid_self",
}
KEYWORDS = {
    "if", "elif", "else", "for", "while", "match", "break", "continue", "pass", "return", "class", "class_name",
    "extends", "is", "in", "as", "self", "signal", "func", "static", "const", "enum", "var", "breakpoint",
    "preload", "await", "yield", "assert", "void", "and", "or", "not", "true", "false", "null", "super", "when",
}


def tokens(text):
    """(art, wert, anfang) fuer Bezeichner; Zeichenketten und Kommentare werden uebersprungen."""
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "#":
            j = text.find("\n", i)
            i = n if j < 0 else j
            continue
        if c in "\"'":
            triple = text[i:i + 3] in ('"""', "'''")
            q = text[i:i + 3] if triple else c
            j = i + len(q)
            while j < n:
                if text[j] == "\\":
                    j += 2
                    continue
                if text.startswith(q, j):
                    j += len(q)
                    break
                j += 1
            i = j
            continue
        if c == "&" or c == "^":
            # StringName / NodePath-Literale wie &"x"
            if i + 1 < n and text[i + 1] in "\"'":
                i += 1
                continue
        if c.isalpha() or c == "_":
            j = i
            while j < n and (text[j].isalnum() or text[j] == "_"):
                j += 1
            yield ("id", text[i:j], i)
            i = j
            continue
        if c.isdigit():
            j = i
            while j < n and (text[j].isalnum() or text[j] in "._"):
                j += 1
            i = j
            continue
        yield ("op", c, i)
        i += 1


def split_blocks(text):
    """world.gd in oberste Bloecke zerlegen: [(art, name, text)]; art in func/var/const/other."""
    lines = text.split("\n")
    blocks, cur, kind, name = [], [], "other", ""
    pending = []  # Kommentare/Dekoratoren direkt vor einer Funktion

    def flush():
        nonlocal cur, kind, name
        if cur:
            blocks.append((kind, name, "\n".join(cur)))
        cur, kind, name = [], "other", ""

    for line in lines:
        top = line and not line[0].isspace()
        if top:
            m = re.match(r"^(static )?func (\w+)", line)
            if m:
                flush()
                cur = pending + [line]
                pending = []
                kind, name = "func", m.group(2)
                continue
            if line.startswith("@rpc") or line.startswith("#"):
                if kind == "func":
                    flush()
                pending.append(line)
                continue
            flush()
            cur = pending + [line]
            pending = []
            m = re.match(r"^(?:@\w+(?:\([^)]*\))?\s+)*(var|const|signal|enum)\s+(\w+)", line)
            kind, name = (m.group(1), m.group(2)) if m else ("other", "")
            flush()
            continue
        if pending and kind != "func":
            # Leerzeile nach Kommentar ohne Funktion: Kommentar gehoert zum vorigen Block
            if line.strip() == "":
                flush()
                cur = pending + [line]
                pending = []
                kind = "other"
                flush()
                continue
        cur.append(line)
    flush()
    if pending:
        blocks.append(("other", "", "\n".join(pending)))
    return blocks


def members(blocks):
    names = {}
    for kind, name, text in blocks:
        if kind in ("func", "var", "const", "signal", "enum") and name:
            names[name] = kind
    return names


def locals_of(func_text):
    head = func_text[func_text.index("func "):]
    sig = head[head.index("(") + 1:]
    depth, params = 1, ""
    for ch in sig:
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                break
        params += ch
    found = set()
    for part in re.split(r",(?![^\[\(]*[\]\)])", params):
        m = re.match(r"\s*(\w+)", part)
        if m:
            found.add(m.group(1))
    found |= set(re.findall(r"\bvar\s+(\w+)", func_text))
    found |= set(re.findall(r"\bfor\s+(\w+)\s+in\b", func_text))
    for m in re.finditer(r"\bfunc\s*\(([^)]*)\)", func_text):
        for part in m.group(1).split(","):
            mm = re.match(r"\s*(\w+)", part)
            if mm:
                found.add(mm.group(1))
    return found


def rewrite(text, replace_ids, prefix_for, local_names, problems, where, own=frozenset()):
    """Bezeichner in text umschreiben. prefix_for(name) -> neuer Text oder None."""
    out, last = [], 0
    toks = list(tokens(text))
    for k, (kind, val, pos) in enumerate(toks):
        if kind != "id":
            continue
        prev = toks[k - 1] if k > 0 else None
        if prev and prev[0] == "op" and prev[1] == "." and text[prev[2] + 1:pos] == "":
            continue
        # Mitgliedszugriff wie 'a . b' ueber Zeilen ausgeschlossen; Schluesselwoerter auslassen
        if val in KEYWORDS or val in local_names:
            continue
        # Typangabe nach ':' oder '->' wird nicht ersetzt (Klassen-Konstanten werden kopiert)
        new = prefix_for(val)
        if new is None:
            continue
        out.append(text[last:pos])
        out.append(new)
        last = pos + len(val)
    out.append(text[last:])
    return "".join(out)


def main():
    args = sys.argv[1:]
    check = "--pruefen" in args
    args = [a for a in args if a != "--pruefen"]
    konst = []
    while "--konst" in args:
        i = args.index("--konst")
        konst.append(args[i + 1])
        del args[i:i + 2]
    root, module_rel, cls, var, *funcs = args
    root = Path(root)
    world_path = root / "scripts/game/world.gd"
    text = world_path.read_text(encoding="utf-8")
    blocks = split_blocks(text)
    assert "\n".join(b[2] for b in blocks) == text, "Zerlegung nicht verlustfrei"
    world_members = members(blocks)
    if var not in world_members and re.search(r"\b%s\b" % re.escape(var), "\n".join(
            q.read_text(encoding="utf-8") for q in list(root.glob("scripts/**/*.gd")))):
        sys.exit("Weltvariable '%s' kommt schon als Name im Code vor: anderen Namen waehlen" % var)
    problems = []
    byname = {b[1]: b for b in blocks if b[0] == "func"}
    for f in funcs:
        if f not in byname:
            sys.exit("Funktion fehlt: " + f)
        if "@rpc" in byname[f][2].split("func ")[0]:
            sys.exit("RPC-Funktion darf nicht verschoben werden: " + f)
    moved = set(funcs)
    moved_consts = set(konst)
    # Preload-Konstanten der Welt, die das Modul braucht, werden kopiert
    preload_consts = {b[1]: b[2] for b in blocks if b[0] == "const" and "preload(" in b[2]}
    copy_consts = set()

    def prefix_in_module(name):
        if name in moved or name in moved_consts:
            return None
        if name in preload_consts:
            copy_consts.add(name)
            return None
        if name in world_members or name in NODE_API:
            return "w." + name
        return None

    module_funcs = []
    for f in funcs:
        body = byname[f][2]
        loc = locals_of(body)
        clash = sorted(n for n in loc if n in world_members and re.search(r"\b%s\b" % re.escape(n), body))
        # Parameter/Variablen mit Weltnamen: bleiben lokal (richtig), aber melden, falls auch als Weltmitglied genutzt
        mod = rewrite(body, None, prefix_in_module, loc, problems, f)
        mod = re.sub(r"\bself\b", "w", mod)
        if clash:
            problems.append("Hinweis %s: lokale Namen gleich Weltmitgliedern %s (lokal belassen, bitte pruefen)" % (f, clash))
        module_funcs.append(mod)
    const_blocks = [b[2] for b in blocks if b[0] == "const" and b[1] in moved_consts]
    # Konstanten im Modul duerfen auf Weltkonstanten verweisen? Nein: dann abbrechen
    for cb in const_blocks:
        for kind, val, _ in tokens(cb.split("=", 1)[1] if "=" in cb else ""):
            if kind == "id" and val in world_members and val not in moved_consts and val not in preload_consts:
                sys.exit("Konstante verweist auf Weltmitglied %s: %s" % (val, cb.splitlines()[0]))

    # Externe Aufrufer finden
    external = {}
    scan = list(root.glob("scripts/**/*.gd")) + list(root.glob("tests/*.gd"))
    sibling_modules = []
    for p in scan:
        if p.resolve() == world_path.resolve():
            continue
        t = p.read_text(encoding="utf-8")
        if "var w: GameWorld" in t:
            # Bereits ausgelagerte Module: w._name wird direkt auf das neue Modul umgestellt
            sibling_modules.append(p)
            continue
        for f in moved | moved_consts:
            if re.search(r"\.%s\b" % re.escape(f), t) or re.search(r"[\"']%s[\"']" % re.escape(f), t):
                external.setdefault(f, []).append(str(p.relative_to(root)))
    # String-Verweise in world.gd (call("_x"), Callable(self, "_x"), has_method)
    for f in moved:
        for kind, name, btext in blocks:
            if name == f:
                continue
            if re.search(r"[\"']%s[\"']" % re.escape(f), btext):
                problems.append("FEHLER: Zeichenkettenverweis auf %s in %s" % (f, name or kind))

    # Welt umschreiben
    def prefix_in_world(name):
        if name in moved:
            return var + "." + name
        if name in moved_consts:
            return cls + "." + name
        return None

    new_blocks = []
    stubs = []
    for kind, name, btext in blocks:
        if kind == "func" and name in moved:
            if name in external:
                sig = btext[btext.index("func "):].split(":\n", 1)[0] if ":\n" in btext else btext.splitlines()[0]
                head_lines = [l for l in btext.split("\n") if l.startswith("func ") or l.startswith("static func")]
                head = head_lines[0]
                # mehrzeilige Signaturen: bis zum ':' am Zeilenende sammeln
                lines = btext.split("\n")
                start = lines.index(head)
                sig_lines = [head]
                j = start
                while not re.search(r"\)\s*(->\s*[\w\[\], ]+)?\s*:\s*(#.*)?$", sig_lines[-1]):
                    j += 1
                    sig_lines.append(lines[j])
                sig = " ".join(s.strip() for s in sig_lines)
                pm = re.match(r"(?:static )?func (\w+)\((.*)\)\s*(->\s*([\w\[\], ]+))?\s*:", sig)
                pnames = []
                for part in re.split(r",(?![^\[\(]*[\]\)])", pm.group(2)):
                    mm = re.match(r"\s*(\w+)", part)
                    if mm:
                        pnames.append(mm.group(1))
                ret = (pm.group(4) or "").strip()
                call = "%s.%s(%s)" % (var, name, ", ".join(pnames))
                body = ("\t" + call) if ret == "void" else ("\treturn " + call)
                stubs.append("%s\n%s\n" % (sig.rstrip(), body))
                new_blocks.append(("func", name, "# Uebergang fuer Aufrufer ausserhalb der Welt (%s)\n%s\n%s\n" % (", ".join(sorted(set(external[name])))[:150], sig.rstrip(), body)))
            continue
        if kind == "const" and name in moved_consts:
            continue
        rewritten = rewrite(btext, None, prefix_in_world, locals_of(btext) if kind == "func" else set(), problems, name)
        new_blocks.append((kind, name, rewritten))

    # Modul zusammenbauen
    header = [
        "extends RefCounted",
        "# Ausgelagert aus world.gd (Version 0.1.5). Zugriff auf den Weltzustand ueber `w`.",
        "",
        "var w: GameWorld",
        "",
    ]
    for c in sorted(copy_consts):
        header.append(preload_consts[c].strip())
    if copy_consts:
        header.append("")
    for cb in const_blocks:
        header.append(cb.rstrip())
    header += ["", "", "func _init(world: GameWorld) -> void:", "\tw = world", ""]
    module_text = "\n".join(header) + "\n\n" + "\n\n".join(m.rstrip() + "\n" for m in module_funcs)
    module_text = re.sub(r"\n{4,}", "\n\n\n", module_text)

    world_text = "\n".join(b[2] for b in new_blocks)
    if "class_name GameWorld" not in world_text:
        world_text = world_text.replace("extends Node3D\n", "extends Node3D\nclass_name GameWorld\n", 1)
    decl = 'var %s = preload("res://%s").new(self)' % (var, module_rel)
    marker = "\nconst SyncCheck"
    if decl not in world_text:
        world_text = world_text.replace(marker, "\n# Ausgelagerte Spielsysteme (Version 0.1.5)\n%s\n%s" % (decl, marker), 1)

    print("verschoben:", len(funcs), "Funktionen,", len(moved_consts), "Konstanten; kopierte Preloads:", sorted(copy_consts))
    print("Uebergaenge fuer externe Aufrufer:", sorted(external))
    for p in problems:
        print(p)
    if any(p.startswith("FEHLER") for p in problems):
        sys.exit(2)
    print("world.gd: %d -> %d Zeilen, Modul %d Zeilen" % (text.count("\n"), world_text.count("\n"), module_text.count("\n")))
    sibling_updates = {}
    for p in sibling_modules:
        t = p.read_text(encoding="utf-8")
        new_t = t
        for f in moved:
            new_t = re.sub(r"\bw\.%s\b" % re.escape(f), "w.%s.%s" % (var, f), new_t)
        for c in moved_consts:
            new_t = re.sub(r"\bw\.%s\b" % re.escape(c), "%s.%s" % (cls, c), new_t)
        if new_t != t:
            sibling_updates[p] = new_t
            print("Modul angepasst:", p.relative_to(root))
    if check:
        return
    for p, new_t in sibling_updates.items():
        p.write_text(new_t, encoding="utf-8")
    (root / module_rel).parent.mkdir(parents=True, exist_ok=True)
    (root / module_rel).write_text(module_text, encoding="utf-8")
    world_path.write_text(world_text, encoding="utf-8")


if __name__ == "__main__":
    main()
