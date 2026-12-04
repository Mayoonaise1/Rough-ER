class_name Arena
extends Node2D
## Eine Petrischale unter dem Mikroskop: Kampfproben, auffällige Proben (Bosse) und der Brutschrank (Hub).
## Ist die Probe gesäubert, erscheint ein Evolutionsknoten; mit [Tab] geht es zurück an den Labortisch,
## wo die nächste Schale gewählt wird.

const TYPE_NAMES := {"combat": "Kampf", "elite": "Elite", "treasure": "Schatzkammer", "mutagen": "Mutagen-Quelle",
	"boss": "Auffällige Probe", "hub": "Brutschrank", "victory": "Aufstieg"}
const TYPE_SUBS := {"combat": "Biomasse & Zufallsteile", "elite": "Garantiert seltenes Teil", "treasure": "Zyste mit 2 Teilen",
	"mutagen": "Ein Teil mutiert aufwärts", "boss": "Einzigartiges Boss-Teil", "hub": "Shop · Wachstum · Volle Heilung",
	"victory": "Den Lauf gewinnen"}

var main = null
var info: Dictionary = {}
var biome: Dictionary = {}
var rng := RandomNumberGenerator.new()
var radius := 760.0
var obstacles: Array = []
var agar: Array = []
var cells: Array = []
var player: Cell = null
var camera: Camera2D
var bg: ParallaxField
var fg: ParallaxField
var fx: FxLayer
var ents: Node2D
var interactables: Array = []
var waves_left := 0
var pending_splits := 0
var splats: Array = []
var wave_delay := 1.0
var cleared := false
var boss: Cell = null
var boss_phase := 0
var t := 0.0
var shake := 0.0
var ended := false
var diff := 0.0
var shop_items: Array = []
var prompt := ""
var prompt_detail := ""


func setup(p_main, p_info: Dictionary) -> void:
	main = p_main
	info = p_info
	biome = PartDB.BIOMES[info["biome"]]
	rng.randomize()
	diff = Run.difficulty(info)
	var typ: String = info["type"]
	if typ == "hub":
		radius = 620.0
	elif typ == "boss":
		radius = 800.0
	else:
		radius = rng.randf_range(680.0, 820.0)
	bg = ParallaxField.new()
	bg.z_index = -20
	add_child(bg)
	bg.setup(biome, false, rng.randi())
	ents = Node2D.new()
	add_child(ents)
	fx = FxLayer.new()
	fx.z_index = 5
	add_child(fx)
	fg = ParallaxField.new()
	fg.z_index = 30
	add_child(fg)
	fg.setup(biome, true, rng.randi())
	camera = Camera2D.new()
	camera.zoom = Vector2(1.0, 1.0)
	add_child(camera)
	camera.make_current()
	_gen_agar()
	_gen_obstacles(typ)
	_spawn_player(typ)
	match typ:
		"hub":
			_setup_hub()
		"combat":
			waves_left = 2
		"elite":
			waves_left = 2
			_spawn_elite()
		"treasure":
			waves_left = 1
		"mutagen":
			waves_left = 2
		"boss":
			waves_left = 0
			_spawn_boss()
	if typ != "hub" and typ != "boss":
		_spawn_wave(1.0)
	queue_redraw()


# ------------------------------------------------------------------ Aufbau

func _gen_agar() -> void:
	var pal: Array = biome["pal"]
	for i in 14:
		agar.append({"p": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, radius * 0.85),
			"r": rng.randf_range(80.0, 260.0), "c": pal[rng.randi() % pal.size()]})


func _gen_obstacles(typ: String) -> void:
	var n := rng.randi_range(3, 6)
	if typ == "hub":
		n = 0
	elif typ == "boss":
		n = 3
	var tries := 0
	while obstacles.size() < n and tries < 200:
		tries += 1
		var r: float = rng.randf_range(30.0, 75.0)
		var pos := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(200.0, radius - r - 80.0)
		var ok := true
		for o in obstacles:
			if pos.distance_to(o["pos"]) < r + float(o["r"]) + 90.0:
				ok = false
				break
		if absf(pos.x) < 140.0 and pos.y > 0.0:
			ok = false  # Startbereich freihalten
		if not ok:
			continue
		var pts := PackedVector2Array()
		var k := rng.randi_range(9, 14)
		for i in k:
			pts.append(Vector2.from_angle(TAU * i / k) * r * rng.randf_range(0.8, 1.15))
		var pal: Array = biome["pal"]
		obstacles.append({"pos": pos, "r": r, "pts": pts, "c": (pal[rng.randi() % pal.size()] as Color).darkened(0.55)})


