extends Node
## Hauptsteuerung: Menüs, Laborjournal (Metaprogression), Kryo-Archiv, Lauf-Ablauf, Pause.

var ui_layer: CanvasLayer
var hud_layer: CanvasLayer
var ui_head_font: Font = null
var hud: Hud
var arena: Arena = null
var editor: CellEditor = null
var recycler: Recycler = null
var backdrop: Node2D = null
var backdrop_cam: Camera2D = null
var pause_box: Control = null
var ui_theme: Theme
var t := 0.0
var fade: ColorRect
var lab: LabTable = null
var mitosis_box: Control = null
var mitosis_cards: Array = []
var chosen_bsl := 1
var transitioning := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	_setup_input()
	_setup_env()
	ui_theme = _make_theme()
	# Mikroskop-Nachbearbeitung: Okular-Vignette, chromatische Aberration, Körnung
	var post_layer := CanvasLayer.new()
	post_layer.layer = 4
	add_child(post_layer)
	var post := ColorRect.new()
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://assets/shaders/post.gdshader")
	post.material = pm
	post_layer.add_child(post)
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 5
	add_child(hud_layer)
	hud = Hud.new()
	hud_layer.add_child(hud)
	hud.visible = false
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 50
	add_child(fade_layer)
	fade = ColorRect.new()
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.color = Color(0.01, 0.02, 0.03, 0.0)
	fade_layer.add_child(fade)
	show_main_menu()


# ------------------------------------------------------------------ Grundsetup

func _add_key(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _add_mouse(action: String, btn: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	InputMap.action_add_event(action, ev)


func _setup_input() -> void:
	_add_key("move_up", [KEY_W, KEY_UP])
	_add_key("move_down", [KEY_S, KEY_DOWN])
	_add_key("move_left", [KEY_A, KEY_LEFT])
	_add_key("move_right", [KEY_D, KEY_RIGHT])
	_add_key("dash", [KEY_SPACE, KEY_SHIFT])
	_add_key("interact", [KEY_E, KEY_F])
	_add_key("next_sample", [KEY_TAB])
	_add_key("pause", [KEY_ESCAPE])
	_add_mouse("primary", MOUSE_BUTTON_LEFT)
	_add_mouse("secondary", MOUSE_BUTTON_RIGHT)
	_add_key("secondary", [KEY_Q])
	# Controller (Xbox-Belegung): linker Stick bewegt, rechter Stick zielt und feuert
	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_axis("primary", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_axis("secondary", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_joy("dash", JOY_BUTTON_A)
	_add_joy("dash", JOY_BUTTON_LEFT_SHOULDER)
	_add_joy("interact", JOY_BUTTON_X)
	_add_joy("next_sample", JOY_BUTTON_Y)
	_add_joy("secondary", JOY_BUTTON_RIGHT_SHOULDER)
	_add_joy("pause", JOY_BUTTON_START)


func _add_axis(action: String, axis: JoyAxis, val: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = val
	InputMap.action_add_event(action, ev)


func _add_joy(action: String, btn: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	InputMap.action_add_event(action, ev)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		Run.using_pad = true
	elif event is InputEventMouseMotion and (event.relative as Vector2).length() > 2.0:
		Run.using_pad = false


func _setup_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(1, 0.0)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(4, 0.6)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 18
	var fv := FontVariation.new()
	fv.base_font = load("res://assets/fonts/Exo2.ttf")
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 560}
	th.default_font = fv
	ThemeDB.fallback_font = fv
	var head := FontVariation.new()
	head.base_font = fv.base_font
	head.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 760}
	ui_head_font = head
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.06, 0.16, 0.2, 0.95)
	normal.border_color = Color(0.25, 0.75, 0.7, 0.7)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(10)
	normal.set_content_margin_all(10)
	normal.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	normal.shadow_size = 6
	normal.shadow_offset = Vector2(0, 3)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.1, 0.28, 0.32, 0.95)
	hover.border_color = Color(0.45, 1.0, 0.9)
	hover.shadow_color = Color(0.3, 1.0, 0.9, 0.35)
	hover.shadow_size = 12
	hover.shadow_offset = Vector2.ZERO
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.15, 0.4, 0.4, 0.95)
	pressed.border_color = Color(0.6, 1.0, 0.95)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.05, 0.08, 0.1, 0.8)
	disabled.border_color = Color(0.2, 0.3, 0.3, 0.5)
	th.set_stylebox("normal", "Button", normal)
	th.set_stylebox("hover", "Button", hover)
	th.set_stylebox("pressed", "Button", pressed)
	th.set_stylebox("hover_pressed", "Button", pressed)
	th.set_stylebox("disabled", "Button", disabled)
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Color(0.85, 1.0, 0.97))
	th.set_color("font_disabled_color", "Button", Color(0.4, 0.5, 0.5))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.03, 0.08, 0.12, 0.92)
	panel.border_color = Color(0.25, 0.8, 0.75, 0.5)
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(16)
	panel.set_content_margin_all(22)
	panel.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	panel.shadow_size = 18
	panel.shadow_offset = Vector2(0, 6)
	panel.border_blend = true
	th.set_stylebox("panel", "PanelContainer", panel)
	th.set_color("font_color", "Label", Color(0.85, 0.95, 1.0))
	th.set_color("font_outline_color", "Label", Color(0.0, 0.03, 0.05, 0.8))
	th.set_constant("outline_size", "Label", 3)
	th.set_color("font_outline_color", "Button", Color(0.0, 0.03, 0.05, 0.6))
	th.set_constant("outline_size", "Button", 2)
	return th


