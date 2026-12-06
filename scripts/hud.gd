class_name Hud
extends Control

var arena = null
var toasts: Array = []
var t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func toast(text: String, col: Color = Color.WHITE) -> void:
	toasts.append({"text": text, "c": col, "life": 3.5})
	if toasts.size() > 6:
		toasts.pop_front()


func _process(delta: float) -> void:
	t += delta
	var keep: Array = []
	for it in toasts:
		it["life"] = float(it["life"]) - delta
		if float(it["life"]) > 0.0:
			keep.append(it)
	toasts = keep
	queue_redraw()


func _bar(pos: Vector2, sz: Vector2, ratio: float, col: Color, label: String = "") -> void:
	draw_rect(Rect2(pos - Vector2(2, 2), sz + Vector2(4, 4)), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(pos, Vector2(sz.x * clampf(ratio, 0.0, 1.0), sz.y)), col)
	draw_rect(Rect2(pos, Vector2(sz.x * clampf(ratio, 0.0, 1.0), sz.y * 0.35)), Color(1, 1, 1, 0.18))
	if label != "":
		_text(pos + Vector2(8, sz.y - 5), label, 15, Color.WHITE)


func _text(pos: Vector2, s: String, size: int, col: Color, center: bool = false) -> void:
	var font := ThemeDB.fallback_font
	var p := pos
	if center:
		p.x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.75))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw_vignette() -> void:
	# Blick durchs Okular: weicher, runder Rand
	var c := size * 0.5
	var r0: float = size.length() * 0.40
	var steps := 18
	var step_w: float = size.length() * 0.012
	for i in steps:
		var k: float = float(i) / float(steps - 1)
		draw_arc(c, r0 + i * step_w, 0, TAU, 96, Color(0.0, 0.01, 0.02, 0.05 + k * 0.06), step_w + 1.0)
	draw_arc(c, r0 + steps * step_w + size.length() * 0.25, 0, TAU, 96, Color(0.0, 0.01, 0.02, 0.92), size.length() * 0.5)
	draw_arc(c, r0 - 2.0, 0, TAU, 96, Color(0.6, 0.9, 1.0, 0.04), 2.0, true)


func _draw_arch_info(p, y: float) -> void:
	var nb := 0
	for prt in Run.design.parts:
		if bool(prt.get("broken", false)) and not bool(prt.get("hijack", false)):
			nb += 1
	if not Run.symbionts.is_empty() or Run.colony > 0:
		var names: Array = []
		for sid in Run.symbionts:
			names.append(str(Run.symbiont_def(sid)["name"]))
		var txt := ""
		if not names.is_empty():
			txt = "Endosymbionten: " + ", ".join(PackedStringArray(names))
		if Run.colony > 0:
			txt += ("  ·  " if txt != "" else "") + ("Vielzeller" if Run.multicell else "Kolonie") + " (%d Tochterzellen)" % Run.colony
		_text(Vector2(24, y), txt, 14, Color(0.6, 1.0, 0.75))
		y += 18.0
	if not p.hijack.is_empty():
		_text(Vector2(24, y), "Gekaperte Teile: %d – sie erholen sich gleich" % p.hijack.size(), 14, Color(0.9, 0.55, 1.0))
		y += 18.0
	if Run.weakness != "":
		_text(Vector2(24, y), "Erbschwäche: " + str(Run.WEAKNESSES[Run.weakness]["name"]), 14, Color(1.0, 0.55, 0.5))
		y += 18.0
	if nb > 0:
		_text(Vector2(24, y), "Abgerissene Teile: %d – am Evo-Knoten nachwachsen lassen" % nb, 15, Color(1.0, 0.55, 0.45))
		y += 20.0
	match Run.arch:
		"bakterie":
			var parts: Array = []
			var names := {"contact": "Nahkampf", "proj": "Projektile", "poison": "Gift", "area": "Flächen"}
			for k in p.resist:
				if float(p.resist[k]) >= 1.0:
					parts.append("%s %d%%" % [names[k], int(p.resist[k])])
			_text(Vector2(24, y), "Resistenz: " + (", ".join(PackedStringArray(parts)) if not parts.is_empty() else "–"), 15, Color(0.5, 1.0, 0.8))
		"amoebe":
			var txt := "Phagozytose bereit (< %d%% Leben)" % int(p.engulf_threshold() * 100.0)
			var col := Color(1.0, 0.75, 0.5)
			if p.engulf_target != null:
				txt = "Verdaue …"
			elif p.engulf_cd > 0.0:
				txt = "Phagozytose: %.1f s" % p.engulf_cd
				col = Color(0.6, 0.55, 0.5)
			_text(Vector2(24, y), txt + "  ·  Wachstum +%d Leben" % int(Run.growth_hp), 15, col)
			var yy := y + 20.0
			for tw in p.temp_weapons:
				_text(Vector2(24, yy), "Verdaut: %s (%d s)" % [PartDB.PARTS[tw["id"]]["name"], int(ceil(float(tw["_exp"])))], 14, Color(1.0, 0.65, 0.4))
				yy += 18.0
		"virus":
			var hosts := 0
			for c in arena.cells:
				if c.is_host:
					hosts += 1
			_text(Vector2(24, y), "Wirte: %d / %d" % [hosts, 3 + int(float(p.stats["host_cap"]))], 15, Color(0.85, 0.6, 1.0))
		"phage":
			var inj := 0
			for c in arena.cells:
				if c.inject_t > 0.0:
					inj += 1
			_text(Vector2(24, y), "Injiziert: %d  ·  Lyse +%d%%  ·  %d Klone" % [inj, int(p.stats["lysis_pct"]), 2 + int(p.stats["lysis_clones"])], 15, Color(0.75, 0.85, 1.0))


