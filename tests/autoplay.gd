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
	if only == "look":
		var gl := CanvasLayer.new()
		gl.layer = 60
		gl.add_child(load("res://tests/cell_look_preview.gd").new())
		get_tree().root.add_child(gl)
		await wait(1.2)
		await shot("zell_look_vorschau")
		print("AUTOTEST FERTIG")
		get_tree().quit()
		return
	if only == "e8" or only == "gal":
		await _etappe8()
		print("AUTOTEST FERTIG")
		get_tree().quit()
		return
	if only == "leistung":
		await _leistung()
		print("AUTOTEST FERTIG")
		get_tree().quit()
		return
	if only == "level":
		# jedes Biom mit seinem Look; mit "level_alle" zusätzlich beide Looks in jedem Biom
		Run.autopilot = false
		for b in ["ursuppe", "schlot", "eis", "saeure", "blut", "kern"]:
			await _level_shot(b)
		print("AUTOTEST FERTIG")
		get_tree().quit()
		return
	if only == "teile":
		var tg := CanvasLayer.new()
		tg.layer = 60
		tg.add_child(load("res://tests/part_style_gallery.gd").new())
		get_tree().root.add_child(tg)
		await wait(1.0)
		await shot("teile_stile")
		tg.queue_free()
		var cg := CanvasLayer.new()
		cg.layer = 60
		var gal: Node = load("res://tests/part_style_gallery.gd").new()
		gal.close_design = 2
		cg.add_child(gal)
		get_tree().root.add_child(cg)
		await wait(0.6)
		await shot("teile_kacheln")
		cg.queue_free()
		await get_tree().process_frame
		Run.autopilot = false
		main.start_run("amoebe", "pfeil")
		await wait(0.5)
		var arena = main.arena
		for n in 3:
			var id: String = ["mouth", "toxin", "mito"][n]
			arena._spawn_part_pickup(PartDB.make_inst(id, 1), arena.player.position + Vector2(90.0 * (n - 1), -105))
		await wait(0.3)
		await shot("teile_beute")
		for id in ["sichelkiefer", "schubgeissel", "mito", "chitin"]:
			Run.inventory.append(PartDB.make_inst(id, 1))
		main.open_editor()
		await wait(0.4)
		await shot("teile_editor")
		print("AUTOTEST FERTIG")
		get_tree().quit()
		return
	if only == "zellen":
		var zg := CanvasLayer.new()
		zg.layer = 60
		zg.add_child(load("res://tests/shader_cells.gd").new())
		get_tree().root.add_child(zg)
		await wait(1.0)
		await shot("zellen_shader")
		zg.queue_free()
		main.start_run("amoebe", "pfeil")
		await wait(0.5)
		main._enter_room({"type": "combat", "biome": "ursuppe", "segment": 1, "room_index": 1})
		await wait(4.0)
		main.arena.camera.zoom = Vector2(1.6, 1.6)
		await wait(0.2)
		await shot("zellen_level")
		print("AUTOTEST FERTIG")
		get_tree().quit()
		return
	if only == "fresszelle":
		await _fresszelle()
		print("AUTOTEST FERTIG")
		get_tree().quit()
		return
	if only == "immun":
		await _immun()
		print("AUTOTEST FERTIG")
		get_tree().quit()
		return
	if only == "neu":
		await _neu()
		print("AUTOTEST FERTIG")
		get_tree().quit()
		return
	if only == "form":
		await _formen()
		print("AUTOTEST FERTIG")
		get_tree().quit()
		return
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
		if is_instance_valid(ar) and ar.player != null and is_instance_valid(ar.player):
			ar.player.hp = ar.player.max_hp
	main.open_lab_table([exits[1]])
	await wait(1.6)
	if main.lab != null:
		main.lab._choose(0)
		await wait(3.0)
		await shot("haendlerprobe")
		print("Händler: Shop-Teile %d · gesäubert %s" % [main.arena.shop_items.size(), main.arena.cleared])
	else:
		print("WARNUNG: Spieler vor der Händlerprobe gestorben, Abschnitt übersprungen")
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
	await _etappe8()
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
	Run.lineage_id = 0
	a.player.die(null)
	await wait(2.0)
	var lw := 0
	while lw < 30 and Run.lineage_id == 0:
		lw += 1
		await wait(0.25)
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