func _unhandled_input(event: InputEvent) -> void:
	if mitosis_box != null and event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode - KEY_1
		if k >= 0 and k < mitosis_cards.size():
			_pick_mitosis(k)
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and arena != null and editor == null and recycler == null and mitosis_box == null and not arena.ended and not transitioning:
		if pause_box == null:
			_show_pause()
		else:
			_hide_pause()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	t += delta
	if Run.using_pad and get_viewport().gui_get_focus_owner() == null:
		_focus_first(ui_layer)
	if Run.active and Run.pending_levels > 0 and mitosis_box == null and editor == null and pause_box == null \
			and lab == null and not transitioning and arena != null and is_instance_valid(arena) and not arena.ended:
		show_mitosis()
	if backdrop_cam != null and is_instance_valid(backdrop_cam):
		backdrop_cam.position = Vector2(t * 40.0, sin(t * 0.2) * 200.0)


# ------------------------------------------------------------------ UI-Helfer

func _focus_first(n: Node) -> bool:
	for c in n.get_children():
		if c is Button and (c as Button).is_visible_in_tree() and not (c as Button).disabled:
			(c as Button).grab_focus()
			return true
		if _focus_first(c):
			return true
	return false


func _clear_ui() -> void:
	for c in ui_layer.get_children():
		c.queue_free()
	editor = null
	pause_box = null
	lab = null
	mitosis_box = null


func _root() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = ui_theme
	ui_layer.add_child(root)
	return root


func _center_panel(root: Control, min_w: float = 520.0) -> VBoxContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(min_w, 0)
	cc.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	return vb


func _label(parent: Control, text: String, size: int = 18, col: Color = Color(0.85, 0.95, 1.0), center: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if size >= 26 and ui_head_font != null:
		l.add_theme_font_override("font", ui_head_font)
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(col.r * 0.15, col.g * 0.25, col.b * 0.3, 0.9))
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _btn(parent: Control, text: String, cb: Callable, h: float = 48.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, h)
	b.pressed.connect(func(): Sfx.play("ui"))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _show_backdrop(biome_id: String) -> void:
	_remove_backdrop()
	backdrop = Node2D.new()
	add_child(backdrop)
	var pf := ParallaxField.new()
	backdrop.add_child(pf)
	pf.setup(PartDB.BIOMES[biome_id], false, randi())
	var pf2 := ParallaxField.new()
	backdrop.add_child(pf2)
	pf2.setup(PartDB.BIOMES[biome_id], true, randi())
	backdrop_cam = Camera2D.new()
	backdrop.add_child(backdrop_cam)
	backdrop_cam.make_current()


func _remove_backdrop() -> void:
	if backdrop != null and is_instance_valid(backdrop):
		backdrop.queue_free()
	backdrop = null
	backdrop_cam = null


func _end_arena() -> void:
	get_tree().paused = false
	if arena != null and is_instance_valid(arena):
		arena.queue_free()
	arena = null
	hud.arena = null
	hud.visible = false


# ------------------------------------------------------------------ Menüs

func show_main_menu() -> void:
	Engine.time_scale = 1.0
	Sfx.set_medium("menu")
	Sfx.set_intensity(0.0)
	_end_arena()
	_clear_ui()
	_show_backdrop("ursuppe")
	var root := _root()
	var vb := _center_panel(root, 560.0)
	_label(vb, "ROUGH:ER", 72, Color(0.45, 1.0, 0.9))
	_label(vb, "Ein Zell-Roguelike der Evolution", 20, Color(0.7, 0.85, 1.0))
	var d: Dictionary = Meta.data
	_label(vb, "DNA: %d   ·   Läufe: %d   ·   Siege: %d" % [Meta.dna(), int(d["runs"]), int(d["wins"])], 17, Color(0.6, 0.85, 1.0))
	_label(vb, "Kryo-Archiv: %d gefallene Zellen · %d Champions" % [(d["graveyard"] as Array).size(), (d["champions"] as Array).size()], 15, Color(0.75, 0.65, 1.0))
	vb.add_child(HSeparator.new())
	if Run.has_save():
		var cb := _btn(vb, "Fortsetzen", continue_run, 56.0)
		cb.tooltip_text = Run.save_summary()
		_label(vb, Run.save_summary(), 14, Color(0.6, 0.95, 0.8))
	_btn(vb, "Neuer Lauf", show_start_select, 56.0 if not Run.has_save() else 48.0)
	_btn(vb, "Laborjournal  (Metaprogression)", show_genlab)
	_btn(vb, "Stammbaum  (Abstammung & Archetypen)", show_lineage)
	_btn(vb, "Kryo-Archiv  (Ahnen, Champions & Zellcodes)", show_archive)
	_btn(vb, "Beenden", func(): get_tree().quit())


