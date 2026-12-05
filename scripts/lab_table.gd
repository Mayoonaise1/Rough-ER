class_name LabTable
extends Control
## Der Labortisch zwischen zwei Proben: Die nächsten Petrischalen stehen beschriftet bereit.
## Mit der Maus über einer Schale wird sie scharfgestellt (man erahnt ihren Inhalt),
## ein Klick schiebt sie unter das Objektiv und zoomt hinein.

const DISH_R := 140.0
const LETTERS := ["A", "B", "C", "D"]

var main = null
var dishes: Array = []
var hovered := -1
var chosen := -1
var anim := 0.0
var done := false
var t := 0.0
var rng := RandomNumberGenerator.new()
var mag := 40
const MAGS := [10, 40, 100]


func setup(p_main, exits: Array) -> void:
	main = p_main
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	rng.randomize()
	for i in exits.size():
		dishes.append(_make_dish(exits[i], i))


func _make_dish(info: Dictionary, i: int) -> Dictionary:
	var typ: String = info["type"]
	var biome_id: String = info.get("biome", "ursuppe")
	var b: Dictionary = PartDB.BIOMES[biome_id]
	var diff := Run.difficulty(info)
	var previews: Array = []
	var n_small := 0
	match typ:
		"combat":
			n_small = 4
		"elite":
			n_small = 2
			previews.append({"d": PartDB.gen_enemy_design(biome_id, diff + 2.0, rng, 4), "p": Vector2(0, -10), "s": 0.9, "rot": rng.randf() * TAU})
		"treasure", "mutagen", "merchant":
			n_small = 2
		"boss":
			var bd: CellDesign = Run.boss_design(info, diff, rng)
			previews.append({"d": bd, "p": Vector2.ZERO, "s": 0.42 if bd.drug != "" else 0.75, "rot": rng.randf() * TAU})
	for k in n_small:
		var pos := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, DISH_R * 0.5)
		previews.append({"d": PartDB.gen_enemy_design(biome_id, diff, rng), "p": pos, "s": 0.6, "rot": rng.randf() * TAU})
	var blotches: Array = []
	var pal: Array = b["pal"]
	for k in 6:
		blotches.append({"p": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, DISH_R * 0.7),
			"r": rng.randf_range(25.0, 70.0), "c": pal[rng.randi() % pal.size()]})
	var title := "Probe %d-%s" % [int(info.get("segment", 0)) + 1, LETTERS[i % LETTERS.size()]]
	var line2: String = "Nährmedium: " + str(b.get("medium", b["name"]))
	var line3: String = "%s · %s" % [Arena.TYPE_NAMES[typ], Arena.TYPE_SUBS[typ]]
	var line4 := ""
	var label_col := Color(0.93, 0.9, 0.78)
	if info.has("reward"):
		line3 = "%s · Belohnung: %s" % [Arena.TYPE_NAMES[typ], Run.REWARD_NAMES[info["reward"]]]
	if info.has("curse"):
		line4 = "KONTAMINIERT (%s) · Beute ×2" % Run.CURSE_SHORT[info["curse"]]
		label_col = Color(1.0, 0.8, 0.88)
	if typ == "merchant":
		label_col = Color(0.95, 0.88, 0.6)
	if typ == "boss":
		title = "AUFFÄLLIG! " + title
		var bname: String = b["boss"]
		if info.get("champ") != null:
			bname = "Champion: " + str(info["champ"]["design"].get("name", "?"))
		elif PartDB.DRUG_DEFS.has(str(info.get("drug", ""))):
			bname = "Medikament: " + str(PartDB.DRUG_DEFS[info["drug"]]["name"])
		line3 = "%s · %s" % [bname, Arena.TYPE_SUBS[typ]]
		label_col = Color(1.0, 0.72, 0.68)
	elif typ == "hub":
		title = "Brutschrank"
		line2 = "Inkubation bei 37 °C"
		label_col = Color(0.78, 0.95, 0.85)
	elif typ == "victory":
		title = "Endprobe"
		line2 = "Der Urozean liegt dir zu Füßen"
		label_col = Color(1.0, 0.9, 0.6)
	elif typ == "elite":
		label_col = Color(1.0, 0.9, 0.62)
	if info.get("secret", false):
		title = "Probe ???"
		line2 = "Etikett unleserlich"
		line3 = "Inhalt unbekannt · Bonus-Beute"
		line4 = ""
		label_col = Color(0.8, 0.8, 0.85)
		previews = []
	return {"info": info, "typ": typ, "biome": b, "previews": previews, "blotches": blotches,
		"title": title, "line2": line2, "line3": line3, "line4": line4, "label_col": label_col, "secret": info.get("secret", false),
		"focus": 0.0, "alpha": 1.0, "tilt": rng.randf_range(-0.06, 0.06), "pos": Vector2.ZERO, "scale": 1.0}


