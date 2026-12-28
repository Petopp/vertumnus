#!/usr/bin/env python3
"""Baut uebersicht_gebaeude/index.html aus liste.json: alle Gebaeude je Epoche zum Ankreuzen.
Die Bilder stecken in der Seite selbst, damit sie auch in Vorschaufenstern sicher erscheinen."""
from html import escape
from pathlib import Path
import base64
import json
import sys

sys.path.insert(0, str(Path(__file__).parent))

FOLDER = Path(__file__).resolve().parents[1] / "uebersicht_gebaeude"
REGIONS = ["Europa", "Mittelmeer", "Zentralasien", "Ostasien", "Nordamerika"]
NEW = {name + "_14" for name in ("settlement", "town_center", "capitol", "house", "university", "barracks", "fortress", "hospital", "airport", "factory", "siege_factory")}
epochs = json.loads((FOLDER / "liste.json").read_text(encoding="utf-8"))
used = {}
for e in epochs:
    for b in e["gebaeude"]:
        used.setdefault((b["typ"], b["stufe"]), []).append(e["nummer"])

parts = []
for e in epochs:
    rows = []
    for i, b in enumerate(e["gebaeude"], 1):
        key = "%s_%02d" % (b["typ"], b["stufe"])
        shown = used[b["typ"], b["stufe"]]
        notes = ""
        if key in NEW:
            notes += '<em class="neu">neu gebaut am 28.12.</em>'
        if len(shown) > 1:
            notes += "<small>gleiches Modell in Epoche %d bis %d</small>" % (shown[0], shown[-1])
        cells = "".join(
            '<label><input type="checkbox" data-key="%s|%d" data-name="%s" data-first="%d" data-last="%d"><img decoding="async" data-bild="%s" alt="%s, %s"><span>%s</span></label>'
            % (key, r, escape(b["name"]), shown[0], shown[-1], escape(f), escape(b["name"]), REGIONS[r], REGIONS[r]) if f else '<div class="leer">kein Modell</div>'
            for r, f in enumerate(b["bilder"]))
        rows.append('<article data-model="%s"><header><h3><b>%d.%02d</b> %s</h3>%s<button type="button" class="alle">alle fünf</button></header><div class="reihe">%s</div>'
                    '<input class="notiz" type="text" data-note="%s" aria-label="Bemerkung zu %s" placeholder="Bemerkung, z. B. Dach zu hell"></article>'
                    % (key, e["nummer"], i, escape(b["name"]), notes, cells, key, escape(b["name"])))
    parts.append('<section id="e%d"><h2>Epoche %d · %s</h2>%s</section>' % (e["nummer"], e["nummer"], escape(e["name"]), "".join(rows)))

