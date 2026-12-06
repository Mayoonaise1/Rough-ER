extends Node2D
## Testhilfe: drei Beispielzellen mit vielen Anhängen und Waffen, je Zeile ein Teile-Stil
## (bisher, Vorschlag A Anatomisch, Vorschlag B Glas-Chitin), im Level-Look mit Zell-Shader.

var style := 0
var close_design := -1  ## >= 0: Nahaufnahme dieses Designs, Spalten = Stile


class Sample extends Node2D:
	var d: CellDesign
	var t := 0.0
	var st := 0
	var anims := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

	func _ready() -> void:
		material = CellBody.material()

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		PartArt.style = st
		PartDraw.draw_cell(self, d, t, {"shadow": Vector2(5, 8), "organic": true, "anims": anims})
		PartArt.style = 0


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


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.09, 0.1)
	bg.size = Vector2(1600, 900)
	add_child(bg)
	var designs := [
		_design("amoebe", Color(0.95, 0.6, 0.45), [["mouth", 1, 0], ["claw", 0, -1], ["claw", 1, 1, 1], ["flagellum", -1, 0], ["mito", 0, 1], ["cilia", -1, 1]]),
		_design("bakterie", Color(0.35, 0.9, 0.5), [["spike", 2, 0], ["toxin", 0, -1], ["needle", 1, -1], ["harpoon", 0, 1, 1], ["twin_flagellum", -2, 0], ["jet", -1, 1]]),
		_design("amoebe", Color(0.55, 0.7, 1.0), [["lance", 1, 0], ["stinger", 1, -1], ["spore", -1, -1, 4], ["fin", -1, 1], ["grab_arm", 0, 1], ["cilia", -1, 0]]),
	]
	var labels := ["Bisher", "Vorschlag A: Anatomisch", "Vorschlag B: Glas-Chitin"]
	if close_design >= 0:
		for col in 3:
			var cl := Label.new()
			cl.text = labels[col]
			cl.position = Vector2(30 + col * 533, 14)
			cl.add_theme_font_size_override("font_size", 26)
			add_child(cl)
			var cs := Sample.new()
			cs.d = designs[close_design]
			cs.st = col
			cs.position = Vector2(266 + col * 533, 470)
			cs.scale = Vector2.ONE * 3.5
			cs.rotation = -0.25
			add_child(cs)
		return
	for row in 3:
		var l := Label.new()
		l.text = labels[row]
		l.position = Vector2(20, 6 + row * 296)
		l.add_theme_font_size_override("font_size", 22)
		add_child(l)
		for i in designs.size():
			var smp := Sample.new()
			smp.d = designs[i]
			smp.st = row
			smp.position = Vector2(300 + i * 500, 160 + row * 296)
			smp.scale = Vector2.ONE * 2.3
			smp.rotation = -0.25
			add_child(smp)
