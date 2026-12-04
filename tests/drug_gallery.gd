extends Node2D
## Testhilfe: zeigt alle Medikamenten-Kreaturen nebeneinander (oben ruhig, unten Endphase und wütend).

var t := 0.0


class Creature extends Node2D:
	var d: CellDesign
	var opts: Dictionary
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		PartDraw.draw_cell(self, d, t, opts)


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	var i := 0
	for id in PartDB.DRUG_BOSSES:
		var d := PartDB.gen_handmade_boss(id, 4.0, rng)
		for row in 2:
			var c := Creature.new()
			c.d = d
			c.t = i * 0.7
			c.position = Vector2(160 + i * 320, 215 + row * 450)
			c.scale = Vector2.ONE * 0.95
			c.opts = {"shadow": Vector2(7, 11), "rot": 0.0, "look": Vector2(0.6, 0.3).normalized(),
				"hpk": 1.0 if row == 0 else 0.2, "phase": 0 if row == 0 else 2, "angry": row == 1}
			add_child(c)
		var l := Label.new()
		l.text = d.cell_name
		l.position = Vector2(100 + i * 320, 425)
		l.add_theme_font_size_override("font_size", 24)
		add_child(l)
		i += 1


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1600, 900), Color(0.03, 0.07, 0.08))
