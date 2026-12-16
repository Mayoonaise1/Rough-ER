class_name Arena
extends Node2D
## Eine Petrischale unter dem Mikroskop: Kampfproben, auffällige Proben (Bosse) und der Brutschrank (Hub).
## Ist die Probe gesäubert, erscheint ein Evolutionsknoten; mit [Tab] geht es zurück an den Labortisch,
## wo die nächste Schale gewählt wird.

const TYPE_NAMES := {"combat": "Kampf", "elite": "Elite", "treasure": "Schatzkammer", "mutagen": "Mutagen-Quelle",
	"boss": "Auffällige Probe", "hub": "Brutschrank", "victory": "Aufstieg", "merchant": "Tauschprobe", "immun": "Die letzte Schleuse"}
const TYPE_SUBS := {"combat": "Biomasse & Zufallsteile", "elite": "Garantiert seltenes Teil", "treasure": "Zyste mit 2 Teilen",
	"mutagen": "Ein Teil mutiert aufwärts", "boss": "Einzigartiges Boss-Teil", "hub": "Shop · Wachstum · Volle Heilung",
	"victory": "Den Lauf gewinnen", "merchant": "Teile gegen Biomasse", "immun": "Endboss"}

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
var terrain: Node2D = null
var fg: ParallaxField
var fx: FxLayer
var ents: Node2D
var interactables: Array = []
var symbiosis_used := false
var leave_confirm_t := 0.0
var zones: Array = []  # Betäubungs- und Giftzonen von Medikamenten-Bossen
var leave_reasons: Array = []
var waves_left := 0
var pending_splits := 0
var splats: Array = []
# Vergrößerung, Kontamination, Laborereignisse
var mag := 40
var reward_mult := 1.0
var curse := ""
var curse_t := 0.0
var ev := {}
var ev_timer := -1.0
var stain_t := 0.0
var temp_speed := 1.0
var event_label := ""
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
var immune: ImmuneFight = null  # Endboss in der Gefäßgabel
# Der Unfall nach dem letzten Kern-Boss: Glas kippt, Objektträger reißt
var accident_t := -1.0
var crack_ang := -PI * 0.5 + 0.55
var crack_k := 0.0
var drop_k := 0.0
var slide := Vector2.ZERO
var pulled := false


func setup(p_main, p_info: Dictionary) -> void:
	main = p_main
	info = p_info
	biome = PartDB.BIOMES[info["biome"]]
	rng.randomize()
	diff = Run.difficulty(info)
	var typ: String = info["type"]
	mag = int(info.get("mag", 40))
	curse = str(info.get("curse", ""))
	reward_mult = mag_k("reward") * (2.0 if curse != "" else 1.0) * (1.5 if info.get("secret", false) else 1.0)
	if typ == "hub":
		radius = 620.0
	elif typ == "immun":
		radius = 1500.0
	elif typ == "boss":
		radius = 800.0
	elif typ == "merchant":
		radius = 560.0
	else:
		radius = rng.randf_range(680.0, 820.0) * mag_k("radius")
	LevelLook.variant = LevelLook.for_biome(biome)
	bg = ParallaxField.new()
	bg.z_index = -20
	add_child(bg)
	bg.setup(biome, false, rng.randi())
	if LevelLook.variant != 0 and typ != "immun":
		# Hindernisse und Schalenrand im Shader-Look
		terrain = Node2D.new()
		terrain.material = LevelLook.material()
		terrain.draw.connect(_draw_terrain)
		add_child(terrain)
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
	if typ == "immun":
		bg.visible = false
		immune = ImmuneFight.new()
		add_child(immune)
		immune.setup(self)
	else:
		_gen_agar()
		_gen_obstacles(typ)
	_spawn_player(typ)
	call_deferred("spawn_colony")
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
		"merchant":
			waves_left = 0
			_setup_merchant()
		"immun":
			waves_left = 0
	if typ != "hub" and typ != "boss" and typ != "merchant" and typ != "immun":
		_spawn_wave(1.0)
	if curse == "swarm":
		waves_left += 1
	if curse == "frail":
		player.hp_mult = 0.75
		player.refresh_stats()
	if curse != "":
		main.hud.toast("Kontaminiert! " + str(Run.CURSES[curse]), Color(1.0, 0.5, 0.8))
		Meta.add_note("contaminated")
	if info.get("secret", false):
		Meta.add_note("secret")
	if mag != 40:
		Meta.add_note("mag")
	if typ in ["combat", "elite", "treasure", "mutagen"] and (rng.randf() < 0.45 or Run.bsl >= 4):
		ev_timer = rng.randf_range(5.0, 10.0)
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
	if typ == "immun":
		player.position = Vector2(0, 1050)
	player.rotation = -PI / 2.0
	cells.append(player)
	camera.position = player.position