func _spawn_player(typ: String) -> void:
	player = Cell.new()
	ents.add_child(player)
	player.setup(Run.design, 0, self, {"player": true, "hp_bonus": Run.hp_bonus(), "hp": Run.hp, "name": Run.design.cell_name})
	player.position = Vector2(0, 0) if typ == "hub" else Vector2(0, radius * 0.6)
	player.rotation = -PI / 2.0
	cells.append(player)
	camera.position = player.position


func _random_spawn_pos(min_dist: float) -> Vector2:
	for i in 40:
		var pos := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(80.0, radius - 90.0)
		if pos.distance_to(player.position) < min_dist:
			continue
		if point_in_obstacle(pos, 60.0):
			continue
		return pos
	return Vector2(0, -radius * 0.5)


func _enemy_opts() -> Dictionary:
	return {"hp_mult": 0.4 + diff * 0.13, "dmg_mult": 0.55 + diff * 0.1, "speed_mult": 0.78,
		"spawn_delay": 0.8 + rng.randf() * 0.7}


func _spawn_enemy(d: CellDesign, pos: Vector2, extra: Dictionary = {}) -> Cell:
	var c := Cell.new()
	ents.add_child(c)
	var opts := _enemy_opts()
	opts.merge(extra, true)
	c.setup(d, 1, self, opts)
	c.position = pos
	c.rotation = (player.position - pos).angle()
	cells.append(c)
	return c


func _spawn_wave(count_mult: float) -> void:
	var n := int(round((2.5 + diff * 0.45) * count_mult + rng.randf_range(0.0, 1.2)))
	n = clampi(n, 2, 12)
	if info["type"] == "treasure":
		n = maxi(2, n / 2)
	for i in n:
		var pos := _random_spawn_pos(360.0)
		var ghost = null
		if rng.randf() < 0.15:
			ghost = Meta.pick_ghost(diff, rng)
		if ghost != null:
			var gd := CellDesign.from_dict(ghost["design"])
			_spawn_enemy(gd, pos, {"ghost": true, "name": "Ahne: " + gd.cell_name,
				"hp_mult": 0.35 + diff * 0.1, "dmg_mult": 0.45 + diff * 0.08})
			main.hud.toast("Ein Ahne kehrt zurück: %s" % gd.cell_name, Color(0.85, 0.6, 1.0))
		elif rng.randf() < 0.75:
			var role := PartDB.pick_role(info["biome"], rng)
			var grp: int = int(PartDB.ROLES[role].get("group", 1))
			for g in grp:
				spawn_role_enemy(role, pos + Vector2.from_angle(TAU * g / grp) * (0.0 if grp == 1 else 40.0))
		else:
			_spawn_enemy(PartDB.gen_enemy_design(info["biome"], diff, rng), pos)
	waves_left -= 1


## Gegner einer Rolle erzeugen (auch für Boss-Beschwörungen und Teilungen).
func spawn_role_enemy(role: String, pos: Vector2, extra: Dictionary = {}) -> Cell:
	var rd: Dictionary = PartDB.ROLES[role]
	var d := PartDB.gen_role_design(role, info["biome"], diff, rng, int(extra.get("size_bonus", 0)))
	var o := _enemy_opts()
	o["hp_mult"] = float(o["hp_mult"]) * float(rd.get("hp", 1.0)) * float(extra.get("hp_scale", 1.0))
	o["speed_mult"] = float(o["speed_mult"]) * float(rd.get("speed", 1.0))
	o["scale"] = float(rd.get("scale", 1.0)) * float(extra.get("scale_mult", 1.0))
	o["role"] = role
	o["name"] = d.cell_name
	for k in extra:
		if k in ["spawn_delay", "split_gen", "elite", "dmg_mult"]:
			o[k] = extra[k]
	pos = pos.limit_length(radius - 60.0)
	return _spawn_enemy(d, pos, o)


func _split_spawn(pos: Vector2, gen: int, elite: bool) -> void:
	pending_splits -= 1
	if ended:
		return
	var c := spawn_role_enemy("teiler", pos, {"split_gen": gen, "spawn_delay": 0.15, "hp_scale": 0.45 if gen == 1 else 0.25,
		"scale_mult": 0.75 if gen == 1 else 0.55, "elite": false})
	c.vel = Vector2.from_angle(rng.randf() * TAU) * 260.0
	fx.text(pos, "Teilung!", Color(1.2, 1.6, 0.8), 13)


func spawn_mine(pos: Vector2, team: int, dmg: float, src) -> void:
	var m := Mine.new()
	m.arena = self
	m.team = team
	m.dmg = dmg
	m.src = src
	m.position = pos.limit_length(radius - 30.0)
	m.col = biome["pal"][0]
	ents.call_deferred("add_child", m)


