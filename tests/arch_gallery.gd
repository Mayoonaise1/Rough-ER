extends Node2D
## Testhilfe: spielbare Archetypen oben in der Editor-Ansicht, unten im Level-Look.

class Sample extends Node2D:
	var d: CellDesign
	var organic := false
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		PartDraw.draw_cell(self, d, t, {"shadow": Vector2(5, 8), "organic": organic})


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var i := 0
	for a in ["bakterie", "amoebe", "virus", "phage"]:
		var d := Run.build_start_design(a, 1, rng)
		for row in 2:
			var smp := Sample.new()
			smp.d = d
			smp.organic = row == 1
			smp.position = Vector2(220 + i * 390, 240 + row * 400)
			smp.scale = Vector2.ONE * 2.0
			add_child(smp)
		var l := Label.new()
		l.text = str(PartDB.ARCHETYPES[a]["name"])
		l.position = Vector2(170 + i * 390, 30)
		l.add_theme_font_size_override("font_size", 24)
		add_child(l)
		i += 1


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1600, 900), Color(0.03, 0.08, 0.09))
