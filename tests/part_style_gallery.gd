extends Node2D
## Stil F über die regulären Zeichenpfade der Zellen und Inventarkacheln.

var close_design := -1  ## 2 zeigt sämtliche Kacheln, sonst Ruhe und Angriff in zwei Maßstäben.


class Sample extends Node2D:
	var d: CellDesign
	var t := 0.0
	var angriff := 0.0

	func _ready() -> void:
		material = CellBody.material()

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		PartDraw.draw_cell(self, d, t, {"organic": true, "anims": [angriff, angriff]})


static func _design(arch: String, col: Color, parts: Array) -> CellDesign:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var d := CellDesign.new()
	d.arch = arch
	d.init_nucleus()
	d.color = col
	d.wobble = float(PartDB.ARCHETYPES[arch]["wobble"])
	for pp in parts:
		var q: int = pp[1]
		var r: int = pp[2]
		var rot: int = CellDesign.outward_rot(q, r) if pp.size() < 4 else int(pp[3])
		d.add_part(PartDB.make_inst(pp[0], 1, rng), q, r, rot)
	return d


## Prüft Innen- und Außenmontage an einem gewellten Zellrand für jede Hexrichtung.
static func _pruefe_ansaetze(design: CellDesign) -> void:
	var rand := design.outline(1.7)
	for rot in 6:
		var dir := CellDesign.dir_vec(rot)
		for p: Vector2 in [Vector2.ZERO, dir * 100.0, dir.orthogonal() * 9.0, dir.orthogonal() * 140.0]:
			var hit := PartArt.socket(rand, p, dir)
			var q := Vector2(hit.x, hit.y)
			var i := int(hit.z)
			var auf_kante := Geometry2D.get_closest_point_to_segment(q, rand[i], rand[(i + 1) % rand.size()])
			assert(q.distance_to(auf_kante) < 0.001)
			assert(not Geometry2D.is_point_in_polygon(q + dir * 0.05, rand))


func _label(value: String, pos: Vector2, size_px: int, tint: Color) -> void:
	var label := Label.new()
	label.text = value
	label.position = pos
	label.add_theme_font_size_override("font_size", size_px)
	label.modulate = tint
	add_child(label)


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#071d22")
	bg.size = Vector2(1600, 900)
	add_child(bg)
	var design := _design("amoebe", Color(0.42, 0.86, 0.69), [
		["mouth", 1, 0], ["toxin", 1, -1], ["flagellum", -1, 0],
		["fin", -1, 1], ["mito", 0, 1]])
	_pruefe_ansaetze(design)
	var ink := Color("#ebf4eb")
	var muted := Color("#98bdb5")
	if close_design == 2:
		_label("Rough:ER   /   Alle 52 Zeichenformen", Vector2(32, 8), 27, ink)
		var gesehen := {}
		for id in PartDB.PARTS:
			var def: Dictionary = PartDB.PARTS[id]
			var shape: String = def["shape"]
			if gesehen.has(shape):
				continue
			assert(PartArt.FORM.has(shape), "Fehlende Form " + shape)
			var n := gesehen.size()
			gesehen[shape] = true
			var tile := PartTile.new().setup(PartDB.make_inst(id, 1))
			tile.position = Vector2(24 + (n % 8) * 195, 59 + floori(n / 8.0) * 118)
			tile.size = Vector2(183, 103)
			add_child(tile)
		assert(gesehen.size() == PartArt.FORM.size())
		return
	_label("Rough:ER   /   Zellteile im Spiel", Vector2(48, 25), 27, muted)
	for j in 2:
		var offset := 800 * j
		_label(["Ruhe", "Angriff"][j], Vector2(offset + 48, 80), 42, ink)
		for klein in [false, true]:
			var sample := Sample.new()
			sample.d = design
			sample.angriff = float(j)
			sample.position = Vector2(offset + 402, 750 if klein else 430)
			sample.scale = Vector2.ONE * (1.0 if klein else 3.65)
			add_child(sample)
		_label("Spielgröße  ·  16 px je Hex", Vector2(offset + 270, 826), 20, muted)
