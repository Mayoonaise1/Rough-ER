class_name DrugAI
extends RefCounted
## Eigene Angriffsmuster der Medikamenten-Bosse. Jedes Muster hat eine klare
## Vorwarnung und eine Lücke, die man lesen lernen kann:
## Penicillin   Sporengarten: Myzel wächst vom Rand ein, Pinsel leuchten der Reihe
##              nach auf und setzen gebogene Sporenvorhänge frei. Dunkle Pinsel = Lücke.
## Paracetamol  Perlmuttrochen: jeder Flügelschlag sendet einen Ring mit Öffnung;
##              die Öffnung wandert von Ring zu Ring weiter (Spiralbahn).
## Ibuprofen    Glutkreisel: eine Sichel glüht auf und zeigt die Stoßrichtung, dann
##              schießt der Kreisel los.
## Aciclovir    Echonatter: Zickzack mit Nachbildern; beim Angriff läuft ein
##              Lichtimpuls die alte Spur rückwärts ab.
## Cortison     Wabenfestung: gepanzert fast unverwundbar; die Platten schwärmen zur
##              Schalenwand aus, dann liegt der Kern frei, bis sie zurückkehren.

var boss  # Cell
var arena
var drug := ""
var layer: Node2D
var t := 0.0
var driving := false  # true: dieses Skript bewegt den Boss selbst

# Penicillin
var hyphae: Array = []
var pen_t := 3.5
var pen_seq := -1.0  # Zeit seit Beginn der Aufleuchtfolge, < 0 = inaktiv
var pen_order: Array = []

# Paracetamol
var rings: Array = []
var beat_t := 1.5
var gap_a := 0.0
var beats := 0

# Ibuprofen
var ibu_state := ""
var ibu_t := 2.5
var ibu_dir := Vector2.RIGHT
var ibu_k := 0.0
var ibu_hit := false

# Aciclovir
var trail: Array = []  # Weltpositionen, älteste zuerst
var trail_t := 0.0
var zig_t := 0.0
var zig_dir := Vector2.RIGHT
var zig_side := 1.0
var echo_t := 3.5
var pulses: Array = []

# Cortison
var plates: Array = []
var cort_state := "armored"
var cort_t := 5.0
var armor_note_t := 0.0

const PEN_COL := Color(0.55, 1.5, 0.8)
const PEARL := Color(1.4, 1.3, 1.7)


func _init(p_boss, p_drug: String) -> void:
	boss = p_boss
	arena = p_boss.arena
	drug = p_drug
	layer = Node2D.new()
	layer.draw.connect(_draw_world)
	arena.add_child(layer)
	arena.move_child(layer, 0)
	match drug:
		"penicillin":
			_pen_setup()
		"aciclovir":
			driving = true
			zig_dir = Vector2.from_angle(randf() * TAU)
		"cortison":
			_cort_setup()


func cleanup() -> void:
	if layer != null and is_instance_valid(layer):
		layer.queue_free()
	layer = null


func phase() -> int:
	return int(boss.boss_phase)


func _player():
	var p = arena.player
	if p == null or not is_instance_valid(p) or p.dead:
		return null
	return p


func _hit_player(p, dmg: float, slow: float = 0.0) -> void:
	p.take_damage(dmg * float(boss.dmg_mult), boss, false, false, false, "area")
	if slow > 0.0:
		p.slow_t = maxf(p.slow_t, slow)
	arena.fx.sparks(p.global_position, Color(2.0, 1.2, 0.8), 6)


## Schadensfaktor auf den Boss (Cortison-Panzer)
func dmg_mult() -> float:
	if drug != "cortison":
		return 1.0
	match cort_state:
		"armored":
			if armor_note_t <= 0.0:
				armor_note_t = 1.2
				arena.fx.text(boss.global_position + Vector2(0, -boss.radius * 1.4), "Wabenpanzer!", Color(1.8, 1.5, 0.5), 15)
			return 0.15
		"exposed":
			return 1.6
	return 0.8


func draw_opts(opts: Dictionary) -> void:
	match drug:
		"ibuprofen":
			if ibu_state == "tele" or ibu_state == "dash":
				opts["tele_ang"] = ibu_dir.angle() - boss.rotation
				opts["tele_k"] = ibu_k if ibu_state == "tele" else 1.0
		"cortison":
			opts["plates_out"] = cort_state != "armored"
		"paracetamol":
			opts["beat"] = 1.0 - clampf(beat_t / _beat_iv(), 0.0, 1.0)


