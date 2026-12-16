class_name FxLayer
extends Node2D
## Leichtgewichtige Partikel- und Texteffekte.

var items: Array = []


func _add(it: Dictionary) -> void:
	if items.size() > 700:
		items.pop_front()
	items.append(it)


func ring(pos: Vector2, rad: float, col: Color, dur: float) -> void:
	_add({"k": "ring", "p": pos, "r": rad, "c": col, "life": dur, "max": dur})


func sparks(pos: Vector2, col: Color, n: int) -> void:
	for i in n:
		_add({"k": "spark", "p": pos, "v": Vector2.from_angle(randf() * TAU) * randf_range(60, 260),
			"c": col, "life": 0.35, "max": 0.35, "s": randf_range(1.5, 3.5)})


func burst(pos: Vector2, col: Color, rad: float) -> void:
	ring(pos, rad * 2.2, PartDraw.glow(col, 1.6), 0.5)
	for i in 18:
		_add({"k": "blob", "p": pos + Vector2.from_angle(randf() * TAU) * randf() * rad,
			"v": Vector2.from_angle(randf() * TAU) * randf_range(30, 180), "c": col,
			"life": randf_range(0.4, 0.9), "max": 0.9, "s": randf_range(3, 8)})


func text(pos: Vector2, s: String, col: Color, size: int = 16) -> void:
	_add({"k": "text", "p": pos, "v": Vector2(randf_range(-15, 15), -55), "c": col, "life": 0.9, "max": 0.9, "txt": s, "size": size})


func number(pos: Vector2, dmg: float, crit: bool, on_player: bool) -> void:
	var col := Color(1.0, 0.95, 0.85)
	if on_player:
		col = Color(1.6, 0.35, 0.35)
	elif crit:
		col = Color(2.0, 1.4, 0.3)
	text(pos, str(int(ceil(dmg))) + ("!" if crit else ""), col, 22 if crit else 16)


func slash(pos: Vector2, dir: Vector2, rad: float, arc: float, col: Color) -> void:
	_add({"k": "slash", "p": pos, "d": dir.angle(), "r": rad, "a": arc, "c": col, "life": 0.18, "max": 0.18})


func bolts(pos: Vector2, rad: float) -> void:
	for i in 6:
		var pts := PackedVector2Array()
		var a: float = randf() * TAU
		for k in 6:
			pts.append(pos + Vector2.from_angle(a + randf_range(-0.25, 0.25)) * rad * k / 5.0)
		_add({"k": "bolt", "pts": pts, "c": Color(0.7, 0.9, 2.2), "life": 0.2, "max": 0.2})


func _process(delta: float) -> void:
	var keep: Array = []
	for it in items:
		it["life"] = float(it["life"]) - delta
		if float(it["life"]) <= 0.0:
			continue
		if it.has("v"):
			it["p"] = (it["p"] as Vector2) + (it["v"] as Vector2) * delta
			it["v"] = (it["v"] as Vector2) * (1.0 - 3.0 * delta)
		keep.append(it)
	items = keep
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	# Funken und Kleckse zuerst gesammelt: weiche Scheiben (gleiche Textur, werden gebündelt),
	# danach alle hellen Funkenkerne in einem Zeichenbefehl. Ringe, Hiebe, Blitze und Texte danach.
	var km := PackedVector2Array()
	var kr := PackedFloat32Array()
	var kc := PackedColorArray()
	for it in items:
		var k0: float = float(it["life"]) / float(it["max"])
		var c0: Color = it["c"]
		if it["k"] == "spark":
			Vis.blob(self, it["p"], float(it["s"]) * k0 * 3.0, Color(c0.r * 1.6, c0.g * 1.6, c0.b * 1.6, k0 * 0.7))
			km.append(it["p"])
			kr.append(float(it["s"]) * k0 * 0.7)
			kc.append(Color(c0.r * 2.0, c0.g * 2.0, c0.b * 2.0, k0))
		elif it["k"] == "blob":
			Vis.blob(self, it["p"], float(it["s"]) * k0 * 1.8, Color(c0.r, c0.g, c0.b, k0 * 0.75))
	Vis.kreise(self, km, kr, kc, 8)
	for it in items:
		var k: float = float(it["life"]) / float(it["max"])
		var c: Color = it["c"]
		match it["k"]:
			"ring":
				draw_arc(it["p"], float(it["r"]) * (1.0 - k * 0.6), 0, TAU, 40, Color(c.r, c.g, c.b, k), 3.0 * k + 1.0, true)
			"text":
				var s: String = it["txt"]
				var sz := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(it["size"]))
				var p: Vector2 = it["p"]
				draw_string_outline(font, p - Vector2(sz.x * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(it["size"]), 4, Color(0, 0, 0, k * 0.7))
				draw_string(font, p - Vector2(sz.x * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(it["size"]), Color(c.r, c.g, c.b, minf(1.0, k * 1.5)))
			"slash":
				var d: float = float(it["d"])
				var a: float = float(it["a"])
				draw_arc(it["p"], float(it["r"]), d - a * 0.5, d + a * 0.5, 16, Color(c.r, c.g, c.b, k), 6.0 * k + 1.0, true)
			"bolt":
				draw_polyline(it["pts"], Color(c.r, c.g, c.b, k), 2.0, true)
