class_name Cell
extends Node2D
## Eine lebende Zelle (Spieler, Gegner, Klon, Wirt, Boss). Alle nutzen dasselbe Teilesystem.
## Gegner kündigen ihre Angriffe an (Ausholen), der Spieler hat Unverwundbarkeit beim Sprint
## und nach Treffern, Nahkampftreffer lassen Gegner taumeln.

const TELEGRAPH := 0.45
const CHARGE_WINDUP := 0.55
const PLAYER_IFRAMES := 0.4
const DASH_IFRAMES := 0.3

var design: CellDesign
var stats: Dictionary = {}
var arena = null
var team := 1
var arch := ""
var is_player := false
var is_boss := false
var is_elite := false
var is_minion := false
var is_ghost := false
var is_host := false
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
var temp_weapons: Array = []
var hit_memory := {}
var aura_tick := 0.0
var poison_dps := 0.0
var poison_t := 0.0
var poison_show := 0.0
var slow_t := 0.0
var stun_t := 0.0
var stagger_t := 0.0
var iframe_t := 0.0
var flash := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var dash_cd_max := 1.0  # für die Ladeanzeige des Faltenkraftwerks
var lunge_t := 0.0
var windup := 0.0
var windup_max := 0.0
var windup_kind := ""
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
# Amöbe
var engulf_target = null
var engulfed_by = null
var engulf_t := 0.0
var engulf_dur := 1.0
var engulf_cd := 0.0
# Virus
var infect_owner = null
# Bakterie
var resist := {"contact": 0.0, "proj": 0.0, "poison": 0.0, "area": 0.0}
var cheat_used := false
# Gegnerrollen und Boss-Phasen
var role := ""
var split_gen := 0
var ability_t := 1.5
var boss_def := ""
var drug_ai: DrugAI = null  # eigene Angriffsmuster der Medikamenten-Bosse
var form_ai: FormAI = null  # Gegner aus dem Designpaket (Zangengleiter, Stachelzyste, Perlenschnur)
var ext_ai = null  # Endboss: Fresszelle und Granulozyten werden von ImmuneFight gesteuert und gezeichnet
var boss_phase := 0
var abil_t := {}
var nova_warn := 0.0
var pull_shots := false
# Treffer auf einzelne Teile
var part_hp := {}
var pad_aim := 0.0
var regen_pct := 0.0
var last_hit_pos = null
# Phage: injiziertes Erbgut
var inject_t := 0.0
var inject_src = null
var is_colony := false
var hijack := {}  # Teil-Index -> verbleibende Sekunden (von Kaperer-Phagen übernommen)
var hijack_cd := 0.0


func setup(d: CellDesign, p_team: int, p_arena, opts: Dictionary = {}) -> void:
	design = d
	# gemeinsamer Zell-Shader (ein Material für alle Zellen)
	material = CellBody.material()
	arch = d.arch
	team = p_team
	arena = p_arena
	is_player = opts.get("player", false)
	is_boss = opts.get("boss", false)
	is_elite = opts.get("elite", false)
	is_minion = opts.get("minion", false)
	is_ghost = opts.get("ghost", false)
	is_host = opts.get("host", false)
	is_colony = opts.get("colony", false)
	display_name = opts.get("name", d.cell_name)
	dmg_mult = opts.get("dmg_mult", 1.0)
	speed_mult = opts.get("speed_mult", 1.0)
	hp_mult = opts.get("hp_mult", 1.0)
	hp_bonus = opts.get("hp_bonus", 0.0)
	spawn_t = opts.get("spawn_delay", 0.0)
	lifetime = opts.get("lifetime", -1.0)
	scale = Vector2.ONE * float(opts.get("scale", 1.0))
	ai_strafe = 1.0 if randf() < 0.5 else -1.0
	role = str(opts.get("role", d.role))
	regen_pct = float(opts.get("regen_pct", 0.0))
	split_gen = int(opts.get("split_gen", 0))
	boss_def = str(opts.get("boss_def", ""))
	pull_shots = role == "faenger"
	ability_t = randf_range(1.0, 2.5)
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


func targetable() -> bool:
	return not dead and spawn_t <= 0.0 and engulfed_by == null


static func turn_toward(a: float, b: float, step: float) -> float:
	var diff: float = wrapf(b - a, -PI, PI)
	return a + clampf(diff, -step, step)


## Nur Zellen im sichtbaren Bereich (plus Rand) zeichnen sich jeden Frame neu.
## Außerhalb bleibt das letzte Bild stehen; es ist ohnehin nicht zu sehen.
func _neu_zeichnen() -> void:
	if arena != null and not is_player:
		var sicht = arena.get("sicht")
		if sicht is Rect2 and (sicht as Rect2).has_area() and not (sicht as Rect2).grow(radius * 3.0).has_point(global_position):
			return
	queue_redraw()