func tick(delta: float) -> void:
	t += delta
	armor_note_t -= delta
	match drug:
		"penicillin":
			_pen_tick(delta)
		"paracetamol":
			_para_tick(delta)
		"ibuprofen":
			_ibu_tick(delta)
		"aciclovir":
			_aci_tick(delta)
		"cortison":
			_cort_tick(delta)
	if layer != null:
		layer.queue_redraw()


## Bewegung, solange driving gesetzt ist (ersetzt die normale Steuerung)
func drive(delta: float) -> void:
	match drug:
		"ibuprofen":
			_ibu_drive(delta)
		"aciclovir":
			_aci_drive(delta)
	var lim: float = arena.radius - boss.radius
	if boss.global_position.length() > lim:
		boss.global_position = boss.global_position.normalized() * lim
		boss.vel = boss.vel.slide(boss.global_position.normalized())


# ------------------------------------------------------------------ Penicillin

func _pen_setup() -> void:
	var n := 6
	var off := randf() * TAU
	for k in n:
		var a: float = off + k * TAU / n + randf_range(-0.2, 0.2)
		var base: Vector2 = Vector2.from_angle(a) * (arena.radius + 10.0)
		var dir := -Vector2.from_angle(a)
		var pts := PackedVector2Array([base])
		var p: Vector2 = base
		var ln: float = arena.radius * randf_range(0.36, 0.46)
		for s in 12:
			dir = dir.rotated(randf_range(-0.22, 0.22))
			p += dir * ln / 12.0
			pts.append(p)
		var side: Array = []
		for s in 3:
			var i0 := 3 + s * 3
			side.append([i0, (1.0 if s % 2 == 0 else -1.0) * randf_range(0.6, 1.0)])
		hyphae.append({"pts": pts, "grow": -k * 0.25, "lit": 0.0, "dark": false, "side": side, "dir": dir})


func _pen_tick(delta: float) -> void:
	for h in hyphae:
		h["grow"] = minf(1.0, float(h["grow"]) + delta / 2.5)
	if pen_seq < 0.0:
		pen_t -= delta
		for h in hyphae:
			h["lit"] = maxf(0.0, float(h["lit"]) - delta * 1.5)
		if pen_t <= 0.0 and float(hyphae[hyphae.size() - 1]["grow"]) >= 1.0:
			pen_seq = 0.0
			var n_dark := 2 if phase() < 2 else 1
			var idx := range(hyphae.size())
			idx.shuffle()
			pen_order = []
			for i in hyphae.size():
				hyphae[i]["dark"] = idx.find(i) < n_dark
			var start := randi() % hyphae.size()
			for k in hyphae.size():
				var i := (start + k) % hyphae.size()
				if not bool(hyphae[i]["dark"]):
					pen_order.append(i)
		return
	pen_seq += delta
	var step: float = 0.32 - phase() * 0.06
	for k in pen_order.size():
		if pen_seq > k * step:
			var h: Dictionary = hyphae[pen_order[k]]
			h["lit"] = minf(1.0, float(h["lit"]) + delta * 4.0)
	if pen_seq > pen_order.size() * step + 0.45:
		for i in pen_order:
			_pen_curtain(hyphae[i])
		pen_seq = -1.0
		pen_t = 4.8 - phase() * 1.1
		for h in hyphae:
			h["dark"] = false


func _pen_curtain(h: Dictionary) -> void:
	var pts: PackedVector2Array = h["pts"]
	var tip: Vector2 = pts[pts.size() - 1]
	var dir: Vector2 = (-tip).normalized()
	var curve: float = 0.4 * (1.0 if randf() < 0.5 else -1.0)
	var n := 11 + phase() * 2
	var w := {"speed": 150.0 + phase() * 20.0, "dmg": 8.0, "life": 6.0, "size": 6.0, "id": "spore"}
	for j in n:
		var a: float = lerpf(-0.75, 0.75, float(j) / float(n - 1))
		var pr = arena.spawn_projectile(boss, tip, dir.rotated(a), w)
		pr.vel = dir.rotated(a) * float(w["speed"])
		pr.curve = curve
		pr.col = Color(0.6, 1.3, 0.8)
	arena.fx.ring(tip, 40.0, PEN_COL, 0.35)


# ------------------------------------------------------------------ Paracetamol

func _beat_iv() -> float:
	return 1.75 - phase() * 0.3