## Etappe 8: Medikamenten-Bosse und Tab-Schutz
func _etappe8() -> void:
	print("=== Etappe 8")
	await _galerie()
	if only == "gal":
		return
	await _etappe8_rest()


func _count_proj(a) -> int:
	var n := 0
	for c in a.ents.get_children():
		if c is Projectile:
			n += 1
	return n


func _galerie() -> void:
	var gl := CanvasLayer.new()
	gl.layer = 60
	var gal: Node2D = load("res://tests/drug_gallery.gd").new()
	gl.add_child(gal)
	get_tree().root.add_child(gl)
	await wait(1.0)
	await shot("medikament_galerie")
	gl.queue_free()
	await wait(0.2)


## Wünsche-Runde: Zellformwahl, Phage, Level-Look, Boss-Vorschau, Editor
func _neu() -> void:
	print("=== Neu")
	main.show_start_select()
	await wait(0.5)
	main._after_arch("bakterie")
	await wait(0.6)
	await shot("zellform_wahl")
	main.start_run("bakterie", "schild")
	await wait(1.5)
	var st: Dictionary = Run.design.get_stats()
	print("Schildzelle: body=%s · Panzer %.0f · Leben %.0f · Tempo %.0f %% · Spieler-Maxleben %.0f" % [Run.design.body, float(st["armor"]), float(st["hp"]), float(st["speed_pct"]), main.arena.player.max_hp])
	await shot("schildzelle_level")
	for id in ["mito", "mito", "sichelkiefer", "widerhakendorn", "pulsvakuole", "schubgeissel", "faltenkraftwerk", "cilia", "wall", "spore", "eye"]:
		Run.inventory.append(PartDB.make_inst(id, Run.rng.randi() % 3))
	main.open_editor()
	await wait(0.6)
	await shot("editor_schild")
	main.editor.tab = "look"
	main.editor._refresh()
	await wait(0.3)
	await shot("editor_aussehen")
	main.editor.tab = "fusion"
	main.editor.fusion_sel = [0, 1]
	main.editor.show_recipes = true
	main.editor._refresh()
	await wait(0.3)
	await shot("editor_fusion")
	main.editor.tab = "inv"
	main.editor._refresh()
	main.editor._close()
	await wait(0.3)
	# Mutationsstation
	main.open_recycler()
	await wait(0.4)
	var n0: int = Run.inventory.size()
	main.recycler._toggle(0)
	main.recycler._toggle(1)
	main.recycler._toggle(2)
	await wait(0.3)
	await shot("mutation_auswahl")
	main.recycler._mutate()
	await wait(0.3)
	print("Mutationsstation: Inventar %d -> %d · neu %s" % [n0, Run.inventory.size(), PartDB.inst_title(main.recycler.last)])
	await shot("mutation_ergebnis")
	main.recycler._close()
	await wait(0.3)
	# Archetypen: Editor-Look oben, Level-Look unten
	var gl := CanvasLayer.new()
	gl.layer = 60
	var g: Node2D = load("res://tests/arch_gallery.gd").new()
	gl.add_child(g)
	get_tree().root.add_child(gl)
	await wait(1.0)
	await shot("archetypen_look")
	gl.queue_free()
	# Boss-Vorschau: jede Variante einmal
	var exits: Array = []
	for drug in ["penicillin", "cortison", ""]:
		var inf := {"type": "boss", "biome": "ursuppe", "segment": 0, "room_index": 3, "boss_pick": true}
		if drug != "":
			inf["drug"] = drug
		exits.append(inf)
	main.open_lab_table(exits)
	await wait(1.6)
	await shot("boss_vorschau")
	main.lab.hovered = 0
	await wait(0.8)
	await shot("boss_vorschau_fokus")
	# Speichern & Fortsetzen
	var inv_n: int = Run.inventory.size()
	var bio: int = Run.biomass
	print("Spielstand vorhanden: %s · %s" % [Run.has_save(), Run.save_summary()])
	Run.active = false
	Run.inventory = []
	main.show_main_menu()
	await wait(0.5)
	await shot("hauptmenue_fortsetzen")
	main.continue_run()
	await wait(1.2)
	print("Fortgesetzt: aktiv %s · Zellform %s · Inventar %d (vorher %d) · Biomasse %d (vorher %d) · Proben %d" % [Run.active, Run.design.body,
		Run.inventory.size(), inv_n, Run.biomass, bio, main.lab.dishes.size() if main.lab != null else -1])
	await shot("fortgesetzt_labortisch")
	# und den Kampf zur ersten Vorschau
	main._enter_room(exits[0])
	await wait(2.5)
	if main.arena.boss != null:
		print("Boss im Raum: %s · drug=%s" % [main.arena.boss.display_name, main.arena.boss.design.drug])
	Run.end_run(false)
	main.show_main_menu()
	await wait(0.3)


