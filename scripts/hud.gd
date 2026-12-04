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


func _draw() -> void:
	if arena == null or not is_instance_valid(arena):
		return
	var p = arena.player
	var vs := size
	if p != null and is_instance_valid(p):
		_bar(Vector2(24, 24), Vector2(340, 24), p.hp / p.max_hp, Color(0.95, 0.25, 0.4), "%d / %d" % [int(ceil(maxf(p.hp, 0.0))), int(p.max_hp)])
		_bar(Vector2(24, 56), Vector2(260, 12), p.energy / p.max_energy, Color(0.3, 0.7, 1.0))
		var dash_ready: bool = p.dash_cd <= 0.0
		_text(Vector2(296, 68), "Sprint" if dash_ready else "Sprint …", 13, Color(0.6, 0.9, 1.0) if dash_ready else Color(0.5, 0.5, 0.6))
	_text(Vector2(24, 100), "Biomasse: %d" % Run.biomass, 18, Color(0.5, 1.0, 0.5))
	_text(Vector2(24, 124), "DNA: %d" % Run.dna, 18, Color(0.55, 0.8, 1.0))
	_text(Vector2(24, 148), "Teile: %d / %d" % [Run.design.count_parts(), Run.capacity()], 16, Color(0.85, 0.85, 0.95))
	if Run.inventory.size() > 0:
		var a: float = 0.6 + sin(t * 4.0) * 0.4
		_text(Vector2(24, 172), "Inventar: %d Teil(e) – am Evolutionsknoten anbauen!" % Run.inventory.size(), 15, Color(1.0, 0.85, 0.4, a))
	# Ort
	var info: Dictionary = arena.info
	var b: Dictionary = arena.biome
	var where: String = str(b["name"])
	match info["type"]:
		"hub":
			where += " · Evolutionsstation"
		"boss":
			where += " · Boss"
		_:
			where += " · Raum %d/%d · %s" % [int(info["room_index"]) + 1, Run.rooms_in_seg(int(info["segment"])), Arena.TYPE_NAMES[info["type"]]]
	_text(Vector2(vs.x * 0.5, 34), where, 20, Color(0.85, 0.95, 1.0), true)
	if not arena.cleared and info["type"] != "hub":
		var n := 0
		for c in arena.cells:
			if c.team == 1:
				n += 1
		_text(Vector2(vs.x * 0.5, 58), "Gegner: %d%s" % [n, "  (+ weitere Welle)" if arena.waves_left > 0 else ""], 15, Color(1.0, 0.7, 0.7), true)
	# Boss
	var boss = arena.boss
	if boss != null and is_instance_valid(boss) and not boss.dead and boss.spawn_t <= 0.0:
		var bw: float = minf(700.0, vs.x * 0.6)
		_bar(Vector2((vs.x - bw) * 0.5, vs.y - 70), Vector2(bw, 18), boss.hp / boss.max_hp, Color(1.0, 0.35, 0.2))
		_text(Vector2(vs.x * 0.5, vs.y - 78), boss.display_name, 20, Color(1.0, 0.75, 0.5), true)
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
		_text(Vector2(vs.x - 24 - 420, 100 + i * 26), it["text"], 17, c)
	_text(Vector2(24, vs.y - 20), "WASD bewegen · Maus zielen/drehen · LMT Primärwaffen · RMT Puls · Leertaste Sprint · E interagieren · Esc Pause", 13, Color(0.6, 0.7, 0.8, 0.8))
