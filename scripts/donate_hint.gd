extends Reference

# Aviso de "Donar" armado con la misma escena que usa el juego para sus avisos de la
# tienda coop ("Mantené [R] para desmantelar"): misma fuente, ícono de la tecla y barra
# que se llena mientras se mantiene apretada. El motivo de bloqueo, que puede ser largo,
# va en un Label aparte con la fuente del juego. Lo usan la tienda
# (shop_donate_actions.gd) y las cajas de fin de oleada (crate_donate_actions.gd).

const Rules = preload("res://mods-unpacked/six666-BrotatoOnline/scripts/shop_donate_rules.gd")
const KeyIconBlank = preload("res://mods-unpacked/six666-BrotatoOnline/scripts/key_icon_blank.gd")
const KeyGlyph = preload("res://mods-unpacked/six666-BrotatoOnline/scripts/donate_key_glyph.gd")

const HINT_SCENE_PATH = "res://ui/menus/shop/coop_shop_hint.tscn"
const NORMAL_FONT_PATH = "res://resources/fonts/actual/base/font_22.tres"
const SMALL_FONT_PATH = "res://resources/fonts/actual/base/font_very_smallest_text.tres"
const GLYPH_FONT_PATH = "res://resources/fonts/raw/Anybody-Medium.ttf"
# Ancho fijo que usa el juego para los avisos largos (CoopShopHint.set_text).
const LONG_TEXT_WIDTH = 350
# La tecla vacía sale del ícono del aviso de desmantelar, que tiene la forma de tecla de
# cada tipo de control.
const BASE_KEY_ACTION = "ui_coop_ban"
const HOLD_NODE = "Hold"
const BLOCKED_NODE = "Blocked"
const CYCLE_NODE = "Cycle"
const GLYPH_NODE = "BrotatoOnlineDonateGlyph"
const STATE_META = "bo_donate_hint_state"
const BLOCKED_COLOR = Color(1, 0.6, 0.6, 1)
const PROGRESS_ALPHA = 0.4

# Acción de input propia: con una acción que el juego no conoce, la escena no le pone
# ninguno de sus íconos.
var input_action = ""
# Letra de la tecla del teclado.
var key_text = ""

var _scene = null
var _normal_font = null
var _small_font = null
var _glyph_font_data = null
var _blank_keys = {}


func _init() -> void:
	_scene = _load_if_exists(HINT_SCENE_PATH)
	_normal_font = _load_if_exists(NORMAL_FONT_PATH)
	_small_font = _load_if_exists(SMALL_FONT_PATH)
	_glyph_font_data = _load_if_exists(GLYPH_FONT_PATH)


func _load_if_exists(path: String):
	return load(path) if ResourceLoader.exists(path) else null


# Crea el aviso (oculto) justo después de anchor, en su mismo contenedor.
func create(anchor: Node, node_name: String):
	if _scene == null or anchor == null or not is_instance_valid(anchor) or anchor.get_parent() == null:
		return null
	var box = VBoxContainer.new()
	box.name = node_name
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.hide()
	var parent = anchor.get_parent()
	parent.add_child(box)
	parent.move_child(box, anchor.get_index() + 1)
	_add_key_hint(box, HOLD_NODE)
	var blocked = Label.new()
	blocked.name = BLOCKED_NODE
	blocked.autowrap = true
	blocked.align = Label.ALIGN_CENTER
	blocked.modulate = BLOCKED_COLOR
	box.add_child(blocked)
	_add_key_hint(box, CYCLE_NODE)
	return box


func _add_key_hint(box: Node, node_name: String) -> void:
	var hint = _scene.instance()
	hint.name = node_name
	hint.set("ui_action", input_action)
	hint.hide()
	box.add_child(hint)
	var progress = hint.get("_progress")
	if progress != null:
		progress.modulate = Color(ProgressData.settings.color_positive)
		progress.modulate.a = PROGRESS_ALPHA
		progress.value = 0


