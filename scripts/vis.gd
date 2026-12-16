class_name Vis
## Gemeinsame weiche Texturen für Glanz, Schatten, Bokeh und Partikel.
## Weiche Verläufe statt übereinandergelegter Kreise vermeiden sichtbare Abstufungen.

static var _soft: Texture2D = null
static var _ring: Texture2D = null


## Radialer Verlauf: Mitte deckend, Rand transparent (Gauß-ähnlich).
static func soft() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.78), Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 128
		tex.height = 128
		_soft = tex
	return _soft


## Weicher Ring (für Bokeh-Scheiben unscharfer Partikel).
static func ring() -> Texture2D:
	if _ring == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.6, 0.82, 0.92, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.25), Color(1, 1, 1, 0.32), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 128
		tex.height = 128
		_ring = tex
	return _ring


static func blob(ci: CanvasItem, pos: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect(soft(), Rect2(pos - Vector2(r, r), Vector2(r, r) * 2.0), false, col)


static func blob_ellipse(ci: CanvasItem, pos: Vector2, rx: float, ry: float, col: Color) -> void:
	ci.draw_texture_rect(soft(), Rect2(pos - Vector2(rx, ry), Vector2(rx, ry) * 2.0), false, col)


static func bokeh(ci: CanvasItem, pos: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect(ring(), Rect2(pos - Vector2(r, r), Vector2(r, r) * 2.0), false, col)


## Viele gefüllte Kreise (je eigene Größe und Farbe) in EINEM Zeichenbefehl.
## Ersetzt Schleifen über draw_circle(), die Godot nicht zu einem Draw-Call zusammenfasst.
static var _kreis_ringe := {}


static func kreise(ci: CanvasItem, mitten: PackedVector2Array, radien: PackedFloat32Array, farben: PackedColorArray, seg: int = 12) -> void:
	var n := mitten.size()
	if n == 0:
		return
	if not _kreis_ringe.has(seg):
		var ring := PackedVector2Array()
		for k in seg:
			ring.append(Vector2.from_angle(TAU * k / seg))
		_kreis_ringe[seg] = ring
	var ring2: PackedVector2Array = _kreis_ringe[seg]
	var st := seg + 1
	var pts := PackedVector2Array()
	pts.resize(n * st)
	var cols := PackedColorArray()
	cols.resize(n * st)
	var idx := PackedInt32Array()
	idx.resize(n * seg * 3)
	var w := 0
	for m in n:
		var b := m * st
		var c := mitten[m]
		var r := radien[m]
		var fc := farben[m]
		pts[b] = c
		cols[b] = fc
		for k in seg:
			pts[b + 1 + k] = c + ring2[k] * r
			cols[b + 1 + k] = fc
			idx[w] = b
			idx[w + 1] = b + 1 + k
			idx[w + 2] = b + 1 + (k + 1) % seg
			w += 3
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)
