extends Node
## Automatischer Testlauf: startet jeden Archetyp, lässt die Zelle per Autopilot kämpfen,
## öffnet Editor und Labortisch und speichert Screenshots.
## Start: godot --path . res://tests/autoplay.tscn -- <ausgabeordner>

var main: Node
var out_dir := "user://autotest"
var shot_n := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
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
	await wait(0.8)
	await shot("hauptmenue")
	main.show_start_select()
	await wait(0.6)
	await shot("archetypen")
	for aid in ["bakterie", "amoebe", "virus"]:
		print("=== Archetyp: ", aid)
		Run.autopilot = true
		main.start_run(aid)
		await wait(1.5)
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
		await wait(1.0)
		_log_state(aid + " gesäubert")
		Run.inventory.append(PartDB.roll_part(Run.rng, 3.0, 0.0, 2))
		main.open_editor()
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
	print("AUTOTEST FERTIG")
	get_tree().quit()
