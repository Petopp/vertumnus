extends RefCounted

## Quellen und Lizenzen fuer die Menueseite "credits". Musikstuecke: data/credits_music.json (aus assets/music/QUELLEN.md).
## Wer Dateien hinzufuegt oder ersetzt, passt diese Liste und CREDITS.md mit an.

const MUSIC := "res://data/credits_music.json"


static func make_label(font_size: int) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.focus_mode = Control.FOCUS_ALL
	for key in ["normal_font_size", "bold_font_size"]:
		label.add_theme_font_size_override(key, font_size)
	label.text = text()
	label.meta_clicked.connect(func(meta): OS.shell_open(String(meta)))
	return label


static func text() -> String:
	var parts: Array = []
	_section(parts, Loc.t("Musik"), [Loc.t("Von opengameart.org, Lizenz CC0:")] + _music())
	_section(parts, Loc.t("Geräusche"), ["0 A.D., © Wildfire Games, " + _link("CC BY-SA 3.0", "https://creativecommons.org/licenses/by-sa/3.0/"),
		_link("github.com/0ad/0ad", "https://github.com/0ad/0ad"), Loc.t("Die Dateien sind unverändert.")])
	_section(parts, Loc.t("Bürger aller Epochen und neue Fußsoldaten"), ["0 A.D., © Wildfire Games, " + _link("CC BY-SA 3.0", "https://creativecommons.org/licenses/by-sa/3.0/"),
		_link("wildfiregames.com", "http://www.wildfiregames.com/"), Loc.t("Modelle, Texturen und Bewegungen wurden für dieses Spiel geändert und stehen unter derselben Lizenz."), Loc.t("Kleidung und Geräte der Steinzeit sowie Kleidung, Hüte und Maschinen ab der Renaissance sind für dieses Spiel gemacht.")])
	_section(parts, Loc.t("Naturmodelle"), ["Stylized Nature MegaKit, Quaternius, CC0", _link("quaternius.com", "https://quaternius.com")])
	_section(parts, Loc.t("Gebäude"), [Loc.t("Gebäude aller Epochen in fünf regionalen Baustilen: eigene Modelle für Vertumnus.")])
	_section(parts, Loc.t("Schiffsmodelle"), [Loc.t("Schiffe und Flöße: eigene Modelle für Vertumnus.")])
	_section(parts, Loc.t("Fahrzeuge, Flugzeuge, Tiere und Gelände"), [Loc.t("Eigene Modelle und selbst gezeichnete Texturen für Vertumnus.")])
	_section(parts, Loc.t("Mit KI erzeugt"), [
		Loc.t("Einheitenstimmen, Sprecher im Intro und moderne Waffengeräusche: ElevenLabs"),
		Loc.t("Symbole und Knöpfe: ElevenLabs, einzelne selbst gezeichnet"),
		Loc.t("Musik im Intro und im Menü: Suno"),
		Loc.t("Hintergrundbilder: ChatGPT (OpenAI)")])
	_section(parts, Loc.t("Schriften"), ["Gelasio, © The Gelasio Project Authors; Cinzel, © The Cinzel Project Authors", _link("SIL Open Font License 1.1", "https://openfontlicense.org")])
	_section(parts, "Godot Engine", [_link("godotengine.org", "https://godotengine.org/license"),
		# Klammern im Lizenztext nicht als BBCode lesen
		Engine.get_license_text().replace("[", "[lb]")])
	return "\n".join(parts)


static func _section(parts: Array, title: String, lines: Array) -> void:
	parts.append("[b][color=#ffde85]%s[/color][/b]" % title)
	parts.append_array(lines)
	parts.append("")


static func _link(title: String, url: String) -> String:
	return "[url=%s]%s[/url]" % [url, title]


static func _music() -> Array:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MUSIC))
	if not parsed is Array:
		return []
	return parsed.map(func(entry): return "%s – %s" % [_link(String(entry["title"]), String(entry["url"])), String(entry["author"])])