page = """<!DOCTYPE html>
<html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Gebäude zum Ankreuzen</title>
<style>
:root{--grund:#f3f1ea;--karte:#fff;--text:#26241f;--leise:#6a655a;--linie:#d6d0c2;--marke:#a8321f}
@media(prefers-color-scheme:dark){:root{--grund:#1d1c19;--karte:#292722;--text:#ece7da;--leise:#a9a292;--linie:#45413a;--marke:#e2684f}}
*{box-sizing:border-box}html{scroll-padding-top:6.5rem}
body{margin:0;background:var(--grund);color:var(--text);font:16px/1.45 Georgia,serif}
nav{position:sticky;top:0;z-index:2;background:var(--karte);border-bottom:1px solid var(--linie);padding:.6rem 1rem;display:flex;flex-wrap:wrap;gap:.4rem .8rem;align-items:center}
nav a{color:var(--text);text-decoration:none;padding:.15rem .5rem;border:1px solid var(--linie);border-radius:4px}
nav a:hover{border-color:var(--marke)}nav .rechts{margin-left:auto;display:flex;gap:.6rem;align-items:center}
button{font:inherit;color:var(--text);background:transparent;border:1px solid var(--linie);border-radius:4px;padding:.2rem .7rem;cursor:pointer}
button:hover{border-color:var(--marke)}#kopieren{background:var(--marke);border-color:var(--marke);color:#fff}
main{max-width:1400px;margin:auto;padding:1rem}h1{margin:.4rem 0;font-size:1.8rem}h2{margin:2.4rem 0 .8rem;font-size:1.5rem}h3{margin:0;font-size:1.1rem}h3 b{color:var(--leise);font-weight:400;margin-right:.3rem}
article{background:var(--karte);border:1px solid var(--linie);border-radius:6px;padding:.8rem;margin-bottom:.8rem}
article header{display:flex;flex-wrap:wrap;gap:.3rem .9rem;align-items:baseline;margin-bottom:.5rem}article .alle{margin-left:auto}
small{color:var(--leise)}.neu{color:var(--marke);font-size:.9rem}
.reihe{display:grid;grid-template-columns:repeat(5,minmax(0,1fr));gap:.5rem}
label{position:relative;display:block;cursor:pointer;border:3px solid transparent;border-radius:6px;overflow:hidden}
label img{display:block;width:100%;aspect-ratio:5/4;object-fit:cover;background:#5c6b47}label span{display:block;text-align:center;font-size:.85rem;color:var(--leise);padding:.15rem}
label input{position:absolute;top:.5rem;left:.5rem;width:1.4rem;height:1.4rem;accent-color:var(--marke)}
label:has(input:checked){border-color:var(--marke)}label:has(input:focus-visible){outline:3px solid var(--text)}
.leer{color:var(--leise);display:grid;place-items:center;border:1px dashed var(--linie)}
.notiz{width:100%;margin-top:.5rem;font:inherit;font-size:.95rem;padding:.35rem .5rem;color:var(--text);background:var(--grund);border:1px solid var(--linie);border-radius:4px}
textarea{width:100%;height:14rem;font:14px/1.4 ui-monospace,monospace;color:var(--text);background:var(--karte);border:1px solid var(--linie);padding:.6rem}
@media(max-width:700px){.reihe{grid-template-columns:repeat(2,minmax(0,1fr))}html{scroll-padding-top:10rem}}
</style></head><body>
<nav>@@NAV@@<span class="rechts"><span id="zahl" aria-live="polite"></span><button id="kopieren" type="button">Liste kopieren</button></span></nav>
<main><h1>Gebäude zum Ankreuzen</h1>
<p>Klicke jedes Bild an, das überarbeitet werden soll. Dann oben auf „Liste kopieren“ und den Text bei mir im Chat einfügen. Deine Kreuze bleiben auf diesem Rechner gespeichert. Steht ein Modell in mehreren Epochen, wird es überall mit angekreuzt. Blau ist die Spielerfarbe.</p>
@@TEIL@@
<h2>Deine Liste</h2><textarea id="liste" readonly aria-label="Deine Liste"></textarea><p><button id="leeren" type="button">Alle Kreuze entfernen</button></p></main>
<script>
const regionen=@@REGIONEN@@,feld='vertumnus-gebaeude';let stand={kreuze:{},notizen:{}};
try{stand=JSON.parse(localStorage.getItem(feld))||stand}catch(e){}
const kisten=[...document.querySelectorAll('input[type=checkbox]')],notizen=[...document.querySelectorAll('.notiz')];
function text(){const g=new Map();for(const k of kisten){const[m,r]=k.dataset.key.split('|');if(!g.has(m))g.set(m,{n:k.dataset.name,a:k.dataset.first,b:k.dataset.last,r:new Set()});if(stand.kreuze[k.dataset.key])g.get(m).r.add(+r)}
const z=[];for(const[m,v]of g){const t=(stand.notizen[m]||'').trim();if(!v.r.size&&!t)continue;const e=v.a===v.b?'Epoche '+v.a:'Epoche '+v.a+' bis '+v.b;
z.push('- '+v.n+' ('+m+', '+e+'): '+(v.r.size===5?'alle Regionen':v.r.size?[...v.r].sort().map(i=>regionen[i]).join(', '):'nur Bemerkung')+(t?' – '+t:''))}return z}
function zeigen(){for(const k of kisten)k.checked=!!stand.kreuze[k.dataset.key];for(const n of notizen)if(n!==document.activeElement)n.value=stand.notizen[n.dataset.note]||'';
const z=text();document.getElementById('zahl').textContent=z.length+(z.length===1?' Gebäude':' Gebäude')+' markiert';document.getElementById('liste').value=z.length?'Diese Gebäude bitte überarbeiten:\\n'+z.join('\\n'):'';
try{localStorage.setItem(feld,JSON.stringify(stand))}catch(e){}}
document.addEventListener('change',e=>{const k=e.target.dataset.key;if(k){if(e.target.checked)stand.kreuze[k]=1;else delete stand.kreuze[k];zeigen()}});
document.addEventListener('input',e=>{const k=e.target.dataset.note;if(k){stand.notizen[k]=e.target.value;zeigen()}});
document.addEventListener('click',e=>{if(e.target.classList.contains('alle')){const q=[...e.target.closest('article').querySelectorAll('[data-key]')],an=q.some(x=>!x.checked);for(const x of q)if(an)stand.kreuze[x.dataset.key]=1;else delete stand.kreuze[x.dataset.key];zeigen()}
if(e.target.id==='leeren'&&confirm('Wirklich alle Kreuze und Bemerkungen entfernen?')){stand={kreuze:{},notizen:{}};zeigen()}
if(e.target.id==='kopieren'){const f=document.getElementById('liste');f.select();const b=e.target,ok=()=>{b.textContent='Kopiert';setTimeout(()=>b.textContent='Liste kopieren',1800)};if(document.execCommand('copy'))ok();else if(navigator.clipboard)navigator.clipboard.writeText(f.value).then(ok)}});
zeigen();
const bilder=@@BILDER@@;for(const b of document.querySelectorAll("img[data-bild]"))b.src="data:image/jpeg;base64,"+bilder[b.dataset.bild];
</script></body></html>
"""
nav = "".join('<a href="#e%d" title="%s">%d</a>' % (e["nummer"], escape(e["name"]), e["nummer"]) for e in epochs)
page = page.replace("@@NAV@@", nav).replace("@@TEIL@@", "\n".join(parts)).replace("@@REGIONEN@@", json.dumps(REGIONS, ensure_ascii=False))
pictures = {f: base64.b64encode((FOLDER / "bilder" / (f + ".jpg")).read_bytes()).decode() for e in epochs for b in e["gebaeude"] for f in b["bilder"] if f}
page = page.replace("@@BILDER@@", json.dumps(pictures))
(FOLDER / "index.html").write_text(page, encoding="utf-8")
print(sum(len(e["gebaeude"]) for e in epochs), "Zeilen,", len(used), "verschiedene Gebäudestufen")