func _spawn_elite() -> void:
	var o := _enemy_opts()
	if rng.randf() < 0.6:
		var role := PartDB.pick_role(info["biome"], rng)
		if role == "schwarm":
			role = "rammer"
		spawn_role_enemy(role, _random_spawn_pos(420.0), {"elite": true, "size_bonus": 4, "hp_scale": 3.0,
			"dmg_mult": float(o["dmg_mult"]) * 1.3, "scale_mult": 1.3})
		return
	var d := PartDB.gen_enemy_design(info["biome"], diff + 2.0, rng, 4)
	_spawn_enemy(d, _random_spawn_pos(420.0), {"elite": true, "hp_mult": float(o["hp_mult"]) * 3.0,
		"dmg_mult": float(o["dmg_mult"]) * 1.3, "scale": 1.3})


func _spawn_boss() -> void:
	var d: CellDesign
	var champ = null
	var chance: float = 0.5 if info["biome"] == "kern" else 0.2
	if rng.randf() < chance:
		champ = Meta.pick_champion(rng)
	var name_txt: String = biome["boss"]
	if champ != null:
		d = CellDesign.from_dict(champ["design"])
		name_txt = "Champion: " + d.cell_name
	elif PartDB.BOSS_DEFS.has(info["biome"]):
		d = PartDB.gen_handmade_boss(info["biome"], diff, rng)
	else:
		d = PartDB.gen_boss_design(info["biome"], diff, rng)
	var hpm: float = 3.2 + diff * 0.55
	if champ != null:
		hpm *= 1.6
	boss = _spawn_enemy(d, Vector2(0, -radius * 0.35), {"boss": true, "hp_mult": hpm, "dmg_mult": 0.7 + diff * 0.1,
		"scale": 1.7, "speed_mult": 0.72, "name": name_txt, "spawn_delay": 1.5,
		"boss_def": info["biome"] if champ == null and PartDB.BOSS_DEFS.has(info["biome"]) else ""})
	boss.set_meta("champion", champ != null)
	main.hud.toast("AUFFÄLLIGE PROBE: %s" % name_txt, Color(1.0, 0.5, 0.4))


func _setup_hub() -> void:
	cleared = true
	Run.hp = -1.0
	player.hp = player.max_hp
	main.hud.toast("Brutschrank – vollständig regeneriert", Color(0.5, 1.0, 0.8))
	_add_interactable("evo", Vector2(0, -170), "Evolutionsknoten", "Zelle umbauen & fusionieren", {}, Color(0.4, 1.0, 0.9))
	var grow := _add_interactable("grow", Vector2(-380, -60), "Zellwachstum", "+1 Kapazität", {}, Color(0.5, 1.0, 0.4))
	grow.price = 60 + Run.growth * 45
	if Meta.has_upgrade("reroll"):
		var rr := _add_interactable("reroll", Vector2(380, -60), "Neu würfeln", "Auslage tauschen", {}, Color(1.0, 0.7, 0.3))
		rr.price = 20
	_fill_shop()


func _fill_shop() -> void:
	for it in shop_items:
		if is_instance_valid(it):
			interactables.erase(it)
			it.queue_free()
	shop_items.clear()
	var seg := int(info["segment"])
	for i in 4:
		var inst := PartDB.roll_part(rng, diff + 1.0, Meta.luck(), 0)
		var pos := Vector2(-270 + i * 180, 190)
		var it := _add_interactable("shop", pos, PartDB.PARTS[inst["id"]]["name"], "", {"inst": inst}, PartDB.rarity_color(int(inst["rarity"])))
		it.price = int(round((30.0 + 35.0 * int(inst["rarity"])) * (1.0 + seg * 0.35)))
		it.sub = "%d Biomasse" % it.price
		shop_items.append(it)


func _add_interactable(kind: String, pos: Vector2, title: String, sub: String, data: Dictionary, col: Color) -> Interactable:
	var it := Interactable.new()
	it.kind = kind
	it.position = pos
	it.title = title
	it.sub = sub
	it.data = data
	it.col = col
	ents.add_child(it)
	it.z_index = -1
	interactables.append(it)
	return it


# ------------------------------------------------------------------ Ablauf

func _process(delta: float) -> void:
	t += delta
	for sp in splats:
		sp["a"] = maxf(0.18, float(sp["a"]) - delta * 0.01)
	_update_camera(delta)
	queue_redraw()
	if ended:
		return
	_check_waves(delta)
	_check_interact()
	_boss_logic()
	if cleared and Input.is_action_just_pressed("next_sample"):
		main.open_lab_table(Run.exits_after(info))


func _physics_process(_delta: float) -> void:
	_separate()