func show_start_select() -> void:
	_clear_ui()
	var root := _root()
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	cc.add_child(outer)
	outer.add_theme_constant_override("separation", 10)
	_label(outer, "Wähle deinen Mikroorganismus", 32, Color(0.45, 1.0, 0.9))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	outer.add_child(hb)
	var locked_row := HBoxContainer.new()
	locked_row.add_theme_constant_override("separation", 14)
	locked_row.alignment = BoxContainer.ALIGNMENT_CENTER
	for aid in PartDB.ARCH_ORDER:
		var a: Dictionary = PartDB.ARCHETYPES[aid]
		var playable: bool = bool(a.get("playable", false)) and Meta.arch_unlocked(aid)
		if playable:
			_arch_card(hb, aid, a)
		else:
			_locked_card(locked_row, a, aid)
	if locked_row.get_child_count() > 0:
		_label(outer, "Noch unentdeckt", 20, Color(0.6, 0.65, 0.75))
		outer.add_child(locked_row)
	# Biosicherheitsstufe (unten neben „Zurück“)
	chosen_bsl = clampi(chosen_bsl, 1, Meta.bsl_max())
	var bdesc := _label(outer, "", 14, Color(0.8, 0.75, 0.6))
	outer.move_child(bdesc, 1)
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 12)
	outer.add_child(brow)
	var bl := Label.new()
	bl.add_theme_font_size_override("font_size", 18)
	bl.add_theme_color_override("font_color", Color(1.0, 0.8, 0.45))
	var upd := func():
		Run.bsl = chosen_bsl
		bl.text = "%s  (DNA ×%.2f)" % [Run.bsl_name(), Run.bsl_dna_mult()]
		bdesc.text = "Biosicherheitsstufe %s: %s%s" % [Run.bsl_name(), Run.bsl_text(chosen_bsl), "" if Meta.bsl_max() > chosen_bsl else "  ·  Ein Sieg schaltet die nächste Stufe frei."]
	var back := _btn(brow, "Zurück", show_main_menu)
	back.custom_minimum_size = Vector2(200, 44)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(40, 0)
	brow.add_child(spacer)
	var minus := Button.new()
	minus.text = "  −  "
	minus.pressed.connect(func():
		chosen_bsl = maxi(1, chosen_bsl - 1)
		upd.call())
	var plus := Button.new()
	plus.text = "  +  "
	plus.pressed.connect(func():
		chosen_bsl = mini(Meta.bsl_max(), chosen_bsl + 1)
		upd.call())
	brow.add_child(minus)
	brow.add_child(bl)
	brow.add_child(plus)
	upd.call()


func _arch_card(parent: Control, aid: String, a: Dictionary) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 0)
	parent.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)
	var pv := CellPreview.new()
	pv.custom_minimum_size = Vector2(320, 140)
	pv.design = Run.build_start_design(aid, 0, RandomNumberGenerator.new())
	vb.add_child(pv)
	_label(vb, a["name"], 26, a["color"])
	_label(vb, a["role"], 15, Color(1.0, 0.85, 0.5))
	_label(vb, a["desc"], 15, Color(0.75, 0.85, 0.95))
	var mech := _label(vb, a["mech"], 13, Color(0.65, 0.95, 0.8))
	mech.custom_minimum_size = Vector2(330, 0)
	var ed := _label(vb, "Editor: " + str(a["edit"]), 13, Color(0.8, 0.7, 1.0))
	ed.custom_minimum_size = Vector2(330, 0)
	_btn(vb, "Wählen", _after_arch.bind(aid))


## Zellform-Wahl nach dem Archetyp (nur für Zellen mit freier Membran; Kapsid-Zellen starten direkt)
func _after_arch(aid: String) -> void:
	if str(PartDB.ARCHETYPES[aid].get("style", "")) in ["capsid", "phage"]:
		start_run(aid)
		return
	show_body_select(aid)


func show_body_select(aid: String) -> void:
	_clear_ui()
	var root := _root()
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	cc.add_child(outer)
	var a: Dictionary = PartDB.ARCHETYPES[aid]
	_label(outer, "Wähle die Zellform deiner %s" % a["name"], 32, Color(0.45, 1.0, 0.9))
	_label(outer, "Die Form bleibt den ganzen Lauf über bestehen.", 15, Color(0.75, 0.85, 0.95))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	outer.add_child(hb)
	for bid in ["", "pfeil", "schild", "knospe"]:
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(290, 0)
		hb.add_child(panel)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		panel.add_child(vb)
		var pv := CellPreview.new()
		pv.custom_minimum_size = Vector2(270, 170)
		pv.horizontal = true
		var d := Run.build_start_design(aid, 0, RandomNumberGenerator.new())
		d.body = bid
		d.mark_dirty()
		pv.design = d
		vb.add_child(pv)
		_label(vb, "Grundform" if bid == "" else str(CellDesign.BODIES[bid]["name"]), 24, a["color"])
		var ds := _label(vb, "Umriss folgt den Bauteilen." if bid == "" else str(CellDesign.BODIES[bid]["desc"]), 14, Color(0.75, 0.85, 0.95))
		ds.custom_minimum_size = Vector2(270, 0)
		var st := _label(vb, CellDesign.body_stats_text(bid), 14, Color(0.65, 0.95, 0.8))
		st.custom_minimum_size = Vector2(270, 0)
		_btn(vb, "Wählen", start_run.bind(aid, bid))
	var back := _btn(outer, "Zurück", show_start_select)
	back.custom_minimum_size = Vector2(200, 44)


