class_name Cell
extends Node2D
## Eine lebende Zelle (Spieler, Gegner, Klon, Boss). Alle nutzen dasselbe Teilesystem:
## Was der Spieler im Editor baut, funktioniert für Gegner identisch.

var design: CellDesign
var stats: Dictionary = {}
var arena = null
var team := 1
var is_player := false
var is_boss := false
var is_elite := false
var is_minion := false
var is_ghost := false
var minion_owner = null
var display_name := ""
var hp := 100.0
var max_hp := 100.0
var energy := 50.0
var max_energy := 50.0
var vel := Vector2.ZERO
var radius := 20.0
var dmg_mult := 1.0
var speed_mult := 1.0
var hp_mult := 1.0
var hp_bonus := 0.0
var cds: Array = []
var anims: Array = []
var hit_memory := {}
var aura_tick := 0.0
var poison_dps := 0.0
var poison_t := 0.0
var poison_show := 0.0
var slow_t := 0.0
var stun_t := 0.0
var flash := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var t := 0.0
var spawn_t := 0.0
var lifetime := -1.0
var ai_strafe := 1.0
var ai_timer := 0.0
var dead := false
var target = null
var last_hit_by = null
var pending_pulse := 0.0
var pending_pulse_t := 0.0


func setup(d: CellDesign, p_team: int, p_arena, opts: Dictionary = {}) -> void:
	design = d
	team = p_team
	arena = p_arena
	is_player = opts.get("player", false)
	is_boss = opts.get("boss", false)
	is_elite = opts.get("elite", false)
	is_minion = opts.get("minion", false)
	is_ghost = opts.get("ghost", false)
	display_name = opts.get("name", d.cell_name)
	dmg_mult = opts.get("dmg_mult", 1.0)
	speed_mult = opts.get("speed_mult", 1.0)
	hp_mult = opts.get("hp_mult", 1.0)
	hp_bonus = opts.get("hp_bonus", 0.0)
	spawn_t = opts.get("spawn_delay", 0.0)
	lifetime = opts.get("lifetime", -1.0)
	scale = Vector2.ONE * float(opts.get("scale", 1.0))
	ai_strafe = 1.0 if randf() < 0.5 else -1.0
	refresh_stats()
	hp = max_hp
	if opts.has("hp") and float(opts["hp"]) > 0.0:
		hp = clampf(float(opts["hp"]), 1.0, max_hp)
	energy = max_energy


func refresh_stats() -> void:
	design.mark_dirty()
	stats = design.get_stats()
	var old_max := max_hp
	max_hp = (float(stats["hp"]) + hp_bonus) * hp_mult
	if old_max > 0.0 and hp > max_hp:
		hp = max_hp
	max_energy = maxf(10.0, float(stats["energy"]))
	radius = design.extent() * scale.x
	var n: int = (stats["weapons"] as Array).size()
	cds.resize(n)
	anims.resize(n)
	for i in n:
		cds[i] = 0.0 if cds[i] == null else cds[i]
		anims[i] = 0.0


func mass_k() -> float:
	return float(stats["mass_factor"]) * scale.x * scale.x * (3.0 if is_boss else 1.0)


static func turn_toward(a: float, b: float, step: float) -> float:
	var diff: float = wrapf(b - a, -PI, PI)
	return a + clampf(diff, -step, step)


func _physics_process(delta: float) -> void:
	if dead:
		return
	t += delta
	flash = maxf(0.0, flash - delta * 4.0)
	if spawn_t > 0.0:
		spawn_t -= delta
		queue_redraw()
		return
	if lifetime > 0.0:
		lifetime -= delta
		if lifetime <= 0.0:
			die(null)
			return
	_statuses(delta)
	if dead:
		return
	var move := Vector2.ZERO
	var aim := rotation
	var want_primary := false
	var want_secondary := false
	var want_dash := false
	if is_player:
		move = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		aim = (get_global_mouse_position() - global_position).angle()
		want_primary = Input.is_action_pressed("primary")
		want_secondary = Input.is_action_pressed("secondary")
		want_dash = Input.is_action_just_pressed("dash")
	else:
		var r: Array = _ai(delta)
		move = r[0]
		aim = r[1]
		want_primary = r[2]
		want_secondary = r[3]
		want_dash = r[4]
	if stun_t > 0.0:
		move = Vector2.ZERO
		want_primary = false
		want_secondary = false
		want_dash = false
	else:
		rotation = turn_toward(rotation, aim, design.turn_rate() * delta)
	_move(move, delta)
	if pending_pulse > 0.0:
		pending_pulse_t -= delta
		if pending_pulse_t <= 0.0:
			_pulse_at(global_position, 120.0, pending_pulse, 300.0, 0.4)
			pending_pulse = 0.0
	if want_dash:
		_try_dash(move)
	_weapons(delta, want_primary, want_secondary)
	energy = minf(max_energy, energy + float(stats["energy_regen"]) * delta)
	if float(stats["regen"]) > 0.0 and poison_t <= 0.0:
		heal(float(stats["regen"]) * delta)
	queue_redraw()