## Kolonie: Tochterzellen des Spielers erscheinen in jeder Probe neu.
func spawn_colony() -> void:
	if player == null or not is_instance_valid(player) or player.dead:
		return
	var have := 0
	for c in cells:
		if c.is_colony:
			have += 1
	for i in range(have, Run.colony):
		var c2 := Cell.new()
		ents.add_child(c2)
		var d := Run.design.copy()
		d.attrs = Run.attr
		d.bonus = Run.bonus_stats
		d.color = d.color.lerp(Color(0.6, 1.0, 0.8), 0.25)
		var hpk := 0.6 if Run.multicell else 0.3
		c2.setup(d, 0, self, {"minion": true, "colony": true, "hp_mult": hpk, "dmg_mult": 0.8 if Run.multicell else 0.55,
			"scale": 0.62, "speed_mult": 1.05, "spawn_delay": 0.3, "name": "Tochterzelle"})
		c2.minion_owner = player
		c2.position = player.position + Vector2.from_angle(PI * 0.5 + (i - 1) * 1.2) * (player.radius + 50.0)
		cells.append(c2)
		fx.ring(c2.position, 40.0, Color(0.6, 1.8, 1.1), 0.5)


func _random_spawn_pos(min_dist: float) -> Vector2:
	for i in 40:
		var pos := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(80.0, radius - 90.0)
		if pos.distance_to(player.position) < min_dist:
			continue
		if point_in_obstacle(pos, 60.0):
			continue
		return pos
	return Vector2(0, -radius * 0.5)


## Faktoren der gewählten Vergrößerung (10×: viele kleine Zellen, 100×: wenige riesige).
func mag_k(what: String) -> float:
	var tbl := {
		10: {"count": 1.5, "scale": 0.8, "hp": 0.65, "dmg": 0.9, "reward": 0.85, "radius": 1.12},
		40: {"count": 1.0, "scale": 1.0, "hp": 1.0, "dmg": 1.0, "reward": 1.0, "radius": 1.0},
		100: {"count": 0.55, "scale": 1.3, "hp": 1.9, "dmg": 1.2, "reward": 1.6, "radius": 0.85},
	}
	return float(tbl.get(mag, tbl[40])[what])


func _enemy_opts() -> Dictionary:
	return {"hp_mult": (0.4 + diff * 0.13) * Run.bsl_hp() * mag_k("hp"), "dmg_mult": (0.55 + diff * 0.1) * Run.bsl_dmg() * mag_k("dmg"),
		"speed_mult": 0.78, "spawn_delay": 0.8 + rng.randf() * 0.7, "scale": mag_k("scale"),
		"regen_pct": 0.02 if curse == "regen" else 0.0}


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
	var n := int(round((2.5 + diff * 0.45) * count_mult * mag_k("count") + rng.randf_range(0.0, 1.2)))
	n = clampi(n, 2, 16)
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
	o["scale"] = float(rd.get("scale", 1.0)) * float(extra.get("scale_mult", 1.0)) * mag_k("scale")
	o["role"] = role
	o["name"] = d.cell_name
	if bool(extra.get("elite", false)) and rd.has("elite_name"):
		d.cell_name = str(PartDB.BIOME_VARIANT[info["biome"]]["prefix"]) + str(rd["elite_name"])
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
	var drug := str(info.get("drug", ""))
	if info.has("boss_pick"):
		# schon beim Erzeugen der Probe festgelegt (passt zur Vorschau)
		champ = info.get("champ")
	else:
		var chance: float = 0.5 if info["biome"] == "kern" else 0.2
		if rng.randf() < chance and drug == "":
			champ = Meta.pick_champion(rng)
		if drug == "" and champ == null and rng.randf() < 0.4:
			drug = PartDB.DRUG_BOSSES[rng.randi() % PartDB.DRUG_BOSSES.size()]
	var name_txt: String = biome["boss"]
	var def_id := ""
	if champ != null:
		d = CellDesign.from_dict(champ["design"])
		name_txt = "Champion: " + d.cell_name
	elif PartDB.DRUG_DEFS.has(drug):
		def_id = drug
		d = PartDB.gen_handmade_boss(drug, diff, rng)
		name_txt = d.cell_name
		var dd: Dictionary = PartDB.DRUG_DEFS[drug]
		main.hud.toast("Die Laborantin dosiert %s (%s) in die Probe!" % [dd["name"], dd["kind"]], Color(1.0, 0.8, 0.5))
		main.hud.toast(str(dd["desc"]), Color(0.85, 0.85, 0.95))
		if Run.arch in dd.get("weak_vs", []):
			main.hud.toast("Gegen dich wirkt %s kaum (−60 %% Schaden)." % dd["name"], Color(0.6, 1.0, 0.7))
		elif Run.arch in dd.get("strong_vs", []):
			main.hud.toast("%s wirkt gegen dich besonders stark (+40 %% Schaden)!" % dd["name"], Color(1.0, 0.5, 0.45))
		Meta.add_note("drug_" + drug)
	elif PartDB.BOSS_DEFS.has(info["biome"]):
		def_id = info["biome"]
		d = PartDB.gen_handmade_boss(info["biome"], diff, rng)
	else:
		d = PartDB.gen_boss_design(info["biome"], diff, rng)
	var hpm: float = 3.2 + diff * 0.55
	if champ != null:
		hpm *= 1.6
	if def_id != "" and PartDB.DRUG_DEFS.has(def_id):
		hpm *= 1.5
	boss = _spawn_enemy(d, Vector2(0, -radius * 0.35), {"boss": true, "hp_mult": hpm, "dmg_mult": 0.7 + diff * 0.1,
		"scale": 1.7, "speed_mult": 0.72, "name": name_txt, "spawn_delay": 1.5,
		"boss_def": def_id})
	boss.set_meta("champion", champ != null)
	main.hud.toast("AUFFÄLLIGE PROBE: %s" % name_txt, Color(1.0, 0.5, 0.4))