func _locked_card(parent: Control, a: Dictionary, aid: String = "") -> void:
	var found: bool = Meta.arch_unlocked(aid) if aid != "" else false
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(260, 0)
	panel.modulate = Color(0.75, 0.75, 0.8, 0.85)
	parent.add_child(panel)
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	var pv := CellPreview.new()
	pv.custom_minimum_size = Vector2(190, 50)
	var d := CellDesign.new()
	d.arch = ""
	d.look = str(a.get("style", "round"))
	d.init_nucleus()
	d.color = (a["color"] as Color) if found else Color(0.25, 0.27, 0.32)
	d.wobble = 0.0 if d.look == "capsid" else 1.0
	pv.design = d
	vb.add_child(pv)
	_label(vb, ("%s · %s" if found else "??? · %s · %s") % [a["name"], a["role"]], 14, (a["color"] as Color) if found else Color(0.7, 0.72, 0.8))
	var hint := _label(vb, ("Entdeckt – noch in Entwicklung" if found else "Bedingung: " + str(a.get("hint", ""))), 12, Color(0.8, 0.75, 0.5) if found else Color(0.55, 0.58, 0.66))
	hint.custom_minimum_size = Vector2(240, 0)


func show_genlab() -> void:
	_clear_ui()
	var root := _root()
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1480, 780)
	cc.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	panel.add_child(outer)
	_label(outer, "LABORJOURNAL", 40, Color(0.45, 1.0, 0.9))
	_label(outer, "DNA: %d  –  dauerhafte Verbesserungen für alle zukünftigen Läufe" % Meta.dna(), 18, Color(0.55, 0.8, 1.0))
	var hb := HBoxContainer.new()
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 20)
	outer.add_child(hb)
	# Spalte 1: Fähigkeiten / Kapazität
	var col1 := _scroll_column(hb, "Mutationen & Fähigkeiten")
	for u in Meta.UPGRADES:
		var owned: bool = Meta.has_upgrade(u["id"])
		_shop_row(col1, u["name"], u["desc"], int(u["cost"]), owned, func():
			if Meta.buy_upgrade(u["id"]):
				show_genlab())
	# Spalte 2: Teile
	var col2 := _scroll_column(hb, "Neue Teile in den Genpool")
	var ids: Array = PartDB.PARTS.keys()
	ids.sort_custom(func(a, b): return int(PartDB.PARTS[a]["unlock"]) < int(PartDB.PARTS[b]["unlock"]))
	for id in ids:
		var def: Dictionary = PartDB.PARTS[id]
		var cost := int(def["unlock"])
		if cost <= 0:
			continue
		var pdesc: String = def["desc"]
		if def.has("arch"):
			pdesc = "[%s] %s" % [PartDB.arch_label(id), pdesc]
		_shop_row(col2, def["name"], pdesc, cost, Meta.part_unlocked(id), func():
			if Meta.buy_part(id):
				show_genlab())
	# Spalte 3: Notizen
	var col3 := _scroll_column(hb, "Notizen (%d / %d)" % [(Meta.data.get("notes", []) as Array).size(), Meta.NOTES.size()])
	for nid in Meta.data.get("notes", []):
		var nl := _label(col3, "• " + str(Meta.NOTES.get(nid, "")), 14, Color(0.75, 0.88, 0.8), false)
		nl.custom_minimum_size = Vector2(300, 0)
	if (Meta.data.get("notes", []) as Array).is_empty():
		_label(col3, "Noch keine Einträge.", 14, Color(0.5, 0.6, 0.65), false)
	var info := "Evolutionsteile entstehen nur durch Fusion. Boss-Teile erbeutest du ausschließlich von ihren Bossen. Höchste freigeschaltete Biosicherheitsstufe: BSL-%d." % Meta.bsl_max()
	_label(outer, info, 14, Color(0.6, 0.7, 0.8))
	var back := _btn(outer, "Zurück", show_main_menu)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size = Vector2(220, 44)


func _scroll_column(parent: Control, title: String) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(vb)
	_label(vb, title, 22, Color(1.0, 0.85, 0.5))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 6)
	sc.add_child(inner)
	return inner


func _shop_row(parent: Control, title: String, desc: String, cost: int, owned: bool, cb: Callable) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	parent.add_child(hb)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	var l1 := _label(vb, title, 17, Color(0.9, 1.0, 0.95) if not owned else Color(0.5, 0.9, 0.6), false)
	l1.autowrap_mode = TextServer.AUTOWRAP_OFF
	var l2 := _label(vb, desc, 13, Color(0.6, 0.7, 0.8), false)
	l2.custom_minimum_size = Vector2(300, 0)
	var b := Button.new()
	b.custom_minimum_size = Vector2(120, 40)
	if owned:
		b.text = "✓"
		b.disabled = true
	else:
		b.text = "%d DNA" % cost
		b.disabled = Meta.dna() < cost
		b.pressed.connect(cb)
	hb.add_child(b)


