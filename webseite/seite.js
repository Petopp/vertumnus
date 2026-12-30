'use strict';
{
  // Texte der jeweiligen Sprache, erzeugt von tools/webseite/bauen.py
  const t = JSON.parse(document.getElementById('daten').textContent);
  // Vorhandene Baustufen je Gebäude (data/building_models.json)
  const stufen = {
    house: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 14],
    settlement: [1],
    town_center: [2, 3, 4, 5],
    capitol: [6, 8, 10, 12, 14],
    barracks: [1, 2, 3, 4, 5, 6, 8, 10, 12, 14]
  };

  const $ = id => document.getElementById(id);
  const zeit = $('zeit');
  const [haus, zentrum, kaserne] = $('stadt').children;
  let volk = t.voelker[t.volk];

  const setze = (figur, art, name, e) => {
    const stufe = stufen[art].filter(s => s <= e).pop();
    const datei = `${t.wurzel}bilder/bau/${volk[3]}${art}_${String(stufe).padStart(2, '0')}.jpg`;
    const bild = figur.firstElementChild;
    if (bild.getAttribute('src') !== datei) bild.src = datei;
    bild.alt = `${name}, ${volk[1]}, ${t.epochen[e - 1][0]}`;
    figur.lastElementChild.textContent = name;
  };
  const zeige = () => {
    const e = Number(zeit.value);
    const [name, neu] = t.epochen[e - 1];
    $('nummer').textContent = e;
    $('epochenname').textContent = name;
    $('neu').textContent = neu;
    zeit.setAttribute('aria-valuetext', `${t.epoche} ${e}, ${name}`);
    setze(haus, 'house', t.haus, e);
    if (e === 1) setze(zentrum, 'settlement', t.siedlung, e);
    else if (e < 6) setze(zentrum, 'town_center', t.zentrum, e);
    else setze(zentrum, 'capitol', t.hauptstadt, e);
    setze(kaserne, 'barracks', t.kaserne, e);
    $('volk').textContent = t.volk_satz.replace('{volk}', volk[1]).replace('{stil}', t.regionen[volk[0]]).replace('{staerken}', volk[2]);
  };

  for (const v of t.voelker) {
    const b = document.createElement('button');
    b.type = 'button';
    b.textContent = v[1];
    b.setAttribute('aria-pressed', v === volk);
    b.addEventListener('click', () => {
      volk = v;
      for (const k of $('voelker').children) k.setAttribute('aria-pressed', k === b);
      zeige();
    });
    $('voelker').append(b);
  }
  zeit.addEventListener('input', zeige);
  zeige();
}
