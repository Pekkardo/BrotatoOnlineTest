extends Reference

# Tests de scripts/key_icon_blank.gd con íconos de tecla armados a mano. Los corre
# tests/run_tests.gd.

const SIZE = 24
const BORDER = Color(0.2, 0.2, 0.2, 1)
const BEVEL = Color(0.45, 0.45, 0.45, 1)
const FACE = Color(0.35, 0.35, 0.35, 1)
const GLYPH = Color(0.85, 0.85, 0.85, 1)

var Blank = null
var failures = []


func setup(blank_script) -> void:
	Blank = blank_script


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _same_color(actual: Color, expected: Color, message: String) -> void:
	var close = abs(actual.r - expected.r) < 0.02 and abs(actual.g - expected.g) < 0.02 and abs(actual.b - expected.b) < 0.02 and abs(actual.a - expected.a) < 0.02
	_check(close, "%s: esperado %s, obtenido %s" % [message, str(expected), str(actual)])


# Tecla de 24x24: 1 px transparente, borde de 2 px, 1 px de relieve y el fondo.
func _keycap() -> Image:
	var image = Image.new()
	image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	image.lock()
	for y in range(SIZE):
		for x in range(SIZE):
			var ring = min(min(x, y), min(SIZE - 1 - x, SIZE - 1 - y))
			var color = Color(0, 0, 0, 0)
			if ring >= 4:
				color = FACE
			elif ring == 3:
				color = BEVEL
			elif ring >= 1:
				color = BORDER
			image.set_pixel(x, y, color)
	image.unlock()
	return image


func _paint(image: Image, points: Array, color: Color) -> void:
	image.lock()
	for point in points:
		image.set_pixel(int(point.x), int(point.y), color)
	image.unlock()


func _pixel(image: Image, x: int, y: int) -> Color:
	image.lock()
	var color = image.get_pixel(x, y)
	image.unlock()
	return color


# Una "L" en el centro, como la letra de una tecla.
func _letter_points() -> Array:
	var points = []
	for y in range(8, 16):
		for x in range(9, 11):
			points.append(Vector2(x, y))
	for y in range(14, 16):
		for x in range(11, 15):
			points.append(Vector2(x, y))
	return points


func test_borra_la_letra_y_respeta_el_borde() -> void:
	var image = _keycap()
	var letter = _letter_points()
	_paint(image, letter, GLYPH)
	var result = Blank.make_blank(image)
	_check(not result.empty(), "devuelve la tecla vacía")
	if result.empty():
		return
	_same_color(result["face"], FACE, "color del fondo")
	var blank = result["image"]
	for point in letter:
		_same_color(_pixel(blank, int(point.x), int(point.y)), FACE, "letra borrada en %s" % str(point))
	_same_color(_pixel(blank, 3, 12), BEVEL, "relieve izquierdo")
	_same_color(_pixel(blank, 12, 20), BEVEL, "relieve de abajo")
	_same_color(_pixel(blank, 1, 12), BORDER, "borde")
	_check(_pixel(blank, 0, 0).a < 0.01, "el exterior sigue transparente")
	_same_color(_pixel(image, 9, 8), GLYPH, "no modifica el ícono original")


func test_simbolo_que_ocupa_casi_todo_el_centro() -> void:
	# Como la B de Xbox: el símbolo tiene más píxeles que el fondo en el centro.
	var image = _keycap()
	var block = []
	for y in range(8, 16):
		for x in range(8, 16):
			block.append(Vector2(x, y))
	_paint(image, block, Color(0.9, 0.1, 0.15, 1))
	var result = Blank.make_blank(image)
	_check(not result.empty(), "devuelve la tecla vacía")
	if result.empty():
		return
	_same_color(result["face"], FACE, "el fondo no es el color del símbolo")
	for point in block:
		_same_color(_pixel(result["image"], int(point.x), int(point.y)), FACE, "símbolo borrado en %s" % str(point))


func test_simbolo_hueco() -> void:
	# Un anillo, como el círculo de PlayStation: el hueco del medio no toca el fondo.
	var image = _keycap()
	var ring = []
	for i in range(8, 16):
		ring.append(Vector2(i, 8))
		ring.append(Vector2(i, 15))
		ring.append(Vector2(8, i))
		ring.append(Vector2(15, i))
	_paint(image, ring, GLYPH)
	var result = Blank.make_blank(image)
	_check(not result.empty(), "devuelve la tecla vacía")
	if result.empty():
		return
	for point in ring:
		_same_color(_pixel(result["image"], int(point.x), int(point.y)), FACE, "anillo borrado en %s" % str(point))
	_same_color(_pixel(result["image"], 12, 12), FACE, "hueco del anillo")


func test_anillo_grande() -> void:
	# Como el círculo de PlayStation: un anillo (acá en rombo) que cruza el borde del
	# recuadro central y deja adentro un hueco del color del fondo.
	var image = _keycap()
	var ring = []
	for y in range(SIZE):
		for x in range(SIZE):
			var distance = abs(x - 11.5) + abs(y - 11.5)
			if distance >= 5 and distance <= 6:
				ring.append(Vector2(x, y))
	_paint(image, ring, Color(0.9, 0.2, 0.2, 1))
	var result = Blank.make_blank(image)
	_check(not result.empty(), "devuelve la tecla vacía")
	if result.empty():
		return
	_same_color(result["face"], FACE, "el fondo no es el color del anillo")
	for point in ring:
		_same_color(_pixel(result["image"], int(point.x), int(point.y)), FACE, "anillo borrado en %s" % str(point))
	_same_color(_pixel(result["image"], 3, 12), BEVEL, "relieve")


func test_tecla_sin_simbolo_queda_igual() -> void:
	var image = _keycap()
	var result = Blank.make_blank(image)
	_check(not result.empty(), "devuelve la tecla")
	if result.empty():
		return
	for point in [Vector2(12, 12), Vector2(3, 3), Vector2(2, 12), Vector2(5, 18)]:
		_same_color(_pixel(result["image"], int(point.x), int(point.y)), _pixel(image, int(point.x), int(point.y)), "pixel %s" % str(point))


func test_imagen_vacia() -> void:
	_check(Blank.make_blank(Image.new()).empty(), "imagen vacía")
	_check(Blank.make_blank(null).empty(), "sin imagen")
