extends Reference

# "Donar" en las mejoras de subida de nivel: el donante le pasa a otro jugador la mejora
# que tiene enfocada. El receptor suma la mejora como si la hubiera elegido él
# (RunData.add_upgrade) y el donante pasa a lo siguiente sin recibirla. El host valida y
# aplica, igual que con Elegir. Como pasa con las mejoras normales, los clientes ven el
# avance del donante por el estado de progresión de siempre y los stats de los dos
# jugadores les llegan con la sincronización de la tienda (quedan marcados como
# modificados); en la oleada manda el host.
#
# Los controles, el destinatario elegido y los textos son los de shop_donate_actions.gd,
# que es quien crea y usa este módulo.

const Rules = preload("res://mods-unpacked/six666-BrotatoOnline/scripts/shop_donate_rules.gd")

const ACTION = "upgrade_donate"
const HINT_META = "bo_upgrade_donate_hint"
const HINT_NODE_NAME = "BrotatoOnlineUpgradeDonateHint"
const HINT_REFRESH_MSEC = 150

var donate
var _hint_refresh_msec = {}


func is_action(action_type: String) -> bool:
	return action_type == ACTION


func _get_ui_and_container(manager, donor: int) -> Array:
	var ui = manager._find_progression_ui(false)
	if not manager._is_valid_progression_ui_visible(ui):
		return []
	var container = manager._get_progression_player_container(ui, donor)
	if not manager._is_live_ref(container) or not container.has_method("_get_upgrade_uis"):
		return []
	return [ui, container]


# on_screen: el panel de mejoras tiene que verse en esta máquina. El host no lo exige
# para un jugador remoto: alcanza con que su copia del panel tenga las mejoras activas.
func _describe_page(manager, container, focused_index: int, on_screen: bool) -> Dictionary:
	var upgrades_container = container.get("_upgrades_container")
	var showing = upgrades_container != null and (upgrades_container.is_visible_in_tree() if on_screen else upgrades_container.visible)
	return {
		"showing_upgrades": showing,
		"button_pressed": bool(container.get("_button_pressed")),
		"focused_index": focused_index
	}


func _get_focused_index(manager, container, donor: int) -> int:
	return Rules.upgrade_index_from_target(manager._get_current_progression_focus_target(container, donor))


func get_block_reason(manager, donor: int, receiver: int, container, focused_index: int, on_screen: bool = true) -> String:
	if not Rules.is_valid_receiver(donor, receiver, RunData.get_player_count()):
		return Rules.REASON_NO_RECEIVER
	return Rules.upgrade_block_reason(_describe_page(manager, container, focused_index, on_screen))


# --- Pedido del donante -------------------------------------------------------------

func try_donate(manager, donor: int, receiver: int) -> void:
	var pair = _get_ui_and_container(manager, donor)
	if pair.empty():
		return
	var container = pair[1]
	var focused_index = _get_focused_index(manager, container, donor)
	if get_block_reason(manager, donor, receiver, container, focused_index) != Rules.ALLOWED:
		return
	var target = Rules.UPGRADE_TARGET_PREFIX + str(focused_index)
	var upgrade_data = manager._get_upgrade_data_for_progression_target(container, target)
	if upgrade_data == null:
		return
	var message = {
		"msg_type": "run_page_action_sync",
		"action_type": ACTION,
		"screen": "progression_upgrade",
		"player_index": donor,
		"receiver_index": receiver,
		"target": target,
		"upgrade_index": focused_index,
		"upgrade_id_hash": int(manager._safe_get(upgrade_data, "upgrade_id_hash", manager._safe_get(upgrade_data, "my_id_hash", 0))),
		"item_id_hash": int(manager._safe_get(upgrade_data, "my_id_hash", 0))
	}
	if not manager._is_online_session_active() or manager._is_game_host():
		apply(donor, message)
		return
	var visible = manager._build_progression_visible_option(donor, pair[0])
	if str(visible.get("mode", "")) != "upgrade":
		return
	message["level"] = int(visible.get("level", 0))
	message["state_key"] = manager._progression_state_key(visible)
	manager._queue_local_run_page_action(message)
	# Igual que Elegir en un cliente: se bloquea el panel hasta que el host responda.
	manager._mark_client_progression_button_pressed(donor)
	manager._client_reduce_local_progression_marker(donor, "upgrade", int(visible.get("level", 0)))


# --- Aplicación (host o coop local) -----------------------------------------------