func _setup_hub() -> void:
	cleared = true
	Run.hp = -1.0
	player.hp = player.max_hp
	main.hud.toast("Brutschrank – vollständig regeneriert", Color(0.5, 1.0, 0.8))
	_add_interactable("evo", Vector2(0, -170), "Evolutionsknoten", "Zelle umbauen & fusionieren", {}, Color(0.4, 1.0, 0.9))
	var grow := _add_interactable("grow", Vector2(-380, -60), "Zellwachstum", "+1 Kapazität", {}, Color(0.5, 1.0, 0.4))
	_add_interactable("recycle", Vector2(0, -330), "Mutationsstation", "3 Teile → 1 neues", {}, Color(0.85, 0.6, 1.0))
	grow.price = 60 + Run.growth * 45
	if Meta.has_upgrade("reroll"):
		var rr := _add_interactable("reroll", Vector2(380, -60), "Neu würfeln", "Auslage tauschen", {}, Color(1.0, 0.7, 0.3))
		rr.price = 20
	_fill_shop()


func _setup_merchant() -> void:
	main.hud.toast("Tauschprobe – ein Kollege bietet Teile an", Color(1.0, 0.85, 0.5))
	Meta.add_note("merchant")
	_add_interactable("recycle", Vector2(380, -120), "Mutationsstation", "3 Teile → 1 neues", {}, Color(0.85, 0.6, 1.0))
	if Meta.has_upgrade("reroll"):
		var rr := _add_interactable("reroll", Vector2(0, -200), "Neu würfeln", "Auslage tauschen", {}, Color(1.0, 0.7, 0.3))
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
	if accident_t >= 0.0:
		_tick_accident(delta)
	if ended:
		return
	if immune != null:
		_check_interact()
		_tick_zones(delta)
		return
	_check_waves(delta)
	_tick_events(delta)
	_check_interact()
	_boss_logic()
	leave_confirm_t = maxf(0.0, leave_confirm_t - delta)
	_tick_zones(delta)
	if cleared and Input.is_action_just_pressed("next_sample"):
		if accident_t >= 0.0:
			if crack_k >= 1.0:
				main.hud.toast("Der Weg führt durch den Riss im Glas.", Color(1.0, 0.6, 0.6))
		else:
			try_leave()


## Zone: kündigt sich 1 s lang an, wirkt dann für die Lebensdauer.
func add_zone(kind: String, pos: Vector2, r: float, life: float, dps: float = 0.0) -> void:
	pos = pos.limit_length(radius - r * 0.5)
	zones.append({"k": kind, "p": pos, "r": r, "life": life, "t": 0.0, "dps": dps})
	Sfx.play("warn", -8.0)


func _tick_zones(delta: float) -> void:
	if zones.is_empty():
		return
	var keep: Array = []
	for z in zones:
		z["t"] = float(z["t"]) + delta
		if float(z["t"]) > float(z["life"]) or cleared:
			continue
		keep.append(z)
		if float(z["t"]) < 1.0:
			continue
		for c in cells:
			if c.team != 0 or c.dead or c.global_position.distance_to(z["p"]) > float(z["r"]) + c.radius * 0.5:
				continue
			match z["k"]:
				"numb":
					c.slow_t = maxf(c.slow_t, 0.15)
				"napqi":
					c.take_damage(float(z["dps"]) * delta, boss, false, false, true, "poison")
	zones = keep


func _draw_zones() -> void:
	for z in zones:
		if terrain != null and float(z["t"]) >= 1.0:
			continue
		var zt: float = z["t"]
		var p: Vector2 = z["p"]
		var r: float = z["r"]
		var fade: float = clampf(float(z["life"]) - zt, 0.0, 1.0)
		var col := Color(0.75, 0.85, 1.0) if z["k"] == "numb" else Color(0.7, 1.0, 0.25)
		if zt < 1.0:
			draw_arc(p, r, 0, TAU, 48, Color(col.r * 2.0, col.g * 2.0, col.b * 2.0, 0.3 + zt * 0.5), 2.0, true)
			draw_circle(p, r * zt, Color(col.r, col.g, col.b, 0.08))
			continue
		draw_circle(p, r, Color(col.r, col.g, col.b, 0.13 * fade))
		for k in 3:
			var rr: float = r * fposmod(zt * 0.35 + k / 3.0, 1.0)
			draw_arc(p, rr, 0, TAU, 40, Color(col.r * 1.6, col.g * 1.6, col.b * 1.6, 0.25 * fade), 1.5, true)
		draw_arc(p, r, 0, TAU, 48, Color(col.r * 1.8, col.g * 1.8, col.b * 1.8, 0.55 * fade), 2.0, true)


