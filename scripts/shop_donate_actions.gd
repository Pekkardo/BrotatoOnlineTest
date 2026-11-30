extends Node

# "Donar" en la tienda: un jugador paga un ítem de su propia tienda y se lo entrega a
# otro jugador. El host valida y aplica la compra con la lógica del juego (cobra al
# donante, equipa al receptor) y reenvía a todos el estado de los dos jugadores por el
# mismo circuito de acciones de tienda de menu_sync_manager.gd. Sin sesión online
# funciona igual en el coop local. Las cajas de fin de oleada están en
# crate_donate_actions.gd y las mejoras de subida de nivel en upgrade_donate_actions.gd;
# los dos usan los mismos controles y textos.
#
# Controles: mantener G (teclado) o Select/Back (mando) sobre un ítem de la tienda
# propia, con una caja abierta o sobre una mejora de nivel, la dona. Con 3 o 4 jugadores, un toque corto cambia
# el destinatario.
#
# Cada jugador puede apagar sus donaciones por pantalla (donate_settings.gd) desde el
# menú "Ajustes de mods" de We Share Everything: este nodo es el que aporta la sección.

const Rules = preload("res://mods-unpacked/six666-BrotatoOnline/scripts/shop_donate_rules.gd")
const CrateDonate = preload("res://mods-unpacked/six666-BrotatoOnline/scripts/crate_donate_actions.gd")
const UpgradeDonate = preload("res://mods-unpacked/six666-BrotatoOnline/scripts/upgrade_donate_actions.gd")
const DonateHint = preload("res://mods-unpacked/six666-BrotatoOnline/scripts/donate_hint.gd")
const DonateInput = preload("res://mods-unpacked/six666-BrotatoOnline/scripts/donate_input.gd")
const DonateSettings = preload("res://mods-unpacked/six666-BrotatoOnline/scripts/donate_settings.gd")

const ACTION = "shop_donate"
const RECEIVE_DELTA = "shop_donate_receive"
const INPUT_ACTION = "bo_donate"
const DONATE_KEY = KEY_G
const DONATE_JOY_BUTTON = JOY_SELECT
const HOLD_MSEC = 700
const HINT_META = "bo_donate_hint"
const HINT_NODE_NAME = "BrotatoOnlineDonateHint"
const SETTINGS_PATH = "user://be_my_saviour.cfg"
const SETTINGS_SECTION = "donate"
# Grupo del menú "Ajustes de mods" de We Share Everything (mod_settings_rules.gd).
const SETTINGS_PROVIDER_GROUP = "mod_settings_provider"

var _chosen_receiver = {}
var _press_state = {}
var _hold_bar = {}
var _input_created = false
var _crate = CrateDonate.new()
var _upgrade = UpgradeDonate.new()
var _hint = DonateHint.new()
var _donate_input = DonateInput.new()
var _settings = DonateSettings.defaults()


func _ready() -> void:
	_load_settings()
	add_to_group(SETTINGS_PROVIDER_GROUP)
	_crate.donate = self
	_upgrade.donate = self
	_hint.input_action = INPUT_ACTION
	_hint.key_text = OS.get_scancode_string(DONATE_KEY)
	_donate_input.base_action = INPUT_ACTION
	_donate_input.key = DONATE_KEY
	_donate_input.joy_button = DONATE_JOY_BUTTON
	_donate_input.remap_end = CoopService.REMAP_END
	_donate_input.keyboard_device = CoopService.KEYBOARD_REMAPPED_DEVICE_ID
	_donate_input.gamepad_device = CoopService.GAMEPAD_REMAPPED_DEVICE_ID


func is_action(action_type: String) -> bool:
	return action_type == ACTION


func get_crate_actions():
	return _crate


func get_upgrade_actions():
	return _upgrade


# En la pantalla de progresión el mismo panel muestra mejoras o cajas: la tecla y la
# barra van al módulo de lo que se ve.
func _get_progression_actions(manager, donor: int):
	return _upgrade if _upgrade.is_showing_upgrades(manager, donor) else _crate


func _refresh_progression_hints(manager, donor: int, force: bool = false) -> void:
	# Los dos: cada aviso se oculta solo cuando su página no está activa, o si el
	# jugador apagó Donar ahí.
	for module in [_crate, _upgrade]:
		if is_context_enabled(_context_of(module)):
			module.refresh_hint(manager, donor, _get_receiver(donor), force)
		else:
			var box = module.get_hint_box(manager, donor)
			if box != null:
				hide_hint_box(box)