func _base_pos(i: int) -> Vector2:
	var n := dishes.size()
	var spacing: float = minf(420.0, size.x / float(n + 1) * 1.1)
	return Vector2(size.x * 0.5 + (i - (n - 1) / 2.0) * spacing, size.y * 0.6)


func _stage_pos() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.34)


func _gui_input(event: InputEvent) -> void:
	if chosen >= 0:
		return
	if event is InputEventMouseMotion:
		hovered = -1
		for i in dishes.size():
			if (event.position as Vector2).distance_to(dishes[i]["pos"]) < DISH_R * 1.1:
				hovered = i
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for k in MAGS.size():
			if (event.position as Vector2).distance_to(_mag_pos(k)) < 30.0:
				_set_mag(MAGS[k])
				accept_event()
				return
		if hovered >= 0:
			_choose(hovered)
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	# Controller / Pfeiltasten: Schale wählen und bestätigen
	if chosen >= 0 or event is InputEventKey:
		return
	if event.is_action_pressed("next_sample"):
		_set_mag(MAGS[(MAGS.find(mag) + 1) % MAGS.size()])
		return
	if event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
		hovered = (hovered + 1) % dishes.size()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
		hovered = (hovered - 1 + dishes.size()) % dishes.size()
	elif event.is_action_pressed("ui_accept") and hovered >= 0:
		_choose(hovered)


func _unhandled_key_input(event: InputEvent) -> void:
	if chosen < 0 and event is InputEventKey and event.pressed:
		if event.keycode == KEY_M:
			_set_mag(MAGS[(MAGS.find(mag) + 1) % MAGS.size()])
			return
		if event.keycode in [KEY_RIGHT, KEY_DOWN]:
			hovered = (hovered + 1) % dishes.size()
			return
		if event.keycode in [KEY_LEFT, KEY_UP]:
			hovered = (hovered - 1 + dishes.size()) % dishes.size()
			return
		if event.keycode in [KEY_ENTER, KEY_SPACE] and hovered >= 0:
			_choose(hovered)
			return
	if chosen >= 0 or not (event is InputEventKey) or not event.pressed:
		return
	var k: int = event.keycode - KEY_1
	if k >= 0 and k < dishes.size():
		_choose(k)


func _mag_pos(k: int) -> Vector2:
	return Vector2(size.x * 0.5 + 150.0 + k * 70.0, size.y * 0.09)


func _set_mag(m: int) -> void:
	mag = m
	Sfx.play("ui")


func _choose(i: int) -> void:
	Sfx.play("ui")
	var inf: Dictionary = dishes[i]["info"]
	if inf["type"] in ["combat", "elite", "treasure", "mutagen"]:
		inf["mag"] = mag
	chosen = i
	anim = 0.0


func _process(delta: float) -> void:
	t += delta
	for i in dishes.size():
		var d: Dictionary = dishes[i]
		var want: float = 1.0 if (i == hovered or i == chosen) else 0.0
		d["focus"] = move_toward(float(d["focus"]), want, delta * 3.5)
		var base := _base_pos(i)
		d["pos"] = base
		d["scale"] = 1.0 + float(d["focus"]) * 0.08
		if chosen >= 0:
			if i != chosen:
				d["alpha"] = maxf(0.0, float(d["alpha"]) - delta * 3.0)
			else:
				var p1: float = clampf(anim / 0.6, 0.0, 1.0)
				var p2: float = clampf((anim - 0.6) / 0.6, 0.0, 1.0)
				p1 = p1 * p1 * (3.0 - 2.0 * p1)
				d["pos"] = base.lerp(_stage_pos(), p1)
				d["scale"] = 1.08 + p2 * p2 * 9.0
	if chosen >= 0:
		anim += delta
		if anim >= 1.2 and not done:
			done = true
			main.on_sample_chosen(dishes[chosen]["info"])
	queue_redraw()