func _physics_process(delta: float) -> void:
	if dead:
		return
	t += delta
	flash = maxf(0.0, flash - delta * 4.0)
	if spawn_t > 0.0:
		spawn_t -= delta
		_neu_zeichnen()
		return
	if engulfed_by != null:
		if not is_instance_valid(engulfed_by) or engulfed_by.dead:
			engulfed_by = null
			z_index = 0
		else:
			global_position = global_position.lerp(engulfed_by.global_position, 1.0 - exp(-8.0 * delta))
			rotation += delta * 2.5
			_neu_zeichnen()
			return
	if lifetime > 0.0:
		lifetime -= delta
		if lifetime <= 0.0:
			die(null)
			return
	if ext_ai != null:
		ext_ai.cell_tick(self, delta)
		_neu_zeichnen()
		return
	iframe_t = maxf(0.0, iframe_t - delta)
	_statuses(delta)
	if dead:
		return
	var move := Vector2.ZERO
	var aim := rotation
	var fire_p := false
	var fire_s := false
	var want_dash := false
	if is_player and Run.autopilot:
		var ap: Array = _ai(delta)
		move = ap[0]
		aim = ap[1]
		fire_p = true
		fire_s = bool(ap[3])
		want_dash = bool(ap[4])
	elif is_player:
		move = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if stick.length() > 0.35:
			Run.using_pad = true
		if Run.using_pad:
			if stick.length() > 0.35:
				aim = stick.angle()
				pad_aim = aim
			else:
				aim = pad_aim
		else:
			aim = (get_global_mouse_position() - global_position).angle()
		fire_p = Input.is_action_pressed("primary") or stick.length() > 0.75
		fire_s = Input.is_action_pressed("secondary")
		want_dash = Input.is_action_just_pressed("dash")
	else:
		var r: Array = _ai(delta)
		if team == 1 and design.form != "":
			if form_ai == null:
				form_ai = FormAI.new(self, design.form, is_elite)
			form_ai.tick(delta)
			r = form_ai.steer(r)
		move = r[0]
		aim = r[1]
		if team == 1:
			_role_tick(delta)
			if boss_def != "":
				_boss_tick(delta)
				if design.drug != "":
					if drug_ai == null:
						drug_ai = DrugAI.new(self, design.drug)
					drug_ai.tick(delta)
		var res: Array = _ai_attack(delta, bool(r[2]), bool(r[3]), bool(r[4]))
		fire_p = res[0]
		fire_s = res[1]
		if windup > 0.0:
			move *= 0.3
	if stun_t > 0.0:
		move = Vector2.ZERO
		fire_p = false
		fire_s = false
		want_dash = false
	elif stagger_t > 0.0:
		move *= 0.3
		fire_p = false
		fire_s = false
		want_dash = false
	else:
		rotation = turn_toward(rotation, aim, design.turn_rate() * delta * (0.35 if windup > 0.0 else 1.0))
	if engulf_target != null:
		move *= 0.75
	if drug_ai != null and drug_ai.driving and stun_t <= 0.0:
		drug_ai.drive(delta)
	elif form_ai != null and form_ai.driving and team == 1 and stun_t <= 0.0:
		form_ai.drive(delta)
	else:
		_move(move, delta)
	if pending_pulse > 0.0:
		pending_pulse_t -= delta
		if pending_pulse_t <= 0.0:
			_pulse_at(global_position, 120.0, pending_pulse, 300.0, 0.4)
			pending_pulse = 0.0
	if want_dash:
		_try_dash(move)
	_weapons(delta, fire_p, fire_s)
	if is_player and arch == "amoebe":
		_engulf_logic(delta)
	energy = minf(max_energy, energy + float(stats["energy_regen"]) * delta)
	if float(stats["regen"]) > 0.0 and poison_t <= 0.0:
		heal(float(stats["regen"]) * delta)
	if regen_pct > 0.0:
		heal(max_hp * regen_pct * delta)
	if is_player:
		modulate.a = 0.45 if iframe_t > 0.0 and fmod(t * 24.0, 2.0) < 1.0 else 1.0
	_neu_zeichnen()


func _move(move: Vector2, delta: float) -> void:
	var slow: float = 0.45 if slow_t > 0.0 else 1.0
	if move.length() > 1.0:
		move = move.normalized()
	var target_v := Vector2.ZERO
	if move.length() > 0.05:
		var ld := move.normalized().rotated(-rotation)
		target_v = move * design.speed_in_dir(ld) * speed_mult * slow * arena.temp_speed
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
	var cd := 1.6
	var pulse := 0.0
	var wl: Array = stats["weapons"]
	for wi in wl.size():
		var w: Dictionary = wl[wi]
		if w["type"] == "dash":
			_anim(wi)
			dir += -(w["dir"] as Vector2).rotated(rotation) * float(w["power"])
			cd = minf(cd, float(w["cd"]))
			pulse = maxf(pulse, float(w.get("pulse_dmg", 0.0)))
	var power := 0.0
	if dir.length() > 1.0:
		power = minf(dir.length(), 1400.0)
		dir = dir.normalized()
	else:
		if energy < 15.0:
			return
		energy -= 15.0
		dir = move.normalized() if move.length() > 0.1 else Vector2.from_angle(rotation)
		power = 480.0
	vel = vel * 0.3 + dir * power
	dash_t = 0.35
	dash_cd = cd * (1.0 - clampf(float(stats["dash_cdr"]) / 100.0, 0.0, 0.6))
	dash_cd_max = dash_cd
	iframe_t = maxf(iframe_t, DASH_IFRAMES)
	arena.fx.ring(global_position, radius * 1.6, PartDraw.glow(Color(0.5, 0.9, 1.0), 1.8), 0.3)
	if is_player:
		Sfx.play("dash", -2.0)
	if pulse > 0.0:
		pending_pulse = pulse
		pending_pulse_t = 0.25


# ------------------------------------------------------------------ Waffen

func _weapons(delta: float, primary: bool, secondary: bool) -> void:
	var rate: float = 1.0 + float(stats["rate_pct"]) / 100.0
	aura_tick -= delta
	var aura_now := aura_tick <= 0.0
	if aura_now:
		aura_tick = 0.25
	var ws: Array = stats["weapons"]
	for i in ws.size():
		cds[i] = maxf(0.0, float(cds[i]) - delta * rate)
		anims[i] = maxf(0.0, float(anims[i]) - delta * 3.0)
		var w: Dictionary = ws[i]
		if _use_weapon(w, i, float(cds[i]), primary, secondary, aura_now):
			cds[i] = float(w.get("cd", 1.0))
	var keep: Array = []
	for tw in temp_weapons:
		var w2: Dictionary = tw
		w2["_exp"] = float(w2["_exp"]) - delta
		if float(w2["_exp"]) <= 0.0:
			continue
		w2["_cd"] = maxf(0.0, float(w2["_cd"]) - delta * rate)
		if _use_weapon(w2, -1, float(w2["_cd"]), primary, secondary, aura_now):
			w2["_cd"] = float(w2.get("cd", 1.0))
		keep.append(w2)
	temp_weapons = keep


## Löst eine Waffe aus. Gibt true zurück, wenn die Abklingzeit gesetzt werden soll.
func _use_weapon(w: Dictionary, idx: int, cd: float, primary: bool, secondary: bool, aura_now: bool) -> bool:
	match w["type"]:
		"spike":
			_spike(w, idx)
		"aura":
			if aura_now:
				_aura(w)
		"melee":
			if primary and cd <= 0.0:
				_melee(w, idx)
				return true
		"shooter":
			if primary and cd <= 0.0:
				return _shoot(w, idx)
		"pulse":
			if secondary and cd <= 0.0:
				return _pulse(w, idx)
		"spawner":
			if cd <= 0.0:
				_anim(idx)
				arena.spawn_minion(self, null)
				return true
	return false


func _anim(idx: int) -> void:
	if idx >= 0 and idx < anims.size():
		anims[idx] = 1.0


func _spike(w: Dictionary, idx: int) -> void:
	# Gegnerische Stacheln sind nur während eines angekündigten Sturmangriffs gefährlich.
	if not (is_player or team == 0 or lunge_t > 0.0):
		return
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
			var open_hit: bool = h.iframe_t <= 0.0
			deal(h, dmg, {"contact": true, "poison": float(w.get("poison", 0.0)), "knock": wd * (150.0 + spd * 0.5), "at": tip})
			if bool(w.get("inject", false)) and team == 1 and h.is_player and not h.dead and open_hit:
				h.hijack_part(self)
			if bool(w.get("inject", false)) and team == 0 and not h.dead and h.inject_t <= 0.0:
				h.inject_t = 1.4
				h.inject_src = self
				arena.fx.text(h.global_position + Vector2(0, -h.radius - 8), "Injiziert", Color(0.8, 0.9, 1.6), 14)
			_anim(idx)