func _update_camera(delta: float) -> void:
	if player != null and is_instance_valid(player) and not player.dead:
		var look: Vector2 = (get_global_mouse_position() - player.position) * 0.15
		if Run.using_pad:
			look = Vector2.from_angle(player.rotation) * 90.0
		look = look.limit_length(130.0)
		camera.position = camera.position.lerp(player.position + look, 1.0 - exp(-6.0 * delta))
	shake = maxf(0.0, shake - delta * 25.0)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake


func add_shake(v: float) -> void:
	shake = minf(18.0, shake + v)


func _check_waves(delta: float) -> void:
	if cleared:
		return
	var enemies := 0
	for c in cells:
		if c.team == 1:
			enemies += 1
	if waves_left > 0 and enemies <= 1:
		wave_delay -= delta
		if wave_delay <= 0.0:
			wave_delay = 1.2
			_spawn_wave(1.0 + (2 - waves_left) * 0.25)
	elif waves_left <= 0 and enemies == 0 and pending_splits <= 0:
		_on_cleared()


func _on_cleared() -> void:
	cleared = true
	Sfx.set_intensity(0.15)
	Run.rooms_cleared += 1
	var typ: String = info["type"]
	if typ == "boss":
		main.hud.toast("Auffällige Probe neutralisiert!", Color(1.0, 0.85, 0.4))
	else:
		main.hud.toast("Probe gesäubert! Ein Evolutionsknoten erscheint.", Color(0.5, 1.0, 0.8))
	_add_interactable("evo", Vector2(0, 0), "Evolutionsknoten", "Einmalig: +25% Heilung", {"heal": true}, Color(0.4, 1.0, 0.9))
	if typ == "treasure":
		_add_interactable("chest", Vector2(-160, 80), "Zyste", "2 Teile", {}, Color(1.0, 0.85, 0.3))
	if typ == "mutagen":
		_add_interactable("mutagen", Vector2(160, 80), "Mutagen", "Teil-Mutation", {}, Color(0.9, 0.4, 1.0))


func _check_interact() -> void:
	var best: Interactable = null
	var bd := INF
	if player == null or not is_instance_valid(player) or player.dead:
		prompt = ""
		return
	for it in interactables:
		if not is_instance_valid(it) or it.used:
			continue
		var d: float = it.position.distance_to(player.position)
		if d < it.radius + player.radius + 25.0 and d < bd:
			best = it
			bd = d
	prompt = best.prompt_text() if best != null else ""
	prompt_detail = best.prompt_detail() if best != null else ""
	if best != null and Input.is_action_just_pressed("interact"):
		_interact(best)


func _interact(it: Interactable) -> void:
	match it.kind:
		"evo":
			if it.data.get("heal", false):
				it.data["heal"] = false
				player.heal(player.max_hp * 0.25)
				it.sub = ""
				fx.ring(player.position, 120.0, Color(0.5, 2.0, 1.2), 0.6)
			main.open_editor()
		"shop":
			if Run.biomass < it.price:
				main.hud.toast("Nicht genug Biomasse", Color(1.0, 0.5, 0.4))
				return
			Run.biomass -= it.price
			Run.inventory.append(it.data["inst"])
			main.hud.toast("Gekauft: " + PartDB.inst_title(it.data["inst"]), PartDB.rarity_color(int(it.data["inst"]["rarity"])))
			_remove_interactable(it)
		"grow":
			if Run.biomass < it.price:
				main.hud.toast("Nicht genug Biomasse", Color(1.0, 0.5, 0.4))
				return
			Run.biomass -= it.price
			Run.growth += 1
			it.price += 45
			main.hud.toast("Zellwachstum! Kapazität: %d Teile" % Run.capacity(), Color(0.5, 1.0, 0.4))
		"reroll":
			if Run.biomass < it.price:
				main.hud.toast("Nicht genug Biomasse", Color(1.0, 0.5, 0.4))
				return
			Run.biomass -= it.price
			it.price += 15
			_fill_shop()
		"chest":
			for i in 2:
				_spawn_part_pickup(PartDB.roll_part(rng, diff + 1.0, Meta.luck(), 1), it.position)
			_remove_interactable(it)
		"mutagen":
			main.hud.toast(Run.mutate_random(), Color(0.9, 0.5, 1.0))
			player.refresh_stats()
			_remove_interactable(it)


func _remove_interactable(it: Interactable) -> void:
	it.used = true
	interactables.erase(it)
	shop_items.erase(it)
	fx.burst(it.position, it.col, 30.0)
	it.queue_free()


