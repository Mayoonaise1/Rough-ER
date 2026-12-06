extends Node2D
## Testhilfe: Zellen im Shader-Look (Spieler-Archetypen oben, Gegnerrollen unten), vergrößert.

class Sample extends Node2D:
	var d: CellDesign
	var t := 0.0

	func _ready() -> void:
		material = CellBody.material()

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		PartDraw.draw_cell(self, d, t, {"shadow": Vector2(5, 8), "organic": true})


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.09, 0.1)
	bg.size = Vector2(1600, 900)
	add_child(bg)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var designs := []
	for a in ["bakterie", "amoebe", "virus", "phage"]:
		designs.append(Run.build_start_design(a, 2, rng))
	for role in ["rammer", "panzer", "sniper", "heiler", "faenger", "minenleger", "teiler", "kaperer"]:
		designs.append(PartDB.gen_role_design(role, "ursuppe", 3.0, rng, 0))
	for f in ["zangengleiter", "stachelzyste", "perlenschnur"]:
		designs.append(PartDB.gen_role_design(f, "ursuppe", 3.0, rng, 0))
	for i in designs.size():
		var smp := Sample.new()
		smp.d = designs[i]
		var row: int = i / 5
		var col: int = i % 5
		smp.position = Vector2(170 + col * 315, 140 + row * 300)
		smp.scale = Vector2.ONE * (2.0 if row == 0 else 1.6)
		smp.rotation = -0.3
		add_child(smp)