func _move(move: Vector2, delta: float) -> void:
	var slow: float = 0.45 if slow_t > 0.0 else 1.0
	if move.length() > 1.0:
		move = move.normalized()
	var target_v := Vector2.ZERO
	if move.length() > 0.05:
		var ld := move.normalized().rotated(-rotation)
		target_v = move * design.speed_in_dir(ld) * speed_mult * slow
	if dash_t > 0.0:
		dash_t -= delta
		vel = vel.lerp(target_v, 1.0 - exp(-1.5 * delta))
	else:
		vel = vel.lerp(target_v, 1.0 - exp(-7.0 * delta))
	position += vel * delta


func _try_dash(move: Vector2) -> void:
	if dash_cd > 0.0:
		return
	var dir := Vector2.ZERO
	var cd := 1.8
	var pulse := 0.0
	for w in stats["weapons"]:
		if w["type"] == "dash":
			dir += -(w["dir"] as Vector2).rotated(rotation) * float(w["power"])
			cd = minf(cd, float(w["cd"]))
			pulse = maxf(pulse, float(w.get("pulse_dmg", 0.0)))
	var power := 0.0
	if dir.length() > 1.0:
		power = minf(dir.length(), 1400.0)
		dir = dir.normalized()
	else:
		if energy < 20.0:
			return
		energy -= 20.0
		dir = move.normalized() if move.length() > 0.1 else Vector2.from_angle(rotation)
		power = 430.0
	vel = vel * 0.3 + dir * power
	dash_t = 0.35
	dash_cd = cd
	arena.fx.ring(global_position, radius * 1.6, PartDraw.glow(Color(0.5, 0.9, 1.0), 1.8), 0.3)
	if pulse > 0.0:
		pending_pulse = pulse
		pending_pulse_t = 0.25


# ------------------------------------------------------------------ Waffen

func _weapons(delta: float, primary: bool, secondary: bool) -> void:
	var rate: float = 1.0 + float(stats["rate_pct"]) / 100.0
	var ws: Array = stats["weapons"]
	aura_tick -= delta
	var aura_now := aura_tick <= 0.0
	if aura_now:
		aura_tick = 0.25
	for i in ws.size():
		var w: Dictionary = ws[i]
		cds[i] = maxf(0.0, float(cds[i]) - delta * rate)
		anims[i] = maxf(0.0, float(anims[i]) - delta * 3.0)
		match w["type"]:
			"spike":
				_spike(w, i)
			"aura":
				if aura_now:
					_aura(w)
			"melee":
				if primary and float(cds[i]) <= 0.0:
					_melee(w, i)
			"shooter":
				if primary and float(cds[i]) <= 0.0:
					_shoot(w, i)
			"pulse":
				if secondary and float(cds[i]) <= 0.0:
					_pulse(w, i)
			"spawner":
				if float(cds[i]) <= 0.0:
					cds[i] = float(w["cd"])
					anims[i] = 1.0
					arena.spawn_minion(self, null)