func _aura(w: Dictionary) -> void:
	var c: Vector2 = to_global(w["pos"])
	var rad: float = float(w["radius"]) * scale.x
	for h in arena.hostiles_of(team):
		if h.global_position.distance_to(c) < rad + h.radius:
			deal(h, float(w["dps"]) * 0.25, {"poison": float(w.get("poison", 0.0)) * 0.25, "quiet": true, "kind": "area"})


func _melee(w: Dictionary, idx: int) -> void:
	_anim(idx)
	if _audible():
		Sfx.play("bite", 0.0 if is_player else -8.0)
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
		deal(h, float(w["dmg"]), {"contact": true, "heal": float(w.get("heal", 0.0)), "poison": float(w.get("poison", 0.0)), "knock": wd * float(w.get("knock", 100.0)),
			"stun": float(w.get("stun", 0.0)),
			"crit": float(w.get("crit", 0.0)), "at": origin})


func _shoot(w: Dictionary, idx: int) -> bool:
	var cost: float = float(w.get("energy", 0.0))
	if energy < cost:
		return false
	energy -= cost
	_anim(idx)
	if _audible():
		Sfx.play("shoot", 0.0 if is_player else -9.0, 0.15)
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
	return true


func _pulse(w: Dictionary, idx: int) -> bool:
	var cost: float = float(w.get("energy", 0.0))
	if energy < cost:
		return false
	energy -= cost
	_anim(idx)
	_pulse_at(to_global(w["pos"]), float(w["radius"]) * scale.x, float(w["dmg"]), float(w.get("knock", 200.0)), float(w.get("stun", 0.0)))
	return true


func _audible() -> bool:
	return is_player or team == 0 or global_position.distance_to(arena.player.global_position if arena.player != null and is_instance_valid(arena.player) else global_position) < 700.0


func _pulse_at(c: Vector2, rad: float, dmg: float, knock: float, stun: float) -> void:
	Sfx.play("pulse", 0.0 if team == 0 else -6.0)
	arena.fx.ring(c, rad, PartDraw.glow(Color(0.55, 0.85, 1.0), 2.2), 0.35)
	arena.fx.bolts(c, rad)
	for h in arena.hostiles_of(team):
		if h.global_position.distance_to(c) < rad + h.radius:
			deal(h, dmg, {"knock": (h.global_position - c).normalized() * knock, "stun": stun, "kind": "area"})


func _infects() -> bool:
	if is_player and arch == "virus":
		return true
	if minion_owner != null and is_instance_valid(minion_owner) and not minion_owner.dead:
		return minion_owner.is_player and minion_owner.arch == "virus"
	return false


func _infect_source():
	return self if is_player else minion_owner


## Schaden verursachen – hier greifen alle Multiplikatoren und On-Hit-Effekte.
func deal(h, base: float, extra: Dictionary = {}) -> void:
	if h == null or not is_instance_valid(h) or h.dead:
		return
	var dmg: float = base * dmg_mult * (1.0 + float(stats["dmg_pct"]) / 100.0)
	if team == 0 and arena.boss != null and is_instance_valid(arena.boss) and not arena.boss.dead and arena.boss.boss_def != "":
		if bool(PartDB.boss_def(arena.boss.boss_def).get("suppress", false)) and global_position.distance_to(arena.boss.global_position) < 340.0:
			dmg *= 0.7
	var crit: bool = randf() * 100.0 < float(stats["crit"]) + float(extra.get("crit", 0.0))
	if crit:
		dmg *= 2.0
	var contact: bool = extra.get("contact", false)
	var kind: String = str(extra.get("kind", "contact" if contact else "area"))
	if _infects() and not h.is_boss:
		h.infect_owner = _infect_source()
	if extra.has("at"):
		h.last_hit_pos = extra["at"]
	var dealt: float = h.take_damage(dmg, self, crit, contact, extra.get("quiet", false), kind)
	if dealt <= 0.0:
		return
	if team == 0:
		Run.log_damage(kind, dealt)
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
	if contact and team == 0 and not h.is_boss:
		# Nahkampftreffer lassen Gegner taumeln und unterbrechen ihr Ausholen
		h.stagger_t = maxf(h.stagger_t, 0.2 if h.is_elite else 0.4)
		h.windup = 0.0
		h.lunge_t = 0.0
	if extra.has("knock"):
		h.vel += (extra["knock"] as Vector2) / h.mass_k()
	if float(extra.get("pull", 0.0)) > 0.0:
		h.vel += (global_position - h.global_position).normalized() * float(extra["pull"]) / h.mass_k()


func take_damage(dmg: float, src, crit: bool = false, contact: bool = false, quiet: bool = false, kind: String = "area") -> float:
	if dead or spawn_t > 0.0 or engulfed_by != null:
		return 0.0
	if iframe_t > 0.0:
		return 0.0
	if ext_ai != null:
		dmg = ext_ai.filter_damage(self, dmg, src, kind)
		if dmg <= 0.0:
			last_hit_pos = null
			return 0.0
	if randf() * 100.0 < minf(60.0, float(stats["dodge"])):
		if not quiet:
			arena.fx.text(global_position + Vector2(0, -radius), "Ausgewichen", Color(0.7, 0.9, 1.0), 14)
		return 0.0
	var armor: float = float(stats["armor"])
	var d: float = dmg * 100.0 / (100.0 + armor * 8.0)
	if infect_owner != null and is_instance_valid(infect_owner) and not infect_owner.dead:
		d *= 1.0 + float(infect_owner.stats["infect_amp"]) / 100.0
	if is_player and arch == "bakterie":
		d = _resist_hit(d, kind)
	if is_player and src != null and is_instance_valid(src) and src is Cell:
		var bsrc = src
		if bsrc.minion_owner != null and is_instance_valid(bsrc.minion_owner):
			bsrc = bsrc.minion_owner
		if bsrc.boss_def != "":
			var bdd: Dictionary = PartDB.boss_def(bsrc.boss_def)
			if arch in bdd.get("weak_vs", []):
				d *= 0.4
			elif arch in bdd.get("strong_vs", []):
				d *= 1.4
	if team == 1:
		d *= Run.pressure_mult(kind)
		if drug_ai != null:
			d *= drug_ai.dmg_mult()
		if arena.stain_t > 0.0:
			d *= 1.25
	if (kind == "contact" or kind == "proj") and ext_ai == null:
		d = _part_hit(d, src)
	last_hit_pos = null
	hp -= d
	flash = 1.0
	if src != null:
		last_hit_by = src
	if not quiet or crit:
		arena.fx.number(global_position + Vector2(randf_range(-12, 12), -radius), d, crit, is_player)
	if is_player:
		arena.add_shake(clampf(d / 6.0, 2.0, 12.0))
		iframe_t = PLAYER_IFRAMES
		Sfx.play("hurt")
		arena.hitstop(0.05)
	elif not quiet:
		Sfx.play("hit", -10.0, 0.25)
		if crit and src != null and is_instance_valid(src) and src.team == 0:
			arena.hitstop(0.03)
	if contact and src != null and is_instance_valid(src) and float(stats["thorns"]) > 0.0:
		src.take_damage(float(stats["thorns"]), self, false, false, false, "contact")
	if hp <= 0.0:
		if _try_cheat_death():
			return d
		die(src)
	return d


