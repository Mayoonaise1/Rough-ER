extends Node
## Automatischer Testlauf: startet jeden Archetyp, lässt die Zelle per Autopilot kämpfen,
## öffnet Editor und Labortisch und speichert Screenshots.
## Start: godot --path . res://tests/autoplay.tscn -- <ausgabeordner>

var main: Node
var out_dir := "user://autotest"
var shot_n := 0
var only := ""  # optional: nur einen Abschnitt testen (z. B. "e6")


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		only = args[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	_run.call_deferred()


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	shot_n += 1
	var path := "%s/%02d_%s.png" % [out_dir, shot_n, label]
	img.save_png(path)
	print("SHOT ", path)


func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _log_state(tag: String) -> void:
	var a = main.arena
	if a == null or not is_instance_valid(a):
		print("[%s] keine Arena" % tag)
		return
	var p = a.player
	var enemies := 0
	var allies := 0
	for c in a.cells:
		if c.team == 1:
			enemies += 1
		elif not c.is_player:
			allies += 1
	print("[%s] Leben %s/%d · Gegner %d · Verbündete %d · Kills %d · Biomasse %d · gesäubert %s" % [tag,
		str(int(p.hp)) if p != null and is_instance_valid(p) else "tot", int(p.max_hp) if p != null and is_instance_valid(p) else 0,
		enemies, allies, Run.kills, Run.biomass, a.cleared])


func _run() -> void:
	Meta.discover_arch("phage")
	if only == "boss":
		await _bosse()
		print("AUTOTEST FERTIG")
		get_tree().quit()
		return
	if only == "e7":
		await _etappe7()
		print("AUTOTEST FERTIG")
		get_tree().quit()
		return
	if only == "e6":
		await _etappe6()
		print("AUTOTEST FERTIG")
		get_tree().quit()
		return
	await wait(0.8)
	await shot("hauptmenue")
	main.show_start_select()
	await wait(0.6)
	await shot("archetypen")
	for aid in ["bakterie", "amoebe", "virus", "phage"]:
		print("=== Archetyp: ", aid)
		Run.autopilot = true
		main.start_run(aid)
		await wait(1.5)
		# Für den Ablauftest robuster machen (Autopilot ist kein Balance-Maßstab)
		if main.arena != null and main.arena.player != null:
			main.arena.player.hp_mult = 2.5
			main.arena.player.refresh_stats()
			main.arena.player.hp = main.arena.player.max_hp
		await shot(aid + "_start")
		for i in 6:
			await wait(3.0)
			_log_state(aid)
			if main.arena == null or main.arena.cleared or not Run.active:
				break
		await shot(aid + "_kampf")
		if not Run.active:
			print("Spieler gestorben")
			main.show_main_menu()
			await wait(0.5)
			continue
		# Raum zwangsweise säubern, um den Ablauf weiter zu testen
		var a = main.arena
		for c in a.cells.duplicate():
			if c.team == 1:
				c.die(a.player)
		a.waves_left = 0
		if a.player != null and is_instance_valid(a.player):
			a.player.hp = a.player.max_hp
			a.player.poison_t = 0.0
		await wait(1.0)
		_log_state(aid + " gesäubert")
		# Mitose-Stufe: Auswahl anzeigen und wählen
		Run.autopilot = false
		Run.add_mito_xp(Run.mito_need() + 1.0)
		await wait(0.5)
		await shot(aid + "_mitose")
		var lv_before: Dictionary = Run.attr.duplicate()
		main._pick_mitosis(0)
		print("Mitose-Stufe %d · Grundwerte vorher %s nachher %s · offen=%s" % [Run.mito_level, lv_before, Run.attr, main.mitosis_box != null])
		Run.autopilot = true
		Run.inventory.append(PartDB.roll_part(Run.rng, 3.0, 0.0, 2))
		# Nachbarschaft: Mitochondrium neben die erste Waffe setzen, Zytoskelett testen
		var d: CellDesign = Run.design
		var wh := Vector2i(1, 0)
		for prt in d.parts:
			if PartDB.PARTS[prt["inst"]["id"]].has("weapon"):
				wh = Vector2i(int(prt["q"]), int(prt["r"]))
				break
		for wid in ["mito", "zyto"]:
			var spot := PartDB.random_free_spot(d, Run.rng, d.max_r())
			for dv in CellDesign.DIRS:
				var nh: Vector2i = wh + (dv as Vector2i)
				if d.can_place_group(nh):
					spot = nh
					break
			if d.can_place_group(spot):
				d.add_group(PartDB.make_inst(wid, 1), spot.x, spot.y, CellDesign.outward_rot(spot.x, spot.y))
		a.on_design_changed()
		var ltxt: Array = []
		for l in d.links():
			ltxt.append(str(l["text"]))
		print("Verbindungen: %d %s" % [d.links().size(), ltxt])
		# Treffer auf Teile: ein Teil abreißen
		var bi := -1
		for i in range(1, d.parts.size()):
			if d.is_active(i):
				bi = i
				break
		if bi > 0 and a.player != null and is_instance_valid(a.player):
			var wn: int = (a.player.stats["weapons"] as Array).size()
			a.player._break_part(bi)
			print("Teil abgerissen: %s · Waffen %d -> %d · kaputt=%s" % [d.parts[bi]["inst"]["id"], wn, (a.player.stats["weapons"] as Array).size(), d.any_broken()])
			await wait(0.4)
			await shot(aid + "_teil_ab")
		main.open_editor()
		print("Nach Evo-Knoten repariert: kaputt=%s" % d.any_broken())
		await wait(0.6)
		await shot(aid + "_editor")
		main.editor._close()
		await wait(0.3)
		main.open_lab_table(Run.exits_after(main.arena.info))
		await wait(1.6)
		await shot(aid + "_labortisch")
		main.lab.hovered = 0
		await wait(0.7)
		await shot(aid + "_labortisch_fokus")
		main.lab._choose(0)
		await wait(0.9)
		await shot(aid + "_zoom")
		await wait(2.0)
		await shot(aid + "_naechste_probe")
		_log_state(aid + " neue Probe")
		Run.autopilot = false
		Run.end_run(false)
		main.show_main_menu()
		await wait(0.5)
	# Etappe 5: Labortisch mit Kontamination/Geheimprobe/Händler, Vergrößerung, Ereignisse
	Run.autopilot = true
	main.chosen_bsl = 1
	main.start_run("amoebe")
	await wait(1.0)
	var exits: Array = [
		{"type": "combat", "biome": "schlot", "segment": 1, "room_index": 1, "mag": 40, "reward": "dna", "curse": "spores"},
		{"type": "merchant", "biome": "schlot", "segment": 1, "room_index": 1, "mag": 40},
		{"type": "elite", "biome": "schlot", "segment": 1, "room_index": 1, "mag": 40, "reward": "part", "secret": true}]
	Run.dmg_log = {"contact": 900.0, "proj": 50.0, "poison": 10.0, "area": 0.0}
	main.open_lab_table(exits)
	await wait(1.6)
	main.lab._set_mag(100)
	main.lab.hovered = 0
	await wait(0.8)
	await shot("labortisch_etappe5")
	main.lab._choose(0)
	await wait(3.0)
	var ar = main.arena
	ar.player.hp_mult = 10.0
	ar.player.refresh_stats()
	ar.player.hp = ar.player.max_hp
	print("Vergrößerung %d · Beute ×%.2f · Fluch %s · Druck %s" % [ar.mag, ar.reward_mult, ar.curse, Run.pressure])
	for evk in ["stain", "pipette", "uv", "temp"]:
		ar.ev_timer = -1.0
		ar.ev = {}
		var tries := 0
		while tries < 20:
			tries += 1
			ar._start_event()
			if ar.ev["k"] == evk:
				break
		await wait(2.2)
		await shot("ereignis_" + evk)
		print("Ereignis %s aktiv: %s" % [evk, ar.event_label])
	main.open_lab_table([exits[1]])
	await wait(1.6)
	main.lab._choose(0)
	await wait(3.0)
	await shot("haendlerprobe")
	print("Händler: Shop-Teile %d · gesäubert %s" % [main.arena.shop_items.size(), main.arena.cleared])
	Run.autopilot = false
	Run.end_run(false)
	main.show_main_menu()
	main.show_start_select()
	await wait(0.6)
	await shot("start_bsl")
	main.show_genlab()
	await wait(0.6)
	await shot("laborjournal")
	main.show_main_menu()
	await wait(0.3)
	await _bosse()
	await _etappe6()
	await _etappe7()
	print("AUTOTEST FERTIG")
	get_tree().quit()


func _bosse() -> void:
	# Gegnerrollen und handgemachte Bosse
	Run.autopilot = true
	main.start_run("bakterie")
	await wait(1.0)
	for biome in ["ursuppe", "schlot", "eis", "saeure", "blut", "kern"]:
		print("=== Boss: ", biome)
		var seg: int = int(PartDB.BIOMES[biome]["seg"])
		main._enter_room({"type": "boss", "biome": biome, "segment": seg, "room_index": 3})
		await wait(0.3)
		var a = main.arena
		a.player.hp_mult = 20.0
		a.player.refresh_stats()
		a.player.hp = a.player.max_hp
		# Ein paar Rollen-Gegner dazu
		var roles: Array = PartDB.BIOME_ROLES[biome].keys()
		for i in mini(3, roles.size()):
			a.spawn_role_enemy(roles[i], Vector2.from_angle(i * 2.0) * 260.0)
		await wait(2.5)
		await shot("boss_" + biome + "_1")
		if not is_instance_valid(a):
			print("WARNUNG: Arena gewechselt · aktiv=%s · neu=%s · Spieler tot=%s" % [Run.active, main.arena.info if main.arena != null and is_instance_valid(main.arena) else "keine", Run.hp])
			break
		var bc = a.boss
		if bc != null and is_instance_valid(bc):
			bc.hp = bc.max_hp * 0.5
			await wait(2.5)
			if is_instance_valid(bc) and not bc.dead:
				bc.hp = bc.max_hp * 0.25
			await wait(3.0)
			if is_instance_valid(bc) and is_instance_valid(a):
				print("Boss %s Phase %d · Gegner %d" % [bc.display_name, bc.boss_phase, a.cells.size()])
			else:
				print("Boss vorzeitig besiegt")
		if not is_instance_valid(a):
			print("WARNUNG: Arena gewechselt")
			break
		await shot("boss_" + biome + "_3")
		_log_state("boss " + biome)
	Run.autopilot = false
	Run.end_run(false)
	main.show_main_menu()
	await wait(0.3)


func _count_colony() -> int:
	var n := 0
	for c in main.arena.cells:
		if c.is_colony:
			n += 1
	return n


## Etappe 7: Endosymbiose, Kolonie, Vielzelligkeit, Mutationsfehler, Kaperer-Phagen
func _etappe7() -> void:
	print("=== Etappe 7")
	Run.autopilot = true
	main.start_run("bakterie")
	await wait(2.0)
	var a = main.arena
	a.player.hp_mult = 10.0
	a.player.refresh_stats()
	a.player.hp = a.player.max_hp
	# Endosymbiose
	var victim = null
	for c in a.cells:
		if c.team == 1 and c.spawn_t <= 0.0:
			victim = c
			break
	if victim != null:
		victim.hp = victim.max_hp * 0.1
		victim.stun_t = 5.0
		a.player.position = victim.position + Vector2(victim.radius + a.player.radius + 10.0, 0)
		await wait(0.3)
		await shot("endosymbiose_ziel")
		var sc = a.symbiosis_candidate()
		print("Endosymbiose-Kandidat: %s · Prompt: %s" % [sc != null, a.prompt])
		if sc != null:
			a.absorb_symbiont(sc)
			print("Symbionten: %s · zweiter erlaubt: %s" % [Run.symbionts, a.symbiosis_candidate() != null])
	# Kolonie und Vielzelligkeit
	Run.mito_level = 6
	Run.apply_mitosis({"id": "colony"})
	Run.apply_mitosis({"id": "colony"})
	a.spawn_colony()
	await wait(1.0)
	print("Kolonie: %d Tochterzellen" % _count_colony())
	await shot("kolonie")
	var hp0: float = a.player.max_hp
	Run.apply_mitosis({"id": "multicell"})
	for cc in a.cells.duplicate():
		if cc.is_colony:
			cc.die(null)
	a.spawn_colony()
	a.player.refresh_stats()
	await wait(1.0)
	print("Vielzelligkeit: %d Tochterzellen · Leben %d -> %d" % [_count_colony(), int(hp0), int(a.player.max_hp)])
	await shot("vielzeller")
	# Mutationsfehler bei Fusion
	var bad := 0
	var good := 0
	for i in 300:
		var r := PartDB.fuse(PartDB.make_inst("spike", 0), PartDB.make_inst("spike", 0), Run.rng)
		var n := str(r.get("_note", ""))
		if n.begins_with("Mutationsfehler"):
			bad += 1
		elif n != "":
			good += 1
	print("Fusionen 300: Fehlmutationen %d · Glückstreffer %d" % [bad, good])
	# Kaperer-Phagen in der Blutbahn
	main._enter_room({"type": "combat", "biome": "blut", "segment": 2, "room_index": 1, "mag": 40})
	await wait(0.6)
	a = main.arena
	a.player.hp_mult = 10.0
	a.player.refresh_stats()
	a.player.hp = a.player.max_hp
	print("Kolonie nach Raumwechsel: %d" % _count_colony())
	var kp = a.spawn_role_enemy("kaperer", a.player.position + Vector2(160, 0))
	a.spawn_role_enemy("kaperer", a.player.position + Vector2(-160, 60))
	await wait(1.5)
	a.player.hijack_cd = 0.0
	a.player.hijack_part(kp)
	var hj: int = a.player.hijack.size()
	await wait(0.4)
	await shot("kaperer")
	a.waves_left = 0
	var tw := 0
	while tw < 40 and not a.player.hijack.is_empty():
		tw += 1
		for c in a.cells.duplicate():
			if c.team == 1:
				c.die(a.player)
		await wait(0.25)
	var br: Array = []
	for prt in Run.design.parts:
		if bool(prt.get("broken", false)):
			br.append("%s%s" % [prt["inst"]["id"], " (gekapert)" if prt.get("hijack", false) else ""])
	print("Gekapert: %d · danach %d · abgerissen %s" % [hj, a.player.hijack.size(), br])
	Run.autopilot = false
	Run.end_run(false)
	main.show_main_menu()
	await wait(0.3)


## Etappe 6: Phage, Stammbaum, Nachfahren, Sporenkapsel, Zellcodes
func _etappe6() -> void:
	print("=== Etappe 6")
	main.show_start_select()
	await wait(0.6)
	await shot("start_mit_phage")
	# Phage: Injektion und Lyse
	Run.autopilot = true
	main.start_run("phage")
	await wait(1.0)
	var a = main.arena
	a.player.hp_mult = 10.0
	a.player.refresh_stats()
	a.player.hp = a.player.max_hp
	var victim = null
	for c in a.cells:
		if c.team == 1:
			victim = c
			break
	if victim != null:
		victim.inject_t = 1.4
		victim.inject_src = a.player
		var hp0: float = victim.hp
		await wait(0.7)
		await shot("phage_injektion")
		var tw := 0
		while tw < 20 and is_instance_valid(victim) and not victim.dead and victim.inject_t > 0.0:
			tw += 1
			await wait(0.25)
		await wait(0.3)
		var allies := 0
		for c in a.cells:
			if c.team == 0 and not c.is_player:
				allies += 1
		print("Lyse: Opfer-Leben %d -> %s · Phagen-Klone %d" % [int(hp0), "tot" if not is_instance_valid(victim) or victim.dead else str(int(victim.hp)), allies])
		await shot("phage_lyse")
	# Tod mit Sporenkapsel
	Run.dna = 50
	Run.biomass = 40
	Run.current = {"type": "combat", "biome": "ursuppe", "segment": 0, "room_index": 1}
	Run.autopilot = false
	a.player.die(null)
	await wait(2.0)
	print("Kapsel: %s · Lauf-DNA %d" % [Meta.data.get("capsule", {}), Run.dna])
	await shot("ende_mit_kapsel")
	var rec = Meta.lineage_get(Run.lineage_id)
	print("Stammbaum-Eintrag: %s Gen %d" % [rec["name"], int(rec["gen"])])
	# Als Nachfahre weiterspielen
	main.start_descendant(rec)
	await wait(1.0)
	print("Nachfahre: %s · Erbstück %s · Schwäche %s · Inventar %d" % [Run.design.cell_name, Run.inherited, Run.weakness, Run.inventory.size()])
	await shot("nachfahre_start")
	# Kapselraum betreten
	main._enter_room({"type": "combat", "biome": "ursuppe", "segment": 0, "room_index": 1, "mag": 40})
	await wait(0.5)
	a = main.arena
	a.player.hp_mult = 10.0
	a.player.refresh_stats()
	a.player.hp = a.player.max_hp
	for c in a.cells.duplicate():
		if c.team == 1:
			c.die(a.player)
	a.waves_left = 0
	var tw2 := 0
	while tw2 < 30 and not a.cleared:
		tw2 += 1
		for c in a.cells.duplicate():
			if c.team == 1:
				c.die(a.player)
		await wait(0.25)
	await wait(0.5)
	var cap = null
	for it in a.interactables:
		if it.kind == "capsule":
			cap = it
	print("Kapsel im Raum: %s" % (cap != null))
	if cap != null:
		a.player.position = cap.position
		await wait(0.4)
		await shot("kapsel_raum")
		var d0 := Run.dna
		a._interact(cap)
		print("Kapsel geborgen: DNA %d -> %d · gespeichert %s" % [d0, Run.dna, Meta.data.has("capsule")])
	Run.end_run(true)
	main._show_end(true, Run.design, Run.dna)
	await wait(0.8)
	await shot("ende_nachfahre")
	# Zellcode
	var code := Meta.encode_design(Run.design.to_dict())
	var back = Meta.decode_design(code)
	print("Zellcode: %d Zeichen · zurück %s · Teile %d/%d · ungültig %s" % [code.length(), back != null,
		(back["parts"] as Array).size() if back != null else -1, Run.design.parts.size(), Meta.decode_design("RER1:kaputt") == null])
	if back != null:
		back["name"] = "Testimport"
		Meta.import_champion(back)
	main.show_lineage()
	await wait(0.8)
	await shot("stammbaum")
	main.show_archive()
	await wait(0.8)
	await shot("kryo_archiv")
	main.show_main_menu()
	await wait(0.3)
