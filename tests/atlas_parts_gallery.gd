extends Node2D
## Testhilfe: Zellformen und Bauteile aus dem Designpaket.
## Oben drei montierte Zellen, unten die neun Teile einzeln (Ruhe / Auslösen).

class Sample extends Node2D:
	var d: CellDesign
	var anims: Array = []
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		PartDraw.draw_cell(self, d, t, {"shadow": Vector2(5, 8), "anims": anims, "charge": 0.45})


class Part extends Node2D:
	var shape: String
	var col: Color
	var anim := 0.0
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		PartDraw.draw_part(self, shape, Vector2.ZERO, Vector2.RIGHT, col, t, CellDesign.HEX, anim)


func _mk(body: String, parts: Array) -> CellDesign:
	var d := CellDesign.new()
	d.arch = "bakterie"
	d.init_nucleus()
	d.color = Color("53db9e")
	d.wobble = 0.5
	d.body = body
	for e in parts:
		d.add_part(PartDB.make_inst(e[0], 1), e[1], e[2], e[3])
	return d


func _ready() -> void:
	var designs := [
		["Pfeilzelle", _mk("pfeil", [["sichelkiefer", 1, 0, 0], ["schubgeissel", -1, 0, 3], ["faltenkraftwerk", 0, 1, 0], ["mito", 0, -1, 0]])],
		["Schildzelle", _mk("schild", [["widerhakendorn", 1, 0, 0], ["pulsvakuole", 0, -1, 0], ["wall", 1, -1, 0], ["flagellum", -1, 0, 3], ["chloro", 0, 1, 0]])],
		["Knospenzelle", _mk("knospe", [["sporentrichter", 1, 0, 0], ["pulsvakuole", -1, 1, 0], ["faltenkraftwerk", 0, -1, 0], ["cilia", -1, 0, 3]])],
	]
	for i in designs.size():
		var smp := Sample.new()
		smp.d = designs[i][1]
		smp.t = i * 0.7
		smp.position = Vector2(270 + i * 530, 250)
		smp.scale = Vector2.ONE * 1.9
		add_child(smp)
		_label(str(designs[i][0]), Vector2(200 + i * 530, 30), 24)
	var ids := ["sichelkiefer", "widerhakendorn", "sporentrichter", "schubgeissel", "faltenkraftwerk", "pulsvakuole"]
	for i in ids.size():
		for row in 2:
			var p := Part.new()
			p.shape = PartDB.PARTS[ids[i]]["shape"]
			p.col = PartDB.PARTS[ids[i]]["col"]
			p.anim = 0.0 if row == 0 else (0.4 if ids[i] == "faltenkraftwerk" else 1.0)
			if ids[i] == "faltenkraftwerk" and row == 0:
				p.anim = 1.0
			p.position = Vector2(110 + i * 255, 590 + row * 150)
			p.scale = Vector2.ONE * 2.0
			add_child(p)
		_label(str(PartDB.PARTS[ids[i]]["name"]), Vector2(60 + i * 255, 500), 18)
	_label("Ruhe", Vector2(1540, 580), 14)
	_label("Auslösen", Vector2(1515, 730), 14)


func _label(txt: String, pos: Vector2, size: int) -> void:
	var l := Label.new()
	l.text = txt
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	add_child(l)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1600, 900), Color("05191e"))