# ------------------------------------------------------------------ Zeichnen

func _text(pos: Vector2, s: String, sz: int, col: Color, center: bool = true) -> void:
	var font := ThemeDB.fallback_font
	var p := pos
	if center:
		p.x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x * 0.5
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _draw() -> void:
	var w := size.x
	var h := size.y
	# Wand und Tischplatte
	draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.05, 0.07))
	draw_rect(Rect2(0, h * 0.42, w, h * 0.58), Color(0.08, 0.09, 0.11))
	draw_rect(Rect2(0, h * 0.42, w, 4), Color(0.25, 0.3, 0.35, 0.5))
	for i in 12:
		var y: float = h * 0.42 + pow(i / 11.0, 1.6) * h * 0.58
		draw_line(Vector2(0, y), Vector2(w, y), Color(1, 1, 1, 0.025), 1.0)
	# Lichtkegel der Lampe
	var st := _stage_pos()
	for k in 6:
		draw_circle(st + Vector2(0, h * 0.25), 520.0 - k * 70.0, Color(0.6, 0.85, 1.0, 0.02))
	# Mikroskop-Objektiv
	var ox: float = w * 0.5
	draw_rect(Rect2(ox - 70, 0, 140, h * 0.1), Color(0.22, 0.24, 0.27))
	draw_rect(Rect2(ox - 70, 0, 20, h * 0.1), Color(0.32, 0.34, 0.38))
	draw_rect(Rect2(ox - 48, h * 0.1, 96, h * 0.07), Color(0.17, 0.18, 0.2))
	draw_rect(Rect2(ox - 48, h * 0.13, 96, 8), Color(0.9, 0.25, 0.25))
	draw_rect(Rect2(ox - 30, h * 0.17, 60, h * 0.035), Color(0.12, 0.13, 0.15))
	var cone := PackedVector2Array([Vector2(ox - 26, h * 0.205), Vector2(ox + 26, h * 0.205),
		Vector2(st.x + DISH_R, st.y), Vector2(st.x - DISH_R, st.y)])
	draw_colored_polygon(cone, Color(0.8, 0.95, 1.0, 0.04 + sin(t * 2.0) * 0.01))
	draw_arc(st, DISH_R + 14.0, 0, TAU, 64, Color(0.6, 0.8, 0.9, 0.12), 2.0, true)
	_text(st + Vector2(0, DISH_R + 34.0), "Objektiv-Tisch", 13, Color(0.5, 0.65, 0.75, 0.6))
	# Kopfzeile / Laborjournal
	_text(Vector2(40, 52), "UNTERSUCHUNG Nr. %d" % (Run.rooms_cleared + 1), 30, Color(0.5, 1.0, 0.9), false)
	_text(Vector2(40, 82), "Wähle die nächste Probe für das Mikroskop", 18, Color(0.7, 0.85, 0.95), false)
	_text(Vector2(40, 112), "%s · Leben %s · Biomasse %d · DNA %d · Teile %d/%d" % [Run.design.cell_name,
		"voll" if Run.hp < 0.0 else str(int(Run.hp)), Run.biomass, Run.dna, Run.design.count_parts(), Run.capacity()],
		15, Color(0.6, 0.7, 0.8), false)
	_text(Vector2(w * 0.5, h - 28), "Maus über eine Schale: scharfstellen · Klick oder Taste 1–%d: unters Mikroskop · M / Klick aufs Objektiv: Vergrößerung" % dishes.size(),
		14, Color(0.55, 0.65, 0.75, 0.8))
	_text(Vector2(40, 136), "%s · %s" % [Run.bsl_name(), Run.bsl_text(Run.bsl)], 13, Color(1.0, 0.8, 0.45, 0.8), false)
	var pt := Run.pressure_text()
	if pt != "":
		_text(Vector2(40, 158), pt, 14, Color(1.0, 0.65, 0.4), false)
	var notes: Array = Meta.data.get("notes", [])
	if not notes.is_empty():
		var nid: String = notes[notes.size() - 1]
		_text(Vector2(w - 420, 52), "Laborjournal, Notiz %d:" % notes.size(), 14, Color(0.6, 0.75, 0.7), false)
		_note_lines(Vector2(w - 420, 74), str(Meta.NOTES.get(nid, "")))
	# Objektivrevolver
	for k in MAGS.size():
		var mp := _mag_pos(k)
		var on: bool = MAGS[k] == mag
		draw_circle(mp, 26.0, Color(0.25, 0.27, 0.3) if not on else Color(0.3, 0.55, 0.55))
		draw_arc(mp, 26.0, 0, TAU, 32, Color(0.5, 1.0, 0.9, 0.9) if on else Color(0.5, 0.55, 0.6, 0.6), 2.0, true)
		_text(mp + Vector2(0, 6), "%d×" % MAGS[k], 16, Color(0.9, 1.0, 1.0) if on else Color(0.6, 0.65, 0.7))
	var mdesc := {10: "10×: viele kleine Zellen, etwas weniger Beute", 40: "40×: Standard", 100: "100×: wenige riesige Zellen, +60 % Beute"}
	_text(_mag_pos(1) + Vector2(0, 50), mdesc[mag], 13, Color(0.6, 0.85, 0.85))
	# Schalen: die gewählte zuletzt (liegt oben)
	var order: Array = range(dishes.size())
	if chosen >= 0:
		order.erase(chosen)
		order.append(chosen)
	for i in order:
		_draw_dish(dishes[i])
	if chosen >= 0:
		var p2: float = clampf((anim - 0.75) / 0.45, 0.0, 1.0)
		var bgc: Color = dishes[chosen]["biome"]["bg"]
		draw_rect(Rect2(0, 0, w, h), Color(bgc.r, bgc.g, bgc.b, p2))