## Gegner aus dem Designpaket: Galerie und echte Kämpfe (Grund- und Eliteform)
func _formen() -> void:
	print("=== Formen")
	var gl := CanvasLayer.new()
	gl.layer = 60
	var fg: Node2D = load("res://tests/form_gallery.gd").new()
	gl.add_child(fg)
	get_tree().root.add_child(gl)
	await wait(1.0)
	await shot("form_galerie")
	fg.queue_free()
	var fg2: Node2D = load("res://tests/form_gallery.gd").new()
	fg2.page = 1
	gl.add_child(fg2)
	await wait(1.0)
	await shot("form_galerie_wuermer")
	fg2.queue_free()
	gl.add_child(load("res://tests/atlas_parts_gallery.gd").new())
	await wait(1.0)
	await shot("atlas_teile")
	gl.queue_free()
	await wait(0.2)
	Run.autopilot = true
	main.start_run("bakterie")
	await wait(1.5)
	Run.autopilot = false  # Spielzelle steht still, damit Treffer messbar sind
	for role in ["zangengleiter", "stachelzyste", "perlenschnur"]:
		for elite in [false, true]:
			main._enter_room({"type": "combat", "biome": "ursuppe", "segment": 0, "room_index": 1, "mag": 40})
			await wait(0.4)
			var a = main.arena
			a.waves_left = 0
			for c in a.cells.duplicate():
				if c.team == 1:
					c.queue_free()
					a.cells.erase(c)
			a.player.hp_mult = 20.0
			a.player.refresh_stats()
			a.player.hp = a.player.max_hp
			var hp0: float = a.player.hp
			var extra := {"elite": true, "hp_scale": 3.0, "scale_mult": 1.3} if elite else {}
			var e = a.spawn_role_enemy(role, a.player.global_position + Vector2(260, -40), extra)
			e.hp_mult = 50.0
			e.refresh_stats()
			e.hp = e.max_hp
			var proj_max := 0
			var states := {}
			for i in 30:
				await wait(0.2)
				if not is_instance_valid(e) or e.dead:
					break
				if e.form_ai != null:
					states[e.form_ai.state] = true
				proj_max = maxi(proj_max, _count_proj(a))
				if i == 12:
					await shot("form_%s%s" % [role, "_elite" if elite else ""])
			if is_instance_valid(e) and e.form_ai != null:
				print("  Angriffe %d · Treffer %d · Abstand %.0f" % [e.form_ai.attacks, e.form_ai.hits, e.global_position.distance_to(a.player.global_position)])
			print("Form %s%s: Name %s · Radius %.0f · Zustände %s · Geschosse max %d · Schaden am Spieler %.0f" % [role,
				" (Elite)" if elite else "", e.display_name if is_instance_valid(e) else "?", e.radius if is_instance_valid(e) else 0.0,
				str(states.keys()), proj_max, hp0 - a.player.hp])
	# Spielzelle mit den neuen Teilen im echten Kampf
	Run.autopilot = true
	for body in ["pfeil", "schild", "knospe"]:
		var d := CellDesign.new()
		d.arch = "bakterie"
		d.init_nucleus()
		d.color = Color("53db9e")
		d.body = body
		var parts: Array = {"pfeil": [["sichelkiefer", 1, 0, 0], ["schubgeissel", -1, 0, 3], ["faltenkraftwerk", 0, 1, 0]],
			"schild": [["widerhakendorn", 1, 0, 0], ["pulsvakuole", 0, -1, 0], ["flagellum", -1, 0, 3]],
			"knospe": [["sporentrichter", 1, 0, 0], ["pulsvakuole", -1, 1, 0], ["cilia", -1, 0, 3]]}[body]
		for e in parts:
			d.add_part(PartDB.make_inst(e[0], 1), e[1], e[2], e[3])
		Run.design = d
		main._enter_room({"type": "combat", "biome": "ursuppe", "segment": 0, "room_index": 1, "mag": 40})
		await wait(0.5)
		var a = main.arena
		a.player.hp_mult = 20.0
		a.player.refresh_stats()
		a.player.hp = a.player.max_hp
		var k0: int = Run.kills
		await wait(8.0)
		await shot("atlas_kampf_" + body)
		var st: Dictionary = a.player.design.get_stats()
		print("Zellform %s: Radius %.0f · Waffen %d · Tempo %+.0f %% · Panzer %.0f · Sprint-CDR %.0f %% · Kills %d" % [body, a.player.radius,
			(st["weapons"] as Array).size(), float(st["speed_pct"]), float(st["armor"]), float(st["dash_cdr"]), Run.kills - k0])
	Run.end_run(false)
	main.show_main_menu()
	await wait(0.3)


