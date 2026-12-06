class_name PartArt
## Zwei Texturstudien für die Galerie. Im normalen Spiel bleibt der Stil auf 0.

static var style := 0
const ATLAS := [preload("res://assets/teile_studie/stil_1.png"), preload("res://assets/teile_studie/stil_2.png")]
const ZEILE := {"mouth": 0, "toxin": 1, "flagellum": 2, "fin": 3, "mito": 4}
const FELD := Vector2(192, 144)


static func handles(shape: String) -> bool:
	return style in [1, 2] and ZEILE.has(shape)


## Äußerster Austritt entlang der Montageachse, auch bei außen liegendem Hexzentrum.
static func anchor(pts: PackedVector2Array, p: Vector2, d: Vector2) -> Vector2:
	var best := -INF
	var result := p
	for i in pts.size():
		var a := pts[i]
		var edge := pts[(i + 1) % pts.size()] - a
		var den := d.cross(edge)
		if absf(den) < 0.00001:
			continue
		var u := (a - p).cross(d) / den
		var dist := (a - p).cross(edge) / den
		if u >= 0.0 and u <= 1.0 and dist > best:
			best = dist
			result = p + d * dist
	if best == -INF and not pts.is_empty():
		# Bei tangentialer Montage außerhalb der Hülle den nächstgelegenen Rand nehmen.
		var nearest := INF
		for i in pts.size():
			var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[(i + 1) % pts.size()])
			if p.distance_squared_to(q) < nearest:
				result = q
				nearest = p.distance_squared_to(q)
	return result


static func draw(ci: CanvasItem, shape: String, p: Vector2, d: Vector2, col: Color, t: float, s: float, anim: float) -> void:
	var frame := roundi(clampf(anim, 0.0, 1.0) * 7.0)
	if shape in ["flagellum", "fin"]:
		frame = posmod(floori(t * 12.0), 8)
	var origin := Vector2(-1.38 if shape == "mito" else -0.48, -1.125)
	ci.draw_set_transform(p, d.angle())
	ci.draw_texture_rect_region(ATLAS[style - 1], Rect2(origin * s, FELD * s / 64.0),
		Rect2(Vector2(frame, ZEILE[shape]) * FELD, FELD), col)
	ci.draw_set_transform(Vector2.ZERO)