## Was in dieser Probe noch ungenutzt ist (Evo-Knoten, Inventar, Zyste …).
func unused_things() -> Array:
	var out: Array = []
	for it in interactables:
		if not is_instance_valid(it) or it.used:
			continue
		match it.kind:
			"evo":
				if it.data.get("heal", false):
					out.append("Evolutionsknoten noch nicht besucht")
			"chest":
				out.append("Zyste noch nicht geöffnet")
			"mutagen":
				out.append("Mutagen liegt noch da")
			"capsule":
				out.append("Sporenkapsel noch nicht geborgen")
	if not Run.inventory.is_empty():
		out.append("%d Teil(e) im Inventar noch nicht angebaut" % Run.inventory.size())
	return out


## Tab: Probe verlassen. Ist noch etwas ungenutzt, muss Tab ein zweites Mal gedrückt werden.
func try_leave() -> void:
	var reasons := unused_things()
	if not reasons.is_empty() and leave_confirm_t <= 0.0:
		leave_confirm_t = 3.5
		leave_reasons = reasons
		Sfx.play("warn", -4.0)
		return
	leave_confirm_t = 0.0
	collect_all()
	main.open_lab_table(Run.exits_after(info))


## Liegengebliebene Beute beim Verlassen automatisch einsammeln.
func collect_all() -> void:
	if player == null or not is_instance_valid(player) or player.dead:
		return
	for n in ents.get_children():
		if n is Pickup and not n.is_queued_for_deletion():
			collect(n)


func _physics_process(_delta: float) -> void:
	_separate()


## Sichtbarer Weltausschnitt (für das Zeichnen nur sichtbarer Zellen)
var sicht := Rect2()


func _update_camera(delta: float) -> void:
	if player != null and is_instance_valid(player) and not player.dead:
		var look: Vector2 = (get_global_mouse_position() - player.position) * 0.15
		if Run.using_pad:
			look = Vector2.from_angle(player.rotation) * 90.0
		look = look.limit_length(130.0)
		camera.position = camera.position.lerp(player.position + look, 1.0 - exp(-6.0 * delta))
	shake = maxf(0.0, shake - delta * 25.0)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	var vs: Vector2 = get_viewport_rect().size / camera.zoom
	sicht = Rect2(camera.get_screen_center_position() - vs * 0.5, vs).grow(160.0)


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
	if typ == "boss" and int(info.get("segment", 0)) >= 3:
		accident_t = 0.0
	if typ == "boss":
		main.hud.toast("Auffällige Probe neutralisiert!", Color(1.0, 0.85, 0.4))
	else:
		main.hud.toast("Probe gesäubert! Ein Evolutionsknoten erscheint.", Color(0.5, 1.0, 0.8))
	_add_interactable("evo", Vector2(0, 0), "Evolutionsknoten", "Einmalig: +25% Heilung", {"heal": true}, Color(0.4, 1.0, 0.9))
	if typ == "treasure":
		_add_interactable("chest", Vector2(-160, 80), "Zyste", "2 Teile", {}, Color(1.0, 0.85, 0.3))
	if typ == "mutagen":
		_add_interactable("mutagen", Vector2(160, 80), "Mutagen", "Teil-Mutation", {}, Color(0.9, 0.4, 1.0))
	var n_rew := 2 if curse != "" else 1
	if info.has("reward"):
		for k in n_rew:
			_grant_reward(str(info["reward"]))
	_maybe_capsule()
	if Run.arch == "amoebe" and int(info.get("segment", 0)) >= 1:
		discover("pilz")
	if info.get("secret", false):
		_spawn_part_pickup(PartDB.roll_part(rng, diff + 2.0, Meta.luck(), 2), Vector2(0, 120))
	curse = "" if curse == "spores" else curse
	ev = {}
	stain_t = 0.0
	temp_speed = 1.0
	event_label = ""


## Sporenkapsel eines gefallenen Vorgängers in genau dieser Probe.
func _maybe_capsule() -> void:
	var cap = Meta.data.get("capsule", null)
	if not (cap is Dictionary) or info["type"] in ["hub", "boss"]:
		return
	if int(cap["segment"]) != int(info["segment"]) or int(cap["room"]) != int(info["room_index"]):
		return
	var it := _add_interactable("capsule", Vector2(0, 170), "Sporenkapsel", "von " + str(cap.get("name", "?")),
		{"dna": int(cap["dna"])}, Color.html(str(cap.get("color", "88ccff"))).lerp(Color(0.6, 0.85, 1.0), 0.5))
	it.radius = 48.0
	main.hud.toast("Eine Sporenkapsel deines Vorgängers liegt in dieser Probe!", Color(0.6, 0.85, 1.0))


func discover(arch_id: String) -> void:
	var nm := Meta.discover_arch(arch_id)
	if nm != "":
		main.hud.toast("Neuer Archetyp entdeckt: " + nm + "!", Color(1.0, 0.9, 0.5))
		Sfx.play("level")
		print("[Entdeckt] ", nm)