func _boss_logic() -> void:
	if boss == null or not is_instance_valid(boss) or boss.dead:
		return
	var ratio: float = boss.hp / boss.max_hp
	if (boss_phase == 0 and ratio < 0.66) or (boss_phase == 1 and ratio < 0.33):
		boss_phase += 1
		main.hud.toast("%s ruft Verstärkung!" % boss.display_name, Color(1.0, 0.5, 0.4))
		add_shake(10.0)
		fx.ring(boss.position, 300.0, Color(2.0, 0.6, 0.5), 0.8)
		for i in 1 + boss_phase:
			var pos: Vector2 = boss.position + Vector2.from_angle(rng.randf() * TAU) * 160.0
			_spawn_enemy(PartDB.gen_enemy_design(info["biome"], diff, rng), pos)


func on_design_changed() -> void:
	if player != null and is_instance_valid(player):
		player.design = Run.design
		player.part_hp.clear()
		player.hp_bonus = Run.hp_bonus()
		player.refresh_stats()


# ------------------------------------------------------------------ Physik

func _separate() -> void:
	var n := cells.size()
	for i in n:
		var a: Cell = cells[i]
		if a.dead or a.spawn_t > 0.0 or a.engulfed_by != null:
			continue
		for j in range(i + 1, n):
			var b: Cell = cells[j]
			if b.dead or b.spawn_t > 0.0 or b.engulfed_by != null:
				continue
			var d: Vector2 = b.position - a.position
			var min_d: float = (a.radius + b.radius) * 0.85
			var l: float = d.length()
			if l < min_d and l > 0.01:
				var push: Vector2 = d / l * (min_d - l)
				var ma: float = a.mass_k()
				var mb: float = b.mass_k()
				a.position -= push * mb / (ma + mb)
				b.position += push * ma / (ma + mb)
	for c in cells:
		if c.engulfed_by != null:
			continue
		var l: float = c.position.length()
		var lim: float = radius - c.radius * 0.6
		if l > lim:
			c.position = c.position / l * lim
			var nrm: Vector2 = c.position / l
			var vn: float = c.vel.dot(nrm)
			if vn > 0.0:
				c.vel -= nrm * vn * 1.5
		for o in obstacles:
			var d2: Vector2 = c.position - (o["pos"] as Vector2)
			var md: float = float(o["r"]) * 0.95 + c.radius * 0.7
			if d2.length() < md and d2.length() > 0.01:
				c.position = (o["pos"] as Vector2) + d2.normalized() * md
				var nn: Vector2 = d2.normalized()
				var v2: float = c.vel.dot(nn)
				if v2 < 0.0:
					c.vel -= nn * v2 * 1.3


func point_in_obstacle(p: Vector2, r: float) -> bool:
	if p.length() > radius + 20.0:
		return true
	for o in obstacles:
		if p.distance_to(o["pos"]) < float(o["r"]) * 0.9 + r:
			return true
	return false


func hostiles_of(team: int) -> Array:
	var out: Array = []
	for c in cells:
		if c.team != team and c.targetable():
			out.append(c)
	return out


func nearest_hostile(me: Cell):
	return nearest_hostile_at(me.team, me.global_position, 1400.0)


func nearest_hostile_at(team: int, pos: Vector2, max_d: float):
	var best = null
	var bd := max_d
	for c in hostiles_of(team):
		var d: float = c.global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = c
	return best


# ------------------------------------------------------------------ Spawns & Beute

func spawn_projectile(src: Cell, pos: Vector2, dir: Vector2, w: Dictionary) -> void:
	var p := Projectile.new()
	p.arena = self
	p.owner_cell = src
	p.team = src.team
	p.position = pos
	p.vel = dir * float(w.get("speed", 500.0)) + src.vel * 0.3
	p.dmg = float(w.get("dmg", 5.0))
	p.pierce = int(w.get("pierce", 0)) + int(src.stats["pierce_bonus"])
	p.life = float(w.get("life", 1.0))
	p.poison = float(w.get("poison", 0.0))
	p.slow = float(w.get("slow", 0.0))
	p.stun = float(w.get("stun", 0.0))
	p.crit = float(w.get("crit", 0.0))
	p.pull = 240.0 if src.pull_shots else 0.0
	p.homing = bool(w.get("homing", false))
	p.size = float(w.get("size", 6.0)) * (1.2 if src.is_boss else 1.0)
	var c: Color = PartDB.PARTS[w["id"]]["col"]
	p.col = c if src.team == 0 else c.lerp(Color(1.0, 0.35, 0.4), 0.35)
	ents.add_child(p)


func _count_allies(owner_cell, hosts: bool) -> int:
	var cnt := 0
	for c in cells:
		if c.is_minion and c.minion_owner == owner_cell and c.is_host == hosts:
			cnt += 1
	return cnt


