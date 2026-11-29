extends Reference

# "Donar" en las cajas de fin de oleada: el donante le pasa a otro jugador el ítem de la
# caja que está viendo. El receptor lo recibe como si lo hubiera tomado de una caja y el
# donante no cobra el oro de reciclaje. El host valida y aplica. Los clientes reciben el
# avance del donante por el estado de progresión de siempre y el ítem del receptor por
# item_box_item_added, el mismo mensaje de cuando alguien toma un ítem de su caja: cada
# cliente repite la toma y refresca el panel del receptor (after_item_added).
#
# Los controles, el destinatario elegido y los textos son los de shop_donate_actions.gd,
# que es quien crea y usa este módulo.

const Rules = preload("res://mods-unpacked/six666-BrotatoOnline/scripts/shop_donate_rules.gd")

const ACTION = "item_box_donate"
const HINT_META = "bo_crate_donate_hint"
const HINT_NODE_NAME = "BrotatoOnlineCrateDonateHint"
const HINT_REFRESH_MSEC = 150
# Marca en item_box_item_added de que el ítem llegó por una donación.
const DONATED_FLAG = "bo_donated"

var donate
var _hint_refresh_msec = {}


func is_action(action_type: String) -> bool:
	return action_type == ACTION


func is_screen_active(manager) -> bool:
	return manager._is_valid_progression_ui_visible(manager._find_progression_ui(false))


func _get_ui_and_container(manager, donor: int) -> Array:
	var ui = manager._find_progression_ui(false)
	if not manager._is_valid_progression_ui_visible(ui):
		return []
	var container = manager._get_progression_player_container(ui, donor)
	if not manager._is_live_ref(container) or not container.has_method("is_showing_item"):
		return []
	return [ui, container]


# --- Validación -------------------------------------------------------------------

# on_screen: el donante local tiene que estar viendo la caja (el carrusel del panel
# puede estar en el inventario o las stats). El host no lo exige para un jugador
# remoto: su copia del panel no sigue el carrusel del cliente.
func get_block_reason(manager, donor: int, receiver: int, container, on_screen: bool = true) -> String:
	if not Rules.is_valid_receiver(donor, receiver, RunData.get_player_count()):
		return Rules.REASON_NO_RECEIVER
	var item_data = container.get("_item_data") if manager._is_live_ref(container) else null
	var items_container = container.get("_items_container") if item_data != null else null
	var item_shown = items_container != null and (items_container.is_visible_in_tree() if on_screen else items_container.visible)
	var showing = item_shown and not bool(container.get("_button_pressed"))
	var crate = {"showing_item": showing, "needs_effect_choice": showing and container._needs_meca_effect_choice()}
	var reason = Rules.crate_block_reason(crate)
	if reason != Rules.ALLOWED:
		return reason
	if item_data is WeaponData:
		reason = Rules.weapon_block_reason(donate._describe_weapon(item_data), donate._describe_weapon_receiver(item_data, receiver))
		# Main._take_item_box_weapon no hace nada si el arma no entra: el ítem se perdería.
		if reason == Rules.ALLOWED and not RunData.can_take_weapon(item_data, receiver):
			return Rules.REASON_NO_WEAPON_SLOT
		return reason
	if item_data is ItemData:
		return Rules.item_block_reason(int(RunData.get_remaining_max_nb_item(item_data, receiver)))
	return Rules.REASON_UNSUPPORTED_ITEM


# --- Pedido del donante -------------------------------------------------------------

func try_donate(manager, donor: int, receiver: int) -> void:
	var pair = _get_ui_and_container(manager, donor)
	if pair.empty():
		return
	var container = pair[1]
	if get_block_reason(manager, donor, receiver, container) != Rules.ALLOWED:
		return
	var item_data = container._item_data
	var message = {
		"msg_type": "run_page_action_sync",
		"action_type": ACTION,
		"screen": "progression_item_box",
		"player_index": donor,
		"receiver_index": receiver,
		"item": manager._serialize_item_parent_identity_for_action(item_data),
		"item_id_hash": int(item_data.my_id_hash)
	}
	if not manager._is_online_session_active() or manager._is_game_host():
		apply(donor, message)
		return
	var visible = manager._build_progression_visible_option(donor, pair[0])
	if str(visible.get("mode", "")) != "item_box":
		return
	message["offer_id"] = str(container.get_meta("bo_box_offer", ""))
	message["state_key"] = manager._progression_state_key(visible)
	manager._queue_local_run_page_action(message)
	# Igual que Tomar/Reciclar en un cliente: se bloquea el panel hasta que el host responda.
	manager._mark_client_progression_button_pressed(donor)
	manager._client_reduce_local_progression_marker(donor, "item_box", 0)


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
	var item_data = container.get("_item_data")
	if item_data == null:
		return false
	var wanted_hash = int(message.get("item_id_hash", 0))
	if wanted_hash != 0 and int(item_data.my_id_hash) != wanted_hash:
		return false
	var online = manager._is_online_session_active()
	if online:
		var offer = manager._build_progression_visible_option(donor, ui)
		if str(offer.get("mode", "")) != "item_box":
			return false
		var offer_id = str(message.get("offer_id", ""))
		if offer_id != "" and offer_id != str(offer.get("offer_id", "")):
			return false
	var receiver = int(message.get("receiver_index", -1))
	if get_block_reason(manager, donor, receiver, container, false) != Rules.ALLOWED:
		return false
	var main = donate.get_tree().current_scene
	if not is_instance_valid(main) or not main.has_method("on_item_box_take_button_pressed"):
		return false
	# Antes de dar el ítem y de avanzar al donante, que cambia la caja que se ve.
	var item_state = manager._serialize_item_parent_data(item_data)
	var consumable_state = manager._serialize_item_parent_data(container.get("_consumable_data"))
	_give_to_receiver(manager, ui, main, container, item_data, receiver)
	_advance_donor(ui, container, donor)
	if online and manager._is_game_host():
		manager._mark_host_shop_run_data_dirty(receiver)
		_broadcast_receiver_take(manager, receiver, item_state, consumable_state)
	return true