func _para_tick(delta: float) -> void:
	beat_t -= delta
	if beat_t <= 0.0:
		beat_t = _beat_iv()
		beats += 1
		rings.append({"c": boss.global_position, "r": boss.radius * 1.2, "gap": gap_a, "w": 1.0 - phase() * 0.12, "hit": false})
		gap_a += 0.6
	var p = _player()
	var speed: float = 150.0 + phase() * 25.0
	for rg in rings.duplicate():
		rg["r"] = float(rg["r"]) + speed * delta
		if float(rg["r"]) > arena.radius * 2.3:
			rings.erase(rg)
			continue
		if p == null or bool(rg["hit"]):
			continue
		var d: Vector2 = p.global_position - (rg["c"] as Vector2)
		if absf(d.length() - float(rg["r"])) < 8.0 + p.radius * 0.6:
			if absf(angle_difference(d.angle(), float(rg["gap"]))) > float(rg["w"]) * 0.5:
				rg["hit"] = true
				_hit_player(p, 9.0, 1.3)


# ------------------------------------------------------------------ Ibuprofen

func _ibu_tick(delta: float) -> void:
	match ibu_state:
		"":
			ibu_t -= delta
			if ibu_t <= 0.0:
				var p = _player()
				if p == null:
					ibu_t = 1.0
					return
				ibu_state = "tele"
				ibu_k = 0.0
				ibu_dir = (p.global_position + p.vel * 0.3 - boss.global_position).normalized()
				driving = true
		"tele":
			ibu_k += delta / (0.85 - phase() * 0.15)
			if ibu_k >= 1.0:
				ibu_state = "dash"
				ibu_t = 0.5
				ibu_hit = false
		"dash":
			ibu_t -= delta
			var p = _player()
			if p != null and not ibu_hit and p.global_position.distance_to(boss.global_position) < boss.radius * 1.15 + p.radius:
				ibu_hit = true
				_hit_player(p, 22.0)
				p.vel += ibu_dir * 520.0
			if randf() < 0.6:
				arena.fx.sparks(boss.global_position - ibu_dir * boss.radius, Color(2.0, 0.9, 0.3), 2)
			if ibu_t <= 0.0:
				ibu_state = "recover"
				ibu_t = 0.45
		"recover":
			ibu_t -= delta
			if ibu_t <= 0.0:
				ibu_state = ""
				driving = false
				ibu_t = 3.2 - phase() * 0.7


func _ibu_drive(delta: float) -> void:
	match ibu_state:
		"tele", "recover":
			boss.vel = boss.vel.lerp(Vector2.ZERO, 1.0 - exp(-6.0 * delta))
		"dash":
			boss.vel = ibu_dir * (980.0 + phase() * 160.0)
			if boss.global_position.length() > arena.radius - boss.radius * 1.2:
				ibu_t = 0.0
				arena.fx.ring(boss.global_position, boss.radius * 1.5, Color(2.0, 1.0, 0.4), 0.3)
	boss.position += boss.vel * delta


# ------------------------------------------------------------------ Aciclovir

func _aci_tick(delta: float) -> void:
	trail_t -= delta
	if trail_t <= 0.0:
		trail_t = 0.04
		trail.append(boss.global_position)
		while trail.size() > 60:
			trail.pop_front()
	echo_t -= delta
	if echo_t <= 0.0 and trail.size() > 20:
		echo_t = 4.0 - phase() * 0.8
		var pts := PackedVector2Array()
		for i in range(trail.size() - 1, -1, -1):
			pts.append(trail[i])
		pulses.append({"pts": pts, "tele": 0.6, "s": 0.0, "hit": false})
	var p = _player()
	for pl in pulses.duplicate():
		if float(pl["tele"]) > 0.0:
			pl["tele"] = float(pl["tele"]) - delta
			continue
		pl["s"] = float(pl["s"]) + (900.0 + phase() * 150.0) * delta
		var head = _along(pl["pts"], float(pl["s"]))
		if head == null:
			pulses.erase(pl)
			continue
		if p != null and not bool(pl["hit"]) and (head as Vector2).distance_to(p.global_position) < 24.0 + p.radius:
			pl["hit"] = true
			_hit_player(p, 16.0)


func _along(pts: PackedVector2Array, s: float):
	var acc := 0.0
	for i in range(1, pts.size()):
		var l: float = pts[i - 1].distance_to(pts[i])
		if acc + l >= s:
			return pts[i - 1].lerp(pts[i], (s - acc) / maxf(l, 0.001))
		acc += l
	return null