func _context_of(module) -> String:
	return DonateSettings.CONTEXT_UPGRADE if module == _upgrade else DonateSettings.CONTEXT_CRATE


# --- Ajustes ------------------------------------------------------------------------

func is_context_enabled(context: String) -> bool:
	return DonateSettings.is_enabled(_settings, context)


# Contrato del menú "Ajustes de mods" de We Share Everything.
func get_settings_section(_locale: String) -> Dictionary:
	return DonateSettings.section(_settings, {
		"title": _tr("BO_SETTINGS_TITLE"),
		"description": _tr("BO_SETTINGS_DESCRIPTION"),
		"shop": _tr("BO_SETTINGS_DONATE_SHOP"),
		"crate": _tr("BO_SETTINGS_DONATE_CRATE"),
		"upgrade": _tr("BO_SETTINGS_DONATE_UPGRADE"),
		"note": _tr("BO_SETTINGS_NOTE")
	})


func set_setting(key: String, value) -> void:
	var updated = DonateSettings.set_value(_settings, key, value)
	if updated.hash() == _settings.hash():
		return
	_settings = updated
	_save_settings()


func _load_settings() -> void:
	var file = ConfigFile.new()
	if file.load(SETTINGS_PATH) != OK:
		_settings = DonateSettings.defaults()
		return
	var raw = {}
	for context in DonateSettings.CONTEXTS:
		raw[context] = file.get_value(SETTINGS_SECTION, context, true)
	_settings = DonateSettings.parse(raw)


func _save_settings() -> void:
	var file = ConfigFile.new()
	for context in DonateSettings.CONTEXTS:
		file.set_value(SETTINGS_SECTION, context, _settings[context])
	var err = file.save(SETTINGS_PATH)
	if err != OK:
		push_warning("[BrotatoOnlineDonate] no se pudieron guardar los ajustes de Donar (error %d)" % err)


func _process(_delta: float) -> void:
	var manager = _get_manager()
	if manager == null:
		return
	var scene = get_tree().current_scene
	var on_shop = manager._is_valid_shop_node(scene)
	if on_shop and not is_context_enabled(DonateSettings.CONTEXT_SHOP):
		_press_state.clear()
		_hold_bar.clear()
		return
	if RunData.get_player_count() < 2 or not (on_shop or _crate.is_screen_active(manager)):
		_press_state.clear()
		_hold_bar.clear()
		return
	_ensure_input_actions()
	for donor in _get_local_donor_indices(manager):
		var index = int(donor)
		if not on_shop:
			_refresh_progression_hints(manager, index)
			if not is_context_enabled(_context_of(_get_progression_actions(manager, index))):
				_press_state.erase(index)
				_hold_bar.erase(index)
				continue
		_poll_donor_input(manager, scene, index, on_shop)
		_update_hold_bar(manager, scene, index, on_shop)


# La barra del aviso solo se toca mientras se mantiene la tecla y al soltarla.
func _update_hold_bar(manager, scene: Node, donor: int, on_shop: bool) -> void:
	var progress = get_hold_progress(donor)
	if progress <= 0.0 and float(_hold_bar.get(donor, 0.0)) <= 0.0:
		return
	_hold_bar[donor] = progress
	_hint.set_progress(_get_hint_box(manager, scene, donor, on_shop), progress)


# Cuánto se mantuvo apretada la tecla, para la barra del aviso (0 si no se está donando).
func get_hold_progress(donor: int) -> float:
	var state = _press_state.get(donor, null)
	if state == null or bool(state["fired"]):
		return 0.0
	return Rules.hold_progress(OS.get_ticks_msec() - int(state["start_msec"]), HOLD_MSEC)


func _get_hint_box(manager, scene: Node, donor: int, on_shop: bool):
	if not on_shop:
		return _get_progression_actions(manager, donor).get_hint_box(manager, donor)
	var popup = scene._get_item_popup(donor) if scene.has_method("_get_item_popup") else null
	if not manager._is_live_ref(popup) or not popup.has_meta(HINT_META):
		return null
	var box = popup.get_meta(HINT_META)
	return box if is_instance_valid(box) else null


