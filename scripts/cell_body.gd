class_name CellBody
## Zeichenhilfe für den gemeinsamen Zell-Shader (assets/shaders/cell_body.gdshader).
## Ein einziges Material für alle Zellen: Farbe, Größe und Art stecken in den Vertexdaten,
## so bleiben die Zeichenaufrufe bündelbar. Alles, was ohne diese Hilfen gezeichnet wird,
## erscheint auf einem Knoten mit diesem Material ganz normal.

const HALO := 1.4

static var _mat: ShaderMaterial = null

static var _faecher_indizes: Dictionary = {}


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/shaders/cell_body.gdshader")
	return _mat


static func uses(ci: CanvasItem) -> bool:
	return ci != null and ci.material == _mat and _mat != null


## Zellkörper: Umriss (sternförmig um den Ursprung, lokale Punkte) wird zum durchscheinenden
## Plasma mit Membran und Hof. Mit pos/rot != 0 wird dafür kurz die Zeichentransformation gesetzt
## (danach Identität): der Shader braucht die Zellmitte im Ursprung.
static func body(ci: CanvasItem, pts: PackedVector2Array, col: Color, seed: int = 0, pos := Vector2.ZERO, rot := 0.0, halo: float = HALO) -> void:
	_with(ci, pos, rot, func(): _fan(ci, Vector2.ZERO, pts, col, seed, 2.0, halo))


## Kern oder Organelle als weich schattierte Ellipse.
static var _ellipsen := {}


static func nucleus(ci: CanvasItem, center: Vector2, rx: float, ry: float, rot: float, col: Color, seed: int = 0) -> void:
	# Ellipsenpunkte je Größe nur einmal berechnen
	var key := Vector2(rx, ry)
	var pts: PackedVector2Array = _ellipsen.get(key, PackedVector2Array())
	if pts.is_empty():
		var n := 18
		for i in n:
			var a: float = TAU * i / n
			pts.append(Vector2(cos(a) * rx, sin(a) * ry))
		if _ellipsen.size() > 256:
			_ellipsen.clear()
		_ellipsen[key] = pts
	_with(ci, center, rot, func(): _fan(ci, Vector2.ZERO, pts, col, seed, 4.0, 1.25))


static func _with(ci: CanvasItem, pos: Vector2, rot: float, f: Callable) -> void:
	if pos == Vector2.ZERO and rot == 0.0:
		f.call()
		return
	ci.draw_set_transform(pos, rot)
	f.call()
	ci.draw_set_transform(Vector2.ZERO, 0.0)


static func _fan(ci: CanvasItem, center: Vector2, pts: PackedVector2Array, col: Color, seed: int, mode: float, halo: float) -> void:
	var n := pts.size()
	if n < 3:
		return
	var ravg := 0.0
	for q in pts:
		ravg += (q - center).length()
	ravg /= n
	var sx: float = float(posmod(seed, 200)) * 4.0
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	points.append(center)
	uvs.append(Vector2(sx, mode + clampf(ravg, 1.0, 999.0) / 1000.0))
	cols.append(col)
	for q in pts:
		var rl: float = clampf((q - center).length(), 1.0, 999.0)
		points.append(q)
		uvs.append(Vector2(sx + 1.0, mode + rl / 1000.0))
		cols.append(col)
	for q in pts:
		var rl2: float = clampf((q - center).length(), 1.0, 999.0)
		points.append(center + (q - center) * halo)
		uvs.append(Vector2(sx + halo, mode + rl2 / 1000.0))
		cols.append(col)
	if not _faecher_indizes.has(n):
		var idx := PackedInt32Array()
		for i in n:
			var j := (i + 1) % n
			idx.append_array([0, 1 + i, 1 + j, 1 + i, 1 + n + i, 1 + j, 1 + j, 1 + n + i, 1 + n + j])
		_faecher_indizes[n] = idx
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _faecher_indizes[n], points, cols, uvs)