func _aci_drive(delta: float) -> void:
	zig_t -= delta
	var p = _player()
	if zig_t <= 0.0:
		zig_t = 0.75 - phase() * 0.12
		var to_p: Vector2 = (p.global_position - boss.global_position).normalized() if p != null else Vector2.from_angle(randf() * TAU)
		zig_side = -zig_side
		zig_dir = to_p.rotated(zig_side * 0.95)
	if boss.global_position.length() > arena.radius * 0.8:
		zig_dir = zig_dir.lerp(-boss.global_position.normalized(), 0.15).normalized()
	var spd: float = (330.0 + phase() * 60.0) * arena.temp_speed * (0.45 if boss.slow_t > 0.0 else 1.0)
	boss.vel = boss.vel.lerp(zig_dir * spd, 1.0 - exp(-9.0 * delta))
	boss.position += boss.vel * delta
	boss.rotation = lerp_angle(boss.rotation, boss.vel.angle(), 1.0 - exp(-12.0 * delta))


# ------------------------------------------------------------------ Cortison

func _cort_setup() -> void:
	for k in 12:
		plates.append({"a": k * TAU / 12.0 + 0.13, "rr": 1.02, "s": 0.3, "p": Vector2.ZERO, "hit": false})
	for k in 6:
		plates.append({"a": k * TAU / 6.0, "rr": 0.62, "s": 0.27, "p": Vector2.ZERO, "hit": false})


func _plate_home(pl: Dictionary) -> Vector2:
	var e: float = maxf(boss.design.extent(), CellDesign.HEX * 2.2) * boss.scale.x
	return boss.global_position + Vector2.from_angle(float(pl["a"]) + boss.rotation) * float(pl["rr"]) * e


func _plate_wall(pl: Dictionary) -> Vector2:
	var a: float = float(pl["a"]) + boss.rotation + t * 0.15
	return Vector2.from_angle(a) * (arena.radius - 28.0 - (24.0 if float(pl["rr"]) < 1.0 else 0.0))


func _cort_tick(delta: float) -> void:
	cort_t -= delta
	var k := 0.0
	match cort_state:
		"armored":
			if cort_t <= 0.0:
				cort_state = "out"
				cort_t = 0.9
				for pl in plates:
					pl["hit"] = false
				arena.main.hud.toast("Die Wabenfestung öffnet sich: Der Kern liegt frei!", Color(1.0, 0.5, 0.9))
		"out":
			k = 1.0 - clampf(cort_t / 0.9, 0.0, 1.0)
			for pl in plates:
				pl["p"] = _plate_home(pl).lerp(_plate_wall(pl), ease(k, -2.0))
			if cort_t <= 0.0:
				cort_state = "exposed"
				cort_t = 4.2 - phase() * 0.6
		"exposed":
			for pl in plates:
				pl["p"] = _plate_wall(pl)
			if cort_t <= 0.0:
				cort_state = "back"
				cort_t = 0.9
				for pl in plates:
					pl["hit"] = false
		"back":
			k = 1.0 - clampf(cort_t / 0.9, 0.0, 1.0)
			for pl in plates:
				pl["p"] = _plate_wall(pl).lerp(_plate_home(pl), ease(k, -2.0))
			if cort_t <= 0.0:
				cort_state = "armored"
				cort_t = 6.0 - phase() * 1.0
	if cort_state == "armored":
		return
	var p = _player()
	if p == null:
		return
	for pl in plates:
		if bool(pl["hit"]):
			continue
		if (pl["p"] as Vector2).distance_to(p.global_position) < 26.0 + p.radius:
			pl["hit"] = true
			_hit_player(p, 12.0)


# ------------------------------------------------------------------ Zeichnen (Weltraum)

func _draw_world() -> void:
	if layer == null or boss == null or not is_instance_valid(boss):
		return
	match drug:
		"penicillin":
			_draw_hyphae()
		"paracetamol":
			for rg in rings:
				var r: float = rg["r"]
				var a: float = clampf(1.0 - (r - arena.radius) / 300.0, 0.0, 1.0)
				var g0: float = float(rg["gap"]) + float(rg["w"]) * 0.5
				var g1: float = float(rg["gap"]) - float(rg["w"]) * 0.5 + TAU
				layer.draw_arc(rg["c"], r, g0, g1, 96, Color(0.8, 0.7, 1.0, 0.18 * a), 16.0, true)
				layer.draw_arc(rg["c"], r, g0, g1, 96, Color(PEARL.r, PEARL.g, PEARL.b, 0.75 * a), 3.0, true)
		"ibuprofen":
			if ibu_state == "tele":
				var p0: Vector2 = boss.global_position
				for i in 14:
					var a0: Vector2 = p0 + ibu_dir * (boss.radius * 1.3 + i * 42.0)
					layer.draw_line(a0, a0 + ibu_dir * 22.0, Color(2.0, 0.9, 0.3, 0.15 + 0.5 * ibu_k), 3.0, true)
		"aciclovir":
			_draw_trail()
		"cortison":
			if cort_state != "armored":
				var e: float = maxf(boss.design.extent(), CellDesign.HEX * 2.2) * boss.scale.x
				for pl in plates:
					var c: Vector2 = pl["p"]
					var r: float = float(pl["s"]) * e
					var hx := DrugDraw._hex(c, r, float(pl["a"]) + boss.rotation + PI / 6.0)
					Vis.blob(layer, c, r * 2.0, Color(1.0, 0.8, 0.3, 0.25))
					layer.draw_colored_polygon(hx, Color(0.8, 0.65, 0.25, 0.55))
					layer.draw_polyline(PartDraw.closed(hx), Color(2.0, 1.7, 0.6), 2.0, true)
				if cort_state == "exposed":
					var bp: Vector2 = boss.global_position
					layer.draw_arc(bp, boss.radius * (1.3 + 0.1 * sin(t * 8.0)), 0, TAU, 48, Color(2.2, 0.5, 1.6, 0.6), 2.5, true)


