extends Reference

# Tests de scripts/donate_settings.gd. Los corre tests/run_tests.gd.

var Settings = null
var failures = []


func setup(settings_script) -> void:
	Settings = settings_script


func _eq(actual, expected, message: String) -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%s: esperado %s, obtenido %s" % [message, str(expected), str(actual)])


func _texts() -> Dictionary:
	return {
		"title": "Be My Saviour",
		"description": "Donar",
		"shop": "En la tienda",
		"crate": "En las cajas",
		"upgrade": "En las mejoras",
		"note": "Solo tus donaciones"
	}


func test_por_defecto_todo_prendido() -> void:
	var settings = Settings.defaults()
	for context in Settings.CONTEXTS:
		_eq(Settings.is_enabled(settings, context), true, context)


func test_parse_completa_y_convierte() -> void:
	var settings = Settings.parse({"shop": false, "crate": 0})
	_eq(settings["shop"], false, "tienda apagada")
	_eq(settings["crate"], false, "cero es apagado")
	_eq(settings["upgrade"], true, "lo que falta queda prendido")
	_eq(Settings.parse("basura")["shop"], true, "otro tipo: valores por defecto")


func test_contexto_desconocido_no_bloquea() -> void:
	_eq(Settings.is_enabled({"shop": false}, "otro"), true, "desconocido")
	_eq(Settings.is_enabled({"shop": false}, Settings.CONTEXT_SHOP), false, "tienda apagada")


func test_set_value_cambia_solo_esa_opcion() -> void:
	var settings = Settings.set_value(Settings.defaults(), Settings.CONTEXT_CRATE, false)
	_eq(settings["crate"], false, "cajas")
	_eq(settings["shop"], true, "tienda intacta")
	var unchanged = Settings.set_value(Settings.defaults(), "otra", false)
	_eq(unchanged.has("otra"), false, "clave desconocida se ignora")


func test_seccion_del_menu() -> void:
	var section = Settings.section({"shop": true, "crate": false, "upgrade": true}, _texts())
	_eq(section["id"], "be_my_saviour", "id")
	_eq(section["title"], "Be My Saviour", "título")
	_eq(section["order"], 20, "después de la banca")
	_eq(section["options"].size(), 3, "tres casillas")
	var keys = []
	for option in section["options"]:
		keys.append(option["key"])
		_eq(option["type"], "bool", "casilla " + option["key"])
	_eq(keys, ["shop", "crate", "upgrade"], "orden")
	_eq(section["options"][1]["value"], false, "cajas apagadas")
	_eq(section["options"][2]["label"], "En las mejoras", "texto")
	_eq(section["notes"], ["Solo tus donaciones"], "nota")