## Trifft das Teil, das in Einschlagrichtung am weitesten außen sitzt.
## Panzerteile fangen einen Teil des Schadens ab; Teile ohne Haltbarkeit fallen ab.
func _part_hit(d: float, src) -> float:
	if is_minion or dead:
		return d
	var at = last_hit_pos
	if at == null:
		if src == null or not is_instance_valid(src):
			return d
		at = src.global_position
	var ld: Vector2 = ((at as Vector2) - global_position).rotated(-rotation)
	if ld.length() < 1.0:
		return d
	ld = ld.normalized()
	var best := -1
	var best_score := 4.0
	for i in range(1, design.parts.size()):
		if not design.is_active(i):
			continue
		var p: Dictionary = design.parts[i]
		var pos := CellDesign.hex_to_px(int(p["q"]), int(p["r"]))
		var along: float = pos.dot(ld)
		var perp: float = absf(pos.cross(ld))
		if perp > CellDesign.HEX * 1.3:
			continue
		var score: float = along - perp * 0.4
		if score > best_score:
			best_score = score
			best = i
	if best < 0:
		return d
	var inst: Dictionary = design.parts[best]["inst"]
	var def: Dictionary = PartDB.PARTS[inst["id"]]
	var out := d
	if def["cat"] == "defense":
		out = d * 0.7
	var ph: float = float(part_hp.get(best, PartDB.part_max_hp(inst) * (1.6 if is_boss else (2.0 if is_player else 1.0))))
	var wb := 1.0
	if src != null and is_instance_valid(src) and src is Cell and src.boss_def != "" and bool(PartDB.boss_def(src.boss_def).get("wallbreak", false)):
		wb = 3.0
	ph -= d * (0.35 if is_player else 0.9) * (1.0 + float(stats["frag_pct"]) / 100.0) * wb
	part_hp[best] = ph
	if ph <= 0.0:
		_break_part(best)
	return out


func _break_part(idx: int) -> void:
	var p: Dictionary = design.parts[idx]
	var inst: Dictionary = p["inst"]
	var def: Dictionary = PartDB.PARTS[inst["id"]]
	p["broken"] = true
	p.erase("hijack")
	hijack.erase(idx)
	part_hp.clear()
	Sfx.play("break", 0.0 if is_player else -5.0)
	arena.hitstop(0.06 if is_player else 0.03)
	var wpos: Vector2 = to_global(CellDesign.hex_to_px(int(p["q"]), int(p["r"])))
	arena.fx.burst(wpos, def["col"], 14.0)
	if is_player:
		arena.fx.text(wpos + Vector2(0, -16), "%s abgerissen!" % def["name"], Color(1.8, 0.6, 0.4), 16)
		print("[Spieler] Teil abgerissen: ", def["name"])
	elif not bool(p.get("copy", false)) and not is_host:
		var ch: float = 0.6 if (is_boss or is_elite) else 0.22
		if randf() < ch and PartDB.part_fits_arch(inst["id"], Run.arch) and int(def["unlock"]) >= -3:
			var drop := PartDB.make_inst(inst["id"], int(inst["rarity"]))
			drop["mods"] = (inst["mods"] as Array).duplicate(true)
			arena._spawn_part_pickup(drop, wpos)
			arena.fx.text(wpos + Vector2(0, -16), "%s fällt ab!" % def["name"], Color(1.6, 1.4, 0.6), 14)
	refresh_stats()


func resist_cap() -> float:
	return 45.0 + float(stats["resist_gain"]) * 0.25


func _resist_hit(d: float, kind: String) -> float:
	var k: String = kind if resist.has(kind) else "area"
	var r: float = float(resist[k])
	resist[k] = minf(resist_cap(), r + 2.5 * (1.0 + float(stats["resist_gain"]) / 100.0))
	return d * (1.0 - r / 100.0)


func _try_cheat_death() -> bool:
	if not is_player or cheat_used or float(stats["cheat_death"]) <= 0.0:
		return false
	cheat_used = true
	hp = max_hp * 0.25
	iframe_t = 1.5
	arena.fx.text(global_position + Vector2(0, -radius - 10), "Endospore!", Color(2.0, 1.8, 0.8), 22)
	arena.fx.ring(global_position, radius * 3.0, Color(2.0, 1.7, 0.7), 0.6)
	return true


func apply_poison(dps: float, src) -> void:
	if boss_def != "" and bool(PartDB.boss_def(boss_def).get("suppress", false)):
		return
	poison_dps += dps
	poison_t = 3.0
	if src != null:
		last_hit_by = src


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)


func _statuses(delta: float) -> void:
	if is_player and not part_hp.is_empty() and iframe_t <= 0.0:
		# Angeschlagene Teile wachsen langsam nach
		for k in part_hp.keys():
			part_hp[k] = float(part_hp[k]) + 4.0 * delta
	hijack_cd = maxf(0.0, hijack_cd - delta)
	if not hijack.is_empty():
		_hijack_tick(delta)
	if inject_t > 0.0:
		inject_t -= delta
		if inject_t <= 0.0:
			_lysis()
			if dead:
				return
	dash_cd = maxf(0.0, dash_cd - delta)
	lunge_t = maxf(0.0, lunge_t - delta)
	stagger_t = maxf(0.0, stagger_t - delta)
	if slow_t > 0.0:
		slow_t -= delta
	if stun_t > 0.0:
		stun_t -= delta
	if poison_t > 0.0:
		poison_t -= delta
		var d: float = poison_dps * delta
		if is_player and arch == "bakterie":
			d *= 1.0 - float(resist["poison"]) / 100.0
			resist["poison"] = minf(resist_cap(), float(resist["poison"]) + delta * 1.5 * (1.0 + float(stats["resist_gain"]) / 100.0))
		if team == 1:
			d *= Run.pressure_mult("poison")
			if last_hit_by != null and is_instance_valid(last_hit_by) and last_hit_by.team == 0:
				Run.log_damage("poison", d)
		hp -= d
		poison_show += d
		if poison_show >= 6.0:
			arena.fx.text(global_position + Vector2(randf_range(-10, 10), -radius), str(int(poison_show)), Color(0.6, 1.4, 0.3), 13)
			poison_show = 0.0
		if hp <= 0.0 and not _try_cheat_death():
			die(last_hit_by)
	else:
		poison_dps = 0.0