func _spike(w: Dictionary, i: int) -> void:
	var tip: Vector2 = to_global((w["pos"] as Vector2) + (w["dir"] as Vector2) * CellDesign.HEX * 1.0)
	var spd: float = vel.length()
	for h in arena.hostiles_of(team):
		if tip.distance_to(h.global_position) < h.radius + 6.0:
			var key: int = h.get_instance_id()
			if float(hit_memory.get(key, -1.0)) > t:
				continue
			hit_memory[key] = t + 0.4
			var dmg: float = float(w["dmg"]) * (0.6 + spd / 220.0)
			var wd: Vector2 = (w["dir"] as Vector2).rotated(rotation)
			deal(h, dmg, {"contact": true, "poison": float(w.get("poison", 0.0)), "knock": wd * (150.0 + spd * 0.5)})
			anims[i] = 1.0


func _aura(w: Dictionary) -> void:
	var c: Vector2 = to_global(w["pos"])
	var rad: float = float(w["radius"]) * scale.x
	for h in arena.hostiles_of(team):
		if h.global_position.distance_to(c) < rad + h.radius:
			deal(h, float(w["dps"]) * 0.25, {"poison": float(w.get("poison", 0.0)) * 0.25, "quiet": true})


func _melee(w: Dictionary, i: int) -> void:
	cds[i] = float(w["cd"])
	anims[i] = 1.0
	var origin: Vector2 = to_global(w["pos"])
	var wd: Vector2 = (w["dir"] as Vector2).rotated(rotation)
	var reach: float = float(w["range"]) * scale.x
	var arc: float = float(w["arc"])
	arena.fx.slash(origin, wd, reach + 12.0, arc, PartDraw.glow(PartDB.PARTS[w["id"]]["col"], 1.6))
	for h in arena.hostiles_of(team):
		var to: Vector2 = h.global_position - origin
		if to.length() - h.radius > reach:
			continue
		if absf(wd.angle_to(to)) > arc * 0.5 and to.length() > h.radius:
			continue
		deal(h, float(w["dmg"]), {"contact": true, "heal": float(w.get("heal", 0.0)), "knock": wd * float(w.get("knock", 100.0))})


func _shoot(w: Dictionary, i: int) -> void:
	var cost: float = float(w.get("energy", 0.0))
	if energy < cost:
		return
	energy -= cost
	cds[i] = float(w["cd"])
	anims[i] = 1.0
	var origin: Vector2 = to_global((w["pos"] as Vector2) + (w["dir"] as Vector2) * CellDesign.HEX * 0.6)
	var base_dir: Vector2 = (w["dir"] as Vector2).rotated(rotation)
	var count: int = int(w.get("count", 1)) + int(stats["proj_bonus"])
	var spread: float = float(w.get("spread", 0.0))
	if count > 1 and spread <= 0.0:
		spread = 0.08 * count
	for k in count:
		var ang := 0.0
		if w.get("radial", false):
			ang = TAU * k / count
		elif count > 1:
			ang = lerpf(-spread, spread, float(k) / float(count - 1))
		arena.spawn_projectile(self, origin, base_dir.rotated(ang), w)


func _pulse(w: Dictionary, i: int) -> void:
	var cost: float = float(w.get("energy", 0.0))
	if energy < cost:
		return
	energy -= cost
	cds[i] = float(w["cd"])
	anims[i] = 1.0
	_pulse_at(to_global(w["pos"]), float(w["radius"]) * scale.x, float(w["dmg"]), float(w.get("knock", 200.0)), float(w.get("stun", 0.0)))


func _pulse_at(c: Vector2, rad: float, dmg: float, knock: float, stun: float) -> void:
	arena.fx.ring(c, rad, PartDraw.glow(Color(0.55, 0.85, 1.0), 2.2), 0.35)
	arena.fx.bolts(c, rad)
	for h in arena.hostiles_of(team):
		if h.global_position.distance_to(c) < rad + h.radius:
			deal(h, dmg, {"knock": (h.global_position - c).normalized() * knock, "stun": stun})