# Se revisa en cada cuadro: el juego borra las acciones del mod cuando reconstruye el
# InputMap (ver donate_input.gd).
func _ensure_input_actions() -> void:
	var created = _donate_input.ensure()
	if created > 0 and _input_created:
		print("[BrotatoOnlineDonate] el juego reconstruyó las teclas: se volvieron a crear %d acciones de Donar" % created)
	_input_created = true


func _poll_donor_input(manager, scene: Node, donor: int, on_shop: bool) -> void:
	var device = int(CoopService.get_remapped_player_device(donor))
	var pressed = device >= 0 and Input.is_action_pressed(_donate_input.device_action(device)) and not _is_input_blocked(manager, scene)
	var state = _press_state.get(donor, null)
	if pressed:
		if state == null:
			_press_state[donor] = {"start_msec": OS.get_ticks_msec(), "fired": false}
		elif not bool(state["fired"]) and OS.get_ticks_msec() - int(state["start_msec"]) >= HOLD_MSEC:
			state["fired"] = true
			if on_shop:
				_try_donate_focused(manager, scene, donor)
			else:
				_get_progression_actions(manager, donor).try_donate(manager, donor, _get_receiver(donor))
		return
	if state != null:
		_press_state.erase(donor)
		if not bool(state["fired"]):
			_cycle_receiver(manager, scene, donor, on_shop)


# La tienda y la escena de la partida (donde están las cajas) tienen su menú de pausa
# en _pause_menu.
func _is_input_blocked(manager, scene: Node) -> bool:
	var pause_menu = manager._safe_get(scene, "_pause_menu", null)
	return manager._is_live_ref(pause_menu) and pause_menu.is_visible_in_tree()


func _try_donate_focused(manager, shop: Node, donor: int) -> void:
	var shop_item = manager._get_focused_shop_item_node(shop, donor)
	if not manager._is_live_ref(shop_item):
		return
	var receiver = _get_receiver(donor)
	if get_block_reason(manager, donor, receiver, shop_item) != Rules.ALLOWED:
		_refresh_focused_hint(manager, shop, donor)
		return
	var message = manager._build_client_shop_item_action(ACTION, shop_item, donor)
	message["receiver_index"] = receiver
	if not manager._is_online_session_active():
		apply(donor, message)
		return
	manager._submit_local_shop_action(message, donor, "donate")


func _cycle_receiver(manager, scene: Node, donor: int, on_shop: bool) -> void:
	var player_count = RunData.get_player_count()
	if player_count <= 2:
		return
	_chosen_receiver[donor] = Rules.next_receiver(donor, _get_receiver(donor), player_count)
	if on_shop:
		_refresh_focused_hint(manager, scene, donor)
	else:
		_refresh_progression_hints(manager, donor, true)


func _get_receiver(donor: int) -> int:
	return Rules.resolve_receiver(donor, int(_chosen_receiver.get(donor, -1)), RunData.get_player_count())


func _get_local_donor_indices(manager) -> Array:
	if not manager._is_online_session_active():
		return range(RunData.get_player_count())
	if manager._is_game_host():
		return manager._get_host_local_player_indices()
	var index = int(manager._get_local_client_player_index())
	return [index] if index >= 0 else []


# --- Validación -------------------------------------------------------------------

func get_block_reason(manager, donor: int, receiver: int, shop_item) -> String:
	if not Rules.is_valid_receiver(donor, receiver, RunData.get_player_count()):
		return Rules.REASON_NO_RECEIVER
	if not manager._is_live_ref(shop_item) or shop_item.item_data == null:
		return Rules.REASON_INACTIVE_ITEM
	var item_data = shop_item.item_data
	var offer = {"active": bool(shop_item.active), "price": int(shop_item.value), "is_meca": bool(item_data.is_meca)}
	var reason = Rules.offer_block_reason(offer, int(RunData.get_player_currency(donor)))
	if reason != Rules.ALLOWED:
		return reason
	if item_data is WeaponData:
		return Rules.weapon_block_reason(_describe_weapon(item_data), _describe_weapon_receiver(item_data, receiver))
	if item_data is ItemData:
		return Rules.item_block_reason(int(RunData.get_remaining_max_nb_item(item_data, receiver)))
	return Rules.REASON_UNSUPPORTED_ITEM


func _describe_weapon(weapon) -> Dictionary:
	var upgrades_into = weapon.upgrades_into
	return {
		"tier": int(weapon.tier),
		"is_melee": weapon.type == WeaponType.MELEE,
		"is_ranged": weapon.type == WeaponType.RANGED,
		"upgrades_into_tier": int(upgrades_into.tier) if upgrades_into != null else -1
	}