func _grant_reward(kind: String) -> void:
	var pos := Vector2(rng.randf_range(-120, 120), 110)
	match kind:
		"bio":
			for i in 10:
				_spawn_pickup("bio", pos, 2 + int(diff * 0.4))
		"dna":
			for i in 4:
				_spawn_pickup("dna", pos, 2 + int(diff * 0.3))
		"part":
			_spawn_part_pickup(PartDB.roll_part(rng, diff + 1.0, Meta.luck(), 1), pos)
		"heal":
			for i in 3:
				_spawn_pickup("heal", pos, 1)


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
		return
	if best == null:
		var sc = symbiosis_candidate()
		if sc != null:
			prompt = "[E] Endosymbiose: %s aufnehmen" % sc.display_name
			prompt_detail = "Wird zur dauerhaften Organelle: " + Run.symbiont_text(sc.role) + "  ·  %d/%d" % [Run.symbionts.size(), Run.MAX_SYMBIONTS]
			if Input.is_action_just_pressed("interact"):
				absorb_symbiont(sc)


## Geschwächter Gegner in Reichweite, der als Endosymbiont aufgenommen werden kann.
func symbiosis_candidate():
	if symbiosis_used or Run.symbionts.size() >= Run.MAX_SYMBIONTS:
		return null
	var best = null
	var bd := INF
	for c in cells:
		if c.team != 1 or c.is_boss or c.dead or c.spawn_t > 0.0 or c.engulfed_by != null or c.ext_ai != null:
			continue
		if c.hp > c.max_hp * 0.2:
			continue
		var d: float = c.global_position.distance_to(player.global_position)
		if d < c.radius + player.radius + 40.0 and d < bd:
			best = c
			bd = d
	return best


func absorb_symbiont(c) -> void:
	symbiosis_used = true
	var nm := Run.add_symbiont(c.role)
	if nm == "":
		return
	Sfx.play("engulf")
	fx.ring(c.global_position, c.radius * 2.5, Color(0.6, 2.0, 1.0), 0.6)
	main.hud.toast("Endosymbiose: %s – nur einmal pro Probe" % nm, Color(0.6, 1.0, 0.75))
	print("[Endosymbiose] ", Run.symbiont_text(c.role))
	c.die(player)
	player.refresh_stats()
	player.heal(player.max_hp * 0.1)
	Meta.add_note("symbiosis")


func _interact(it: Interactable) -> void:
	match it.kind:
		"evo":
			if it.data.get("heal", false):
				it.data["heal"] = false
				player.heal(player.max_hp * (0.125 if Run.bsl >= 4 else 0.25))
				it.sub = ""
				fx.ring(player.position, 120.0, Color(0.5, 2.0, 1.2), 0.6)
			main.open_editor()
		"recycle":
			main.open_recycler()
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
			discover("nanobot")
			_remove_interactable(it)
		"capsule":
			var v := int(it.data.get("dna", 0))
			Run.dna += v
			Run.capsule_found += v
			Meta.data.erase("capsule")
			Meta.save_data()
			Sfx.play("level")
			fx.ring(it.position, 140.0, Color(0.6, 1.2, 2.0), 0.7)
			main.hud.toast("Sporenkapsel geborgen: +%d DNA" % v, Color(0.6, 0.85, 1.0))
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
	if boss == null or not is_instance_valid(boss) or boss.dead or boss.boss_def != "":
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
	# Zellen nach x sortieren und nur Nachbarn prüfen, die sich überhaupt berühren können
	# (vorher wurde jede Zelle mit jeder verglichen). Positionen laufen über lokale Arrays.
	var act: Array[Cell] = []
	for c in cells:
		if not (c.dead or c.spawn_t > 0.0 or c.engulfed_by != null):
			act.append(c)
	act.sort_custom(func(x: Cell, y: Cell) -> bool: return x.position.x < y.position.x)
	var m := act.size()
	var pos := PackedVector2Array()
	var rad := PackedFloat32Array()
	var mk := PackedFloat32Array()
	pos.resize(m)
	rad.resize(m)
	mk.resize(m)
	var rmax := 0.0
	for k in m:
		pos[k] = act[k].position
		rad[k] = act[k].radius
		mk[k] = act[k].mass_k()
		rmax = maxf(rmax, rad[k])
	var moved := false
	for i in m:
		var reach: float = (rad[i] + rmax) * 0.85
		for j in range(i + 1, m):
			var d: Vector2 = pos[j] - pos[i]
			if d.x > reach:
				break
			var min_d: float = (rad[i] + rad[j]) * 0.85
			var l: float = d.length()
			if l < min_d and l > 0.01:
				var push: Vector2 = d / l * (min_d - l)
				var ma: float = mk[i]
				var mb: float = mk[j]
				pos[i] -= push * mb / (ma + mb)
				pos[j] += push * ma / (ma + mb)
				moved = true
	if moved:
		for k in m:
			if act[k].position != pos[k]:
				act[k].position = pos[k]
	for c in cells:
		if c.engulfed_by != null:
			continue
		if immune != null:
			immune.clamp_cell(c)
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
	if immune != null:
		return not immune.inside(p, r * 0.5)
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

func spawn_projectile(src: Cell, pos: Vector2, dir: Vector2, w: Dictionary) -> Projectile:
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
	return p


func _count_allies(owner_cell, hosts: bool) -> int:
	var cnt := 0
	for c in cells:
		if c.is_minion and c.minion_owner == owner_cell and c.is_host == hosts and not c.is_colony:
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