## Kaperer-Phage: übernimmt ein Teil des Spielers für einige Sekunden (es fällt aus).
func hijack_part(src) -> void:
	if hijack.size() >= 2 or hijack_cd > 0.0:
		return
	hijack_cd = 3.0
	var cand: Array = []
	for i in range(1, design.parts.size()):
		if design.is_active(i) and not bool(design.parts[i].get("copy", false)):
			cand.append(i)
	if cand.is_empty():
		return
	var idx: int = cand[randi() % cand.size()]
	var p: Dictionary = design.parts[idx]
	p["broken"] = true
	p["hijack"] = true
	hijack[idx] = 5.0
	var def: Dictionary = PartDB.PARTS[p["inst"]["id"]]
	var wpos: Vector2 = to_global(CellDesign.hex_to_px(int(p["q"]), int(p["r"])))
	arena.fx.text(wpos + Vector2(0, -16), "%s gekapert!" % def["name"], Color(1.4, 0.6, 2.0), 16)
	arena.fx.ring(wpos, 30.0, Color(1.4, 0.6, 2.0), 0.4)
	Sfx.play("break", -2.0)
	print("[Kaperer] Teil übernommen: ", def["name"])
	Meta.add_note("kaperer")
	refresh_stats()
	if src != null and is_instance_valid(src) and not arena.cleared and randf() < 0.4:
		arena.call_deferred("spawn_role_enemy", "kaperer", wpos + Vector2.from_angle(randf() * TAU) * 60.0, {"hp_scale": 0.5, "spawn_delay": 0.3})


func _hijack_tick(delta: float) -> void:
	var done: Array = []
	for idx in hijack:
		hijack[idx] = float(hijack[idx]) - delta
		if float(hijack[idx]) <= 0.0:
			done.append(idx)
	for idx in done:
		hijack.erase(idx)
		if idx < design.parts.size():
			var p: Dictionary = design.parts[idx]
			if bool(p.get("hijack", false)):
				p.erase("hijack")
				p.erase("broken")
				arena.fx.text(to_global(CellDesign.hex_to_px(int(p["q"]), int(p["r"]))), "zurückerobert", Color(0.6, 1.6, 1.0), 14)
	if not done.is_empty():
		refresh_stats()


## Phage: Die Wirtszelle platzt und setzt Phagen-Klone frei.
func _lysis() -> void:
	var src = inject_src
	inject_src = null
	if src == null or not is_instance_valid(src) or src.dead:
		return
	var pct: float = 1.0 + float(src.stats["lysis_pct"]) / 100.0
	var dmg: float = (30.0 + max_hp * (0.08 if is_boss else 0.35)) * pct
	Sfx.play("boom", -4.0)
	arena.fx.burst(global_position, Color(0.8, 0.9, 1.6), radius * 1.6)
	arena.fx.ring(global_position, radius * 2.0, Color(1.2, 1.4, 2.2), 0.4)
	arena.hitstop(0.05)
	var pos := global_position
	src.deal(self, dmg, {"kind": "area", "at": pos})
	var n: int = 2 + int(float(src.stats["lysis_clones"]))
	for i in n:
		arena.spawn_minion(src, pos)


func die(killer) -> void:
	if dead:
		return
	dead = true
	if drug_ai != null:
		drug_ai.cleanup()
	if engulf_target != null and is_instance_valid(engulf_target):
		engulf_target.engulfed_by = null
		engulf_target.z_index = 0
	engulf_target = null
	# Zytoplasma bleibt als Fleck auf dem Nährboden liegen (nicht bei Medikamenten und im Endboss)
	if design != null and design.drug == "" and ext_ai == null and arena.immune == null:
		arena.splat(global_position, design.color, clampf(radius * 0.45, 8.0, 40.0))
	arena.on_cell_died(self, killer)
	queue_free()


# ------------------------------------------------------------------ Amöbe: Phagozytose

func engulf_threshold() -> float:
	return 0.35 + float(stats["engulf_pct"]) / 100.0


func _engulf_logic(delta: float) -> void:
	engulf_cd = maxf(0.0, engulf_cd - delta)
	if engulf_target != null:
		if not is_instance_valid(engulf_target) or engulf_target.dead:
			engulf_target = null
			return
		engulf_t += delta
		if engulf_t >= engulf_dur:
			_digest(engulf_target)
		return
	if engulf_cd > 0.0:
		return
	var th := engulf_threshold()
	for h in arena.hostiles_of(team):
		if h.is_boss or h.ext_ai != null:
			continue
		if h.global_position.distance_to(global_position) > radius + h.radius * 0.5 + 8.0:
			continue
		var small: bool = h.radius < radius * 0.6
		if h.hp / h.max_hp <= th or small:
			engulf_target = h
			Sfx.play("engulf")
			h.engulfed_by = self
			h.z_index = -1
			h.windup = 0.0
			h.lunge_t = 0.0
			engulf_t = 0.0
			engulf_dur = clampf(0.5 + h.max_hp / 160.0, 0.6, 1.8)
			arena.fx.ring(h.global_position, h.radius * 2.0, PartDraw.glow(design.color, 1.8), 0.5)
			arena.fx.text(global_position + Vector2(0, -radius - 12), "Phagozytose!", Color(1.8, 1.1, 0.6), 17)
			break


