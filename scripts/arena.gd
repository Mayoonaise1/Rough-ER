class_name Arena
extends Node2D
## Ein Raum der Welt: Kampfräume, Bossräume und Evolutionsstationen (Hubs).
## Nach dem Säubern erscheinen ein Evolutionsknoten und mehrere Ausgänge (Strömungen),
## zwischen denen der Spieler seinen Weg wählt.

const TYPE_NAMES := {"combat": "Kampf", "elite": "Elite", "treasure": "Schatzkammer", "mutagen": "Mutagen-Quelle",
	"boss": "Boss", "hub": "Evolutionsstation"}
const TYPE_SUBS := {"combat": "Biomasse & Zufallsteile", "elite": "Garantiert seltenes Teil", "treasure": "Zyste mit 2 Teilen",
	"mutagen": "Ein Teil mutiert aufwärts", "boss": "Einzigartiges Boss-Teil", "hub": "Shop · Wachstum · Volle Heilung"}

var main = null
var info: Dictionary = {}
var biome: Dictionary = {}
var rng := RandomNumberGenerator.new()
var radius := 1300.0
var obstacles: Array = []
var cells: Array = []
var player: Cell = null
var camera: Camera2D
var bg: ParallaxField
var fg: ParallaxField
var fx: FxLayer
var ents: Node2D
var interactables: Array = []
var waves_left := 0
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
		radius = 950.0
	elif typ == "boss":
		radius = 1150.0
	else:
		radius = rng.randf_range(1150.0, 1450.0)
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
	camera.zoom = Vector2(0.95, 0.95)
	add_child(camera)
	camera.make_current()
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

func _gen_obstacles(typ: String) -> void:
	var n := 4 if typ == "hub" else rng.randi_range(9, 15)
	if typ == "boss":
		n = 5
	var tries := 0
	while obstacles.size() < n and tries < 200:
		tries += 1
		var r: float = rng.randf_range(35.0, 120.0)
		var pos := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(300.0, radius - r - 60.0)
		var ok := true
		for o in obstacles:
			if pos.distance_to(o["pos"]) < r + float(o["r"]) + 90.0:
				ok = false
				break
		if absf(pos.x) < 160.0 and pos.y > 0.0:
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
	player.position = Vector2(0, 0) if typ == "hub" else Vector2(0, radius * 0.55)
	player.rotation = -PI / 2.0
	cells.append(player)
	camera.position = player.position


func _random_spawn_pos(min_dist: float) -> Vector2:
	for i in 40:
		var pos := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(100.0, radius - 120.0)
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
	var n := int(round((3.0 + diff * 0.55) * count_mult + rng.randf_range(0.0, 1.5)))
	n = clampi(n, 2, 16)
	if info["type"] == "treasure":
		n = maxi(2, n / 2)
	for i in n:
		var pos := _random_spawn_pos(500.0)
		var ghost = null
		if rng.randf() < 0.15:
			ghost = Meta.pick_ghost(diff, rng)
		if ghost != null:
			var gd := CellDesign.from_dict(ghost["design"])
			_spawn_enemy(gd, pos, {"ghost": true, "name": "Ahne: " + gd.cell_name,
				"hp_mult": 0.35 + diff * 0.1, "dmg_mult": 0.45 + diff * 0.08})
			main.hud.toast("Ein Ahne kehrt zurück: %s" % gd.cell_name, Color(0.85, 0.6, 1.0))
		else:
			_spawn_enemy(PartDB.gen_enemy_design(info["biome"], diff, rng), pos)
	waves_left -= 1