func _etappe8_rest() -> void:
	Run.autopilot = true
	main.start_run("bakterie")
	await wait(1.5)
	for drug in PartDB.DRUG_BOSSES:
		print("=== Medikament: ", drug)
		main._enter_room({"type": "boss", "biome": "ursuppe", "segment": 0, "room_index": 3, "drug": drug})
		await wait(0.4)
		var a = main.arena
		a.player.hp_mult = 20.0
		a.player.refresh_stats()
		a.player.hp = a.player.max_hp
		if drug == "aciclovir":
			for i in 3:
				a.spawn_minion(a.player, null)
		await wait(1.0)
		var bc = a.boss
		if bc != null and is_instance_valid(bc):
			# Spieler in Sichtweite des Bosses bringen, damit das Muster im Bild ist
			a.player.global_position = bc.global_position + Vector2(0, 330)
		if drug == "cortison":
			await wait(2.0)
			if bc != null and is_instance_valid(bc) and bc.drug_ai != null:
				bc.drug_ai.cort_t = 0.0
		await wait(2.8)
		if bc != null and is_instance_valid(bc) and bc.drug_ai != null:
			var ai = bc.drug_ai
			print("Muster %s: Hyphen %d · Sporen %d · Ringe %d · Kreisel %s · Spur %d · Impulse %d · Panzer %s · Schadensfaktor %.2f" % [drug,
				ai.hyphae.size(), _count_proj(a), ai.rings.size(), ai.ibu_state, ai.trail.size(), ai.pulses.size(), ai.cort_state, ai.dmg_mult()])
		await shot("medikament_" + drug + "_1")
		if bc != null and is_instance_valid(bc):
			print("Boss: %s · Form %s · Def %s · Zonen %d · Klone %d" % [bc.display_name, bc.design.style(), bc.boss_def, a.zones.size(), a._count_allies(a.player, false)])
			bc.hp = bc.max_hp * 0.5
			await wait(2.5)
			if is_instance_valid(bc) and not bc.dead:
				bc.hp = bc.max_hp * 0.25
			await wait(3.5)
			if is_instance_valid(bc) and is_instance_valid(a):
				print("Phase %d · Zonen %d · Gegner %d · Tempo-Faktor %.2f" % [bc.boss_phase, a.zones.size(), a.cells.size(), a.temp_speed])
		if is_instance_valid(a):
			await shot("medikament_" + drug + "_3")
	# Tab-Schutz: ungenutzter Evo-Knoten
	main._enter_room({"type": "combat", "biome": "ursuppe", "segment": 0, "room_index": 1, "mag": 40})
	await wait(0.5)
	var ar = main.arena
	ar.player.hp_mult = 20.0
	ar.player.refresh_stats()
	ar.waves_left = 0
	var tw := 0
	while tw < 30 and not ar.cleared:
		tw += 1
		for c in ar.cells.duplicate():
			if c.team == 1:
				c.die(ar.player)
		await wait(0.25)
	Run.inventory.append(PartDB.make_inst("mito", 1))
	Run.autopilot = false
	await wait(1.0)
	var pick_before := 0
	for n in ar.ents.get_children():
		if n is Pickup:
			pick_before += 1
	ar.try_leave()
	await wait(0.3)
	print("Tab 1: noch im Raum %s · Warnung %s · Gründe %s" % [main.arena == ar and not main.transitioning, ar.leave_confirm_t > 0.0, ar.leave_reasons])
	await shot("tab_warnung")
	var bio0 := Run.biomass
	ar.try_leave()
	await wait(0.2)
	print("Tab 2: Übergang %s · Beute eingesammelt %d Pickups · Biomasse %d -> %d" % [main.transitioning, pick_before, bio0, Run.biomass])
	await wait(2.5)
	Run.end_run(false)
	main.show_main_menu()
	await wait(0.3)



