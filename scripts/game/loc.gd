extends Node

## Sprachen: Englisch, Franzoesisch, Deutsch, Spanisch.
## Reihenfolge der Wahl: Einstellung im Spiel (language), sonst Sprache des Betriebssystems,
## sonst Englisch. Textschluessel sind entweder Kennungen (de.json) oder der deutsche Quelltext selbst;
## fehlt eine Uebersetzung, wird auf Deutsch und zuletzt auf den Schluessel zurueckgegriffen.

signal language_changed

const LANGUAGES := {"en": "English", "fr": "Français", "de": "Deutsch", "es": "Español"}
const SETTINGS_PATH := "user://settings.cfg"

var strings: Dictionary = {}
var fallback: Dictionary = {}
var names: Dictionary = {}
var current_language := "de"
# "auto" oder ein Sprachkuerzel aus LANGUAGES
var preference := "auto"
var _number_pattern := RegEx.new()


func _ready() -> void:
	_number_pattern.compile("\\d+(?:\\.\\d+)?")
	fallback = _read("res://locale/de.json")
	preference = _stored_preference()
	_activate(resolve(preference))


func _stored_preference() -> String:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return "auto"
	return String(config.get_value("settings", "language", "auto"))


func resolve(choice: String) -> String:
	"""Sprachkuerzel zu einer Wahl; 'auto' fragt das Betriebssystem."""
	if LANGUAGES.has(choice):
		return choice
	var system := OS.get_locale_language()
	return system if LANGUAGES.has(system) else "en"


func set_preference(choice: String) -> void:
	"""Wahl aus den Einstellungen: 'auto' oder ein Kuerzel. Gilt sofort und wird gespeichert."""
	preference = choice if choice == "auto" or LANGUAGES.has(choice) else "auto"
	Settings.set_value("language", preference)
	Settings.save()
	_activate(resolve(preference))
	language_changed.emit()


func load_language(language: String) -> void:
	_activate(language)


func _activate(language: String) -> void:
	current_language = language
	strings = fallback if language == "de" else _read("res://locale/%s.json" % language)
	names = _read("res://locale/names_%s.json" % language)


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}


func t(key: String) -> String:
	if strings.has(key):
		return String(strings[key])
	if fallback.has(key):
		return String(fallback[key])
	return key


func tf(key: String, args: Array) -> String:
	return t(key) % args


func name_of(kind: String, id: String, default_text: String = "") -> String:
	"""Name einer Einheit, eines Gebaeudes, einer Forschung, eines Volkes usw. in der Sprache."""
	var table: Variant = names.get(kind)
	if table is Dictionary and table.has(id):
		return String(table[id])
	return default_text if default_text != "" else id


func epoch_title(index: int, default_text: String = "") -> String:
	var table: Variant = names.get("epoch")
	if table is Array and index >= 0 and index < table.size():
		return String(table[index])
	return default_text


func text_of(kind: String, english: String) -> String:
	"""Uebersetzt feste englische Beschreibungen; Zahlen werden als N gefuehrt und wieder eingesetzt."""
	if english.is_empty():
		return english
	var table: Variant = names.get(kind)
	if not (table is Dictionary):
		return english
	var numbers: Array[String] = []
	var pattern := english
	for found in _number_pattern.search_all(english):
		numbers.append(found.get_string())
	pattern = _number_pattern.sub(english, "N", true)
	var template := String(table.get(pattern, ""))
	if template.is_empty():
		return english
	for number in numbers:
		var position := template.find("N")
		if position < 0:
			break
		template = template.substr(0, position) + number + template.substr(position + 1)
	return template