func show_archive() -> void:
	_clear_ui()
	var root := _root()
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1150, 760)
	cc.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	panel.add_child(outer)
	_label(outer, "KRYO-ARCHIV", 40, Color(0.8, 0.6, 1.0))
	_label(outer, "Gescheiterte Zellen kehren als Gegner zurück. Siegreiche Zellen werden zu Champions – und damit zu Bossen.", 16, Color(0.7, 0.75, 0.9))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	sc.add_child(grid)
	var entries: Array = []
	for c in (Meta.data["champions"] as Array).duplicate():
		entries.push_front({"d": c["design"], "champ": true, "imp": bool(c.get("imported", false))})
	var g: Array = Meta.data["graveyard"]
	for i in range(g.size() - 1, -1, -1):
		entries.append({"d": g[i]["design"], "champ": false})
	if entries.is_empty():
		_label(outer, "Noch leer. Jede Zelle, die du baust, wird Teil dieser Geschichte.", 18, Color(0.6, 0.7, 0.8))
	for e in entries:
		var vb := VBoxContainer.new()
		grid.add_child(vb)
		var pv := CellPreview.new()
		pv.custom_minimum_size = Vector2(200, 160)
		pv.design = CellDesign.from_dict(e["d"])
		vb.add_child(pv)
		_label(vb, ("★ " if e["champ"] else "") + pv.design.cell_name + (" (Import)" if e.get("imp", false) else ""), 15, Color(1.0, 0.85, 0.4) if e["champ"] else Color(0.8, 0.7, 1.0))
		var cb := Button.new()
		cb.text = "Zellcode kopieren"
		cb.add_theme_font_size_override("font_size", 13)
		var dd: Dictionary = e["d"]
		cb.pressed.connect(func():
			DisplayServer.clipboard_set(Meta.encode_design(dd))
			cb.text = "Kopiert!")
		vb.add_child(cb)
	# Zellcode-Import
	var ib := HBoxContainer.new()
	ib.add_theme_constant_override("separation", 10)
	outer.add_child(ib)
	var le := LineEdit.new()
	le.placeholder_text = "Zellcode einfügen (RER1:…) – wird als Champion-Boss eingefroren"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ib.add_child(le)
	var msg := _label(outer, "", 14, Color(0.7, 0.9, 0.8))
	var do_import := func(code: String):
		var d = Meta.decode_design(code)
		if d == null:
			msg.text = "Ungültiger Zellcode."
			msg.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))
			return
		Meta.import_champion(d)
		show_archive()
	var paste := Button.new()
	paste.text = "Aus Zwischenablage"
	paste.pressed.connect(func(): le.text = DisplayServer.clipboard_get())
	ib.add_child(paste)
	var imp := Button.new()
	imp.text = "Importieren"
	imp.pressed.connect(func(): do_import.call(le.text))
	ib.add_child(imp)
	var back := _btn(outer, "Zurück", show_main_menu)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size = Vector2(220, 44)


# ------------------------------------------------------------------ Lauf

## Gespeicherten Lauf am Labortisch fortsetzen
func continue_run() -> void:
	var exits: Array = Run.load_run()
	if exits.is_empty():
		Run.active = false
		Run.clear_save()
		show_main_menu()
		return
	_clear_ui()
	_remove_backdrop()
	Sfx.set_medium("lab")
	_show_lab(exits)


func start_run(sid: String, body: String = "") -> void:
	Run.new_run(sid, chosen_bsl, null, body)
	Meta.add_note("start")
	_clear_ui()
	_remove_backdrop()
	fade.color.a = 1.0
	_enter_room(Run.current)


## Neuer Lauf als Nachfahre einer früheren Zelle: erbt ihr bestes Teil und eine Schwäche.
func start_descendant(rec: Dictionary) -> void:
	var aid := str(rec.get("arch", ""))
	if not PartDB.ARCHETYPES.has(aid) or not bool(PartDB.ARCHETYPES[aid].get("playable", false)) or not Meta.arch_unlocked(aid):
		return
	Run.new_run(aid, chosen_bsl, rec)
	Meta.add_note("start")
	_clear_ui()
	_remove_backdrop()
	fade.color.a = 1.0
	_enter_room(Run.current)
	if hud != null:
		if Run.inherited != "":
			hud.toast("Erbstück: %s (im Inventar)" % Run.inherited, Color(1.0, 0.85, 0.4))
		var w: Dictionary = Run.WEAKNESSES[Run.weakness]
		hud.toast("Erbschwäche: %s (%s)" % [w["name"], w["desc"]], Color(1.0, 0.55, 0.5))