## Endboss: Unfall nach dem Kern-Boss, Gefäßgabel, vier Phasen, Öffnung, Flucht, Sieg.
func _immun() -> void:
	print("=== Boss-Verteilung (1000 Läufe, mit Champions im Archiv)")
	if Meta.data["champions"].is_empty():
		Meta.data["champions"].append({"design": Run.build_start_design("bakterie", 1, Run.rng).to_dict()})
	var cnt := {}
	for i in 1000:
		Run.drugs_used = []
		for seg in 4:
			var bi: String = PartDB.SEG_BIOMES[seg][0]
			var inf: Dictionary = Run.pick_boss({"type": "boss", "biome": bi, "segment": seg, "room_index": 3})
			var kind: String = "champion" if inf.get("champ") != null else ("medikament" if inf.has("drug") else "biom")
			var key := "Abschnitt %d %s" % [seg + 1, kind]
			cnt[key] = int(cnt.get(key, 0)) + 1
	var keys: Array = cnt.keys()
	keys.sort()
	for k in keys:
		print("  %s: %.0f %%" % [k, cnt[k] / 10.0])
	print("=== Endboss Immunsystem")
	Run.autopilot = true
	main.start_run("bakterie", "pfeil")
	await _wm(0.8)
	for id in ["sichelkiefer", "schubgeissel", "faltenkraftwerk"]:
		Run.inventory.append(PartDB.make_inst(id, 2))
	main.on_sample_chosen({"type": "boss", "biome": "kern", "segment": 3, "room_index": 1, "boss_pick": true})
	await _wm(0.3)
	var a = main.arena
	a.player.hp_mult = 20.0
	a.player.refresh_stats()
	a.player.hp = a.player.max_hp
	await _wm(2.0)
	a.boss.take_damage(99999.0, a.player)
	await _wm(1.0)
	for c in a.cells.duplicate():
		if c.team == 1:
			c.die(null)
	for i in 8:
		await _wm(0.5)
		_skip_mitosis()
	while a.accident_t < 4.5:
		await _wm(0.2)
	print("Unfall: aktiv %s · Kamera-Neigung %.3f" % [a.accident_t >= 0.0, a.camera.rotation])
	await shot("unfall_glas_kippt")
	Run.autopilot = false
	a.player.position = a.crack_point() - Vector2.from_angle(a.crack_ang) * 330.0
	while a.accident_t < 6.5:
		await _wm(0.1)
	await shot("unfall_riss")
	while a.accident_t < 9.0:
		await _wm(0.2)
	_skip_mitosis()
	await shot("unfall_blutstropfen")
	Run.autopilot = false
	a.player.position = a.crack_point() - Vector2.from_angle(a.crack_ang) * 70.0
	await _wm(0.3)
	print("Riss: t %.1f · Tropfen %.2f · gezogen %s · pausiert %s · Abstand %.0f · Mitose %s" % [a.accident_t, a.drop_k, a.pulled, get_tree().paused, a.player.position.distance_to(a.crack_point()), main.mitosis_box != null])
	_skip_mitosis()
	await _wm(1.2)
	await _wm(2.5)
	for i in 60:
		if main.arena != null and is_instance_valid(main.arena) and main.arena.immune != null:
			break
		await _wm(0.25)
	var im = main.arena.immune
	god = true
	main.arena.player.hp_mult = 20.0
	main.arena.player.refresh_stats()
	main.arena.player.hp = main.arena.player.max_hp
	print("Gefäßgabel: Arena-Typ %s · Endboss-Controller %s" % [main.arena.info["type"], im != null])
	await _wm(1.0)
	await shot("gefaess_ankunft")
	await _wm(3.2)
	await shot("fresszelle_loest_sich")
	while im.banner_t < 1.2:
		await _wm(0.1)
	await shot("titel_letzte_schleuse")
	Run.autopilot = true
	await _wm(12.0)
	print("Phase 1: Zugriffe %d · Fehlgriffe %d · getroffen %d · Boss %.0f/%.0f · Spieler %.0f" % [im.grabs, im.misses, im.caught, im.mac.hp, im.mac.max_hp, main.arena.player.hp if is_instance_valid(main.arena.player) else -1.0])
	# Zugriff zeigen: Spielzelle vor die Fresszelle, Zugriff auslösen
	Run.autopilot = false
	for i in 30:
		if im.m_state in ["crawl", "rest"]:
			break
		await _wm(0.1)
	main.arena.player.position = im.mac.position + Vector2(0, 330)
	main.arena.player.vel = Vector2.ZERO
	im._start_reach(main.arena.player)
	await _wm(0.62)
	await shot("zugriff_arme")
	# spät seitlich ausbrechen
	var pl = main.arena.player
	var side: Vector2 = Vector2.from_angle(im.grab_dir).orthogonal()
	pl.position += side * 230.0
	for i in 30:
		if im.m_state == "fold":
			break
		await _wm(0.1)
	print("Ausweichen: Zustand %s · Fehlgriffe %d · Falte offen %.1f s" % [im.m_state, im.misses, im.fold_open])
	# offene Flanke treffen
	pl.position = im.mac.position + Vector2.from_angle(im.fold_dir) * (im.MAC_R + pl.radius + 10.0)
	pl.rotation = im.fold_dir + PI
	var hp0: float = im.mac.hp
	await _wm(0.6)
	print("Autopilot an der Falte: Boss %.0f -> %.0f" % [hp0, im.mac.hp])
	hp0 = im.mac.hp
	pl.deal(im.mac, 40.0, {"contact": true, "at": im._fold_point()})
	var hp1: float = im.mac.hp
	pl.deal(im.mac, 40.0, {"contact": true, "at": im.mac.position - Vector2.from_angle(im.fold_dir) * im.MAC_R})
	print("Treffer Falte: %.0f -> %.0f · Treffer Rückseite: %.0f -> %.0f" % [hp0, hp1, hp1, im.mac.hp])
	Run.autopilot = true
	await _wm(0.1)
	await shot("goldene_falte_offen")
	main.arena.player.hp = main.arena.player.max_hp
	im.mac.hp = im.mac.max_hp * 0.66
	await _wm(5.0)
	print("Phase %d: Granulozyten %s / %s" % [im.phase, im.neus[0] != null, im.neus[1] != null])
	await shot("treibjagd_granulozyten")
	main.arena.player.hp = main.arena.player.max_hp
	im.mac.hp = im.mac.max_hp * 0.38
	await _wm(1.4)
	await shot("serum_schatten")
	await _wm(1.0)
	await shot("serum_antikoerper")
	await _wm(2.0)
	print("Phase %d: Antikörper im Wasser %d · haftend %d" % [im.phase, im.ys.size(), im.stuck.size()])
	main.arena.player.hp = main.arena.player.max_hp
	im.mac.hp = im.mac.max_hp * 0.16
	im._apply_damage(im.mac.max_hp * 0.05)
	while im.m_state == "transit":
		await _wm(0.2)
	await _wm(2.0)
	print("Phase %d: Zustand %s · Kerben %s" % [im.phase, im.m_state, str(im.notches)])
	await shot("letzte_schleuse_verkeilt")
	await _wm(5.0)
	main.arena.player.hp = main.arena.player.max_hp
	im.notches[0] = 0.0
	im.notches[1] = 40.0
	Run.autopilot = false
	await shot("herzschlaege_kerben")
	im._apply_damage(500.0)
	await _wm(1.2)
	print("Durchbruch: Bühne %s · Auslauf offen %s" % [im.stage, im.outlet_open()])
	await shot("auslauf_offen")
	Run.autopilot = false
	main.arena.player.position = Vector2(0, -980)
	await _wm(0.6)
	main.arena.player.position = Vector2(0, -1180)
	await _wm(1.0)
	print("Flucht: Bühne %s" % im.stage)
	await _wm(3.0)
	await shot("mikroskop_ein_letztes_mal")
	await _wm(4.5)
	await shot("sieg")


