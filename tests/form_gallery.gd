extends Node2D
## Testhilfe: die Gegner aus dem Designpaket in Ruhe, Vorwarnung und Angriff
## (oben Grundform, unten Eliteform).

var page := 0  # 0: Gleiter und Zysten, 1: Würmer

const STATES := [["", 0.0, 0.0, "Ruhe"], ["tele", 0.8, 0.0, "Vorwarnung"], ["act", 1.0, 0.05, "Angriff"]]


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
	rng.seed = 3
	var col := 0
	var roles: Array = ["zangengleiter", "stachelzyste"] if page == 0 else ["perlenschnur"]
	for role in roles:
		var d := PartDB.gen_role_design(role, "ursuppe", 3.0, rng)
		for row in 2:
			for si in STATES.size():
				var st: Array = STATES[si]
				var c := Creature.new()
				c.d = d
				c.t = si * 0.5
				if page == 0:
					c.position = Vector2(150 + col * 800 + si * 235, 210 + row * 420)
					c.scale = Vector2.ONE * 1.25
				else:
					c.position = Vector2(400 + si * 520, 200 + row * 420)
					c.scale = Vector2.ONE * 0.85
				c.opts = {"shadow": Vector2(5, 8), "elite": row == 1, "state": st[0], "k": st[1],
					"st_t": 0.4 if (role == "stachelzyste" and row == 1 and st[0] == "act") else st[2], "since": 9.0}
				add_child(c)
				var sl := Label.new()
				sl.text = st[3]
				sl.position = c.position + Vector2(-40, 120)
				sl.add_theme_font_size_override("font_size", 14)
				add_child(sl)
			var l := Label.new()
			l.text = str(PartDB.ROLES[role]["elite_name"] if row == 1 else PartDB.ROLES[role]["name"])
			l.position = Vector2(70 + col * 800, 40 + row * 420)
			l.add_theme_font_size_override("font_size", 24)
			add_child(l)
		col += 1


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1600, 900), Color(0.03, 0.07, 0.08))
