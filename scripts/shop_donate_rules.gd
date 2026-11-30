extends Reference

# Reglas puras de "Donar": deciden si un jugador puede comprarle a otro el ítem de su
# tienda, pasarle el ítem de una caja de fin de oleada o la mejora de subida de nivel.
# No usan clases del juego (RunData, Keys, etc.) para poder testearlas fuera de Brotato;
# shop_donate_actions.gd, crate_donate_actions.gd y upgrade_donate_actions.gd arman los
# datos de entrada.

const ALLOWED = ""
const REASON_NO_RECEIVER = "no_receiver"
const REASON_INACTIVE_ITEM = "inactive_item"
const REASON_UNSUPPORTED_ITEM = "unsupported_item"
const REASON_NOT_ENOUGH_CURRENCY = "not_enough_currency"
const REASON_ITEM_LIMIT = "item_limit"
const REASON_WEAPON_TIER = "weapon_tier"
const REASON_NO_MELEE = "no_melee"
const REASON_NO_RANGED = "no_ranged"
const REASON_WEAPONS_LOCKED = "weapons_locked"
const REASON_NO_DUPLICATES = "no_duplicates"
const REASON_NO_WEAPON_SLOT = "no_weapon_slot"


static func is_valid_receiver(donor: int, receiver: int, player_count: int) -> bool:
	return player_count >= 2 and donor >= 0 and donor < player_count and receiver >= 0 and receiver < player_count and receiver != donor


# Siguiente destinatario en orden circular, salteando al donante. Con current < 0
# devuelve el primero disponible.
static func next_receiver(donor: int, current: int, player_count: int) -> int:
	if player_count < 2 or donor < 0 or donor >= player_count:
		return -1
	var candidate = current
	if candidate < -1 or candidate >= player_count:
		candidate = -1
	for _i in range(player_count):
		candidate = (candidate + 1) % player_count
		if candidate != donor:
			return candidate
	return -1


# Destinatario a usar: el elegido si sigue siendo válido, si no el primero disponible.
static func resolve_receiver(donor: int, chosen: int, player_count: int) -> int:
	if is_valid_receiver(donor, chosen, player_count):
		return chosen
	return next_receiver(donor, -1, player_count)


# offer: {"active": bool, "price": int, "is_meca": bool}
static func offer_block_reason(offer: Dictionary, donor_currency: int) -> String:
	if not bool(offer.get("active", false)):
		return REASON_INACTIVE_ITEM
	# Las armas meca requieren elegir efecto antes de comprar: fuera de la primera versión.
	if bool(offer.get("is_meca", false)):
		return REASON_UNSUPPORTED_ITEM
	if donor_currency < int(offer.get("price", 0)):
		return REASON_NOT_ENOUGH_CURRENCY
	return ALLOWED


# crate: {"showing_item": bool, "needs_effect_choice": bool}
static func crate_block_reason(crate: Dictionary) -> String:
	if not bool(crate.get("showing_item", false)):
		return REASON_INACTIVE_ITEM
	# Los ítems meca con dos efectos piden elegir uno antes de tomarlos: igual que en la
	# tienda, quedan fuera de Donar.
	if bool(crate.get("needs_effect_choice", false)):
		return REASON_UNSUPPORTED_ITEM
	return ALLOWED


# Mejora de subida de nivel: se dona la que el donante tiene enfocada en su panel.
# page: {"showing_upgrades": bool, "button_pressed": bool, "focused_index": int (-1 sin mejora enfocada)}
static func upgrade_block_reason(page: Dictionary) -> String:
	if not bool(page.get("showing_upgrades", false)) or bool(page.get("button_pressed", false)):
		return REASON_INACTIVE_ITEM
	if int(page.get("focused_index", -1)) < 0:
		return REASON_INACTIVE_ITEM
	return ALLOWED


const UPGRADE_TARGET_PREFIX = "upgrade_"


# Índice de la mejora a partir del foco del panel ("upgrade_2" -> 2); -1 si el foco no
# está en una mejora (por ejemplo, en Rerollear).
static func upgrade_index_from_target(target: String) -> int:
	if not target.begins_with(UPGRADE_TARGET_PREFIX):
		return -1
	var raw = target.substr(UPGRADE_TARGET_PREFIX.length())
	if raw == "" or not raw.is_valid_integer():
		return -1
	return int(raw)