func _draw() -> void:
	if arena == null or not is_instance_valid(arena):
		return
	pass  # Vignette jetzt im Post-Shader
	var p = arena.player
	var vs := size
	if p != null and is_instance_valid(p):
		_bar(Vector2(24, 24), Vector2(340, 24), p.hp / p.max_hp, Color(0.95, 0.25, 0.4), "%d / %d" % [int(ceil(maxf(p.hp, 0.0))), int(p.max_hp)])
		_bar(Vector2(24, 56), Vector2(260, 12), p.energy / p.max_energy, Color(0.3, 0.7, 1.0))
		var dash_ready: bool = p.dash_cd <= 0.0
		_text(Vector2(296, 68), "Sprint" if dash_ready else "Sprint …", 13, Color(0.6, 0.9, 1.0) if dash_ready else Color(0.5, 0.5, 0.6))
	_bar(Vector2(24, 76), Vector2(260, 8), Run.mito_xp / Run.mito_need(), Color(0.4, 1.0, 0.7))
	_text(Vector2(296, 86), "Mitose %d · A%d S%d M%d" % [Run.mito_level, int(Run.attr["atk"]), int(Run.attr["met"]), int(Run.attr["mem"])], 13, Color(0.6, 1.0, 0.8))
	_text(Vector2(24, 106), "Biomasse: %d" % Run.biomass, 18, Color(0.5, 1.0, 0.5))
	_text(Vector2(24, 128), "DNA: %d" % Run.dna, 18, Color(0.55, 0.8, 1.0))
	_text(Vector2(24, 148), "%s · Teile: %d / %d" % [Run.arch_def()["name"], Run.design.count_parts(), Run.capacity()], 16, Color(0.85, 0.85, 0.95))
	if p != null and is_instance_valid(p):
		_draw_arch_info(p, 172.0)
	if Run.inventory.size() > 0:
		var a: float = 0.6 + sin(t * 4.0) * 0.4
		_text(Vector2(24, 250), "Inventar: %d Teil(e) – am Evolutionsknoten anbauen!" % Run.inventory.size(), 15, Color(1.0, 0.85, 0.4, a))
	# Ort
	var info: Dictionary = arena.info
	var b: Dictionary = arena.biome
	var where: String = str(b.get("medium", b["name"]))
	match info["type"]:
		"hub":
			where = "Brutschrank"
		"boss":
			where += " · Auffällige Probe"
		"immun":
			where = "Blutgefäß unter dem Objektträger"
		_:
			where += " · Raum %d/%d · %s" % [int(info["room_index"]) + 1, Run.rooms_in_seg(int(info["segment"])), Arena.TYPE_NAMES[info["type"]]]
	where += " · %d× · %s" % [arena.mag, Run.bsl_name()]
	_text(Vector2(vs.x * 0.5, 34), where, 20, Color(0.85, 0.95, 1.0), true)
	if not arena.cleared and info["type"] != "hub" and arena.immune == null:
		var n := 0
		for c in arena.cells:
			if c.team == 1:
				n += 1
		_text(Vector2(vs.x * 0.5, 58), "Gegner: %d%s" % [n, "  (+ weitere Welle)" if arena.waves_left > 0 else ""], 15, Color(1.0, 0.7, 0.7), true)
	# Laborereignis, Kontamination, Selektionsdruck
	var ly := 80.0
	if arena.event_label != "":
		_text(Vector2(vs.x * 0.5, ly), arena.event_label, 17, Color(0.95, 0.8, 1.0, 0.75 + sin(t * 5.0) * 0.25), true)
		ly += 22.0
	if arena.curse != "" and not arena.cleared:
		_text(Vector2(vs.x * 0.5, ly), "Kontaminiert: " + str(Run.CURSES[arena.curse]), 15, Color(1.0, 0.5, 0.8), true)
		ly += 20.0
	var pt := Run.pressure_text()
	if pt != "" and not arena.cleared:
		_text(Vector2(vs.x * 0.5, ly), pt, 14, Color(1.0, 0.7, 0.45), true)
	# Boss
	var boss = arena.boss
	if boss != null and is_instance_valid(boss) and not boss.dead and boss.spawn_t <= 0.0:
		var bw: float = minf(700.0, vs.x * 0.6)
		_bar(Vector2((vs.x - bw) * 0.5, vs.y - 70), Vector2(bw, 18), boss.hp / boss.max_hp, Color(1.0, 0.35, 0.2))
		_text(Vector2(vs.x * 0.5, vs.y - 78), boss.display_name, 20, Color(1.0, 0.75, 0.5), true)
	if arena.immune != null:
		arena.immune.draw_hud(self, vs)
	if arena.accident_t >= 0.0 and not arena.ended:
		if arena.drop_k >= 1.0:
			var pa2: float = 0.65 + sin(t * 3.0) * 0.35
			_text(Vector2(vs.x * 0.5, vs.y - 110), "Ein Riss im Objektträger …", 22, Color(1.0, 0.6, 0.6, pa2), true)
	elif arena.cleared and not arena.ended and arena.prompt == "":
		var pa: float = 0.65 + sin(t * 3.0) * 0.35
		if arena.leave_confirm_t > 0.0:
			_text(Vector2(vs.x * 0.5, vs.y - 196), "Noch nicht alles genutzt:", 20, Color(1.0, 0.8, 0.4), true)
			for i in arena.leave_reasons.size():
				_text(Vector2(vs.x * 0.5, vs.y - 172 + i * 20), "• " + str(arena.leave_reasons[i]), 16, Color(1.0, 0.85, 0.6), true)
			_text(Vector2(vs.x * 0.5, vs.y - 110), "[Tab] erneut: trotzdem weiter  ·  [E] am Evolutionsknoten: Zelle bearbeiten", 22, Color(1.0, 0.75, 0.4, pa), true)
		else:
			var unused: bool = not arena.unused_things().is_empty()
			_text(Vector2(vs.x * 0.5, vs.y - 110), "Probe abgeschlossen  ·  " + ("[E] Evolutionsknoten besuchen  ·  " if unused else "") + "[Tab] Nächste Probe unters Mikroskop", 22, Color(0.6, 1.0, 0.9, pa), true)
	# Interaktion
	if arena.prompt != "":
		_text(Vector2(vs.x * 0.5, vs.y - 140), arena.prompt, 20, Color(1.0, 1.0, 0.8), true)
		var lines: PackedStringArray = str(arena.prompt_detail).split("\n")
		for i in lines.size():
			_text(Vector2(vs.x * 0.5, vs.y - 116 + i * 18), lines[i], 14, Color(0.75, 0.85, 0.95), true)
	# Meldungen
	for i in toasts.size():
		var it: Dictionary = toasts[i]
		var c: Color = it["c"]
		c.a = clampf(float(it["life"]), 0.0, 1.0)
		var tw: float = ThemeDB.fallback_font.get_string_size(str(it["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		_text(Vector2(vs.x - 24 - maxf(420.0, tw), 100 + i * 26), it["text"], 17, c)
	_text(Vector2(24, vs.y - 20), "WASD bewegen · Maus zielen/drehen · LMT Primärwaffen · RMT Puls · Leertaste Sprint (kurz unverwundbar) · E interagieren · Tab nächste Probe · Esc Pause", 13, Color(0.6, 0.7, 0.8, 0.8))