func _skip_mitosis() -> void:
	if main.mitosis_box != null and is_instance_valid(main.mitosis_box):
		main._pick_mitosis(0)


var god := false


func _wm(sec: float) -> void:
	var left := sec
	while left > 0.0:
		_skip_mitosis()
		if god and main.arena != null and is_instance_valid(main.arena) and main.arena.player != null and is_instance_valid(main.arena.player):
			main.arena.player.hp = maxf(main.arena.player.hp, main.arena.player.max_hp * 0.6)
		var st: float = minf(0.25, left)
		await wait(st)
		left -= st
	_skip_mitosis()


## Nahaufnahmen der Fresszelle (Shader-Look) für den Vergleich mit dem Konzeptbild.
func _fresszelle() -> void:
	print("=== Fresszelle")
	Run.autopilot = false
	main.start_run("bakterie", "pfeil")
	await _wm(0.5)
	main._enter_room({"type": "immun", "biome": "gefaess", "segment": 4, "room_index": 0})
	god = true
	var a = main.arena
	var im = a.immune
	while im.mac == null or im.banner_t < 0.0:
		await _wm(0.2)
	await _wm(5.2)
	var pl = a.player
	im.mac.position = Vector2(60, -260)
	im.mac_rot = PI * 0.85
	im.m_state = "rest"
	im.st = 99.0
	pl.position = im.mac.position + Vector2(-420, 120)
	pl.rotation = 0.0
	a.camera.position = im.mac.position + Vector2(-120, 20)
	a.camera.zoom = Vector2(1.5, 1.5)
	set_process(false)
	await _wm(0.6)
	a.camera.position = im.mac.position + Vector2(-120, 20)
	await shot("fresszelle_ruhe")
	im._start_reach(pl)
	im.st = 99.0
	im.arm_k = 1.0
	im.close_k = 0.0
	await _wm(0.3)
	a.camera.position = im.mac.position + Vector2(-160, 20)
	await shot("fresszelle_arme")
	im.arm_k = 0.0
	im.m_state = "fold"
	im.fold_dir = PI * 0.85
	im.fold_open = 99.0
	await _wm(0.6)
	a.camera.position = im.mac.position + Vector2(-120, 20)
	await shot("fresszelle_falte_offen")
	im.phase = 4
	im.notches = [0.0, 60.0, 100.0]
	await _wm(0.3)
	a.camera.position = im.mac.position + Vector2(-120, 20)
	await shot("fresszelle_kerben")
	a.camera.zoom = Vector2(1.0, 1.0)
	await _wm(0.3)
	await shot("fresszelle_normalzoom")
	# Granulozyten in Nahaufnahme
	im.phase = 2
	im._spawn_neu(0)
	im._spawn_neu(1)
	await _wm(1.5)
	for i in 2:
		im.neus[i].position = im.mac.position + Vector2(-330 + i * 90, 230 + i * 40)
		im.neus[i].spawn_t = 0.0
	im.st = 99.0
	a.camera.position = im.mac.position + Vector2(-280, 230)
	a.camera.zoom = Vector2(3.0, 3.0)
	await _wm(0.05)
	for i in 2:
		im.neus[i].position = im.mac.position + Vector2(-330 + i * 90, 230 + i * 40)
	a.camera.position = im.mac.position + Vector2(-280, 230)
	await shot("granulozyten_nah")