# state: {"allowed": bool, "hold": "Mantené {key} para donar a X", "blocked": String,
#         "cycle": "Tocá {key} para cambiar de jugador" o "", "fallback_key": "[G]"}
func show_state(box, player_index: int, state: Dictionary) -> void:
	if box == null or not is_instance_valid(box):
		return
	var hold = box.get_node_or_null(HOLD_NODE)
	var blocked = box.get_node_or_null(BLOCKED_NODE)
	var cycle = box.get_node_or_null(CYCLE_NODE)
	if hold == null or blocked == null or cycle == null:
		return
	var key = get_key(player_index)
	# Las cajas lo refrescan varias veces por segundo: si no cambió nada, no se toca.
	var signature = str(state) + str(player_index) + str(key.get("kind", ""))
	var previous = str(box.get_meta(STATE_META)) if box.has_meta(STATE_META) else ""
	if box.visible and previous == signature:
		return
	box.set_meta(STATE_META, signature)
	var allowed = bool(state.get("allowed", false))
	var fallback = str(state.get("fallback_key", ""))
	if allowed:
		_fill_key_hint(hold, str(state.get("hold", "")), key, fallback)
	else:
		_fill_blocked(blocked, str(state.get("blocked", "")))
		set_progress(box, 0.0)
	hold.visible = allowed
	blocked.visible = not allowed
	var cycle_text = str(state.get("cycle", ""))
	if cycle_text != "":
		_fill_key_hint(cycle, cycle_text, key, fallback)
	cycle.visible = cycle_text != ""
	box.show()


func hide_box(box) -> void:
	if box != null and is_instance_valid(box):
		box.hide()


func set_progress(box, value: float) -> void:
	if box == null or not is_instance_valid(box):
		return
	var hold = box.get_node_or_null(HOLD_NODE)
	var progress = hold.get("_progress") if hold != null else null
	if progress != null and progress.value != value:
		progress.value = value


func _fill_key_hint(hint: Node, text: String, key: Dictionary, fallback: String) -> void:
	var label1 = hint.get("_label1")
	var label2 = hint.get("_label2")
	var icon = hint.get("_key_icon")
	if label1 == null or label2 == null or icon == null:
		return
	if key.empty():
		# Sin ícono la tecla va escrita, como antes.
		label1.text = text.replace(Rules.KEY_PLACEHOLDER, fallback).strip_edges()
		label2.text = ""
		icon.hide()
	else:
		var parts = Rules.split_key_text(text)
		label1.text = parts[0]
		label2.text = parts[1]
		icon.texture = key["texture"]
		_get_glyph(icon).setup(key["kind"], key["text"], key["face"], _glyph_font_data)
		icon.show()
	var long = Rules.is_long_hint(label1.text, label2.text)
	hint.rect_min_size.x = LONG_TEXT_WIDTH if long else 0
	hint.set("scroll_horizontal_enabled", long)
	var font = _small_font if long else _normal_font
	if font != null:
		label1.add_font_override("font", font)
		label2.add_font_override("font", font)


func _fill_blocked(label: Label, text: String) -> void:
	label.text = text
	var font = _small_font if Rules.is_long_hint(text, "") else _normal_font
	if font != null:
		label.add_font_override("font", font)


func _get_glyph(icon: Control):
	var glyph = icon.get_node_or_null(GLYPH_NODE)
	if glyph == null:
		glyph = KeyGlyph.new()
		glyph.name = GLYPH_NODE
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.add_child(glyph)
		glyph.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	return glyph


# --- Ícono de la tecla ------------------------------------------------------------

# {"texture", "face", "kind", "text"} con la tecla del tipo de control del jugador, o {}
# si no se pudo armar (el aviso escribe la tecla).
func get_key(player_index: int) -> Dictionary:
	var base = CoopService.get_player_key_texture(BASE_KEY_ACTION, player_index)
	if base == null:
		return {}
	var cache_key = base.get_instance_id()
	if not _blank_keys.has(cache_key):
		_blank_keys[cache_key] = _make_blank_texture(base)
	var blank = _blank_keys[cache_key]
	if blank.empty():
		return {}
	var kind = _glyph_kind(base)
	return {"texture": blank["texture"], "face": blank["face"], "kind": kind, "text": key_text if kind == KeyGlyph.KIND_TEXT else ""}


func _make_blank_texture(base: Texture) -> Dictionary:
	var blank = KeyIconBlank.make_blank(base.get_data())
	if blank.empty():
		return {}
	var texture = ImageTexture.new()
	texture.create_from_image(blank["image"], base.flags)
	return {"texture": texture, "face": blank["face"]}


func _glyph_kind(base: Texture) -> String:
	if base == CoopService.get("gamepad_xbox_ui_coop_ban_icon"):
		return KeyGlyph.KIND_VIEW
	if base == CoopService.get("gamepad_playstation_ui_coop_ban_icon"):
		return KeyGlyph.KIND_CREATE
	if base == CoopService.get("gamepad_switch_ui_coop_ban_icon"):
		return KeyGlyph.KIND_MINUS
	return KeyGlyph.KIND_TEXT
