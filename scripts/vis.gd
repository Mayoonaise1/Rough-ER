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