# ------------------------------------------------------------------ Laborereignisse

const EVENT_NAMES := {"stain": "Gram-Färbung", "pipette": "Pipette", "uv": "UV-Lampe", "temp": "Temperatur"}


func _start_event() -> void:
	var kinds := ["stain", "pipette", "uv", "temp"]
	var k: String = kinds[rng.randi() % kinds.size()]
	ev = {"k": k, "t": 0.0}
	Meta.add_note("event_" + k)
	match k:
		"stain":
			ev["dur"] = 12.0
			stain_t = 12.0
			event_label = "Gram-Färbung: gefärbte Gegner nehmen +25 % Schaden"
		"pipette":
			var pp: Vector2 = player.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 200.0)
			ev["p"] = pp.limit_length(radius - 150.0)
			ev["mode"] = "suck" if rng.randf() < 0.6 else "drop"
			ev["dur"] = 4.2
			event_label = "Pipette: " + ("Absaugen! Weg vom Schatten!" if ev["mode"] == "suck" else "frisches Nährmedium")
		"uv":
			ev["a"] = rng.randf() * TAU
			ev["dur"] = 9.0
			ev["dose"] = 0.0
			ev["tick"] = 0.0
			event_label = "UV-Lampe: Lichtstreifen meiden (oder mutieren …)"
		"temp":
			var warm := rng.randf() < 0.5
			ev["warm"] = warm
			ev["dur"] = 15.0
			temp_speed = 1.3 if warm else 0.7
			event_label = "Brutschrank-Störung: " + ("Hitze, alle Zellen schneller" if warm else "Kälte, alle Zellen träger")
	main.hud.toast("Laborereignis: " + EVENT_NAMES[k], Color(0.9, 0.85, 1.0))
	Sfx.play("warn", -2.0)


func _tick_events(delta: float) -> void:
	stain_t = maxf(0.0, stain_t - delta)
	if curse == "spores" and not cleared:
		curse_t -= delta
		if curse_t <= 0.0:
			curse_t = 4.0
			spawn_mine(Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, radius * 0.8), 1, 10.0 + diff * 2.0, null)
	if ev_timer > 0.0 and not cleared:
		ev_timer -= delta
		if ev_timer <= 0.0:
			_start_event()
	if ev.is_empty():
		return
	ev["t"] = float(ev["t"]) + delta
	var et: float = ev["t"]
	match ev["k"]:
		"pipette":
			var pp: Vector2 = ev["p"]
			if et > 1.6 and et < 4.0 and ev["mode"] == "suck":
				for c in cells:
					var to: Vector2 = pp - c.position
					if to.length() < 260.0 and to.length() > 4.0:
						c.vel += to.normalized() * 900.0 * delta / c.mass_k()
			if et >= 1.6 and not ev.get("dropped", false) and ev["mode"] == "drop":
				ev["dropped"] = true
				for i in 8:
					_spawn_pickup("bio", pp, 2 + int(diff * 0.3))
				for i in 2:
					_spawn_pickup("heal", pp, 1)
				fx.ring(pp, 120.0, Color(0.6, 2.0, 1.4), 0.6)
			if et >= 4.0 and not ev.get("hit", false) and ev["mode"] == "suck":
				ev["hit"] = true
				fx.ring(pp, 90.0, Color(2.0, 1.8, 1.6), 0.5)
				for c in cells.duplicate():
					if c.position.distance_to(pp) < 90.0 + c.radius:
						c.take_damage(15.0 + diff * 3.0, null, false, false, false, "area")
		"uv":
			var n := Vector2.from_angle(float(ev["a"]))
			var off: float = lerpf(-radius, radius, et / float(ev["dur"]))
			ev["tick"] = float(ev["tick"]) - delta
			var tick: bool = float(ev["tick"]) <= 0.0
			if tick:
				ev["tick"] = 0.25
			for c in cells.duplicate():
				if absf(c.position.dot(n) - off) < 60.0 + c.radius * 0.5:
					if tick:
						c.take_damage((8.0 + diff) * 0.25, null, false, false, true, "area")
					if c == player:
						ev["dose"] = float(ev["dose"]) + delta
						if float(ev["dose"]) >= 1.5 and not ev.get("mutated", false):
							ev["mutated"] = true
							main.hud.toast("UV-Mutation! " + Run.mutate_random(), Color(0.9, 0.7, 1.0))
							player.refresh_stats()
	if et >= float(ev["dur"]):
		if ev["k"] == "temp":
			temp_speed = 1.0
		ev = {}
		event_label = ""


