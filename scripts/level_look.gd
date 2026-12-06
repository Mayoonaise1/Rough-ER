class_name LevelLook
## Shader-Look des Levels (Nährboden, Hindernisse, Schalenrand). Jedes Biom wählt seinen Look
## über den Schlüssel "look" in PartDB.BIOMES: 1 = Gel & Kristall, 2 = Biofilm & Kolonie, 0 = alter Look.

## Look der aktuellen Probe (setzt die Arena beim Aufbau)
static var variant := 1
## Zum Testen: >= 0 erzwingt einen Look für alle Biome
static var force := -1


static func for_biome(biome: Dictionary) -> int:
	if force >= 0:
		return force
	return int(biome.get("look", 1))

static var _mat: ShaderMaterial = null


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/shaders/terrain.gdshader")
	_mat.set_shader_parameter("look", variant)
	return _mat


## Hindernis als Fächer um seine Mitte (pts relativ zur Mitte); Daten in den Vertices wie beim Zell-Shader.
static func obstacle(ci: CanvasItem, pos: Vector2, pts: PackedVector2Array, col: Color, seed: int) -> void:
	var n := pts.size()
	var ravg := 0.0
	for q in pts:
		ravg += q.length()
	ravg /= n
	var sx: float = float(posmod(seed, 200)) * 4.0
	var points := PackedVector2Array([Vector2.ZERO])
	var uvs := PackedVector2Array([Vector2(sx, 6.0 + ravg / 1000.0)])
	var cols := PackedColorArray([col])
	var idx := PackedInt32Array()
	for q in pts:
		points.append(q)
		uvs.append(Vector2(sx + 1.0, 6.0 + clampf(q.length(), 1.0, 999.0) / 1000.0))
		cols.append(col)
	for q in pts:
		points.append(q * 1.45)
		uvs.append(Vector2(sx + 1.45, 6.0 + clampf(q.length(), 1.0, 999.0) / 1000.0))
		cols.append(col)
	for i in n:
		var j: int = (i + 1) % n
		idx.append_array([0, 1 + i, 1 + j, 1 + i, 1 + n + i, 1 + j, 1 + j, 1 + n + i, 1 + n + j])
	ci.draw_set_transform(pos, 0.0)
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, points, cols, uvs)
	ci.draw_set_transform(Vector2.ZERO, 0.0)


## Schalenrand als Ring um den Ursprung: UV.x = Abstand zum Rand / 100 + 4, UV.y = 7 + Radius / 10000.
static func rim(ci: CanvasItem, radius: float, col: Color, inner: float = 90.0, outer: float = 90.0) -> void:
	var n := 160
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in n:
		var a: float = TAU * i / n
		var d := Vector2.from_angle(a)
		points.append(d * (radius - inner))
		uvs.append(Vector2(4.0 - inner / 100.0, 7.0 + radius / 10000.0))
		points.append(d * (radius + outer))
		uvs.append(Vector2(4.0 + outer / 100.0, 7.0 + radius / 10000.0))
		cols.append(col)
		cols.append(col)
	for i in n:
		var a0: int = i * 2
		var b0: int = ((i + 1) % n) * 2
		idx.append_array([a0, a0 + 1, b0, b0, a0 + 1, b0 + 1])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, points, cols, uvs)
