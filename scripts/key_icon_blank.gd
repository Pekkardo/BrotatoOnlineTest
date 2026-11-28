extends Reference

# Saca el símbolo de un ícono de tecla del juego y deja la tecla vacía, con su mismo
# estilo, para dibujarle otro símbolo encima: el juego no trae íconos para las teclas
# de Donar (G y Select).
#
# El fondo de la tecla es la región de color parejo más grande que arranca en el centro
# del ícono: la cara de la tecla siempre es más grande que el símbolo, aunque el símbolo
# ocupe casi todo el centro (la B de Xbox) o lo rodee (el círculo de PlayStation). Todo
# lo que queda encerrado por esa región (a izquierda, derecha, arriba y abajo) es el
# símbolo, y se pinta del color del fondo. El borde y el relieve de la tecla no quedan
# encerrados y no se tocan.

const CENTER_MARGIN = 0.3
const FACE_TOLERANCE = 0.06
const MIN_ALPHA = 0.5


# Devuelve {"image": Image, "face": Color}, o {} si el ícono no se puede leer.
static func make_blank(src: Image) -> Dictionary:
	if src == null or src.is_empty() or src.is_compressed():
		return {}
	var image = Image.new()
	image.copy_from(src)
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	var width = image.get_width()
	var height = image.get_height()
	var box = _center_box(width, height)
	image.lock()
	var region = _largest_center_region(image, width, height, box)
	if region.empty():
		image.unlock()
		return {}
	var face = region["face"]
	_paint_enclosed(image, width, height, region["mask"], face)
	image.unlock()
	return {"image": image, "face": face}


static func _center_box(width: int, height: int) -> Rect2:
	var x0 = int(width * CENTER_MARGIN)
	var y0 = int(height * CENTER_MARGIN)
	return Rect2(x0, y0, max(1, width - 2 * x0), max(1, height - 2 * y0))


# Recorre las regiones de color parejo que tocan el recuadro central y se queda con la
# más grande: {"mask": Array (true en sus píxeles), "face": Color promedio}.
static func _largest_center_region(image: Image, width: int, height: int, box: Rect2) -> Dictionary:
	var visited = []
	visited.resize(width * height)
	var best = []
	var best_sum = Color(0, 0, 0, 0)
	for y in range(int(box.position.y), int(box.end.y)):
		for x in range(int(box.position.x), int(box.end.x)):
			if visited[y * width + x]:
				continue
			var seed_color = image.get_pixel(x, y)
			if seed_color.a < MIN_ALPHA:
				visited[y * width + x] = true
				continue
			var region = _flood(image, width, height, x, y, seed_color, visited)
			if region[0].size() > best.size():
				best = region[0]
				best_sum = region[1]
	if best.empty():
		return {}
	var mask = []
	mask.resize(width * height)
	for index in best:
		mask[index] = true
	var count = float(best.size())
	return {"mask": mask, "face": Color(best_sum.r / count, best_sum.g / count, best_sum.b / count, best_sum.a / count)}


static func _is_close(color: Color, reference: Color) -> bool:
	if color.a < MIN_ALPHA:
		return false
	return abs(color.r - reference.r) <= FACE_TOLERANCE and abs(color.g - reference.g) <= FACE_TOLERANCE and abs(color.b - reference.b) <= FACE_TOLERANCE


# Devuelve [índices de la región, suma de sus colores].
static func _flood(image: Image, width: int, height: int, start_x: int, start_y: int, seed_color: Color, visited: Array) -> Array:
	var indices = []
	var sum = Color(0, 0, 0, 0)
	var stack = [Vector2(start_x, start_y)]
	while not stack.empty():
		var point = stack.pop_back()
		var x = int(point.x)
		var y = int(point.y)
		var index = y * width + x
		if visited[index]:
			continue
		var color = image.get_pixel(x, y)
		if not _is_close(color, seed_color):
			continue
		visited[index] = true
		indices.append(index)
		sum = Color(sum.r + color.r, sum.g + color.g, sum.b + color.b, sum.a + color.a)
		if x > 0:
			stack.append(Vector2(x - 1, y))
		if x < width - 1:
			stack.append(Vector2(x + 1, y))
		if y > 0:
			stack.append(Vector2(x, y - 1))
		if y < height - 1:
			stack.append(Vector2(x, y + 1))
	return [indices, sum]


static func _paint_enclosed(image: Image, width: int, height: int, mask: Array, face: Color) -> void:
	var row_min = []
	var row_max = []
	var col_min = []
	var col_max = []
	for y in range(height):
		row_min.append(width)
		row_max.append(-1)
	for x in range(width):
		col_min.append(height)
		col_max.append(-1)
	for y in range(height):
		for x in range(width):
			if mask[y * width + x]:
				row_min[y] = min(row_min[y], x)
				row_max[y] = max(row_max[y], x)
				col_min[x] = min(col_min[x], y)
				col_max[x] = max(col_max[x], y)
	for y in range(height):
		for x in range(width):
			if mask[y * width + x]:
				continue
			if x > row_min[y] and x < row_max[y] and y > col_min[x] and y < col_max[x] and image.get_pixel(x, y).a >= MIN_ALPHA:
				image.set_pixel(x, y, face)