## Schaden verursachen – hier greifen alle Multiplikatoren und On-Hit-Effekte.
func deal(h, base: float, extra: Dictionary = {}) -> void:
	if h == null or not is_instance_valid(h) or h.dead:
		return
	var dmg: float = base * dmg_mult * (1.0 + float(stats["dmg_pct"]) / 100.0)
	var crit: bool = randf() * 100.0 < float(stats["crit"])
	if crit:
		dmg *= 2.0
	var dealt: float = h.take_damage(dmg, self, crit, extra.get("contact", false), extra.get("quiet", false))
	if dealt <= 0.0:
		return
	var ls: float = float(stats["lifesteal"]) / 100.0 + float(extra.get("heal", 0.0))
	if ls > 0.0:
		heal(dealt * ls)
	var poison: float = float(extra.get("poison", 0.0))
	if poison > 0.0 and not h.dead:
		h.apply_poison(poison * dmg_mult * (1.0 + float(stats["poison_pct"]) / 100.0), self)
	if h.dead:
		return
	if float(extra.get("slow", 0.0)) > 0.0:
		h.slow_t = maxf(h.slow_t, float(extra["slow"]))
	if float(extra.get("stun", 0.0)) > 0.0:
		h.stun_t = maxf(h.stun_t, float(extra["stun"]) * (0.3 if h.is_boss else 1.0))
	if extra.has("knock"):
		h.vel += (extra["knock"] as Vector2) / h.mass_k()


func take_damage(dmg: float, src, crit: bool = false, contact: bool = false, quiet: bool = false) -> float:
	if dead or spawn_t > 0.0:
		return 0.0
	if randf() * 100.0 < minf(60.0, float(stats["dodge"])):
		if not quiet:
			arena.fx.text(global_position + Vector2(0, -radius), "Ausgewichen", Color(0.7, 0.9, 1.0), 14)
		return 0.0
	var armor: float = float(stats["armor"])
	var d: float = dmg * 100.0 / (100.0 + armor * 8.0)
	hp -= d
	flash = 1.0
	if src != null:
		last_hit_by = src
	if not quiet or crit:
		arena.fx.number(global_position + Vector2(randf_range(-12, 12), -radius), d, crit, is_player)
	if is_player:
		arena.add_shake(clampf(d / 6.0, 2.0, 12.0))
	if contact and src != null and is_instance_valid(src) and float(stats["thorns"]) > 0.0:
		src.take_damage(float(stats["thorns"]), self, false, false)
	if hp <= 0.0:
		die(src)
	return d


func apply_poison(dps: float, src) -> void:
	poison_dps += dps
	poison_t = 3.0
	if src != null:
		last_hit_by = src


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)


func _statuses(delta: float) -> void:
	dash_cd = maxf(0.0, dash_cd - delta)
	if slow_t > 0.0:
		slow_t -= delta
	if stun_t > 0.0:
		stun_t -= delta
	if poison_t > 0.0:
		poison_t -= delta
		var d: float = poison_dps * delta
		hp -= d
		poison_show += d
		if poison_show >= 6.0:
			arena.fx.text(global_position + Vector2(randf_range(-10, 10), -radius), str(int(poison_show)), Color(0.6, 1.4, 0.3), 13)
			poison_show = 0.0
		if hp <= 0.0:
			die(last_hit_by)
	else:
		poison_dps = 0.0


func die(killer) -> void:
	if dead:
		return
	dead = true
	arena.on_cell_died(self, killer)
	queue_free()


# ------------------------------------------------------------------ KI

func _has_type(tp: String) -> bool:
	for w in stats["weapons"]:
		if w["type"] == tp:
			return true
	return false


func _main_weapon_dir() -> Vector2:
	for w in stats["weapons"]:
		if w["type"] in ["melee", "shooter", "spike"]:
			return w["dir"]
	return Vector2.RIGHT


