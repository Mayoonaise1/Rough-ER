extends Node
## Erzeugt das Spiel-Icon aus dem Zeichencode des Spiels: die Spielzelle im
## organischen Level-Look auf dem Nährboden, in einer runden Petrischale.
## Aufruf: Godot --path . res://tools/make_icon.tscn -- <ausgabeordner>

const SIZE := 1024

class Sample extends Node2D:
	var d: CellDesign
	var t := 1.3

	func _draw() -> void:
		PartDraw.draw_cell(self, d, t, {"shadow": Vector2(6, 10), "organic": true})


class Dish extends Node2D:
	func _draw() -> void:
		var c := Vector2(SIZE, SIZE) * 0.5
		# weicher Lichthof hinter der Zelle
		for i in 24:
			var k := 1.0 - i / 24.0
			draw_circle(c, 120.0 + i * 14.0, Color(0.35, 1.0, 0.85, 0.018 * k))
		# Rand der Petrischale
		draw_arc(c, SIZE * 0.455, 0, TAU, 160, Color(0.55, 1.0, 0.9, 0.5), 18.0, true)
		draw_arc(c, SIZE * 0.455, -2.6, -1.2, 60, Color(0.9, 1.0, 1.0, 0.55), 10.0, true)
		draw_arc(c, SIZE * 0.425, 0.6, 1.9, 60, Color(0.6, 1.0, 0.9, 0.18), 5.0, true)


func _design(arch: String, body: String, extra: Array) -> CellDesign:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var d := Run.build_start_design(arch, 2, rng)
	for e in extra:
		var inst := PartDB.make_inst(e[0], 2, rng)
		if d.can_place(e[1], e[2]):
			d.add_group(inst, e[1], e[2], e[3])
	d.body = body
	d.mark_dirty()
	return d


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://"
	var variants := [
		["bakterie", "pfeil", [], -0.62],
	]
	var i := 0
	for v in variants:
		i += 1
		var img := await _render(_design(v[0], v[1], v[2]), float(v[3]))
		img.save_png("%s/icon.png" % out)
		print("ICON ", i)
	print("ICON FERTIG")
	get_tree().quit()


func _render(d: CellDesign, rot: float) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bg := ColorRect.new()
	bg.size = Vector2(SIZE, SIZE)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/agar.gdshader")
	bg.material = mat
	vp.add_child(bg)
	vp.add_child(Dish.new())
	var s := Sample.new()
	s.d = d
	s.position = Vector2(SIZE, SIZE) * 0.5
	s.rotation = rot
	s.scale = Vector2.ONE * (SIZE * 0.4 / maxf(d.extent(), 1.0))
	vp.add_child(s)
	for k in 4:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGBA8)
	# runde Ecken und Vignette
	var r := SIZE * 0.2
	var c := Vector2(SIZE, SIZE) * 0.5
	for y in SIZE:
		for x in SIZE:
			var px := Vector2(x + 0.5, y + 0.5)
			var q := (px - c).abs() - Vector2(c.x - r, c.y - r)
			var dist := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r
			var a := clampf(0.5 - dist, 0.0, 1.0)
			var col := img.get_pixel(x, y)
			var vig := 1.0 - 0.45 * pow(clampf(px.distance_to(c) / (SIZE * 0.72), 0.0, 1.0), 2.2)
			img.set_pixel(x, y, Color(col.r * vig, col.g * vig, col.b * vig, a))
	return img