func spawn_minion(owner_cell, at) -> void:
	if owner_cell == null or not is_instance_valid(owner_cell) or owner_cell.dead:
		return
	if _count_allies(owner_cell, false) >= 4:
		return
	var c2 := Cell.new()
	ents.add_child(c2)
	var bonus: float = 1.0 + float(owner_cell.stats["dmg_pct"]) / 100.0
	c2.setup(PartDB.minion_design(owner_cell.design.color), owner_cell.team, self,
		{"minion": true, "hp_mult": 0.45, "dmg_mult": owner_cell.dmg_mult * bonus, "lifetime": 14.0, "scale": 0.7, "speed_mult": 1.15})
	c2.minion_owner = owner_cell
	var base_pos: Vector2 = owner_cell.global_position if at == null else at
	c2.position = base_pos + Vector2.from_angle(randf() * TAU) * 30.0
	cells.append(c2)
	fx.ring(c2.position, 30.0, PartDraw.glow(owner_cell.design.color, 1.6), 0.4)


## Virus: ein infizierter Gegner erhebt sich als Wirt und kämpft für den Spieler.
## info: {design, pos, hp_mult, dmg_mult, scale} – vorab kopiert, da die tote Zelle freigegeben wird.
func spawn_host(hinfo: Dictionary, owner_cell) -> void:
	if owner_cell == null or not is_instance_valid(owner_cell) or owner_cell.dead or ended:
		return
	var cap: int = 3 + int(float(owner_cell.stats["host_cap"]))
	if _count_allies(owner_cell, true) >= cap:
		return
	var d: CellDesign = hinfo["design"]
	d.color = d.color.lerp(Color(0.8, 0.4, 1.0), 0.6)
	var pct: float = 1.0 + float(owner_cell.stats["host_pct"]) / 100.0
	var c2 := Cell.new()
	ents.add_child(c2)
	c2.setup(d, 0, self, {"minion": true, "host": true, "hp_mult": float(hinfo["hp_mult"]) * 0.6 * pct,
		"dmg_mult": float(hinfo["dmg_mult"]) * pct, "lifetime": 20.0, "scale": float(hinfo["scale"]) * 0.9,
		"speed_mult": 0.9, "spawn_delay": 0.4, "name": "Wirt"})
	c2.minion_owner = owner_cell
	c2.position = hinfo["pos"]
	cells.append(c2)
	fx.ring(c2.position, 50.0, Color(1.6, 0.6, 2.2), 0.5)


## Kurzes Einfrieren bei wuchtigen Treffern (Hitstop).
func hitstop(dur: float) -> void:
	if Engine.time_scale < 1.0 or ended:
		return
	Engine.time_scale = 0.06
	get_tree().create_timer(dur, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)


## Zytoplasma-Spritzer bleiben eine Weile auf dem Agar liegen.
func splat(pos: Vector2, col: Color, size: float) -> void:
	var blobs: Array = []
	for i in rng.randi_range(5, 9):
		blobs.append([Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, size * 1.6), rng.randf_range(size * 0.15, size * 0.45)])
	splats.append({"p": pos, "c": col, "a": 0.5, "b": blobs})
	if splats.size() > 70:
		splats.pop_front()


func explosion(pos: Vector2, rad: float, dmg: float, src_team: int, src) -> void:
	Sfx.play("boom", -2.0)
	fx.ring(pos, rad, Color(2.0, 1.3, 0.4), 0.45)
	fx.sparks(pos, Color(1.0, 0.7, 0.2), 14)
	add_shake(4.0)
	for h in hostiles_of(src_team):
		if h.global_position.distance_to(pos) < rad + h.radius:
			if src != null and is_instance_valid(src) and not src.dead:
				src.deal(h, dmg, {"knock": (h.global_position - pos).normalized() * 250.0, "kind": "area"})
			else:
				h.take_damage(dmg, null, false, false)


func on_cell_died(c: Cell, killer) -> void:
	cells.erase(c)
	fx.burst(c.global_position, c.design.color, c.radius)
	splat(c.global_position, c.design.color, c.radius)
	Sfx.play("kill", 0.0 if c.is_boss else -3.0)
	if killer != null and is_instance_valid(killer) and killer is Cell and killer.team == 0:
		hitstop(0.3 if c.is_boss else 0.035)
	if c == player:
		ended = true
		Run.hp = 0.0
		add_shake(15.0)
		get_tree().create_timer(1.4, false).timeout.connect(main.on_player_died)
		return
	if c.team == 1 and c.role == "teiler" and c.split_gen < 2 and c.infect_owner == null:
		for k in 2:
			var off := Vector2.from_angle(rng.randf() * TAU) * c.radius
			pending_splits += 1
			call_deferred("_split_spawn", c.global_position + off, c.split_gen + 1, c.is_elite)
	if c.team == 1 and not c.is_minion:
		Run.kills += 1
		_drops(c)
		if c.infect_owner != null and is_instance_valid(c.infect_owner) and not c.is_boss:
			var hinfo := {"design": c.design.copy(), "pos": c.global_position, "hp_mult": c.hp_mult,
				"dmg_mult": c.dmg_mult, "scale": c.scale.x}
			call_deferred("spawn_host", hinfo, c.infect_owner)
	if is_instance_valid(killer) and killer is Cell and not killer.dead:
		var k: Cell = killer
		if float(k.stats["kill_heal"]) > 0.0:
			k.heal(float(k.stats["kill_heal"]))
		if rng.randf() * 100.0 < float(k.stats["explode_kill"]):
			call_deferred("explosion", c.global_position, 80.0 + c.radius, c.max_hp * 0.35 + 15.0, k.team, k)
		if rng.randf() * 100.0 < float(k.stats["minion_kill"]):
			call_deferred("spawn_minion", k, c.global_position)
	if c == boss:
		_boss_drops(c)
		boss = null