func _digest(h) -> void:
	engulf_target = null
	engulf_cd = 1.5
	heal(h.max_hp * 0.3 * (1.0 + float(stats["digest_heal"]) / 100.0))
	Run.growth_hp += 2.0
	hp_bonus = Run.hp_bonus()
	refresh_stats()
	var cands: Array = []
	for w in h.stats["weapons"]:
		if w["type"] in ["melee", "shooter", "spike", "aura", "pulse"]:
			cands.append(w)
	if not cands.is_empty():
		var w2: Dictionary = (cands[randi() % cands.size()] as Dictionary).duplicate()
		w2["pos"] = Vector2(CellDesign.HEX * 1.3, 0.0) if w2["type"] != "aura" else Vector2.ZERO
		w2["dir"] = Vector2.RIGHT
		w2["_cd"] = 0.0
		w2["_exp"] = 12.0
		temp_weapons.append(w2)
		while temp_weapons.size() > 3:
			temp_weapons.pop_front()
		arena.main.hud.toast("Verdaut: %s – 12 s lang nutzbar" % PartDB.PARTS[w2["id"]]["name"], Color(1.0, 0.7, 0.45))
	arena.fx.burst(global_position, design.color, radius * 0.6)
	h.engulfed_by = null
	h.hp = 0.0
	h.die(self)


# ------------------------------------------------------------------ KI

func _has_type(tp: String) -> bool:
	for w in stats["weapons"]:
		if w["type"] == tp:
			return true
	return false


func _ready_type(tp: String) -> bool:
	var ws: Array = stats["weapons"]
	for i in ws.size():
		if ws[i]["type"] == tp and float(cds[i]) <= 0.0:
			if tp == "shooter" and energy < float(ws[i].get("energy", 0.0)):
				continue
			return true
	return false


func _main_weapon_dir() -> Vector2:
	for w in stats["weapons"]:
		if w["type"] in ["melee", "shooter", "spike"]:
			return w["dir"]
	return Vector2.RIGHT


func _start_windup(kind: String, dur: float) -> void:
	windup = dur
	windup_max = dur
	windup_kind = kind


func _lunge() -> void:
	var dir := Vector2.from_angle(rotation)
	if target != null and is_instance_valid(target):
		dir = (target.global_position - global_position).normalized()
	vel = dir * 560.0 * speed_mult
	lunge_t = 0.5
	dash_t = 0.35
	dash_cd = 1.6 if is_boss else 2.4


## Gegner holen vor jedem Angriff sichtbar aus – so kann man ausweichen oder zuerst treffen.
func _ai_attack(delta: float, wp: bool, ws: bool, wc: bool) -> Array:
	if stun_t > 0.0 or stagger_t > 0.0:
		return [false, false]
	if team == 0:
		# Verbündete (Klone, Wirte) greifen ohne Ankündigung an
		if wc and dash_cd <= 0.0:
			_lunge()
		return [wp, ws]
	if windup > 0.0:
		windup -= delta
		if windup <= 0.0:
			windup = 0.0
			match windup_kind:
				"melee", "shoot":
					return [true, false]
				"pulse":
					return [false, true]
				"charge":
					_lunge()
		return [false, false]
	var tg: float = TELEGRAPH * (0.75 if is_boss else 1.0)
	if wc and dash_cd <= 0.0:
		_start_windup("charge", CHARGE_WINDUP * (0.8 if is_boss else 1.0))
	elif wp and _ready_type("melee"):
		_start_windup("melee", tg)
	elif wp and _ready_type("shooter"):
		_start_windup("shoot", tg * (1.9 if role == "sniper" else 0.7))
	elif ws and _ready_type("pulse"):
		_start_windup("pulse", 0.6)
	return [false, false]


# ------------------------------------------------------------------ Rollen-Fähigkeiten

func _role_tick(delta: float) -> void:
	ability_t -= delta
	if ability_t > 0.0 or stun_t > 0.0:
		return
	match role:
		"heiler":
			ability_t = 3.2
			var any := false
			for c in arena.cells:
				if c != self and c.team == team and not c.dead and c.hp < c.max_hp and c.global_position.distance_to(global_position) < 260.0:
					c.heal(c.max_hp * 0.15)
					arena.fx.text(c.global_position + Vector2(0, -c.radius), "+", Color(0.5, 2.0, 0.6), 18)
					any = true
			if any:
				arena.fx.ring(global_position, 260.0, Color(0.4, 1.8, 0.6, 0.6), 0.5)
		"minenleger":
			ability_t = 2.6
			arena.spawn_mine(global_position - transform.x * radius * 1.2, team, 10.0 + 10.0 * dmg_mult, self)


func _boss_tick(delta: float) -> void:
	var phases: Array = PartDB.boss_def(boss_def)["phases"]
	if boss_phase + 1 < phases.size() and hp / max_hp <= float(phases[boss_phase + 1]["at"]):
		_enter_phase(boss_phase + 1)
	var ph: Dictionary = phases[boss_phase]
	if nova_warn > 0.0:
		nova_warn -= delta
		if nova_warn <= 0.0:
			_nova()
	for key in ["summon", "nova", "mines", "numb", "napqi", "antiviral", "buff"]:
		if not ph.has(key):
			continue
		var interval: float = float(ph[key][1]) if key == "summon" else float(ph[key])
		abil_t[key] = float(abil_t.get(key, interval * 0.6)) - delta
		if float(abil_t[key]) > 0.0:
			continue
		abil_t[key] = interval
		match key:
			"summon":
				var foes := 0
				for c in arena.cells:
					if c.team == team:
						foes += 1
				if foes >= 8:
					continue
				var r: String = ph["summon"][0]
				var n := 3 if r == "schwarm" else 2
				for i in n:
					var off := Vector2.from_angle(randf() * TAU) * (radius + 60.0)
					arena.spawn_role_enemy(r, global_position + off, {"spawn_delay": 0.6, "minion_of_boss": true})
				arena.fx.ring(global_position, radius * 2.2, PartDraw.glow(design.color, 1.6), 0.5)
			"nova":
				nova_warn = 0.7
				Sfx.play("warn", -3.0)
			"mines":
				arena.spawn_mine(global_position + Vector2.from_angle(randf() * TAU) * radius * 1.3, team, 12.0 + 12.0 * dmg_mult, self)
			"numb":
				# Betäubungszone dort, wo der Spieler gerade ist
				var tg = arena.player
				if tg != null and is_instance_valid(tg) and not tg.dead:
					arena.add_zone("numb", tg.global_position + tg.vel * 0.4, 150.0, 6.0)
			"napqi":
				var tg2 = arena.player
				if tg2 != null and is_instance_valid(tg2) and not tg2.dead:
					arena.add_zone("napqi", tg2.global_position + Vector2.from_angle(randf() * TAU) * 90.0, 110.0, 7.0, 6.0 * dmg_mult)
			"antiviral":
				_antiviral_pulse()
			"buff":
				_cortison_buff()


