extends SceneTree

# Corre los tests de reglas puras del mod con cualquier binario de Godot 3:
#   godot --no-window -s tests/run_tests.gd
# Con el ejecutable de Brotato hay que pasar un paquete vacío para no cargar el juego;
# tests/run_tests.ps1 lo hace solo.

const SUITES = [
	["test_shop_donate_rules.gd", "../scripts/shop_donate_rules.gd"],
	["test_fork_guard.gd", "../scripts/fork_guard.gd"],
	["test_key_icon_blank.gd", "../scripts/key_icon_blank.gd"],
	["test_mod_display_name.gd", "../scripts/mod_display_name.gd"],
	["test_donate_input.gd", "../scripts/donate_input.gd"],
	["test_donate_settings.gd", "../scripts/donate_settings.gd"]
]


func _init() -> void:
	var base_dir = get_script().resource_path.get_base_dir()
	var total = 0
	var failed = 0
	for suite in SUITES:
		var suite_script = load(base_dir.plus_file(suite[0]))
		var target_script = load(base_dir.plus_file(suite[1]))
		if suite_script == null or target_script == null:
			print("FALLO no se pudo cargar ", suite)
			failed += 1
			continue
		for method in suite_script.get_script_method_list():
			var name = str(method.get("name", ""))
			if not name.begins_with("test_"):
				continue
			var instance = suite_script.new()
			instance.setup(target_script)
			instance.call(name)
			total += 1
			if instance.failures.empty():
				print("ok    ", suite[0], " :: ", name)
			else:
				failed += 1
				print("FALLO ", suite[0], " :: ", name)
				for failure in instance.failures:
					print("      - ", failure)
	print("")
	print("%d tests, %d con fallas" % [total, failed])
	quit(1 if failed > 0 or total == 0 else 0)