func _spawn_pickup(kind: String, pos: Vector2, value: int) -> void:
	var p := Pickup.new()
	p.arena = self
	p.kind = kind
	p.value = value
	p.position = pos
	p.vel = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 220.0)
	p.z_index = -1
	ents.call_deferred("add_child", p)


func _spawn_part_pickup(inst: Dictionary, pos: Vector2) -> void:
	var p := Pickup.new()
	p.arena = self
	p.kind = "part"
	p.inst = inst
	p.position = pos
	p.vel = Vector2.from_angle(rng.randf() * TAU) * 120.0
	p.z_index = -1
	ents.call_deferred("add_child", p)


func _drops(c: Cell) -> void:
	var pos := c.global_position
	var bio_n := rng.randi_range(2, 4) + (8 if c.is_elite else 0)
	for i in bio_n:
		_spawn_pickup("bio", pos, 1 + int(diff * 0.35))
	if rng.randf() < 0.22 or c.is_elite or c.is_ghost:
		_spawn_pickup("dna", pos, rng.randi_range(1, 3) + int(diff * 0.3))
	if rng.randf() < 0.05:
		_spawn_pickup("heal", pos, 1)
	if Run.arch == "bakterie" and (rng.randf() < 0.14 or c.is_elite):
		_spawn_pickup("plasmid", pos, 1)
	var chance: float = 0.06 + Meta.luck() * 0.02
	if c.is_elite:
		_spawn_part_pickup(PartDB.roll_part(rng, diff + 2.0, Meta.luck(), 2), pos)
	elif c.is_ghost and rng.randf() < 0.5:
		# Ahnen lassen eines ihrer eigenen Teile fallen (sofern es zum Archetyp passt)
		var parts: Array = c.design.parts
		var inst: Dictionary = {}
		if parts.size() > 1:
			var src: Dictionary = parts[rng.randi_range(1, parts.size() - 1)]["inst"]
			if int(PartDB.PARTS[src["id"]]["unlock"]) != -3 and PartDB.part_fits_arch(src["id"], Run.arch):
				inst = PartDB.make_inst(src["id"], int(src["rarity"]))
				inst["mods"] = (src["mods"] as Array).duplicate(true)
		if inst.is_empty():
			inst = PartDB.roll_part(rng, diff, Meta.luck(), 1)
		_spawn_part_pickup(inst, pos)
	elif rng.randf() < chance:
		_spawn_part_pickup(PartDB.roll_part(rng, diff, Meta.luck(), 0), pos)


func _boss_drops(c: Cell) -> void:
	var pos := c.global_position
	for i in 18:
		_spawn_pickup("bio", pos, 2 + int(diff * 0.4))
	for i in 6:
		_spawn_pickup("dna", pos, 3 + int(diff * 0.4))
	var inst: Dictionary = {}
	if c.get_meta("champion", false):
		var parts: Array = c.design.parts
		if parts.size() > 1:
			var src: Dictionary = parts[rng.randi_range(1, parts.size() - 1)]["inst"]
			if PartDB.part_fits_arch(src["id"], Run.arch):
				inst = PartDB.make_inst(src["id"], maxi(3, int(src["rarity"])), rng)
		if inst.is_empty():
			inst = PartDB.roll_part(rng, diff, Meta.luck(), 3)
	else:
		var r: int = PartDB.roll_rarity(rng, diff, Meta.luck(), 2 if int(info["segment"]) == 0 else 3)
		inst = PartDB.make_inst(biome["boss_part"], r, rng)
	_spawn_part_pickup(inst, pos)