func _spawn_elite() -> void:
	var d := PartDB.gen_enemy_design(info["biome"], diff + 2.0, rng, 4)
	var o := _enemy_opts()
	_spawn_enemy(d, _random_spawn_pos(600.0), {"elite": true, "hp_mult": float(o["hp_mult"]) * 3.0,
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
	else:
		d = PartDB.gen_boss_design(info["biome"], diff, rng)
	var hpm: float = 3.2 + diff * 0.55
	if champ != null:
		hpm *= 1.6
	boss = _spawn_enemy(d, Vector2(0, -radius * 0.35), {"boss": true, "hp_mult": hpm, "dmg_mult": 0.7 + diff * 0.1,
		"scale": 1.7, "speed_mult": 0.72, "name": name_txt, "spawn_delay": 1.5})
	boss.set_meta("champion", champ != null)
	main.hud.toast("BOSS: %s" % name_txt, Color(1.0, 0.5, 0.4))


func _setup_hub() -> void:
	cleared = true
	Run.hp = -1.0
	player.hp = player.max_hp
	main.hud.toast("Evolutionsstation – vollständig regeneriert", Color(0.5, 1.0, 0.8))
	_add_interactable("evo", Vector2(0, -170), "Evolutionsknoten", "Zelle umbauen & fusionieren", {}, Color(0.4, 1.0, 0.9))
	var grow := _add_interactable("grow", Vector2(-420, -60), "Zellwachstum", "+1 Kapazität", {}, Color(0.5, 1.0, 0.4))
	grow.price = 60 + Run.growth * 45
	if Meta.has_upgrade("reroll"):
		var rr := _add_interactable("reroll", Vector2(420, -60), "Neu würfeln", "Auslage tauschen", {}, Color(1.0, 0.7, 0.3))
		rr.price = 20
	_fill_shop()
	_spawn_exits()


func _fill_shop() -> void:
	for it in shop_items:
		if is_instance_valid(it):
			interactables.erase(it)
			it.queue_free()
	shop_items.clear()
	var seg := int(info["segment"])
	for i in 4:
		var inst := PartDB.roll_part(rng, diff + 1.0, Meta.luck(), 0)
		var pos := Vector2(-270 + i * 180, 170)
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


func _spawn_exits() -> void:
	var exits: Array = Run.exits_after(info)
	var n := exits.size()
	for k in n:
		var ex: Dictionary = exits[k]
		var ang: float = -PI / 2.0 + (k - (n - 1) / 2.0) * 0.55
		var pos := Vector2.from_angle(ang) * (radius - 150.0)
		if ex["type"] == "victory":
			_add_interactable("victory", Vector2(0, -radius * 0.5), "Aufstieg", "Der Urozean liegt dir zu Füßen", ex, Color(1.0, 0.85, 0.4))
			continue
		var b: Dictionary = PartDB.BIOMES[ex["biome"]]
		var title: String = TYPE_NAMES[ex["type"]]
		if ex["type"] == "boss":
			title = "BOSS: " + str(b["boss"])
		var sub: String = TYPE_SUBS[ex["type"]]
		if ex["biome"] != info["biome"] or info["type"] == "hub":
			sub = str(b["name"]) + " · " + sub
		var col: Color = (b["pal"] as Array)[0]
		if ex["type"] == "boss":
			col = Color(1.0, 0.35, 0.3)
		elif ex["type"] == "elite":
			col = Color(1.0, 0.8, 0.3)
		_add_interactable("portal", pos, title, sub, ex, col)


# ------------------------------------------------------------------ Ablauf

func _process(delta: float) -> void:
	t += delta
	_update_camera(delta)
	queue_redraw()
	if ended:
		return
	_check_waves(delta)
	_check_interact()
	_boss_logic()


func _physics_process(_delta: float) -> void:
	_separate()


func _update_camera(delta: float) -> void:
	if player != null and is_instance_valid(player) and not player.dead:
		var look: Vector2 = (get_global_mouse_position() - player.position) * 0.15
		look = look.limit_length(150.0)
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
	elif waves_left <= 0 and enemies == 0:
		_on_cleared()


func _on_cleared() -> void:
	cleared = true
	Run.rooms_cleared += 1
	var typ: String = info["type"]
	if typ == "boss":
		main.hud.toast("Boss besiegt!", Color(1.0, 0.85, 0.4))
	else:
		main.hud.toast("Raum gesäubert! Ein Evolutionsknoten erscheint.", Color(0.5, 1.0, 0.8))
		_add_interactable("evo", Vector2(0, 0), "Evolutionsknoten", "Einmalig: +25% Heilung", {"heal": true}, Color(0.4, 1.0, 0.9))
	if typ == "treasure":
		_add_interactable("chest", Vector2(-160, 80), "Zyste", "2 Teile", {}, Color(1.0, 0.85, 0.3))
	if typ == "mutagen":
		_add_interactable("mutagen", Vector2(160, 80), "Mutagen", "Teil-Mutation", {}, Color(0.9, 0.4, 1.0))
	_spawn_exits()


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
		"portal":
			Run.hp = player.hp
			ended = true
			main.go_to_room(it.data)
		"victory":
			ended = true
			main.on_victory()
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
		for i in 2 + boss_phase:
			var pos: Vector2 = boss.position + Vector2.from_angle(rng.randf() * TAU) * 180.0
			_spawn_enemy(PartDB.gen_enemy_design(info["biome"], diff, rng), pos)


func on_design_changed() -> void:
	if player != null and is_instance_valid(player):
		player.design = Run.design
		player.refresh_stats()


# ------------------------------------------------------------------ Physik

func _separate() -> void:
	var n := cells.size()
	for i in n:
		var a: Cell = cells[i]
		if a.dead or a.spawn_t > 0.0:
			continue
		for j in range(i + 1, n):
			var b: Cell = cells[j]
			if b.dead or b.spawn_t > 0.0:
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
		if c.team != team and not c.dead and c.spawn_t <= 0.0:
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
	p.homing = bool(w.get("homing", false))
	p.size = float(w.get("size", 6.0)) * (1.2 if src.is_boss else 1.0)
	var c: Color = PartDB.PARTS[w["id"]]["col"]
	p.col = c if src.team == 0 else c.lerp(Color(1.0, 0.35, 0.4), 0.35)
	ents.add_child(p)


func spawn_minion(owner_cell, at) -> void:
	if owner_cell == null or not is_instance_valid(owner_cell) or owner_cell.dead:
		return
	var cnt := 0
	for c in cells:
		if c.is_minion and c.minion_owner == owner_cell:
			cnt += 1
	if cnt >= 4:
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


func explosion(pos: Vector2, rad: float, dmg: float, src_team: int, src) -> void:
	fx.ring(pos, rad, Color(2.0, 1.3, 0.4), 0.45)
	fx.sparks(pos, Color(1.0, 0.7, 0.2), 14)
	add_shake(4.0)
	for h in hostiles_of(src_team):
		if h.global_position.distance_to(pos) < rad + h.radius:
			if src != null and is_instance_valid(src) and not src.dead:
				src.deal(h, dmg, {"knock": (h.global_position - pos).normalized() * 250.0})
			else:
				h.take_damage(dmg, null, false, false)


func on_cell_died(c: Cell, killer) -> void:
	cells.erase(c)
	fx.burst(c.global_position, c.design.color, c.radius)
	if c == player:
		ended = true
		Run.hp = 0.0
		add_shake(15.0)
		get_tree().create_timer(1.4, false).timeout.connect(main.on_player_died)
		return
	if c.team == 1 and not c.is_minion:
		Run.kills += 1
		_drops(c)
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
	var chance: float = 0.06 + Meta.luck() * 0.02
	if c.is_elite:
		_spawn_part_pickup(PartDB.roll_part(rng, diff + 2.0, Meta.luck(), 2), pos)
	elif c.is_ghost and rng.randf() < 0.5:
		# Ahnen lassen eines ihrer eigenen Teile fallen
		var parts: Array = c.design.parts
		if parts.size() > 1:
			var src: Dictionary = parts[rng.randi_range(1, parts.size() - 1)]["inst"]
			var inst := PartDB.make_inst(src["id"], int(src["rarity"]))
			inst["mods"] = (src["mods"] as Array).duplicate(true)
			if int(PartDB.PARTS[src["id"]]["unlock"]) == -3:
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
	var inst: Dictionary
	if c.get_meta("champion", false):
		var parts: Array = c.design.parts
		var src: Dictionary = parts[rng.randi_range(1, parts.size() - 1)]["inst"] if parts.size() > 1 else PartDB.roll_part(rng, diff, 0.0, 3)
		inst = PartDB.make_inst(src["id"], maxi(3, int(src["rarity"])), rng)
	else:
		var r: int = PartDB.roll_rarity(rng, diff, Meta.luck(), 2 if int(info["segment"]) == 0 else 3)
		inst = PartDB.make_inst(biome["boss_part"], r, rng)
	_spawn_part_pickup(inst, pos)


func collect(p: Pickup) -> void:
	match p.kind:
		"bio":
			var v := int(round(p.value * (1.0 + float(player.stats["bio_pct"]) / 100.0)))
			Run.biomass += v
		"dna":
			var v2 := int(round(p.value * (1.0 + float(player.stats["dna_pct"]) / 100.0)))
			Run.dna += v2
			fx.text(p.position, "+%d DNA" % v2, Color(0.5, 0.8, 2.0), 14)
		"heal":
			player.heal(player.max_hp * 0.15)
			fx.text(p.position, "+Leben", Color(1.6, 0.5, 0.6), 14)
		"part":
			Run.inventory.append(p.inst)
			main.hud.toast("Neues Teil: " + PartDB.inst_title(p.inst), PartDB.rarity_color(int(p.inst["rarity"])))
			fx.ring(p.position, 60.0, PartDraw.glow(PartDB.rarity_color(int(p.inst["rarity"])), 2.0), 0.5)
	fx.sparks(p.position, Color(0.6, 1.0, 0.7), 3)
	p.queue_free()


# ------------------------------------------------------------------ Zeichnen

func _draw() -> void:
	var wc: Color = biome["wall"]
	draw_arc(Vector2.ZERO, radius + 900.0, 0, TAU, 160, Color(wc.r * 0.2, wc.g * 0.2, wc.b * 0.2), 1800.0)
	var pts := PackedVector2Array()
	for i in 161:
		var a: float = TAU * i / 160.0
		pts.append(Vector2.from_angle(a) * (radius + 14.0 + sin(a * 9.0 + t) * 9.0 + sin(a * 23.0 - t * 1.7) * 4.0))
	draw_polyline(pts, wc.darkened(0.3), 46.0, true)
	draw_polyline(pts, PartDraw.glow(wc.lightened(0.3), 1.5), 3.0, true)
	for o in obstacles:
		var op: Vector2 = o["pos"]
		var c: Color = o["c"]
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
		draw_colored_polygon(body, c)
		draw_colored_polygon(hl, c.lightened(0.18))
		draw_polyline(PartDraw.closed(body), PartDraw.glow(c.lightened(0.45), 1.2), 2.0, true)
