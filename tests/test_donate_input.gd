extends Reference

# Tests de scripts/donate_input.gd. Los corre tests/run_tests.gd. Usan el InputMap real
# con un nombre de acción propio y lo limpian al terminar.

const BASE = "bo_test_donate"
const REMAP_END = 8
const GAMEPAD_DEVICE = 6
const KEYBOARD_DEVICE = 7

var DonateInput = null
var failures = []


func setup(target_script) -> void:
	DonateInput = target_script


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _eq(actual, expected, message: String) -> void:
	_check(actual == expected, "%s: esperado %s, obtenido %s" % [message, str(expected), str(actual)])


func _make():
	var input = DonateInput.new()
	input.base_action = BASE
	input.key = KEY_G
	input.joy_button = JOY_SELECT
	input.remap_end = REMAP_END
	input.keyboard_device = KEYBOARD_DEVICE
	input.gamepad_device = GAMEPAD_DEVICE
	return input


func _clean() -> void:
	for action in InputMap.get_actions():
		if str(action).begins_with(BASE):
			InputMap.erase_action(action)


func _event_devices(action: String, type_name: String) -> Array:
	var devices = []
	for event in InputMap.get_action_list(action):
		if event.get_class() == type_name:
			devices.append(event.device)
	return devices


func test_crea_una_accion_por_dispositivo() -> void:
	_clean()
	var input = _make()
	_eq(input.ensure(), REMAP_END + 1, "acción base y una por dispositivo")
	_check(InputMap.has_action(BASE), "falta la acción base")
	for device in range(REMAP_END):
		_check(InputMap.has_action(input.device_action(device)), "falta la acción del dispositivo %d" % device)
	_eq(input.device_action(6), BASE + "_6", "nombre como el de InputService")
	_eq(_event_devices(input.device_action(KEYBOARD_DEVICE), "InputEventKey"), [0], "teclado remapeado usa el dispositivo 0")
	_eq(_event_devices(input.device_action(GAMEPAD_DEVICE), "InputEventJoypadButton"), [0], "mando remapeado usa el dispositivo 0")
	_eq(_event_devices(input.device_action(2), "InputEventKey"), [2], "tecla del dispositivo 2")
	_eq(_event_devices(input.device_action(2), "InputEventJoypadButton"), [2], "botón del dispositivo 2")
	_clean()


func test_no_duplica_si_ya_estan() -> void:
	_clean()
	var input = _make()
	input.ensure()
	_eq(input.ensure(), 0, "segunda vez no crea nada")
	_eq(InputMap.get_action_list(input.device_action(3)).size(), 2, "una tecla y un botón, sin repetir")
	_clean()


# Regresión: al abrir Opciones o cambiar "movimiento con mando", el juego hace
# InputMap.load_from_globals() y borra las acciones del mod. Antes se creaban una sola
# vez y Donar dejaba de responder ("The InputMap action "bo_donate_6" doesn't exist").
func test_vuelve_a_crearlas_si_el_juego_reconstruye_las_teclas() -> void:
	_clean()
	var input = _make()
	input.ensure()
	InputMap.load_from_globals()
	_check(not InputMap.has_action(input.device_action(GAMEPAD_DEVICE)), "el juego debería haberlas borrado")
	_eq(input.ensure(), REMAP_END + 1, "se recrean todas")
	_check(InputMap.has_action(input.device_action(GAMEPAD_DEVICE)), "falta la acción del mando después de reconstruir")
	_clean()