func collect(p: Pickup) -> void:
	match p.kind:
		"bio":
			var v := int(round(p.value * (1.0 + float(player.stats["bio_pct"]) / 100.0)))
			Run.biomass += v
			Sfx.play("pickup", -12.0, 0.2)
			if Run.add_mito_xp(v) > 0:
				fx.ring(player.global_position, player.radius * 4.0, Color(0.6, 2.0, 1.6), 0.7)
				fx.text(player.global_position + Vector2(0, -player.radius - 20), "Mitose!", Color(0.7, 2.0, 1.7), 22)
		"dna":
			var v2 := int(round(p.value * (1.0 + float(player.stats["dna_pct"]) / 100.0)))
			Run.dna += v2
			fx.text(p.position, "+%d DNA" % v2, Color(0.5, 0.8, 2.0), 14)
		"heal":
			player.heal(player.max_hp * 0.15)
			fx.text(p.position, "+Leben", Color(1.6, 0.5, 0.6), 14)
		"plasmid":
			main.hud.toast(Run.apply_plasmid(), Color(0.5, 1.0, 0.9))
			player.refresh_stats()
			fx.ring(p.position, 50.0, Color(0.6, 2.0, 1.8), 0.4)
		"part":
			Sfx.play("level", -6.0)
			Run.inventory.append(p.inst)
			main.hud.toast("Neues Teil: " + PartDB.inst_title(p.inst), PartDB.rarity_color(int(p.inst["rarity"])))
			fx.ring(p.position, 60.0, PartDraw.glow(PartDB.rarity_color(int(p.inst["rarity"])), 2.0), 0.5)
	fx.sparks(p.position, Color(0.6, 1.0, 0.7), 3)
	p.queue_free()


# ------------------------------------------------------------------ Zeichnen (Petrischale)

func _draw() -> void:
	# Nährboden
	for a in agar:
		var c: Color = a["c"]
		var ar: float = a["r"]
		for k in 3:
			draw_circle(a["p"], ar * (1.0 - k * 0.3), Color(c.r, c.g, c.b, 0.025))
	# Spritzer
	for sp in splats:
		var sc: Color = sp["c"]
		var sa: float = sp["a"]
		for bl in sp["b"]:
			draw_circle((sp["p"] as Vector2) + (bl[0] as Vector2), float(bl[1]), Color(sc.r * 0.7, sc.g * 0.7, sc.b * 0.7, sa * 0.45))
			draw_circle((sp["p"] as Vector2) + (bl[0] as Vector2) * 0.95, float(bl[1]) * 0.5, Color(sc.r, sc.g, sc.b, sa * 0.3))
	# Außerhalb der Schale: dunkler Labortisch
	draw_arc(Vector2.ZERO, radius + 1000.0, 0, TAU, 160, Color(0.015, 0.02, 0.03), 1900.0)
	# Glasrand der Petrischale
	var wc: Color = biome["wall"]
	draw_arc(Vector2.ZERO, radius + 22.0, 0, TAU, 160, Color(0.75, 0.88, 0.95, 0.10), 40.0, true)
	draw_arc(Vector2.ZERO, radius + 2.0, 0, TAU, 160, PartDraw.glow(wc.lightened(0.3), 1.4), 2.5, true)
	draw_arc(Vector2.ZERO, radius + 42.0, 0, TAU, 160, Color(0.85, 0.95, 1.0, 0.35), 2.0, true)
	draw_arc(Vector2.ZERO, radius + 30.0, PI * 1.08, PI * 1.42, 40, Color(1.6, 1.7, 1.8, 0.5), 5.0, true)
	draw_arc(Vector2.ZERO, radius + 30.0, PI * 0.12, PI * 0.22, 20, Color(1.4, 1.5, 1.6, 0.35), 3.0, true)
	# Meniskus: Leuchten am inneren Rand
	for k in 4:
		draw_arc(Vector2.ZERO, radius - 4.0 - k * 7.0, 0, TAU, 120, Color(wc.r, wc.g, wc.b, 0.07 - k * 0.015), 7.0, true)
	for o in obstacles:
		var op: Vector2 = o["pos"]
		var c2: Color = o["c"]
		var src: PackedVector2Array = o["pts"]
		var sh := PackedVector2Array()
		var body := PackedVector2Array()
		var hl := PackedVector2Array()
		var r: float = o["r"]
		for i in src.size():
			var q: Vector2 = src[i] * (1.0 + sin(t * 0.8 + i) * 0.015)
			sh.append(op + q + Vector2(12, 18))
			body.append(op + q)
			hl.append(op + q * 0.55 + Vector2(-r * 0.15, -r * 0.2))
		draw_colored_polygon(sh, Color(0, 0, 0, 0.35))
		draw_colored_polygon(body, c2)
		draw_colored_polygon(hl, c2.lightened(0.18))
		draw_polyline(PartDraw.closed(body), PartDraw.glow(c2.lightened(0.45), 1.2), 2.0, true)