func _note_lines(pos: Vector2, txt: String) -> void:
	var words := txt.split(" ")
	var line := ""
	var y := pos.y
	var font := ThemeDB.fallback_font
	for wd in words:
		var tl := (line + " " + wd).strip_edges()
		if font.get_string_size(tl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > 380.0:
			_text(Vector2(pos.x, y), line, 13, Color(0.75, 0.85, 0.8, 0.85), false)
			y += 17.0
			line = wd
		else:
			line = tl
	if line != "":
		_text(Vector2(pos.x, y), line, 13, Color(0.75, 0.85, 0.8, 0.85), false)


func _draw_dish(d: Dictionary) -> void:
	var a: float = d["alpha"]
	if a <= 0.01:
		return
	var c: Vector2 = d["pos"]
	var sc: float = d["scale"]
	var r: float = DISH_R * sc
	var f: float = d["focus"]
	var b: Dictionary = d["biome"]
	var bgc: Color = b["bg"]
	var agar := bgc.lightened(0.12)
	# Schatten
	draw_colored_polygon(PartDraw.ellipse(c + Vector2(16, 26) * sc, r * 1.02, r * 0.98, 0.0, 40), Color(0, 0, 0, 0.4 * a))
	# Nährboden
	draw_circle(c, r, Color(agar.r, agar.g, agar.b, a))
	for bl in d["blotches"]:
		var bc: Color = bl["c"]
		draw_circle(c + (bl["p"] as Vector2) * sc, float(bl["r"]) * sc, Color(bc.r, bc.g, bc.b, 0.08 * a))
	# Inhalt
	match d["typ"]:
		"treasure":
			draw_circle(c + Vector2(-20, 10) * sc, 26.0 * sc, Color(1.0, 0.8, 0.3, 0.6 * a))
			draw_circle(c + Vector2(-20, 10) * sc, 12.0 * sc, Color(2.0, 1.6, 0.6, a))
		"mutagen":
			for k in 3:
				draw_arc(c, (20.0 + k * 14.0) * sc, t * (1.0 + k), t * (1.0 + k) + PI * 1.3, 24, Color(1.5, 0.6, 2.0, 0.6 * a), 3.0, true)
		"hub":
			for k in 5:
				var hp2 := c + Vector2.from_angle(k * TAU / 5.0 + t * 0.3) * 60.0 * sc
				draw_circle(hp2, 12.0 * sc, Color(0.5, 1.6, 1.1, 0.7 * a))
			draw_circle(c, 26.0 * sc, Color(0.4, 2.0, 1.5, 0.5 * a))
		"victory":
			for k in 4:
				draw_circle(c, (90.0 - k * 20.0) * sc, Color(1.6, 1.3, 0.5, 0.12 * a))
		"merchant":
			for k in 4:
				var mp2 := c + Vector2(-54 + k * 36, 30) * sc
				draw_rect(Rect2(mp2 - Vector2(12, 12) * sc, Vector2(24, 24) * sc), Color(1.0, 0.85, 0.4, 0.5 * a))
	if d["secret"]:
		_text(c + Vector2(0, 26) * sc, "?", int(70 * sc), Color(0.9, 0.9, 1.0, 0.6 * a))
	if d["info"].has("curse"):
		for k in 3:
			var ca: float = t * 0.5 + k * TAU / 3.0
			draw_arc(c, r * 0.82, ca, ca + 0.7, 16, Color(1.6, 0.3, 0.9, 0.5 * a), 6.0 * sc, true)
	for pv in d["previews"]:
		var pd: CellDesign = pv["d"]
		var ps: float = float(pv["s"]) * sc
		draw_set_transform(c + (pv["p"] as Vector2) * sc, float(pv["rot"]) + sin(t * 0.4) * 0.2, Vector2(ps, ps))
		PartDraw.draw_cell(self, pd, t + float(pv["rot"]), {})
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Unschärfe-Schleier, verschwindet beim Scharfstellen
	draw_circle(c, r, Color(agar.r, agar.g, agar.b, (0.72 * (1.0 - f)) * a))
	for k in 3:
		draw_arc(c, r * (0.3 + k * 0.25), 0, TAU, 40, Color(1, 1, 1, 0.03 * (1.0 - f) * a), 18.0 * sc, true)
	# Glasschale
	draw_arc(c, r, 0, TAU, 64, Color(0.8, 0.92, 1.0, 0.4 * a), 5.0 * sc, true)
	draw_arc(c, r + 7.0 * sc, 0, TAU, 64, Color(0.8, 0.92, 1.0, 0.18 * a), 3.0 * sc, true)
	draw_arc(c, r - 6.0 * sc, PI * 1.1, PI * 1.45, 24, Color(1.6, 1.7, 1.8, 0.55 * a), 4.0 * sc, true)
	if f > 0.05:
		draw_arc(c, r + 16.0 * sc, -t, -t + TAU * 0.3, 24, Color(0.5, 1.6, 1.4, f * a), 2.0, true)
	# Etikett
	if sc < 1.5:
		var lp := c + Vector2(0, r + 46.0)
		draw_set_transform(lp, float(d["tilt"]), Vector2.ONE)
		var lw := 310.0
		var lc: Color = d["label_col"]
		var lh := 72.0 if d["line4"] == "" else 92.0
		draw_rect(Rect2(-lw * 0.5 + 3, -26 + 4, lw, lh), Color(0, 0, 0, 0.3 * a))
		draw_rect(Rect2(-lw * 0.5, -26, lw, lh), Color(lc.r, lc.g, lc.b, a))
		draw_rect(Rect2(-lw * 0.5 - 8, -30, 36, 14), Color(1, 1, 0.9, 0.35 * a))
		draw_rect(Rect2(lw * 0.5 - 28, -30, 36, 14), Color(1, 1, 0.9, 0.35 * a))
		var ink := Color(0.12, 0.13, 0.22, a)
		var ink2 := Color(0.6, 0.1, 0.1, a) if d["typ"] == "boss" else ink
		_text(Vector2(0, -4), d["title"], 18, ink2)
		_text(Vector2(0, 17), d["line2"], 13, ink)
		_text(Vector2(0, 36), d["line3"], 13, ink2)
		if d["line4"] != "":
			_text(Vector2(0, 56), d["line4"], 12, Color(0.6, 0.05, 0.35, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
