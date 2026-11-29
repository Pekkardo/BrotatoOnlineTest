extends Control

# Símbolo de la tecla de Donar, dibujado sobre la tecla vacía que arma key_icon_blank.gd:
# la letra en el teclado, o el botón Select de cada mando (Vista en Xbox, Crear en
# PlayStation, "−" en Switch).

const KIND_TEXT = "text"
const KIND_VIEW = "view"
const KIND_CREATE = "create"
const KIND_MINUS = "minus"
# Mismo gris claro que las letras de las teclas del juego.
const GLYPH_COLOR = Color(0.86, 0.86, 0.86, 1)
const FONT_SIZE_RATIO = 0.4
const CAP_HEIGHT_RATIO = 0.72

var kind = KIND_TEXT
var text = ""
var face_color = Color(0.35, 0.35, 0.35, 1)
var font_data = null
var _font = null


func setup(p_kind: String, p_text: String, p_face_color: Color, p_font_data) -> void:
	if kind == p_kind and text == p_text and face_color == p_face_color and font_data == p_font_data:
		return
	kind = p_kind
	text = p_text
	face_color = p_face_color
	font_data = p_font_data
	_font = null
	update()


func _draw() -> void:
	var size = rect_size
	if size.x <= 0 or size.y <= 0:
		return
	var line = max(1.5, size.y * 0.07)
	match kind:
		KIND_TEXT:
			_draw_text(size)
		KIND_VIEW:
			_draw_view(size, line)
		KIND_CREATE:
			_draw_create(size, line)
		KIND_MINUS:
			draw_line(Vector2(size.x * 0.33, size.y * 0.5), Vector2(size.x * 0.67, size.y * 0.5), GLYPH_COLOR, line * 1.3)


func _draw_text(size: Vector2) -> void:
	if font_data == null or text == "":
		return
	var font_size = int(max(8, round(size.y * FONT_SIZE_RATIO)))
	if _font == null or _font.size != font_size:
		_font = DynamicFont.new()
		_font.font_data = font_data
		_font.size = font_size
	var text_width = _font.get_string_size(text).x
	var cap_height = _font.get_ascent() * CAP_HEIGHT_RATIO
	var baseline = Vector2((size.x - text_width) / 2.0, (size.y + cap_height) / 2.0)
	draw_string(_font, baseline.round(), text, GLYPH_COLOR)


# Dos ventanitas superpuestas, como el botón Vista del mando de Xbox.
func _draw_view(size: Vector2, line: float) -> void:
	var window = Vector2(size.x * 0.27, size.y * 0.21)
	var center = size / 2.0
	var back = Rect2(center + Vector2(-window.x * 0.3, -window.y * 0.85), window)
	var front = Rect2(center + Vector2(-window.x * 0.7, -window.y * 0.15), window)
	draw_rect(back, GLYPH_COLOR, false, line)
	draw_rect(front, face_color, true)
	draw_rect(front, GLYPH_COLOR, false, line)


# Tres rayitas en abanico, como el botón Crear del mando de PlayStation.
func _draw_create(size: Vector2, line: float) -> void:
	var origin = Vector2(size.x * 0.5, size.y * 0.64)
	var length = size.y * 0.3
	for angle in [-PI * 0.78, -PI * 0.5, -PI * 0.22]:
		var direction = Vector2(cos(angle), sin(angle))
		draw_line(origin + direction * length * 0.4, origin + direction * length, GLYPH_COLOR, line)
