extends Node2D
## Vorschau (noch nicht im Spiel): dieselben Zellen oben in der Editor-Ansicht,
## unten in einer organischeren Level-Ansicht. Im Level verschmelzen die Bauteile
## mit der Zelle: Organellen schimmern weich durchs Zytoplasma, Anhänge wachsen aus
## der Membran, alle Farben werden zur Zellfarbe hin gezogen.

var t := 0.0


class Sample extends Node2D:
	var d: CellDesign
	var organic := false
	var t := 0.0
	var bg := Color(0.02, 0.1, 0.12)

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		if organic:
			OrganicLook.draw(self, d, t, bg)
		else:
			PartDraw.draw_cell(self, d, t, {"shadow": Vector2(5, 8)})


class OrganicLook:
	static func tone(c: Color, cell: Color, bg: Color, k: float) -> Color:
		# Bauteilfarbe zur Zellfarbe ziehen, etwas Umgebungsfarbe beimischen
		var r := c.lerp(cell, k)
		return r.lerp(bg.lightened(0.3), 0.08)

	static func draw(ci: CanvasItem, d: CellDesign, t: float, bg: Color) -> void:
		var pts := d.outline(t)
		var s := CellDesign.HEX
		var e := d.extent()
		var col: Color = tone(d.color, d.color, bg, 0.0)
		var widx := {}
		Vis.blob_ellipse(ci, Vector2(8, 12), e * 1.5, e * 1.35, Color(0, 0, 0, 0.4))
		Vis.blob(ci, Vector2.ZERO, e * 2.1, Color(col.r, col.g, col.b, 0.09))
		# 1) Anhänge: in Zellfarbe, mit weichem Ansatz aus der Membran
		for i in d.parts.size():
			var p: Dictionary = d.parts[i]
			var def: Dictionary = PartDB.PARTS[p["inst"]["id"]]
			if not PartDraw.is_appendage(def["cat"], def["shape"]):
				continue
			var pos := CellDesign.hex_to_px(int(p["q"]), int(p["r"]))
			var dir := CellDesign.dir_vec(int(p["rot"]))
			var ac := tone(def["col"], col, bg, 0.55)
			PartDraw.draw_part(ci, def["shape"], pos, dir, ac, t, s, 0.0)
			Vis.blob(ci, pos + dir * s * 0.3, s * 1.1, Color(col.r * 0.8, col.g * 0.8, col.b * 0.8, 0.45))
		# 2) Zytoplasma: dunkler Saum, leuchtendes Inneres
		ci.draw_colored_polygon(pts, Color(col.r * 0.35, col.g * 0.38, col.b * 0.42, 0.62))
		var mid := PackedVector2Array()
		for q in pts:
			mid.append(q * 0.86 + Vector2(-e * 0.04, -e * 0.06))
		ci.draw_colored_polygon(mid, Color(col.r * 0.6, col.g * 0.62, col.b * 0.62, 0.3))
		Vis.blob(ci, Vector2(-e * 0.12, -e * 0.15), e * 1.05, Color(col.r * 1.1, col.g * 1.15, col.b * 1.15, 0.2))
		# Zytoplasmaströmung
		for k in 26:
			var a: float = k * 2.39996 + t * 0.15 * (1.0 if k % 2 == 0 else -0.7)
			var rr: float = e * (0.15 + fposmod(k * 0.173, 0.68))
			ci.draw_circle(Vector2.from_angle(a) * rr, 0.9 + (k % 3) * 0.35, Color(col.r * 1.4, col.g * 1.4, col.b * 1.4, 0.22))
		# 3) Organellen: weiche Leuchtflecken statt harter Symbole
		for i in d.parts.size():
			var p: Dictionary = d.parts[i]
			var def: Dictionary = PartDB.PARTS[p["inst"]["id"]]
			if PartDraw.is_appendage(def["cat"], def["shape"]):
				continue
			var pos := CellDesign.hex_to_px(int(p["q"]), int(p["r"]))
			var oc := tone(def["col"], col, bg, 0.45)
			var pulse: float = 0.85 + 0.15 * sin(t * 2.0 + i * 1.7)
			if def["cat"] == "core":
				# Kern: großer, matter Körper mit leuchtendem Kernkörperchen
				Vis.blob(ci, pos, s * 1.9, Color(col.r * 0.5, col.g * 0.55, col.b * 0.6, 0.55))
				ci.draw_circle(pos, s * 0.78, Color(col.r * 0.55, col.g * 0.6, col.b * 0.62, 0.55))
				ci.draw_arc(pos, s * 0.78, 0, TAU, 32, Color(col.r * 1.3, col.g * 1.3, col.b * 1.3, 0.35), 1.5, true)
				Vis.blob(ci, pos + Vector2(s * 0.12, s * 0.08), s * 0.7, Color(1.4, 1.5, 1.1, 0.5 * pulse))
				ci.draw_circle(pos + Vector2(s * 0.12, s * 0.08), s * 0.16, Color(1.6, 1.7, 1.3, 0.9))
				continue
			# Form nur angedeutet: längliche Kraftwerke, runde Bläschen
			var ang: float = CellDesign.dir_vec(int(p["rot"])).angle() + sin(t * 0.7 + i) * 0.2
			var elong: float = 1.6 if def["shape"] in ["mito", "chloro", "golgi", "secretor", "symbiont"] else 1.0
			Vis.blob_ellipse(ci, pos, s * 0.95 * elong, s * 0.95, Color(oc.r, oc.g, oc.b, 0.45 * pulse))
			ci.draw_colored_polygon(PartDraw.ellipse(pos, s * 0.36 * elong, s * 0.3, ang, 14), Color(oc.r * 0.9, oc.g * 0.9, oc.b * 0.9, 0.35))
			Vis.blob(ci, pos, s * 0.45, Color(oc.r * 1.8, oc.g * 1.8, oc.b * 1.8, 0.55 * pulse))
		# 4) Membran: Fresnel-Saum und feine Leuchtkante
		for k in 4:
			var band := PackedVector2Array()
			var f: float = 1.0 - 0.035 * float(k + 1)
			for q in pts:
				band.append(q * f)
			ci.draw_polyline(PartDraw.closed(band), Color(col.r, col.g, col.b, 0.26 - k * 0.06), 4.5 - k, true)
		ci.draw_polyline(PartDraw.closed(pts), Color(col.r, col.g, col.b, 0.22), 6.0, true)
		ci.draw_polyline(PartDraw.closed(pts), Color(col.r * 1.5, col.g * 1.5, col.b * 1.45, 0.95), 1.4, true)
		ci.draw_colored_polygon(PartDraw.ellipse(Vector2(-e * 0.38, -e * 0.42), e * 0.25, e * 0.1, -0.6, 12), Color(1, 1, 1, 0.1))
		ci.draw_circle(Vector2(-e * 0.45, -e * 0.48), maxf(1.4, e * 0.045), Color(1.3, 1.3, 1.3, 0.45))


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var designs: Array = []
	var labels: Array = []
	for a in ["bakterie", "amoebe", "virus", "phage"]:
		designs.append(Run.build_start_design(a, 1, rng))
		labels.append(str(PartDB.ARCHETYPES[a]["name"]))
	# ausgebaute Bakterie, wie nach einigen Räumen
	var big := Run.build_start_design("bakterie", 2, rng)
	for e in [["spike", 2, -1, 0], ["mito", 0, 1, 0], ["ribosome", 0, -1, 0], ["wall", 1, 1, 1], ["cilia", -1, 1, 3], ["eye", 1, -1, 0]]:
		big.add_group(PartDB.make_inst(e[0], 2, rng), e[1], e[2], e[3])
	designs.append(big)
	labels.append("Bakterie, ausgebaut")
	designs.append(PartDB.gen_enemy_design("ursuppe", 3.0, rng))
	labels.append("Gegner (Ursuppe)")
	for i in designs.size():
		for row in 2:
			var smp := Sample.new()
			smp.d = designs[i]
			smp.organic = row == 1
			smp.t = i * 0.6
			smp.position = Vector2(140 + i * 262, 250 + row * 400)
			smp.scale = Vector2.ONE * 1.55
			add_child(smp)
		var l := Label.new()
		l.text = labels[i]
		l.position = Vector2(70 + i * 262, 400)
		l.add_theme_font_size_override("font_size", 17)
		add_child(l)
	for row in 2:
		var h := Label.new()
		h.text = "Editor-Ansicht (Teile klar erkennbar)" if row == 0 else "Level-Ansicht (Vorschlag: organisch, einheitliche Farbwelt)"
		h.position = Vector2(30, 40 + row * 410)
		h.add_theme_font_size_override("font_size", 22)
		h.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
		add_child(h)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1600, 900), Color(0.015, 0.06, 0.07))
	draw_rect(Rect2(0, 0, 1600, 440), Color(0.06, 0.08, 0.1))
	for k in 14:
		Vis.blob(self, Vector2(fposmod(k * 397.0, 1600.0), 470.0 + fposmod(k * 151.0, 420.0)), 120.0, Color(0.1, 0.35, 0.3, 0.12))