func _describe_weapon_receiver(weapon, receiver: int) -> Dictionary:
	return {
		"min_tier": int(RunData.get_player_effect(Keys.min_weapon_tier_hash, receiver)),
		"max_tier": int(RunData.get_player_effect(Keys.max_weapon_tier_hash, receiver)),
		"no_melee": bool(RunData.get_player_effect_bool(Keys.no_melee_weapons_hash, receiver)),
		"no_ranged": bool(RunData.get_player_effect_bool(Keys.no_ranged_weapons_hash, receiver)),
		"no_duplicates": bool(RunData.get_player_effect_bool(Keys.no_duplicate_weapons_hash, receiver)),
		"lock_current": bool(RunData.get_player_effect_bool(Keys.lock_current_weapons_hash, receiver)),
		"slot_available": bool(RunData.has_weapon_slot_available(weapon, receiver)),
		"has_combine_candidate": RunData.get_combine_candidates(weapon, receiver).size() > 0,
		"has_weapon_family": RunData.get_unique_weapon_ids(receiver).has(weapon.weapon_id)
	}


# --- Aplicación (host o coop local) -----------------------------------------------

func apply(donor: int, message: Dictionary) -> bool:
	var manager = _get_manager()
	if manager == null:
		return false
	var shop = manager._find_shop_node()
	if not manager._is_valid_shop_node(shop):
		return false
	var receiver = int(message.get("receiver_index", -1))
	var shop_item = manager._get_shop_item_for_action(shop, donor, message)
	if get_block_reason(manager, donor, receiver, shop_item) != Rules.ALLOWED:
		return false
	var item_data = shop_item.item_data
	message["resolved_shop_index"] = manager._get_shop_item_index(shop_item, donor)
	# Serialización completa, como en la compra normal: los ítems malditos o con efectos
	# cambiados en la partida viajan con sus datos y el receptor no los recibe como base.
	message["resolved_item"] = manager._serialize_item_parent_data(item_data)
	_charge_donor(shop, shop_item, donor)
	_give_to_receiver(shop, item_data, receiver)
	shop_item.deactivate()
	shop._update_stats(donor)
	var donor_container = shop._get_shop_items_container(donor)
	if manager._is_live_ref(donor_container):
		donor_container.update_buttons_color()
	manager._mark_host_shop_run_data_dirty(donor)
	manager._mark_host_shop_run_data_dirty(receiver)
	return true


func _charge_donor(shop: Node, shop_item, donor: int) -> void:
	# Igual que la compra normal: la oferta sale de la tienda del donante y se cobra su precio.
	_forget_offer(shop, donor, str(shop_item.item_data.my_id))
	RunData.remove_currency(int(shop_item.value), donor)


func _give_to_receiver(shop: Node, item_data, receiver: int) -> void:
	# Mismos efectos que la compra normal, pero sobre el receptor.
	var reroll_price_before = int(RunData.get_player_effect(Keys.reroll_price_hash, receiver))
	if item_data is WeaponData:
		shop.buy_weapon(item_data, receiver)
	else:
		shop.buy_item(item_data, receiver)
	shop._update_stats(receiver)
	shop._get_shop_items_container(receiver).reload_shop_items()
	if item_data.my_id_hash == Keys.item_hourglass_hash:
		shop.update_next_wave_ui()
	if item_data.my_id_hash == Keys.item_cybernetic_arm_hash:
		shop._get_gear_container(receiver).set_weapons_data(RunData.get_player_weapons(receiver))
	var reroll_price_after = int(RunData.get_player_effect(Keys.reroll_price_hash, receiver))
	if int(shop._reroll_price[receiver]) > 0 and reroll_price_after < reroll_price_before:
		var result = ItemService.get_reroll_price(RunData.current_wave, shop._paid_reroll_count[receiver], receiver)
		shop._reroll_price[receiver] = result[0]
		shop._reroll_discount[receiver] = result[1]
	var total_free_rerolls = int(RunData.get_player_effect(Keys.free_rerolls_hash, receiver))
	if total_free_rerolls > int(shop._initial_free_rerolls[receiver]):
		shop._free_rerolls[receiver] += total_free_rerolls - int(shop._initial_free_rerolls[receiver])
		shop._initial_free_rerolls[receiver] = total_free_rerolls
	shop._refresh_bonus_free_reroll(receiver)
	shop.set_reroll_button_price(receiver)