func _draw_events() -> void:
	if stain_t > 0.0:
		var a: float = minf(1.0, stain_t / 2.0) * 0.08
		draw_circle(Vector2.ZERO, radius, Color(0.55, 0.15, 0.85, a))
		var wave: float = 12.0 - stain_t
		if wave < 1.5:
			draw_arc(Vector2.ZERO, radius * wave / 1.5, 0, TAU, 96, Color(1.2, 0.4, 2.0, 0.5), 18.0, true)
	if ev.is_empty():
		return
	var et: float = ev["t"]
	match ev["k"]:
		"pipette":
			var pp: Vector2 = ev["p"]
			if et < 1.6:
				var k: float = et / 1.6
				draw_circle(pp, 260.0 * (1.2 - k * 0.2), Color(0, 0, 0, 0.12 + k * 0.15))
				draw_arc(pp, 90.0, 0, TAU, 40, Color(2.0, 1.8, 1.6, 0.3 + k * 0.5), 3.0, true)
			elif ev["mode"] == "suck" and et < 4.0:
				for r2 in 4:
					var rr: float = fposmod(260.0 - (et * 300.0 + r2 * 65.0), 260.0)
					draw_arc(pp, rr, 0, TAU, 40, Color(0.8, 0.95, 1.2, 0.35), 2.0, true)
				draw_circle(pp, 30.0, Color(0.9, 0.95, 1.0, 0.4))
		"uv":
			var n := Vector2.from_angle(float(ev["a"]))
			var off: float = lerpf(-radius, radius, et / float(ev["dur"]))
			var tang := n.orthogonal() * radius * 1.2
			var c := n * off
			var band := PackedVector2Array([c - tang - n * 60.0, c + tang - n * 60.0, c + tang + n * 60.0, c - tang + n * 60.0])
			draw_colored_polygon(band, Color(0.75, 0.5, 2.0, 0.16))
			draw_line(c - tang, c + tang, Color(1.4, 1.0, 2.4, 0.5), 3.0, true)
		"temp":
			var col := Color(1.0, 0.35, 0.15, 0.07) if ev["warm"] else Color(0.3, 0.6, 1.0, 0.08)
			draw_circle(Vector2.ZERO, radius, col)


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
		if killer != null and is_instance_valid(killer) and killer is Cell and killer.is_ghost:
			discover("parasit")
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
		if c.infect_owner != null and is_instance_valid(c.infect_owner) and not c.is_boss and c.ext_ai == null:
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
		if Run.arch == "bakterie":
			discover("phage")
		_boss_drops(c)
		boss = null


func _spawn_pickup(kind: String, pos: Vector2, value: int) -> void:
	var p := Pickup.new()
	p.arena = self
	p.kind = kind
	p.value = maxi(1, int(round(value * (reward_mult if kind in ["bio", "dna"] else 1.0))))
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
		Vis.blob(self, a["p"], ar * 1.2, Color(c.r, c.g, c.b, 0.09))
	# Spritzer
	for sp in (splats if terrain == null else []):
		var sc: Color = sp["c"]
		var sa: float = sp["a"]
		for bl in sp["b"]:
			Vis.blob(self, (sp["p"] as Vector2) + (bl[0] as Vector2), float(bl[1]) * 1.6, Color(sc.r * 0.7, sc.g * 0.7, sc.b * 0.7, sa * 0.6))
			draw_circle((sp["p"] as Vector2) + (bl[0] as Vector2) * 0.95, float(bl[1]) * 0.5, Color(sc.r, sc.g, sc.b, sa * 0.3))
	_draw_events()
	_draw_zones()
	if immune != null:
		return
	if accident_t >= 0.0:
		_draw_accident()
	draw_set_transform(slide, 0.0, Vector2.ONE)
	# Außerhalb der Schale: dunkler Labortisch
	draw_arc(Vector2.ZERO, radius + 1000.0, 0, TAU, 160, Color(0.015, 0.02, 0.03), 1900.0)
	if terrain != null:
		terrain.position = slide
		terrain.queue_redraw()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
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
		var mid := PackedVector2Array()
		var hl := PackedVector2Array()
		var r: float = o["r"]
		for i in src.size():
			var q: Vector2 = src[i] * (1.0 + sin(t * 0.8 + i) * 0.015)
			body.append(op + q)
			mid.append(op + q * 0.8 + Vector2(-r * 0.06, -r * 0.08))
			hl.append(op + q * 0.55 + Vector2(-r * 0.15, -r * 0.2))
		# weicher Schatten, Verlauf in drei Stufen, Glanzpunkt
		Vis.blob_ellipse(self, op + Vector2(14, 22), r * 1.5, r * 1.35, Color(0, 0, 0, 0.5))
		draw_colored_polygon(body, c2.darkened(0.25))
		draw_colored_polygon(mid, c2)
		draw_colored_polygon(hl, c2.lightened(0.15))
		Vis.blob(self, op + Vector2(-r * 0.3, -r * 0.35), r * 0.45, Color(1.0, 1.0, 1.0, 0.12))
		draw_polyline(PartDraw.closed(body), Color(c2.r, c2.g, c2.b, 0.35).lightened(0.4), 6.0, true)
		draw_polyline(PartDraw.closed(body), PartDraw.glow(c2.lightened(0.45), 1.2), 2.0, true)