func show_lineage() -> void:
	_clear_ui()
	var root := _root()
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1480, 800)
	cc.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	_label(outer, "STAMMBAUM", 40, Color(0.45, 1.0, 0.9))
	_label(outer, "Jede Zelle ist ein Zweig. Starte als Nachfahre: Du erbst das beste Teil (eine Stufe schwächer) – und eine zufällige Erbschwäche.", 15, Color(0.7, 0.8, 0.9))
	var hb := HBoxContainer.new()
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 16)
	outer.add_child(hb)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sc)
	var tree := LineageTree.new()
	tree.setup(Meta.data.get("lineage", []))
	sc.add_child(tree)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(430, 0)
	side.add_theme_constant_override("separation", 8)
	hb.add_child(side)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	side.add_child(info)
	var arch_box := VBoxContainer.new()
	side.add_child(arch_box)
	_label(arch_box, "Archetypen", 22, Color(1.0, 0.85, 0.5))
	for aid in PartDB.ARCH_ORDER:
		var a: Dictionary = PartDB.ARCHETYPES[aid]
		var ok := Meta.arch_unlocked(aid)
		var st := "verfügbar" if ok and bool(a.get("playable", false)) else ("entdeckt · in Entwicklung" if ok else str(a.get("hint", "")))
		var l := _label(arch_box, "%s %s – %s" % ["●" if ok else "○", a["name"], st], 14, (a["color"] as Color) if ok else Color(0.55, 0.6, 0.68), false)
		l.custom_minimum_size = Vector2(420, 0)
	tree.selected.connect(func(rec: Dictionary):
		for ch in info.get_children():
			ch.queue_free()
		var pv := CellPreview.new()
		pv.custom_minimum_size = Vector2(420, 180)
		pv.design = CellDesign.from_dict(rec.get("design", {}))
		info.add_child(pv)
		_label(info, str(rec.get("name", "?")), 24, Color.html(str(rec.get("color", "55ddcc"))))
		var a_name := str(PartDB.ARCHETYPES.get(str(rec.get("arch", "")), {}).get("name", "?"))
		_label(info, "%s · Generation %d · BSL-%d" % [a_name, int(rec.get("gen", 1)), int(rec.get("bsl", 1))], 15, Color(0.75, 0.85, 0.95))
		_label(info, "%s · %d Räume · %d Kills" % ["Aufgestiegen ★" if rec.get("won", false) else "Zerfallen", int(rec.get("rooms", 0)), int(rec.get("kills", 0))], 15, Color(1.0, 0.85, 0.4) if rec.get("won", false) else Color(0.85, 0.7, 0.75))
		if str(rec.get("weak", "")) != "" and Run.WEAKNESSES.has(str(rec["weak"])):
			_label(info, "Erbschwäche: " + str(Run.WEAKNESSES[str(rec["weak"])]["name"]), 14, Color(1.0, 0.55, 0.5))
		var h := Run.best_heirloom(rec.get("design", {}), str(rec.get("arch", "")))
		if not h.is_empty():
			_label(info, "Erbstück: %s (%s)" % [PartDB.PARTS[str(h["id"])]["name"], PartDB.RARITY_NAMES[maxi(0, int(h.get("rarity", 0)) - 1)]], 14, Color(1.0, 0.85, 0.5))
		var aid := str(rec.get("arch", ""))
		if PartDB.ARCHETYPES.has(aid) and bool(PartDB.ARCHETYPES[aid].get("playable", false)) and Meta.arch_unlocked(aid):
			_btn(info, "Als Nachfahre starten", start_descendant.bind(rec), 46.0)
		var cbtn := _btn(info, "Zellcode kopieren", func(): pass, 38.0)
		var code := Meta.encode_design(rec.get("design", {}))
		cbtn.pressed.connect(func():
			DisplayServer.clipboard_set(code)
			cbtn.text = "Kopiert!"))
	var recs: Array = Meta.data.get("lineage", [])
	if not recs.is_empty():
		tree.select(int(recs[recs.size() - 1]["id"]))
	var back := _btn(outer, "Zurück", show_main_menu)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size = Vector2(220, 44)


func _enter_room(info: Dictionary) -> void:
	if arena != null and is_instance_valid(arena):
		arena.queue_free()
	Run.current = info
	Run.update_pressure()
	if not Run.pressure.is_empty():
		Meta.add_note("pressure")
	Engine.time_scale = 1.0
	Sfx.set_medium(info["biome"])
	Sfx.music_mute = info["type"] == "immun"
	match info["type"]:
		"hub", "treasure":
			Sfx.set_intensity(0.1)
		"boss", "elite":
			Sfx.set_intensity(1.0)
		_:
			Sfx.set_intensity(0.7)
	arena = Arena.new()
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(arena)
	hud.arena = arena
	hud.visible = true
	arena.setup(self, info)
	# Hineinzoomen: das Mikroskop wird scharfgestellt
	arena.camera.zoom = Vector2(2.6, 2.6)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(arena.camera, "zoom", Vector2(1.0, 1.0), 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(fade, "color:a", 0.0, 0.6)


## Zurück an den Labortisch: herauszoomen, dann die nächsten Proben zeigen.
func open_lab_table(exits: Array) -> void:
	if transitioning or arena == null:
		return
	transitioning = true
	Engine.time_scale = 1.0
	Sfx.set_medium("lab")
	Sfx.set_intensity(0.0)
	if arena.player != null and is_instance_valid(arena.player):
		Run.hp = arena.player.hp
	arena.ended = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(arena.camera, "zoom", Vector2(0.3, 0.3), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(fade, "color:a", 1.0, 0.7)
	tw.chain().tween_callback(_show_lab.bind(exits))


func _show_lab(exits: Array) -> void:
	_end_arena()
	_clear_ui()
	lab = LabTable.new()
	lab.theme = ui_theme
	ui_layer.add_child(lab)
	lab.setup(self, exits)
	# Speicherpunkt: zwischen zwei Proben lässt sich der Lauf später fortsetzen
	Run.save_run(exits)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.45)
	transitioning = false


func on_sample_chosen(info: Dictionary) -> void:
	if info["type"] == "victory":
		on_victory()
		return
	var bgc: Color = PartDB.BIOMES[info["biome"]]["bg"]
	fade.color = Color(bgc.r, bgc.g, bgc.b, 1.0)
	_clear_ui()
	_enter_room(info)


func open_editor() -> void:
	if editor != null:
		return
	get_tree().paused = true
	var fixed: int = Run.design.repair_all()
	if fixed > 0 and arena != null and arena.player != null and is_instance_valid(arena.player):
		arena.player.part_hp.clear()
		arena.player.refresh_stats()
	editor = CellEditor.new()
	editor.theme = ui_theme
	ui_layer.add_child(editor)
	editor.setup(self, _on_editor_closed)


func open_recycler() -> void:
	if editor != null or recycler != null:
		return
	get_tree().paused = true
	recycler = Recycler.new()
	recycler.theme = ui_theme
	ui_layer.add_child(recycler)
	recycler.setup(_on_recycler_closed)


func _on_recycler_closed() -> void:
	if recycler != null:
		recycler.queue_free()
	recycler = null
	get_tree().paused = false


func _on_editor_closed() -> void:
	if editor != null:
		editor.queue_free()
	editor = null
	get_tree().paused = false
	if arena != null:
		arena.on_design_changed()


func _show_pause() -> void:
	get_tree().paused = true
	var root := _root()
	pause_box = root
	var bgc := ColorRect.new()
	bgc.color = Color(0, 0, 0, 0.5)
	bgc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bgc)
	var vb := _center_panel(root, 420.0)
	_label(vb, "Pause", 40, Color(0.45, 1.0, 0.9))
	_btn(vb, "Weiter", _hide_pause)
	var mb := _btn(vb, "Musik: " + ("an" if Sfx.music_on else "aus"), func(): pass)
	mb.pressed.connect(func(): mb.text = "Musik: " + ("an" if Sfx.toggle_music() else "aus"))
	var sb := _btn(vb, "Soundeffekte: " + ("an" if Sfx.sfx_on else "aus"), func(): pass)
	sb.pressed.connect(func(): sb.text = "Soundeffekte: " + ("an" if Sfx.toggle_sfx() else "aus"))
	if Run.has_save():
		var qb := _btn(vb, "Speichern & Hauptmenü", func():
			_hide_pause()
			Run.active = false
			show_main_menu())
		qb.tooltip_text = "Weiter geht es später am letzten Labortisch (die laufende Probe zählt nicht)."
	_btn(vb, "Lauf aufgeben", func():
		_hide_pause()
		on_player_died())