func _draw_hyphae() -> void:
	for h in hyphae:
		var pts: PackedVector2Array = h["pts"]
		var g: float = float(h["grow"])
		if g <= 0.0:
			continue
		var n := maxi(2, int(ceil(g * (pts.size() - 1))) + 1)
		var vis := pts.slice(0, n)
		layer.draw_polyline(vis, Color(0.5, 0.85, 0.6, 0.12), 14.0, true)
		layer.draw_polyline(vis, Color(0.6, 1.0, 0.7, 0.35), 5.0, true)
		layer.draw_polyline(vis, Color(0.8, 1.3, 0.9, 0.7), 1.6, true)
		for sd in h["side"]:
			var i0: int = sd[0]
			if i0 >= n - 1:
				continue
			var dv: Vector2 = (pts[i0 + 1] - pts[i0]).normalized().rotated(float(sd[1]))
			var sp := PackedVector2Array([pts[i0]])
			var q: Vector2 = pts[i0]
			for s in 4:
				dv = dv.rotated(-float(sd[1]) * 0.15)
				q += dv * 16.0
				sp.append(q)
			layer.draw_polyline(sp, Color(0.6, 1.0, 0.7, 0.4), 2.0, true)
			layer.draw_circle(q, 3.0, Color(0.7, 1.3, 0.85, 0.6))
		if g < 1.0:
			continue
		# Pinsel an der Spitze
		var tip: Vector2 = pts[pts.size() - 1]
		var dir: Vector2 = (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized()
		var lit: float = float(h["lit"])
		var dark: bool = bool(h["dark"]) and pen_seq >= 0.0
		var bc := Color(0.6, 1.2, 0.75).lerp(Color(1.6, 2.4, 1.2), lit)
		if dark:
			bc = Color(0.25, 0.35, 0.3)
		Vis.blob(layer, tip, 40.0 + lit * 50.0, Color(bc.r, bc.g, bc.b, 0.15 + lit * 0.45))
		for b in 5:
			var bd := dir.rotated((b - 2) * 0.32)
			for s in 4:
				var q := tip + bd * (8.0 + s * 9.0)
				layer.draw_circle(q, 3.6 - s * 0.5, Color(bc.r, bc.g, bc.b, 0.9))
			layer.draw_line(tip, tip + bd * 8.0, Color(bc.r, bc.g, bc.b, 0.7), 2.0, true)


func _draw_trail() -> void:
	# Nachbilder entlang der Spur
	for i in range(0, trail.size(), 3):
		var k: float = float(i) / maxf(1.0, trail.size())
		var r: float = boss.radius * (0.35 + 0.35 * k)
		layer.draw_circle(trail[i], r, Color(0.3, 0.5, 1.0, 0.05 + 0.08 * k))
		layer.draw_arc(trail[i], r, 0, TAU, 14, Color(0.4, 0.9, 1.2, 0.12 + 0.2 * k), 1.2, true)
	for pl in pulses:
		var pts: PackedVector2Array = pl["pts"]
		if float(pl["tele"]) > 0.0:
			var k: float = 1.0 - float(pl["tele"]) / 0.6
			layer.draw_polyline(pts, Color(0.6, 0.9, 2.0, 0.2 + 0.4 * k), 3.0 + 3.0 * k, true)
			continue
		var head = _along(pts, float(pl["s"]))
		if head == null:
			continue
		for j in 8:
			var q = _along(pts, maxf(0.0, float(pl["s"]) - j * 14.0))
			if q != null:
				Vis.blob(layer, q, 30.0 - j * 3.0, Color(0.6, 1.2, 2.2, 0.6 - j * 0.07))
		layer.draw_circle(head, 9.0, Color(1.6, 2.0, 2.6))