# Antes iba el inventario completo del receptor (item_box_inventory_state). Ahora, como
# cuando toma un ítem de su propia caja, va solo ese ítem y cada cliente repite la toma;
# el inventario completo queda para un ítem que no se pueda repetir. Las diferencias que
# dejen los efectos al azar las corrige la sincronización al entrar a la tienda, porque
# el receptor quedó marcado como modificado.
func _broadcast_receiver_take(manager, receiver: int, item_state: Dictionary, consumable_state: Dictionary) -> void:
	if Rules.receiver_sync_mode(item_state) != Rules.RECEIVER_SYNC_REPLAY:
		manager._get_crate_inventory()._broadcast_host_inventory(receiver)
		return
	var message = {
		"msg_type": "run_page_action_sync",
		"action_type": "item_box_item_added",
		"screen": "progression_item_box",
		"player_index": receiver,
		"item": item_state,
		"item_id_hash": int(item_state.get("my_id_hash", 0)),
		"consumable": consumable_state
	}
	message[DONATED_FLAG] = true
	manager._queue_local_run_page_action(message)


# En los clientes, después de que item_box_item_added repitió la toma del receptor: el
# mismo refresco que hace el host en _give_to_receiver. Las tomas normales no lo
# necesitan porque el estado de la caja siguiente ya refresca el panel.
func after_item_added(manager, receiver: int, message: Dictionary) -> void:
	if manager._is_game_host() or not bool(message.get(DONATED_FLAG, false)):
		return
	var ui = manager._find_progression_ui()
	if not manager._is_live_ref(ui):
		return
	LinkedStats.reset_player(receiver)
	if ui.has_method("_update_player_stats"):
		ui._update_player_stats(receiver)
	var container = manager._get_progression_player_container(ui, receiver)
	if manager._is_live_ref(container):
		container.update_inventory()
		container.refresh_take_button()
	var item_state = message.get("item", {})
	if typeof(item_state) == TYPE_DICTIONARY and str(item_state.get("type", "")) == "weapon" and ui.has_method("_refresh_weapons_inventory"):
		ui._refresh_weapons_inventory(receiver)


func _give_to_receiver(manager, ui: Node, main: Node, container, item_data, receiver: int) -> void:
	# Lo mismo que hacen Main y UpgradesUI._on_take_button_pressed cuando el receptor toma
	# un ítem de su propia caja, sin avanzar sus cajas.
	var reward = UpgradesUI.ConsumableToProcess.new()
	reward.player_index = receiver
	reward.consumable_data = container.get("_consumable_data")
	main.on_item_box_take_button_pressed(item_data, reward)
	LinkedStats.reset_player(receiver)
	ui._update_player_stats(receiver)
	# Un ítem con límite puede dejar sin lugar a los ítems extra que el receptor tenía en cola.
	ui._recheck_extra_items(receiver)
	var receiver_container = manager._get_progression_player_container(ui, receiver)
	if manager._is_live_ref(receiver_container):
		receiver_container.update_inventory()
		receiver_container.refresh_take_button()
	if item_data is WeaponData and ui.has_method("_refresh_weapons_inventory"):
		ui._refresh_weapons_inventory(receiver)


func _advance_donor(ui: Node, container, donor: int) -> void:
	# Mismo recorrido que Reciclar (UpgradesUIPlayerContainer._on_DiscardButton_pressed y
	# UpgradesUI._on_discard_button_pressed) pero sin emitir item_discard_button_pressed:
	# esa señal es la que hace que Main le pague el reciclaje al donante.
	container._button_pressed = true
	container._button_delay_timer.start()
	var things = container.get("_things_to_process_container")
	var consumable_data = container.get("_consumable_data")
	if things != null and consumable_data != null:
		things.consumables.remove_element(consumable_data)
	ui._player_is_choosing[donor] = false
	var consumable = ui._showing_option[donor]
	LinkedStats.reset_player(donor)
	ui._update_player_stats(donor)
	ui._recheck_extra_items(donor)
	if not ui._extra_items_to_process[donor]:
		ui.emit_signal("consumable_selected", consumable)
		ui._showing_option[donor] = null
	if not ui._show_next_player_options():
		ui.emit_signal("options_processed")


# --- Aviso en el panel de la caja -------------------------------------------------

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
	var reason = get_block_reason(manager, donor, receiver, container)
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


func _get_or_create_hint(container):
	if container.has_meta(HINT_META):
		var existing = container.get_meta(HINT_META)
		if is_instance_valid(existing):
			return existing
	var box = donate.create_hint(container.get("_ban_button"), HINT_NODE_NAME)
	if box != null:
		container.set_meta(HINT_META, box)
	return box