func apply(donor: int, message: Dictionary) -> bool:
	var manager = donate._get_manager()
	if manager == null:
		return false
	var pair = _get_ui_and_container(manager, donor)
	if pair.empty():
		return false
	var ui = pair[0]
	var container = pair[1]
	var receiver = int(message.get("receiver_index", -1))
	var focused_index = int(message.get("upgrade_index", -1))
	if get_block_reason(manager, donor, receiver, container, focused_index, false) != Rules.ALLOWED:
		return false
	# Busca por hash entre las mejoras visibles, como Elegir: si el panel ya cambió de
	# nivel, la mejora pedida no está y no se aplica nada.
	var upgrade_data = manager._get_upgrade_data_from_select_action(container, message)
	if upgrade_data == null:
		return false
	var wanted_hash = int(message.get("upgrade_id_hash", 0))
	if wanted_hash != 0 and int(manager._safe_get(upgrade_data, "upgrade_id_hash", 0)) != wanted_hash and int(manager._safe_get(upgrade_data, "my_id_hash", 0)) != int(message.get("item_id_hash", 0)):
		return false
	_give_to_receiver(manager, ui, upgrade_data, receiver)
	_advance_donor(ui, container, donor)
	if manager._is_online_session_active() and manager._is_game_host():
		manager._mark_host_shop_run_data_dirty(receiver)
		manager._mark_host_shop_run_data_dirty(donor)
	return true


func _give_to_receiver(manager, ui: Node, upgrade_data, receiver: int) -> void:
	# Lo mismo que Main.on_upgrade_selected cuando el receptor elige una mejora propia.
	RunData.add_upgrade(upgrade_data, receiver)
	LinkedStats.reset_player(receiver)
	ui._update_player_stats(receiver)
	var receiver_container = manager._get_progression_player_container(ui, receiver)
	if manager._is_live_ref(receiver_container) and receiver_container.has_method("update_stats"):
		receiver_container.update_stats()


func _advance_donor(ui: Node, container, donor: int) -> void:
	# Mismo recorrido que Elegir (UpgradesUIPlayerContainer._on_choose_button_pressed y
	# UpgradesUI._on_choose_button_pressed) pero sin emitir upgrade_selected: esa señal es
	# la que hace que Main le sume la mejora al donante.
	container._button_pressed = true
	container._button_delay_timer.start()
	var things = container.get("_things_to_process_container")
	if things != null:
		things.upgrades.remove_element(container.get("_level"))
	ui._player_is_choosing[donor] = false
	LinkedStats.reset_player(donor)
	ui._update_player_stats(donor)
	if not ui._show_next_player_options():
		ui.emit_signal("options_processed")


# --- Aviso en el panel de mejoras -------------------------------------------------

func refresh_hint(manager, donor: int, receiver: int, force: bool = false) -> void:
	var now = OS.get_ticks_msec()
	if not force and now - int(_hint_refresh_msec.get(donor, -HINT_REFRESH_MSEC)) < HINT_REFRESH_MSEC:
		return
	_hint_refresh_msec[donor] = now
	var pair = _get_ui_and_container(manager, donor)
	if pair.empty():
		return
	var container = pair[1]
	var box = _get_or_create_hint(container)
	if box == null:
		return
	var reason = get_block_reason(manager, donor, receiver, container, _get_focused_index(manager, container, donor))
	if reason == Rules.REASON_INACTIVE_ITEM or reason == Rules.REASON_NO_RECEIVER:
		donate.hide_hint_box(box)
		return
	donate.show_hint_state(box, donor, donate.build_hint_state(manager, donor, receiver, reason))


func get_hint_box(manager, donor: int):
	var pair = _get_ui_and_container(manager, donor)
	if pair.empty() or not pair[1].has_meta(HINT_META):
		return null
	var box = pair[1].get_meta(HINT_META)
	return box if is_instance_valid(box) else null


# ¿El panel del donante está mostrando mejoras (y no una caja)? Decide a qué módulo
# van la tecla y la barra del aviso.
func is_showing_upgrades(manager, donor: int) -> bool:
	var pair = _get_ui_and_container(manager, donor)
	if pair.empty():
		return false
	var upgrades_container = pair[1].get("_upgrades_container")
	return upgrades_container != null and upgrades_container.is_visible_in_tree()


func _get_or_create_hint(container):
	if container.has_meta(HINT_META):
		var existing = container.get_meta(HINT_META)
		if is_instance_valid(existing):
			return existing
	# Debajo de Rerollear, que está dentro del contenedor de mejoras: el aviso se oculta
	# solo cuando el panel pasa a mostrar una caja.
	var box = donate.create_hint(container.get("_reroll_button"), HINT_NODE_NAME)
	if box != null:
		container.set_meta(HINT_META, box)
	return box
