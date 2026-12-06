class_name LevelLook
## Shader-Look des Levels (Nährboden, Hindernisse, Schalenrand, Spritzer, Gefahrenzonen). Jedes Biom wählt seinen Look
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
	_fan(ci, pos, pts, col, seed, 6.0, 1.45)


## Zytoplasma-Spritzer: Umriss aus den Einzelklecksen (sternförmig um die Mitte)
static func stain(ci: CanvasItem, pos: Vector2, blobs: Array, col: Color, seed: int) -> void:
	var n := 24
	var rad := PackedFloat32Array()
	var rmin := 6.0
	for bl in blobs:
		rmin = maxf(rmin, float(bl[1]) * 1.3)
	for i in n:
		var d := Vector2.from_angle(TAU * i / n)
		var best := rmin
		for bl in blobs:
			var o: Vector2 = bl[0]
			var r: float = float(bl[1]) * 1.6
			var perp: float = absf(o.cross(d))
			var k: float = clampf(1.0 - perp / (r * 2.5), 0.0, 1.0)
			best = maxf(best, o.dot(d) * k + r * (0.6 + 0.4 * k))
		rad.append(best)
	# zweimal glätten: weicher Fleck statt Zacken
	for _k in 2:
		var sm := PackedFloat32Array()
		for i in n:
			sm.append((rad[(i + n - 1) % n] + rad[i] * 2.0 + rad[(i + 1) % n]) * 0.25)
		rad = sm
	var pts := PackedVector2Array()
	for i in n:
		pts.append(Vector2.from_angle(TAU * i / n) * rad[i])
	_fan(ci, pos, pts, col, seed, 8.0, 1.5)


## Gefahrenzone als Kreis
static func zone(ci: CanvasItem, pos: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		pts.append(Vector2.from_angle(TAU * i / 32.0) * r)
	_fan(ci, pos, pts, col, 0, 9.0, 1.12)


static func _fan(ci: CanvasItem, pos: Vector2, pts: PackedVector2Array, col: Color, seed: int, mode: float, halo: float) -> void:
	var n := pts.size()
	var ravg := 0.0
	for q in pts:
		ravg += q.length()
	ravg /= n
	var sx: float = float(posmod(seed, 200)) * 4.0
	var points := PackedVector2Array([Vector2.ZERO])
	var uvs := PackedVector2Array([Vector2(sx, mode + clampf(ravg, 1.0, 999.0) / 1000.0)])
	var cols := PackedColorArray([col])
	var idx := PackedInt32Array()
	for q in pts:
		points.append(q)
		uvs.append(Vector2(sx + 1.0, mode + clampf(q.length(), 1.0, 999.0) / 1000.0))
		cols.append(col)
	for q in pts:
		points.append(q * halo)
		uvs.append(Vector2(sx + halo, mode + clampf(q.length(), 1.0, 999.0) / 1000.0))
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