func _level_shot(b: String) -> void:
	main.start_run("amoebe", "pfeil")
	await wait(0.3)
	main._enter_room({"type": "combat", "biome": b, "segment": int(PartDB.BIOMES[b]["seg"]), "room_index": 1})
	var a = main.arena
	# Die Testzelle soll für die Aufnahme in allen sechs Biomen verfügbar bleiben.
	a.player.hp_mult = 100.0
	a.player.refresh_stats()
	a.player.hp = a.player.max_hp
	await wait(2.5)
	var far = null
	for o in a.obstacles:
		if far == null or (o["pos"] as Vector2).length() > (far["pos"] as Vector2).length():
			far = o
	var spot: Vector2 = Vector2(0, -a.radius + 300.0)
	if far != null:
		spot = (far["pos"] as Vector2).normalized() * (a.radius - 330.0)
	a.player.position = spot
	for c in a.cells:
		if c != a.player:
			c.set_physics_process(false)
	# Spritzer und Gefahrenzonen zum Begutachten
	var side: Vector2 = spot.normalized().orthogonal()
	a.splat(spot + side * 170.0 + spot.normalized() * 40.0, Color(0.4, 1.0, 0.5), 18.0)
	a.splat(spot - side * 170.0 + spot.normalized() * 40.0, Color(1.0, 0.5, 0.7), 24.0)
	print("Spritzer: %d" % a.splats.size())
	a.add_zone("acid", spot - spot.normalized() * 260.0 + side * 120.0, 95.0, 30.0, 0.0)
	a.add_zone("numb", spot - spot.normalized() * 220.0 - side * 260.0, 80.0, 30.0, 0.0)
	a.zones[-1]["t"] = 1.3
	a.zones[-2]["t"] = 1.3
	await wait(1.2)
	await shot("look%d_%s" % [LevelLook.variant, b])


