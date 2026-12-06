extends Node2D
## Materialvergleich am selben Zellaufbau in Nahaufnahme und Spielgröße.

var close_design := -1  ## 1 zeigt den Angriff am Ende seiner Bewegung.


class Sample extends Node2D:
	var d: CellDesign
	var t := 0.0
	var st := 0
	var anims := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

	var stoff := ShaderMaterial.new()

	func _ready() -> void:
		stoff.shader = preload("res://assets/shaders/teile_membran.gdshader")
		material = stoff
		stoff.set_shader_parameter("grund", d.color)
		stoff.set_shader_parameter("variante", float(st - 1))

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var pts := d.outline(t)
		var radii := PackedFloat32Array()
		for q in pts:
			radii.append(q.length())
		var axes := PackedVector4Array()
		var colors := PackedVector4Array()
		for teil in d.parts:
			var id: String = teil["inst"]["id"]
			if id == "nucleus":
				continue
			var pos := CellDesign.hex_to_px(teil["q"], teil["r"])
			var dir := CellDesign.dir_vec(teil["rot"])
			if id != "mito":
				pos = PartArt.anchor(pts, pos, dir)
			var col: Color = PartDB.PARTS[id]["col"]
			axes.append(Vector4(pos.x, pos.y, dir.x, dir.y))
			colors.append(Vector4(col.r, col.g, col.b, col.a))
		stoff.set_shader_parameter("radien", radii)
		stoff.set_shader_parameter("achsen", axes)
		stoff.set_shader_parameter("farben", colors)
		stoff.set_shader_parameter("phase", t)
		stoff.set_shader_parameter("biss", anims[0])
		draw_rect(Rect2(-108, -96, 216, 192), Color.WHITE)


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
	var ink := Color("#ebf4eb")
	var muted := Color("#98bdb5")
	_label("Rough:ER   /   Zellteile", Vector2(48, 25), 27, muted)
	for j in 2:
		var offset := 800 * j
		_label(["C   Fließende Membran", "D   Ausgezogene Membran"][j], Vector2(offset + 48, 80), 42, ink)
		var sample := Sample.new()
		sample.d = design
		sample.st = j + 1
		sample.position = Vector2(offset + 405, 430)
		sample.scale = Vector2.ONE * 3.65
		if close_design == 1:
			sample.anims.fill(1.0)
		add_child(sample)
		var small := Sample.new()
		small.d = design
		small.st = j + 1
		small.position = Vector2(offset + 396, 750)
		small.anims = sample.anims
		add_child(small)
		_label("Spielgröße  ·  16 px je Hex", Vector2(offset + 270, 826), 20, muted)