static func item_block_reason(remaining_max_count: int) -> String:
	return REASON_ITEM_LIMIT if remaining_max_count <= 0 else ALLOWED


# Mismo orden de chequeos que la tienda del juego al comprar un arma, pero evaluado
# contra el receptor.
# weapon: {"tier": int, "is_melee": bool, "is_ranged": bool, "upgrades_into_tier": int (-1 si no mejora)}
# receiver: {"min_tier", "max_tier", "no_melee", "no_ranged", "no_duplicates", "lock_current",
#            "slot_available", "has_combine_candidate", "has_weapon_family"}
static func weapon_block_reason(weapon: Dictionary, receiver: Dictionary) -> String:
	var tier = int(weapon.get("tier", 0))
	var max_tier = int(receiver.get("max_tier", 99))
	var slot_available = bool(receiver.get("slot_available", false))
	if tier > max_tier or tier < int(receiver.get("min_tier", 0)):
		return REASON_WEAPON_TIER
	if bool(receiver.get("no_melee", false)) and bool(weapon.get("is_melee", false)):
		return REASON_NO_MELEE
	if bool(receiver.get("no_ranged", false)) and bool(weapon.get("is_ranged", false)):
		return REASON_NO_RANGED
	if bool(receiver.get("lock_current", false)) and not slot_available:
		return REASON_WEAPONS_LOCKED
	var upgrades_into_tier = int(weapon.get("upgrades_into_tier", -1))
	if bool(receiver.get("has_combine_candidate", false)) and not slot_available and upgrades_into_tier >= 0 and upgrades_into_tier <= max_tier:
		return ALLOWED
	if bool(receiver.get("no_duplicates", false)) and bool(receiver.get("has_weapon_family", false)):
		return REASON_NO_DUPLICATES
	return ALLOWED if slot_available else REASON_NO_WEAPON_SLOT


# --- Aviso ------------------------------------------------------------------------

const KEY_PLACEHOLDER = "{key}"
# Desde este largo el juego pasa sus avisos a la fuente chica (CoopShopHint.set_text).
const LONG_HINT_CHARS = 30


# Texto con la tecla en el medio ("Mantené {key} para donar"): lo que va antes y
# después del ícono de la tecla. Sin {key}, todo va antes.
static func split_key_text(text: String) -> Array:
	var at = text.find(KEY_PLACEHOLDER)
	if at < 0:
		return [text.strip_edges(), ""]
	return [text.substr(0, at).strip_edges(), text.substr(at + KEY_PLACEHOLDER.length()).strip_edges()]


static func is_long_hint(before: String, after: String) -> bool:
	return before.length() + after.length() >= LONG_HINT_CHARS


# Cuánto se llenó la barra del aviso mientras se mantiene la tecla (0 a 1).
static func hold_progress(elapsed_msec: int, hold_msec: int) -> float:
	if hold_msec <= 0:
		return 1.0
	return clamp(float(elapsed_msec) / float(hold_msec), 0.0, 1.0)


# --- Estado del receptor -----------------------------------------------------------

const RECEIVER_SYNC_REPLAY = "replay"
const RECEIVER_SYNC_FULL = "full"
const REPLAYABLE_TYPES = ["item", "weapon"]


# Cómo les llega a los demás lo que recibió el receptor de una donación, en la tienda o
# en una caja. Como en las compras y tomas del mod, cada cliente repite la compra o la
# toma con el ítem serializado y la sincronización de la tienda corrige diferencias. El
# inventario completo del receptor solo va si no hay un ítem que se pueda repetir.
# donated_item: el ítem serializado ({"type", "my_id", ...}).
static func receiver_sync_mode(donated_item: Dictionary) -> String:
	if str(donated_item.get("type", "")) in REPLAYABLE_TYPES and str(donated_item.get("my_id", "")) != "":
		return RECEIVER_SYNC_REPLAY
	return RECEIVER_SYNC_FULL