## Aciclovir: Puls, der Klone, Wirte und Tochterzellen des Spielers zerstört.
func _antiviral_pulse() -> void:
	var r := 560.0
	Sfx.play("pulse", -2.0)
	arena.fx.ring(global_position, r, Color(0.5, 0.9, 2.2), 0.6)
	var hit := 0
	for c in arena.cells.duplicate():
		if c.team == 0 and c.is_minion and not c.dead and c.global_position.distance_to(global_position) < r:
			c.take_damage(c.max_hp * 0.65 + 10.0, self, false, false, false, "area")
			hit += 1
	if hit > 0:
		arena.fx.text(global_position + Vector2(0, -radius - 30), "Replikation gehemmt!", Color(0.6, 1.0, 2.0), 18)


## Cortison: Begleiter heilen und regenerieren dauerhaft etwas.
func _cortison_buff() -> void:
	var n := 0
	for c in arena.cells:
		if c.team == team and c != self and not c.dead:
			c.heal(c.max_hp * 0.35)
			c.regen_pct = minf(0.04, c.regen_pct + 0.01)
			c.repair_parts()
			arena.fx.ring(c.global_position, c.radius * 1.8, Color(2.0, 1.7, 0.6), 0.4)
			n += 1
	if n > 0:
		arena.fx.text(global_position + Vector2(0, -radius - 30), "Cortison-Schub!", Color(2.0, 1.7, 0.6), 18)


func repair_parts() -> void:
	if design.repair_all() > 0:
		part_hp.clear()
		refresh_stats()


func _enter_phase(i: int) -> void:
	boss_phase = i
	abil_t.clear()
	var ph: Dictionary = PartDB.boss_def(boss_def)["phases"][i]
	if str(ph.get("text", "")) != "":
		arena.main.hud.toast(ph["text"], Color(1.0, 0.55, 0.4))
	arena.fx.ring(global_position, radius * 3.0, Color(2.0, 0.8, 0.4), 0.7)
	arena.add_shake(8.0)
	arena.hitstop(0.18)
	Sfx.play("boom", 2.0, 0.0)
	stagger_t = 0.6
	if ph.get("enrage", false):
		speed_mult *= 1.3
		dmg_mult *= 1.2
	if ph.get("pull", false):
		pull_shots = true
	if ph.get("cool", false):
		arena.temp_speed = 0.8
		arena.event_label = "Fieber gesenkt: Die Probe kühlt ab (alle Zellen träge)"
	if float(ph.get("heal", 0.0)) > 0.0:
		heal(max_hp * float(ph["heal"]))
	if ph.get("shed", false):
		for k in range(design.parts.size() - 1, 0, -1):
			if design.is_active(k) and PartDB.PARTS[design.parts[k]["inst"]["id"]]["cat"] == "defense":
				design.parts[k]["broken"] = true
				arena.fx.burst(to_global(CellDesign.hex_to_px(int(design.parts[k]["q"]), int(design.parts[k]["r"]))), design.color, 16.0)
		refresh_stats()
		speed_mult *= 1.25


func _nova() -> void:
	var n := 14
	var w := {"speed": 300.0, "dmg": 9.0, "life": 2.2, "size": 7.0, "pierce": 0, "id": "spore"}
	for wpn in stats["weapons"]:
		w["id"] = wpn["id"]
		break
	var off := randf() * TAU
	for k in n:
		arena.spawn_projectile(self, global_position, Vector2.from_angle(off + TAU * k / n), w)
	arena.fx.ring(global_position, radius * 1.6, Color(2.0, 1.0, 0.5), 0.3)


func _ai(delta: float) -> Array:
	ai_timer -= delta
	if target == null or not is_instance_valid(target) or not target.targetable():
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
	var want: float = 260.0 + radius
	match role:
		"sniper":
			ranged = true
			want = 470.0 + radius
		"heiler":
			ranged = true
			want = 380.0 + radius
		"minenleger":
			ranged = true
			want = 240.0 + radius
		"faenger":
			ranged = true
			want = 300.0 + radius
	var move := Vector2.ZERO
	if ranged:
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
				if facing and dist - target.radius < float(w["range"]) * scale.x + radius + 10.0:
					primary = true
			"shooter":
				if (facing or w.get("radial", false)) and dist < 600.0:
					primary = true
			"pulse":
				if dist < float(w["radius"]) * scale.x + radius + target.radius:
					secondary = true
	var charge := _has_type("spike") and dist < 300.0 + radius and dist > 50.0 and randf() < delta * 3.0
	if role == "rammer" or role == "schwarm" or role == "kaperer":
		charge = _has_type("spike") and dist < 420.0 + radius and dist > 40.0 and randf() < delta * 4.0
	elif role in ["sniper", "heiler", "minenleger", "faenger"]:
		charge = false
	if team == 1 and stats["weapons"].is_empty() and dist < 200.0:
		move = -dir
	return [move.normalized() if move.length() > 0.0 else move, aim, primary, secondary, charge]


# ------------------------------------------------------------------ Zeichnen