# ------------------------------------------------------------------ Mitose-Stufen

func show_mitosis() -> void:
	get_tree().paused = true
	mitosis_cards = Run.mitosis_choices()
	var root := _root()
	mitosis_box = root
	var bgc := ColorRect.new()
	bgc.color = Color(0.0, 0.03, 0.04, 0.6)
	bgc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bgc)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	cc.add_child(vb)
	_label(vb, "Mitose · Stufe %d" % Run.mito_level, 38, Color(0.5, 1.0, 0.8))
	_label(vb, "Deine Zelle teilt sich und behält das Beste. Wähle eine Entwicklung [1–3].", 17, Color(0.75, 0.9, 1.0))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	vb.add_child(hb)
	for i in mitosis_cards.size():
		var c: Dictionary = mitosis_cards[i]
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(300, 230)
		hb.add_child(panel)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 10)
		panel.add_child(cv)
		_label(cv, "[%d]" % (i + 1), 14, Color(0.6, 0.7, 0.8))
		_label(cv, c["title"], 26, c["col"])
		var dl := _label(cv, c["desc"], 16, Color(0.8, 0.88, 0.95))
		dl.custom_minimum_size = Vector2(270, 70)
		if c["id"] == "attr":
			_label(cv, "Aktuell: %d" % int(Run.attr[c["attr"]]), 14, Color(0.6, 0.75, 0.85))
		_btn(cv, "Wählen", _pick_mitosis.bind(i))
	var line := "Angriff %d · Stoffwechsel %d · Membran %d" % [int(Run.attr["atk"]), int(Run.attr["met"]), int(Run.attr["mem"])]
	_label(vb, line, 15, Color(0.65, 0.8, 0.9))
	if Run.autopilot:
		_pick_mitosis.call_deferred(0)


func _pick_mitosis(i: int) -> void:
	if mitosis_box == null or i < 0 or i >= mitosis_cards.size():
		return
	var c: Dictionary = mitosis_cards[i]
	var msg: String = Run.apply_mitosis(c)
	if arena != null and is_instance_valid(arena) and arena.player != null and is_instance_valid(arena.player):
		var p = arena.player
		if c["id"] == "rest":
			p.part_hp.clear()
		p.refresh_stats()
		if c["id"] == "rest":
			p.heal(p.max_hp * 0.4)
		if c["id"] == "attr" and c["attr"] == "mem":
			p.heal(8.0)
		if c["id"] in ["colony", "multicell"]:
			Meta.add_note(c["id"])
			if c["id"] == "multicell":
				for cc in arena.cells.duplicate():
					if cc.is_colony:
						cc.die(null)
			arena.call_deferred("spawn_colony")
		arena.fx.ring(p.global_position, p.radius * 3.0, PartDraw.glow(c["col"], 2.0), 0.6)
	hud.toast(msg, c["col"])
	mitosis_box.queue_free()
	mitosis_box = null
	get_tree().paused = false


func _hide_pause() -> void:
	if pause_box != null:
		pause_box.queue_free()
	pause_box = null
	get_tree().paused = false


func on_player_died() -> void:
	if not Run.active:
		return
	var design: CellDesign = Run.design
	Run.end_run(false)
	Meta.add_note("death")
	_show_end(false, design, Run.dna)


## Durch den Riss im Objektträger: hinein in die Gefäßgabel des Endbosses.
func enter_immune() -> void:
	if transitioning or arena == null:
		return
	transitioning = true
	if arena.player != null and is_instance_valid(arena.player):
		Run.hp = arena.player.hp
	var tw := create_tween()
	fade.color = Color(0.0, 0.0, 0.0, fade.color.a)
	tw.tween_property(fade, "color:a", 1.0, 0.9)
	tw.tween_interval(1.0)
	tw.tween_callback(func():
		transitioning = false
		_enter_room({"type": "immun", "biome": "gefaess", "segment": 4, "room_index": 0}))


