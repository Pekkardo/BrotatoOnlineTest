extends Reference

# Tests de scripts/fork_guard.gd. Los corre tests/run_tests.gd.

var Guard = null
var failures = []


func setup(guard_script) -> void:
	Guard = guard_script


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func test_id_oficial_armado_bien() -> void:
	_check(Guard.OFFICIAL_MOD_ID == "six666" + "-BrotatoOnline", "id oficial")


func test_version_propia_se_apaga_con_el_oficial_activo() -> void:
	_check(Guard.should_disable("DonarMod-BrotatoOnline", ["DonarMod-BrotatoOnline", Guard.OFFICIAL_MOD_ID]), "los dos activos")


func test_version_propia_sola_arranca() -> void:
	_check(not Guard.should_disable("DonarMod-BrotatoOnline", ["DonarMod-BrotatoOnline"]), "solo la propia")
	_check(not Guard.should_disable("DonarMod-BrotatoOnline", []), "lista vacía")


func test_codigo_con_id_original_nunca_se_apaga() -> void:
	# En el repo el id sigue siendo el original: el guard no debe frenar el desarrollo.
	_check(not Guard.should_disable(Guard.OFFICIAL_MOD_ID, [Guard.OFFICIAL_MOD_ID]), "id original")
