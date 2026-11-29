extends Reference

# Acciones de input de "Donar". El coop del juego usa una acción por dispositivo
# ("accion_<dispositivo>", como InputService.add_action) y el juego las copia al arrancar,
# antes de que exista el mod, así que las crea el mod con el mismo esquema.
#
# El juego reconstruye el InputMap desde la configuración del proyecto
# (InputService.enable_gamepad_movement / disable_gamepad_movement, por ejemplo al abrir
# Opciones o cambiar "movimiento con mando") y eso borra las acciones del mod. Por eso
# ensure() se llama en cada cuadro y vuelve a crear las que falten.
#
# No usa autoloads del juego para poder testearlo: los dispositivos los pasa
# shop_donate_actions.gd desde CoopService.

var base_action = ""
var key = 0
var joy_button = 0
var remap_end = 0
# Dispositivos remapeados del teclado y del mando que usan el dispositivo 0 de Godot.
var keyboard_device = -1
var gamepad_device = -1


func device_action(device: int) -> String:
	return "%s_%d" % [base_action, device]


# Crea las acciones que falten y devuelve cuántas creó (0 si ya estaban todas).
func ensure() -> int:
	var created = 0
	if not InputMap.has_action(base_action):
		InputMap.add_action(base_action)
		InputMap.action_add_event(base_action, _key_event(0))
		InputMap.action_add_event(base_action, _joy_event(0))
		created += 1
	for device in range(remap_end):
		var action = device_action(device)
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.5)
		InputMap.action_add_event(action, _key_event(0 if device == keyboard_device else device))
		InputMap.action_add_event(action, _joy_event(0 if device == gamepad_device else device))
		created += 1
	return created


func _key_event(device: int) -> InputEventKey:
	var event = InputEventKey.new()
	event.device = device
	event.scancode = key
	return event


func _joy_event(device: int) -> InputEventJoypadButton:
	var event = InputEventJoypadButton.new()
	event.device = device
	event.button_index = joy_button
	return event