func _forget_offer(shop: Node, player_index: int, item_id: String) -> void:
	var offers = shop._shop_items[player_index]
	for offer in offers:
		if str(offer[0].my_id) == item_id:
			offers.erase(offer)
			return


# Estado que el host reenvía a todos: el del donante (oro y casillero vacío) y el del
# receptor (el ítem que recibió, como en una compra). session_manager.gd convierte
# all_player_states en host_states_after y los clientes aplican cada uno por su
# player_index.
func build_result_state(donor: int, message: Dictionary, applied: bool) -> Dictionary:
	var manager = _get_manager()
	var shop = manager._find_shop_node() if manager != null else null
	if manager == null or not manager._is_valid_shop_node(shop):
		return {}
	if not applied:
		var correction = manager._build_shop_player_state(donor, shop, true)
		correction["full_snapshot"] = true
		correction["delta_action"] = ACTION
		correction["host_applied"] = false
		return correction
	var donor_state = {"mode": "shop", "shop_delta": true, "delta_action": ACTION, "host_applied": true, "player_index": donor}
	manager._append_shop_scalar_state(donor_state, shop, donor)
	var slot_index = int(message.get("resolved_shop_index", message.get("shop_index", -1)))
	donor_state["shop_items"] = manager._build_shop_slot_entries_for_player(shop, donor, slot_index)
	donor_state["shop_items_full"] = false
	donor_state["donated_item"] = message.get("resolved_item", {})
	if RunData.get_player_effects(donor)[Keys.hp_shop_hash]:
		# Los personajes que pagan con vida máxima cambian sus stats al donar.
		manager._append_forced_shop_run_data_repair_to_delta_state(donor_state, donor, ACTION)
	var receiver = int(message.get("receiver_index", -1))
	var receiver_state = {"mode": "shop", "shop_delta": true, "delta_action": RECEIVE_DELTA, "host_applied": true, "player_index": receiver, "donor_index": donor}
	manager._append_shop_scalar_state(receiver_state, shop, receiver)
	var donated_item = message.get("resolved_item", {})
	if Rules.receiver_sync_mode(donated_item) == Rules.RECEIVER_SYNC_REPLAY:
		# Solo el ítem: cada cliente repite la compra del receptor (apply_client_state).
		# Antes iba su inventario completo, 40-50 KB por donación.
		receiver_state["donated_item"] = donated_item
	else:
		manager._append_forced_shop_run_data_repair_to_delta_state(receiver_state, receiver, ACTION)
	var result = donor_state.duplicate(true)
	result["all_player_states"] = [donor_state, receiver_state]
	return result


# Se llama en los clientes después de aplicar cada estado de tienda del host.
func apply_client_state(shop: Node, state: Dictionary) -> void:
	var delta = str(state.get("delta_action", ""))
	if delta != ACTION and delta != RECEIVE_DELTA:
		return
	var manager = _get_manager()
	if manager == null or manager._is_game_host() or not bool(state.get("host_applied", false)):
		return
	var index = int(state.get("player_index", -1))
	if index < 0 or index >= RunData.get_player_count():
		return
	if delta == ACTION:
		var donated = state.get("donated_item", {})
		if typeof(donated) == TYPE_DICTIONARY:
			_forget_offer(shop, index, str(donated.get("my_id", "")))
	else:
		_replay_receiver_purchase(manager, shop, index, state)
		LinkedStats.reset_player(index)
		var container = shop._get_shop_items_container(index)
		if manager._is_live_ref(container):
			container.reload_shop_items()
	shop._update_stats(index)


# Igual que las compras del mod: el cliente aplica la compra con las funciones del juego
# (ítems duplicados, efectos al comprar, inventario en pantalla) en lugar de recibir el
# inventario entero. Si el resultado difiere del host, la sincronización periódica de la
# tienda lo corrige porque el host marcó al receptor como modificado.
func _replay_receiver_purchase(manager, shop: Node, receiver: int, state: Dictionary) -> void:
	var item_state = state.get("donated_item", {})
	if typeof(item_state) != TYPE_DICTIONARY or Rules.receiver_sync_mode(item_state) != Rules.RECEIVER_SYNC_REPLAY:
		return
	var item_data = manager._resolve_item_parent_data(item_state)
	if item_data == null:
		return
	# El ítem resuelto puede ser el recurso compartido del juego: no hay que modificarlo.
	if item_data.has_method("duplicate"):
		item_data = item_data.duplicate()
	_give_to_receiver(shop, item_data, receiver)


