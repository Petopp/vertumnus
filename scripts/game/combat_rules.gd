extends RefCounted

## Verbuendetenschaden: wie viel Schaden eigene und verbuendete Einheiten von eigenen Waffen bekommen.
## Gilt fuer alle Flaechentreffer (Artillerie, Kanonen, Panzer, Raketen, Bomben, Torpedos, Schiffsgeschuetze)
## und fuer Atomwaffen. Der Schaden wird nur auf dem Gastgeber berechnet (world._simulate).
##
## Einstellungen (Lobby, stehen in config):
##   "friendly_fire": "off" | "reduced" | "half" | "full"      -> Verbuendete bekommen 0 / 25 / 50 / 100 %
##   "nuke_friendly": "same" | "none" | "full"                -> Atomwaffe: wie oben / nie / immer voll
##
## Berechnungsreihenfolge fuer jedes getroffene Ziel (world._apply_hit):
##   Angriffswert x Waffen-gegen-Ziel-Faktor x Abstandsabfall x Anteil (diese Datei) x (1 - Ruestungsbonus)
##   Ist der Anteil 0, gibt es gar keinen Schaden (auch nicht den sonst ueblichen Mindestschaden von 1).
##
## Anteil je nach Verhaeltnis zwischen Schuetze und Getroffenem:
##   Gegner und Herrenloses       1.0
##   Verbuendeter (anderer Spieler, gleiches Team)   Faktor aus "friendly_fire"
##   eigene Einheit/eigenes Gebaeude                  waffeneigener Wert "splash_friendly" (Standard 0.5),
##                                                    wie bisher und unabhaengig von der Einstellung
##   Atomwaffe: eigene Dinge voll (wie bisher), Verbuendete nach "nuke_friendly"
## Aeltere Spielstaende ohne diese Angaben verhalten sich wie bisher: Verbuendete bekommen vollen Schaden.

const FRIENDLY_FIRE := ["off", "reduced", "half", "full"]
const FACTORS := {"off": 0.0, "reduced": 0.25, "half": 0.5, "full": 1.0}
const NUKE_MODES := ["same", "none", "full"]
const DEFAULT_FRIENDLY := "off"
const DEFAULT_NUKE := "same"
## Was fehlende Angaben (alte Spielstaende) bedeuten: bisheriges Verhalten
const LEGACY_FRIENDLY := "full"
const LEGACY_NUKE := "full"

const TITLES := {
	"off": "Aus (0 %)",
	"reduced": "Reduziert (25 %)",
	"half": "Mittel (50 %)",
	"full": "Vollständig (100 %)",
}
const NUKE_TITLES := {
	"same": "Wie Verbündete",
	"none": "Immer aus",
	"full": "Immer voll",
}


static func ally_factor(config: Dictionary, nuclear: bool) -> float:
	"""Anteil fuer Verbuendete (andere Spieler im selben Team)."""
	var general := String(config.get("friendly_fire", LEGACY_FRIENDLY))
	if not FACTORS.has(general):
		general = LEGACY_FRIENDLY
	if nuclear:
		match String(config.get("nuke_friendly", LEGACY_NUKE)):
			"none":
				return 0.0
			"same":
				return float(FACTORS[general])
			_:
				return 1.0
	return float(FACTORS[general])


static func share(relation: String, config: Dictionary, weapon_friendly: float, nuclear: bool) -> float:
	"""relation: "self", "ally", "enemy" oder "neutral" (siehe teams.gd relation())."""
	match relation:
		"self":
			return 1.0 if nuclear else clampf(weapon_friendly, 0.0, 1.0)
		"ally":
			return ally_factor(config, nuclear)
		_:
			return 1.0