func _draw_terrain() -> void:
	var wc: Color = biome["wall"]
	var si := 0
	for sp in splats:
		var sc: Color = sp["c"]
		LevelLook.stain(terrain, sp["p"], sp["b"], Color(sc.r, sc.g, sc.b, minf(1.0, float(sp["a"]) * 1.8)), 5 + si * 7)
		si += 1
	for z in zones:
		var zt: float = z["t"]
		if zt < 1.0:
			continue
		var fade: float = clampf(float(z["life"]) - zt, 0.0, 1.0)
		var zc := Color(0.75, 0.85, 1.0) if z["k"] == "numb" else Color(0.7, 1.0, 0.25)
		LevelLook.zone(terrain, z["p"], float(z["r"]), Color(zc.r, zc.g, zc.b, fade))
	LevelLook.rim(terrain, radius, wc.lightened(0.2))
	var i := 0
	for o in obstacles:
		var op: Vector2 = o["pos"]
		var r: float = o["r"]
		Vis.blob_ellipse(terrain, op + Vector2(14, 22), r * 1.5, r * 1.35, Color(0, 0, 0, 0.45))
		var src: PackedVector2Array = o["pts"]
		var pts := PackedVector2Array()
		for k in src.size():
			pts.append(src[k] * (1.0 + sin(t * 0.8 + k) * 0.006))
		LevelLook.obstacle(terrain, op, pts, (o["c"] as Color).lightened(0.25), 17 + i * 13)
		i += 1


# ------------------------------------------------------------------ Der Unfall

var crack_lines: Array = []


func crack_point() -> Vector2:
	return Vector2.from_angle(crack_ang) * (radius + 6.0) + slide


## Nach dem letzten Kern-Boss: Musik endet, das Glas kippt, der Objektträger reißt.
func _tick_accident(delta: float) -> void:
	var t0 := accident_t
	accident_t += delta
	if t0 < 0.8 and accident_t >= 0.8:
		Sfx.music_mute = true
	if accident_t > 1.5 and not pulled:
		var k: float = clampf((accident_t - 1.5) / 4.5, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		camera.ignore_rotation = false
		camera.rotation = 0.085 * k
		slide = Vector2(-46.0, 28.0) * k
		bg.position = slide * 1.6
	if t0 < 6.0 and accident_t >= 6.0:
		Sfx.play("crack", 2.0, 0.0)
		add_shake(7.0)
		_make_crack()
	if accident_t >= 6.0:
		crack_k = minf(1.0, crack_k + delta / 0.35)
	if accident_t >= 6.6:
		drop_k = minf(1.0, drop_k + delta / 1.6)
	if drop_k >= 1.0 and not pulled and player != null and is_instance_valid(player) and not player.dead:
		if player.position.distance_to(crack_point()) < player.radius + 110.0:
			_pull_through()


func _make_crack() -> void:
	crack_lines.clear()
	var c := Vector2.from_angle(crack_ang) * (radius + 6.0)
	for i in 5:
		var pts := PackedVector2Array([c])
		var dir: float = crack_ang + PI + rng.randf_range(-1.2, 1.2) if i < 3 else crack_ang + PI * 0.5 * (1.0 if i == 3 else -1.0)
		var p := c
		for k in 6:
			p += Vector2.from_angle(dir + rng.randf_range(-0.5, 0.5)) * rng.randf_range(18.0, 34.0)
			pts.append(p)
		crack_lines.append(pts)


## Mit dem Flüssigkeitsfilm über die Kante gezogen – hinein ins Blutgefäß.
func _pull_through() -> void:
	pulled = true
	ended = true
	collect_all()
	player.stun_t = 4.0
	Sfx.play("scrape", 0.0, 0.0)
	var out: Vector2 = crack_point() + Vector2.from_angle(crack_ang) * 160.0
	var tw := create_tween()
	tw.tween_property(player, "position", out, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(main.enter_immune)


func _draw_accident() -> void:
	var c: Vector2 = crack_point()
	var outw := Vector2.from_angle(crack_ang)
	if crack_k > 0.0:
		for pts in crack_lines:
			var n: int = maxi(2, int(pts.size() * crack_k))
			var sub := PackedVector2Array()
			for i in n:
				sub.append((pts[i] as Vector2) + slide)
			draw_polyline(sub, Color(0.0, 0.0, 0.0, 0.6), 4.0, true)
			draw_polyline(sub, Color(1.7, 1.8, 1.9, 0.85), 1.6, true)
			if drop_k >= 1.0:
				var seep: float = clampf((accident_t - 8.2) / 3.0, 0.0, 1.0)
				var m: int = maxi(2, int(sub.size() * seep))
				draw_polyline(sub.slice(0, m), Color(0.42, 0.02, 0.07, 0.85), 4.5, true)
	if drop_k > 0.0:
		var dp: Vector2 = c + outw * 280.0 * (1.0 - drop_k)
		var dr: float = 30.0 * (1.0 + (0.25 if drop_k >= 1.0 else 0.0) * clampf(accident_t - 8.2, 0.0, 1.0))
		Vis.blob(self, dp, dr * 2.0, Color(0.3, 0.0, 0.04, 0.4))
		draw_colored_polygon(PartDraw.ellipse(dp, dr, dr * 0.85, crack_ang, 24), Color(0.32, 0.02, 0.06))
		draw_circle(dp + Vector2(-dr * 0.3, -dr * 0.35), dr * 0.22, Color(1.0, 0.6, 0.65, 0.5))
		if drop_k >= 1.0:
			var a: float = 0.5 + sin(t * 4.0) * 0.3
			draw_arc(c, 70.0, 0, TAU, 32, Color(1.0, 0.4, 0.45, a * 0.5), 2.0, true)
