extends Reference

# Tests de scripts/mod_display_name.gd. Los corre tests/run_tests.gd.

var DisplayName = null
var failures = []


func setup(display_name_script) -> void:
	DisplayName = display_name_script


func _eq(actual, expected, message: String) -> void:
	if actual != expected:
		failures.append("%s: esperado %s, obtenido %s" % [message, str(expected), str(actual)])


func test_nombre_propio() -> void:
	_eq(DisplayName.for_mod(DisplayName.OWN_MOD_ID, "BrotatoOnline"), "Be My Saviour", "este mod")


func test_otros_mods_sin_cambios() -> void:
	_eq(DisplayName.for_mod("Otro-Mod", "Otro"), "Otro", "otro mod")
	_eq(DisplayName.for_mod("", "Algo"), "Algo", "sin id")