# --- Aviso en el popup del ítem ---------------------------------------------------

func refresh_hint(popup, shop_item) -> void:
	var box = _get_or_create_hint(popup)
	if box == null:
		return
	var manager = _get_manager()
	var donor = int(popup.player_index)
	if manager == null or RunData.get_player_count() < 2 or not _get_local_donor_indices(manager).has(donor) or not is_context_enabled(DonateSettings.CONTEXT_SHOP):
		_hint.hide_box(box)
		return
	var receiver = _get_receiver(donor)
	var reason = get_block_reason(manager, donor, receiver, shop_item)
	if reason == Rules.REASON_INACTIVE_ITEM or reason == Rules.REASON_NO_RECEIVER:
		_hint.hide_box(box)
		return
	show_hint_state(box, donor, build_hint_state(manager, donor, receiver, reason))


func hide_hint(popup) -> void:
	if popup.has_meta(HINT_META):
		_hint.hide_box(popup.get_meta(HINT_META))


func _refresh_focused_hint(manager, shop: Node, donor: int) -> void:
	var popup = shop._get_item_popup(donor)
	var shop_item = manager._get_focused_shop_item_node(shop, donor)
	if manager._is_live_ref(popup) and manager._is_live_ref(shop_item):
		refresh_hint(popup, shop_item)


func _get_or_create_hint(popup):
	if popup.has_meta(HINT_META):
		var existing = popup.get_meta(HINT_META)
		if is_instance_valid(existing):
			return existing
	var box = create_hint(popup.get("_coop_dismantle_hint"), HINT_NODE_NAME)
	if box != null:
		popup.set_meta(HINT_META, box)
	return box


# Aviso con la escena de avisos del juego (donate_hint.gd); también lo usan las cajas.
func create_hint(anchor, node_name: String):
	return _hint.create(anchor, node_name)


func show_hint_state(box, donor: int, state: Dictionary) -> void:
	_hint.show_state(box, donor, state)


func hide_hint_box(box) -> void:
	_hint.hide_box(box)


# Textos del aviso; {key} queda para el ícono de la tecla.
func build_hint_state(manager, donor: int, receiver: int, reason: String) -> Dictionary:
	var receiver_name = _get_player_label(manager, receiver)
	var state = {
		"allowed": reason == Rules.ALLOWED,
		"hold": _tr("BO_DONATE_HINT_HOLD").format({"name": receiver_name}),
		"blocked": "",
		"cycle": "",
		"fallback_key": _get_input_label(donor)
	}
	if reason != Rules.ALLOWED:
		state["blocked"] = _tr("BO_DONATE_HINT_BLOCKED").format({"name": receiver_name, "reason": _tr("BO_DONATE_REASON_" + reason.to_upper())})
	if RunData.get_player_count() > 2:
		state["cycle"] = _tr("BO_DONATE_HINT_CYCLE")
	return state


func _get_input_label(donor: int) -> String:
	if int(CoopService.get_remapped_player_device(donor)) == CoopService.KEYBOARD_REMAPPED_DEVICE_ID:
		return "[" + OS.get_scancode_string(DONATE_KEY) + "]"
	return "[" + _tr("BO_DONATE_KEY_GAMEPAD") + "]"


func _get_player_label(manager, index: int) -> String:
	var display_name = ""
	var slot_manager = manager._get_slot_manager()
	var session = manager._get_session_manager()
	if slot_manager != null and slot_manager.has_method("get_remote_steam_id") and session != null and session.has_method("get_peer_display_name"):
		var peer = str(slot_manager.get_remote_steam_id(index))
		if peer != "":
			display_name = str(session.get_peer_display_name(peer)).strip_edges()
	if display_name != "":
		return display_name
	return _tr("BO_DONATE_PLAYER").format({"n": index + 1})


func _tr(key: String) -> String:
	var parent = get_parent()
	var i18n = parent.get_node_or_null("BrotatoOnlineI18n") if parent != null else null
	if i18n != null and i18n.has_method("get_text"):
		return str(i18n.get_text(key))
	return key


func _get_manager():
	var parent = get_parent()
	if parent == null:
		return null
	return parent.get_node_or_null("BrotatoOnlineMenuSyncManager")
