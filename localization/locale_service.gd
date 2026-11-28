extends Node

signal locale_changed(locale: String)

var current_locale := "en"

func _ready() -> void:
    var device_locale := OS.get_locale_language().to_lower()
    current_locale = "ro" if device_locale == "ro" else "en"
    TranslationServer.set_locale(current_locale)

func set_locale(locale: String) -> void:
    var normalized := "ro" if locale.to_lower().begins_with("ro") else "en"
    if normalized == current_locale:
        return
    current_locale = normalized
    TranslationServer.set_locale(current_locale)
    locale_changed.emit(current_locale)

func tr_text(key: String) -> String:
    return tr(key)