func _ai(delta: float) -> Array:
	ai_timer -= delta
	if target == null or not is_instance_valid(target) or target.dead:
		target = arena.nearest_hostile(self)
	if target == null:
		var mv := Vector2.ZERO
		if is_minion and minion_owner != null and is_instance_valid(minion_owner):
			var to_o: Vector2 = minion_owner.global_position - global_position
			if to_o.length() > 140.0:
				mv = to_o.normalized()
		return [mv, mv.angle() if mv.length() > 0.0 else rotation, false, false, false]
	var to: Vector2 = target.global_position - global_position
	var dist: float = to.length()
	var dir := to / maxf(dist, 0.001)
	if ai_timer <= 0.0:
		ai_timer = randf_range(1.0, 2.6)
		if randf() < 0.5:
			ai_strafe = -ai_strafe
	var side := dir.orthogonal() * ai_strafe
	var ranged := _has_type("shooter") and not (_has_type("melee") or _has_type("spike"))
	var move := Vector2.ZERO
	if ranged:
		var want: float = 280.0 + radius
		if dist > want + 70.0:
			move = dir + side * 0.3
		elif dist < want - 70.0:
			move = -dir + side * 0.5
		else:
			move = side
	else:
		move = dir + side * (0.6 if dist < 160.0 + radius else 0.15)
	# Zielen: die Hauptwaffe soll auf das Ziel zeigen (Gegner nutzen dieselbe Bau-Logik!)
	var aim: float = to.angle() - _main_weapon_dir().angle()
	var primary := false
	var secondary := false
	for w in stats["weapons"]:
		var wd: Vector2 = (w["dir"] as Vector2).rotated(rotation)
		var facing: bool = absf(wd.angle_to(to)) < 0.45
		match w["type"]:
			"melee":
				if facing and dist - target.radius < float(w["range"]) * scale.x + radius:
					primary = true
			"shooter":
				if (facing or w.get("radial", false)) and dist < 650.0:
					primary = true
			"pulse":
				if dist < float(w["radius"]) * scale.x + radius + target.radius:
					secondary = true
	var dash := (not ranged) and dist < 300.0 and dist > 120.0 and randf() < delta * 0.5
	if is_boss:
		dash = dist > 200.0 and randf() < delta * 0.35
	return [move.normalized() if move.length() > 0.0 else move, aim, primary, secondary, dash]


# ------------------------------------------------------------------ Zeichnen

func _draw() -> void:
	if design == null:
		return
	if spawn_t > 0.0:
		var k: float = 1.0 - clampf(spawn_t, 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius / scale.x * (2.0 - k), 0.0, TAU, 32, PartDraw.with_a(PartDraw.glow(design.color, 1.6), 0.3 + k * 0.6), 2.0, true)
		draw_circle(Vector2.ZERO, radius / scale.x * k * 0.5, PartDraw.with_a(design.color, 0.4))
		return
	for w in stats["weapons"]:
		if w["type"] == "aura":
			var ac: Color = PartDB.PARTS[w["id"]]["col"]
			var rr: float = float(w["radius"]) * (1.0 + sin(t * 3.0) * 0.05)
			draw_circle(w["pos"], rr, Color(ac.r, ac.g, ac.b, 0.07))
			draw_arc(w["pos"], rr, t, t + TAU * 0.8, 32, PartDraw.with_a(PartDraw.glow(ac, 1.5), 0.35), 1.5, true)
	var opts := {"shadow": Vector2(7, 11).rotated(-rotation) / scale.x, "flash": flash, "anims": anims}
	if poison_t > 0.0:
		opts["tint"] = Color(0.5, 1.0, 0.2)
	elif slow_t > 0.0:
		opts["tint"] = Color(0.5, 0.8, 1.0)
	if is_elite or is_boss:
		opts["rim"] = Color(2.2, 1.6, 0.4)
	elif is_ghost:
		opts["rim"] = Color(1.0, 0.6, 2.0)
	PartDraw.draw_cell(self, design, t, opts)
	if stun_t > 0.0:
		for k2 in 3:
			draw_circle(Vector2.from_angle(t * 6.0 + k2 * TAU / 3.0) * radius / scale.x * 0.8, 3.0, Color(2, 2, 0.6))
	# Name und Lebensbalken (gegen die Rotation gedreht)
	draw_set_transform(Vector2.ZERO, -rotation, Vector2.ONE / scale.x)
	var font := ThemeDB.fallback_font
	if not is_player and not is_boss and hp < max_hp:
		var bw: float = clampf(radius * 1.6, 30.0, 90.0)
		var y: float = -radius - 14.0
		draw_rect(Rect2(-bw * 0.5, y, bw, 4), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-bw * 0.5, y, bw * clampf(hp / max_hp, 0.0, 1.0), 4), Color(1.6, 0.35, 0.4) if team == 1 else Color(0.4, 1.6, 0.8))
	if is_ghost or is_elite:
		var label := display_name if is_ghost else "Elite"
		var sz := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		draw_string(font, Vector2(-sz.x * 0.5, -radius - 20.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			Color(0.85, 0.7, 1.0) if is_ghost else Color(1.0, 0.85, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