func _draw() -> void:
	if design == null or ext_ai != null:
		return
	var ls: float = 1.0 / scale.x
	if spawn_t > 0.0:
		var k: float = 1.0 - clampf(spawn_t, 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius * ls * (2.0 - k), 0.0, TAU, 32, PartDraw.with_a(PartDraw.glow(design.color, 1.6), 0.3 + k * 0.6), 2.0, true)
		draw_circle(Vector2.ZERO, radius * ls * k * 0.5, PartDraw.with_a(design.color, 0.4))
		return
	if team == 1 and not is_boss and hp <= max_hp * 0.2 and arena != null and not arena.symbiosis_used and Run.symbionts.size() < Run.MAX_SYMBIONTS and arena.player != null:
		var sr: float = radius * ls * 1.35
		for i in 8:
			var a0: float = t * 1.5 + i * TAU / 8.0
			draw_arc(Vector2.ZERO, sr, a0, a0 + TAU / 16.0, 6, Color(0.5, 1.8, 0.9, 0.85), 2.5, true)
	if inject_t > 0.0:
		var ik: float = 1.0 - inject_t / 1.4
		draw_arc(Vector2.ZERO, radius * ls * (1.25 - ik * 0.2), 0.0, TAU, 36, Color(0.9, 1.1, 2.2, 0.35 + ik * 0.55), 2.0 + ik * 3.0, true)
		for i in 6:
			draw_circle(Vector2.from_angle(t * 4.0 + i * TAU / 6.0) * radius * ls * 0.6 * (1.0 - ik * 0.5), 2.5, Color(0.9, 1.2, 2.2))
	for w in stats["weapons"]:
		if w["type"] == "aura":
			var ac: Color = PartDB.PARTS[w["id"]]["col"]
			var rr: float = float(w["radius"]) * (1.0 + sin(t * 3.0) * 0.05)
			draw_circle(w["pos"], rr, Color(ac.r, ac.g, ac.b, 0.07))
			draw_arc(w["pos"], rr, t, t + TAU * 0.8, 32, PartDraw.with_a(PartDraw.glow(ac, 1.5), 0.35), 1.5, true)
	if windup > 0.0:
		_draw_telegraph(ls)
	var opts := {"shadow": Vector2(7, 11).rotated(-rotation) * ls, "flash": flash, "anims": anims,
		"charge": 1.0 - clampf(dash_cd / maxf(dash_cd_max, 0.01), 0.0, 1.0), "organic": true}
	if infect_owner != null and is_instance_valid(infect_owner):
		opts["tint"] = Color(0.8, 0.35, 1.0)
	elif poison_t > 0.0:
		opts["tint"] = Color(0.5, 1.0, 0.2)
	elif slow_t > 0.0:
		opts["tint"] = Color(0.5, 0.8, 1.0)
	if is_elite or is_boss:
		opts["rim"] = Color(2.2, 1.6, 0.4)
	elif is_ghost:
		opts["rim"] = Color(1.0, 0.6, 2.0)
	elif is_host:
		opts["rim"] = Color(1.5, 0.6, 2.2)
	if windup > 0.0:
		var wk: float = 1.0 - windup / maxf(windup_max, 0.01)
		opts["rim"] = Color(2.0, 0.5 + 0.5 * (1.0 - wk), 0.3)
	if role == "heiler" and not opts.has("rim"):
		opts["rim"] = Color(0.5, 2.0, 0.7)
	if design.drug != "":
		# Medikamenten-Kreaturen: Gesicht bleibt aufrecht, Blick folgt dem Spieler
		opts["rot"] = rotation
		opts["hpk"] = hp / maxf(max_hp, 1.0)
		opts["phase"] = boss_phase
		opts["angry"] = windup > 0.0 or nova_warn > 0.0
		if drug_ai != null:
			drug_ai.draw_opts(opts)
		if arena != null and arena.player != null and is_instance_valid(arena.player):
			opts["look"] = (arena.player.global_position - global_position).normalized()
	if design.form != "":
		opts["elite"] = is_elite
		opts["rot"] = rotation
		opts["speed"] = vel.length()
		if form_ai != null:
			form_ai.draw_opts(opts)
	PartDraw.draw_cell(self, design, t, opts)
	if nova_warn > 0.0:
		var nk: float = 1.0 - nova_warn / 0.7
		draw_arc(Vector2.ZERO, radius * ls * (1.1 + (1.0 - nk) * 1.2), 0.0, TAU, 40, Color(2.0, 0.9, 0.3, 0.3 + nk * 0.6), 3.0, true)
	if stun_t > 0.0 or stagger_t > 0.0:
		for k2 in 3:
			draw_circle(Vector2.from_angle(t * 6.0 + k2 * TAU / 3.0) * radius * ls * 0.8, 3.0, Color(2, 2, 0.6))
	if infect_owner != null and is_instance_valid(infect_owner):
		for k3 in 4:
			draw_circle(Vector2.from_angle(-t * 2.0 + k3 * TAU / 4.0) * radius * ls * 1.15, 2.2, Color(1.4, 0.6, 2.0, 0.8))
	# Name und Lebensbalken (gegen die Rotation gedreht)
	draw_set_transform(Vector2.ZERO, -rotation, Vector2.ONE * ls)
	var font := ThemeDB.fallback_font
	if not is_player and not is_boss and hp < max_hp:
		var bw: float = clampf(radius * 1.6, 30.0, 90.0)
		var y: float = -radius - 14.0
		draw_rect(Rect2(-bw * 0.5, y, bw, 4), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-bw * 0.5, y, bw * clampf(hp / max_hp, 0.0, 1.0), 4), Color(1.6, 0.35, 0.4) if team == 1 else Color(0.4, 1.6, 0.8))
	if is_ghost or is_elite or is_host:
		var label := "Elite"
		if is_ghost:
			label = display_name
		elif is_host:
			label = "Wirt"
		var sz := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var lc := Color(1.0, 0.85, 0.4)
		if is_ghost:
			lc = Color(0.85, 0.7, 1.0)
		elif is_host:
			lc = Color(0.9, 0.6, 1.0)
		draw_string(font, Vector2(-sz.x * 0.5, -radius - 20.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, lc)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_telegraph(ls: float) -> void:
	var k: float = 1.0 - windup / maxf(windup_max, 0.01)
	var wr: float = radius * ls
	draw_arc(Vector2.ZERO, wr + 6.0 + (1.0 - k) * 14.0, 0.0, TAU, 40, Color(2.0, 0.4, 0.3, 0.25 + k * 0.6), 2.5, true)
	var warn := Color(1.6, 0.25, 0.2, 0.12 + k * 0.25)
	match windup_kind:
		"melee":
			for w in stats["weapons"]:
				if w["type"] != "melee":
					continue
				var p0: Vector2 = w["pos"]
				var d0: Vector2 = w["dir"]
				var arc: float = float(w["arc"])
				var rng_r: float = float(w["range"]) + 10.0
				var pts := PackedVector2Array([p0])
				for j in 11:
					var a: float = d0.angle() - arc * 0.5 + arc * j / 10.0
					pts.append(p0 + Vector2.from_angle(a) * rng_r)
				draw_colored_polygon(pts, warn)
		"charge":
			var ld := Vector2.RIGHT
			if target != null and is_instance_valid(target):
				ld = (target.global_position - global_position).normalized().rotated(-rotation)
			var side := ld.orthogonal() * wr * 0.8
			var far := ld * (wr + 260.0 * ls)
			draw_colored_polygon(PackedVector2Array([side, far + side * 0.6, far - side * 0.6, -side]), warn)
		"shoot":
			for w in stats["weapons"]:
				if w["type"] == "shooter" and role == "sniper":
					var o: Vector2 = w["pos"]
					draw_line(o, o + (w["dir"] as Vector2) * 900.0, Color(2.0, 0.3, 0.3, 0.15 + k * 0.5), 1.0 + k * 2.0, true)
				if w["type"] == "shooter":
					draw_circle((w["pos"] as Vector2) + (w["dir"] as Vector2) * CellDesign.HEX * 0.6, 4.0 + k * 6.0, Color(2.0, 0.6, 0.4, 0.4 + k * 0.5))
		"pulse":
			for w in stats["weapons"]:
				if w["type"] == "pulse":
					draw_arc(w["pos"], float(w["radius"]) * k, 0.0, TAU, 32, warn * Color(1, 1, 1, 2.0), 2.0, true)