## Leistungstest: Kampfraum mit vielen Gegnern, misst Frame- und Skriptzeiten.
## Ist scripts/prof.gd vorhanden (temporäre Messversion), wird zusätzlich pro Funktion aufgeschlüsselt.
func _leistung() -> void:
	Run.autopilot = false
	main.start_run("amoebe", "pfeil")
	await wait(0.3)
	main._enter_room({"type": "combat", "biome": "ursuppe", "segment": 1, "room_index": 1})
	var a = main.arena
	a.player.hp_mult = 1000.0
	a.player.refresh_stats()
	a.player.hp = a.player.max_hp
	var ziel := int(OS.get_environment("BENCH_N")) if OS.get_environment("BENCH_N") != "" else 60
	while a.cells.size() < ziel:
		a.waves_left = 99
		a._spawn_wave(3.0)
	await wait(2.0)
	var prof = load("res://scripts/prof.gd") if ResourceLoader.exists("res://scripts/prof.gd") else null
	if prof != null:
		prof.on = true
	var frames := 240
	var dcalls := 0.0
	var proc := 0.0
	var phys := 0.0
	var zeiten: Array = []
	var last := Time.get_ticks_usec()
	for i in frames:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		zeiten.append(now - last)
		last = now
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		dcalls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	zeiten.sort()
	print("LEISTUNG Zellen: %d  Projektile: %d" % [a.cells.size(), a.get_tree().get_nodes_in_group("projectiles").size()])
	print("LEISTUNG Frame Median: %.2f ms  (Process %.2f ms, Physics %.2f ms im Schnitt)" % [zeiten[frames / 2] / 1000.0, proc / frames * 1000.0, phys / frames * 1000.0])
	print("LEISTUNG Draw-Calls pro Frame: %d" % int(dcalls / frames))
	# Aufschlüsselung: welche Ebene erzeugt wie viele Draw-Calls (Ebene kurz ausblenden)
	var ebenen := {"Zellen/Geschosse/Beute": a.ents, "Hintergrund": a.bg, "Vordergrund": a.fg, "Effekte": a.fx, "HUD": main.hud}
	if a.terrain != null:
		ebenen["Terrain"] = a.terrain
	var basis := await _dc_mittel()
	for nm in ebenen:
		var nd: CanvasItem = ebenen[nm]
		nd.visible = false
		var ohne := await _dc_mittel()
		nd.visible = true
		print("LEISTUNG   %-24s %5d Draw-Calls" % [nm, int(basis - ohne)])
	if prof != null:
		prof.on = false
		var keys: Array = prof.acc.keys()
		keys.sort_custom(func(x, y): return prof.acc[x] > prof.acc[y])
		for k in keys:
			print("LEISTUNG %-32s %7.2f ms/Frame  (%d Aufrufe/Frame)" % [k, prof.acc[k] / 1000.0 / frames, prof.calls[k] / frames])


func _dc_mittel() -> float:
	await get_tree().process_frame
	await get_tree().process_frame
	var sum := 0.0
	for i in 6:
		await get_tree().process_frame
		sum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	return sum / 6.0
