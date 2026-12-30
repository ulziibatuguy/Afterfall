extends Node
## Autoload: English or Mongolian. The code and the saves stay in English; the
## words are swapped as they are shown. Buttons and labels do it by themselves,
## anything drawn or built from pieces goes through Lang.t().

const NAMES := {"en": "English", "mn": "Монгол хэл"}

func _ready() -> void:
	var mn := Translation.new()
	mn.locale = "mn"
	for key in LangMn.TEXT:
		mn.add_message(key, LangMn.TEXT[key])
	TranslationServer.add_translation(mn)
	TranslationServer.set_locale(current())

## The chosen language, or the phone's if nothing was chosen yet.
func current() -> String:
	var chosen: String = Settings.get_value("language")
	if chosen in NAMES:
		return chosen
	return "mn" if OS.get_locale_language() == "mn" else "en"

func toggle() -> void:
	Settings.set_value("language", "en" if current() == "mn" else "mn")
	TranslationServer.set_locale(current())

func t(text: String) -> String:
	return String(TranslationServer.translate(text))