## Durch den Auslauf entkommen: das Mikroskop fährt ein letztes Mal scharf.
func immune_escaped() -> void:
	if transitioning:
		return
	transitioning = true
	Sfx.music_mute = true
	if arena != null:
		arena.ended = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(arena.camera, "zoom", Vector2(0.5, 0.5), 2.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	fade.color = Color(0.0, 0.0, 0.0, 0.0)
	tw.tween_property(fade, "color:a", 1.0, 2.0)
	tw.chain().tween_callback(_final_focus)


func _final_focus() -> void:
	_end_arena()
	_clear_ui()
	var ff := FinalFocus.new()
	ui_layer.add_child(ff)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.8)
	tw.tween_interval(4.2)
	tw.tween_property(fade, "color:a", 1.0, 0.8)
	tw.tween_callback(func():
		ff.queue_free()
		transitioning = false
		on_victory()
		create_tween().tween_property(fade, "color:a", 0.0, 0.5))


## Leere Petrischale unter dem Mikroskop, die langsam scharf wird.
class FinalFocus extends Control:
	var t := 0.0

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var vs := get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0.01, 0.015, 0.02))
		var c := vs * 0.5
		var r: float = vs.y * 0.36
		var blur: float = 1.0 - clampf((t - 0.6) / 2.6, 0.0, 1.0)
		blur = blur * blur
		# Lichtfleck des Okulars
		Vis.blob(self, c, r * 1.6, Color(0.1, 0.25, 0.27, 0.6))
		# Glasrand: unscharf = viele breite, blasse Ringe; scharf = ein klarer Ring
		for k in 6:
			var off: float = (k - 2.5) * 9.0 * blur
			draw_arc(c, r + off, 0, TAU, 128, Color(0.75, 0.9, 0.95, 0.1 + 0.5 * (1.0 - blur) / (1.0 + absf(off) * 0.2)), 2.0 + blur * 10.0, true)
		draw_arc(c, r + 18.0, PI * 1.08, PI * 1.42, 40, Color(1.0, 1.0, 1.0, 0.35 * (1.0 - blur)), 4.0, true)
		draw_circle(c, r - 4.0, Color(0.05, 0.16, 0.18, 0.55))
		var a: float = clampf((t - 3.2) / 1.0, 0.0, 1.0)
		var f: Font = ThemeDB.fallback_font
		var s := "Die Petrischale ist leer."
		var w: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		draw_string(f, Vector2(c.x - w * 0.5, c.y + r + 60.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.85, 0.95, 1.0, a))


func on_victory() -> void:
	var design: CellDesign = Run.design
	Run.end_run(true)
	_show_end(true, design, Run.dna)


func _show_end(victory: bool, design: CellDesign, dna: int) -> void:
	Sfx.music_mute = false
	_end_arena()
	_clear_ui()
	fade.color = Color(0.01, 0.02, 0.03, 0.0)
	_show_backdrop("kern" if victory else "blut")
	var root := _root()
	var vb := _center_panel(root, 620.0)
	_label(vb, "AUFSTIEG!" if victory else "Deine Zelle ist zerfallen", 44, Color(1.0, 0.85, 0.4) if victory else Color(1.0, 0.5, 0.5))
	var pv := CellPreview.new()
	pv.custom_minimum_size = Vector2(300, 240)
	pv.design = design
	vb.add_child(pv)
	_label(vb, design.cell_name, 24, design.color)
	_label(vb, "Räume: %d   ·   Kills: %d   ·   Teile: %d" % [Run.rooms_cleared, Run.kills, design.count_parts()], 18)
	_label(vb, "+%d DNA ins Laborjournal übertragen (gesamt: %d)" % [dna, Meta.dna()], 18, Color(0.55, 0.8, 1.0))
	if Run.capsule_found > 0:
		_label(vb, "Davon %d DNA aus einer geborgenen Sporenkapsel" % Run.capsule_found, 15, Color(0.6, 0.85, 1.0))
	if not victory and Run.capsule_dna > 0:
		_label(vb, "Sporenkapsel mit %d DNA in Probe %d (Medium %d) zurückgelassen – im nächsten Lauf bergen!" % [Run.capsule_dna, int(Run.current.get("room_index", 0)) + 1, int(Run.current.get("segment", 0)) + 1], 15, Color(0.6, 0.85, 1.0))
	if victory:
		_label(vb, "Deine Zelle ist jetzt ein Champion und wird künftigen Zellen als Boss begegnen.", 16, Color(1.0, 0.85, 0.5))
	else:
		_label(vb, "Deine Zelle wurde im Kryo-Archiv eingefroren. Sie wird dir als Gegner wieder begegnen …", 16, Color(0.8, 0.65, 1.0))
	var rec = Meta.lineage_get(Run.lineage_id)
	if rec != null and bool(PartDB.ARCHETYPES[Run.arch].get("playable", false)):
		_btn(vb, "Als Nachfahre weiterspielen", start_descendant.bind(rec), 52.0)
	_btn(vb, "Neuer Lauf", show_start_select, 52.0)
	_btn(vb, "Stammbaum", show_lineage)
	_btn(vb, "Laborjournal", show_genlab)
	_btn(vb, "Hauptmenü", show_main_menu)
