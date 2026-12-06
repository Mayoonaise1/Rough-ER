class_name CellEditor
extends Control
## Der Evolutions-Editor (Spore/Thrive-artig): Teile auf dem Hex-Raster anbringen, drehen,
## entfernen, spiegeln, fusionieren und die Zelle gestalten. Platzierung und Ausrichtung
## haben direkte Spielauswirkungen (Schub- und Angriffsrichtung).

const PANEL_W := 470.0
const SWATCHES := [Color(0.3, 0.85, 1.0), Color(0.4, 1.0, 0.5), Color(1.0, 0.55, 0.35), Color(1.0, 0.35, 0.6),
	Color(0.75, 0.45, 1.0), Color(1.0, 0.9, 0.35), Color(0.95, 0.95, 1.0), Color(0.2, 0.5, 1.0)]

var main = null
var on_close: Callable
var design: CellDesign
var selected := -1
var rot_offset := 0
var symmetry := true
var tab := "inv"
var fusion_sel: Array = []
var hover_inv := -1  # Inventar-Kachel unter der Maus (zeigt Details im Infofeld)
var show_recipes := false
var hover_hex := Vector2i(999, 999)
var preview_links: Array = []
var t := 0.0
var grid_center := Vector2.ZERO
var grid_scale := 2.5
var message := ""
var message_t := 0.0

var list_box: VBoxContainer
var info_label: RichTextLabel
var stats_label: RichTextLabel
var cap_label: Label
var tab_buttons := {}


func setup(p_main, p_on_close: Callable) -> void:
	main = p_main
	on_close = p_on_close
	design = Run.design
	symmetry = design.rule() != "radial"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_refresh()


# ------------------------------------------------------------------ UI-Aufbau

func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -PANEL_W
	panel.offset_right = 0.0
	panel.offset_top = 0.0
	panel.offset_bottom = 0.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.07, 0.11, 0.97)
	sb.border_color = Color(0.25, 0.85, 0.75, 0.6)
	sb.border_width_left = 2
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var title := Label.new()
	title.text = "EVOLUTION"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.45, 1.0, 0.9))
	vb.add_child(title)
	cap_label = Label.new()
	cap_label.tooltip_text = str(Run.arch_def().get("edit", ""))
	cap_label.mouse_filter = Control.MOUSE_FILTER_PASS
	cap_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap_label.custom_minimum_size = Vector2(PANEL_W - 40.0, 0)
	vb.add_child(cap_label)

	var tabs := HBoxContainer.new()
	vb.add_child(tabs)
	for tb in [["inv", "Inventar"], ["fusion", "Fusion"], ["look", "Aussehen"]]:
		var b := Button.new()
		b.text = tb[1]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_tab.bind(tb[0]))
		tabs.add_child(b)
		tab_buttons[tb[0]] = b

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 220)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list_box)

	info_label = RichTextLabel.new()
	info_label.bbcode_enabled = true
	info_label.fit_content = true
	info_label.scroll_active = false
	info_label.custom_minimum_size = Vector2(0, 90)
	vb.add_child(info_label)

	vb.add_child(HSeparator.new())
	stats_label = RichTextLabel.new()
	stats_label.add_theme_font_size_override("normal_font_size", 14)
	stats_label.bbcode_enabled = true
	stats_label.fit_content = true
	stats_label.scroll_active = false
	vb.add_child(stats_label)

	var done := Button.new()
	done.text = "Evolution abschließen  ✓"
	done.custom_minimum_size = Vector2(0, 46)
	done.pressed.connect(_close)
	vb.add_child(done)


func _set_tab(id: String) -> void:
	tab = id
	fusion_sel.clear()
	_refresh()


func _clear_list() -> void:
	for c in list_box.get_children():
		c.queue_free()


func _refresh() -> void:
	for k in tab_buttons:
		tab_buttons[k].button_pressed = (k == tab)
	cap_label.text = _cap_text()
	_clear_list()
	match tab:
		"inv":
			_build_inventory()
		"fusion":
			_build_fusion()
		"look":
			_build_look()
	_update_info()
	stats_label.text = _stats_text()
	queue_redraw()


func _cap_text() -> String:
	var sym := "an" if symmetry else "aus"
	if design.rule() == "radial":
		sym = "3-fach radial"
	return "%s · Teile: %d / %d · Biomasse: %d · Symmetrie: %s" % [Run.arch_def()["name"], design.count_parts(), Run.capacity(), Run.biomass, sym]


## Inventar als Kachelraster: Grafik und Name, Details im Infofeld beim Überfahren
func _inv_grid(sel: Array, cb: Callable) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	list_box.add_child(grid)
	for i in Run.inventory.size():
		var tile := PartTile.new().setup(Run.inventory[i])
		tile.tooltip_text = ""
		tile.button_pressed = sel.has(i)
		tile.pressed.connect(cb.bind(i))
		tile.mouse_entered.connect(func():
			hover_inv = i
			_update_info())
		tile.mouse_exited.connect(func():
			if hover_inv == i:
				hover_inv = -1
				_update_info())
		grid.add_child(tile)


func _hint(text: String, col: Color = Color(0.7, 0.8, 0.9)) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", col)
	list_box.add_child(l)


func _build_inventory() -> void:
	if Run.inventory.is_empty():
		_hint("Inventar leer – Teile gibt es im Kampf, von Elite-Gegnern, Bossen und im Brutschrank.")
	_inv_grid([selected], _on_inv_pressed)


func _on_inv_pressed(i: int) -> void:
	selected = -1 if selected == i else i
	rot_offset = 0
	_refresh()


func _build_fusion() -> void:
	_hint("Zwei Teile wählen: zwei gleiche → eine Stufe höher, passende Paare → Evolutionsteil.")
	if fusion_sel.size() == 2:
		var a: Dictionary = Run.inventory[fusion_sel[0]]
		var b: Dictionary = Run.inventory[fusion_sel[1]]
		var pv := PartDB.fusion_preview(a, b)
		_hint(pv["text"], Color(0.5, 1.0, 0.7) if pv["ok"] else Color(1.0, 0.6, 0.5))
		if pv["ok"]:
			var fb := Button.new()
			fb.text = "Fusionieren"
			fb.custom_minimum_size = Vector2(0, 40)
			fb.pressed.connect(_do_fusion)
			list_box.add_child(fb)
	_inv_grid(fusion_sel, _on_fusion_pressed)
	# Rezepte nur auf Wunsch aufklappen
	var rb := Button.new()
	rb.text = ("▾ " if show_recipes else "▸ ") + "Evolutionsrezepte"
	rb.flat = true
	rb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	rb.pressed.connect(func():
		show_recipes = not show_recipes
		_refresh())
	list_box.add_child(rb)
	if not show_recipes:
		return
	var txt := ""
	for key in PartDB.RECIPES:
		var ab: PackedStringArray = str(key).split("|")
		var res: String = PartDB.RECIPES[key]
		if not PartDB.part_fits_arch(res, Run.arch):
			continue
		if Meta.has_upgrade("recipes"):
			txt += "• %s + %s → %s\n" % [PartDB.PARTS[ab[0]]["name"], PartDB.PARTS[ab[1]]["name"], PartDB.PARTS[res]["name"]]
		else:
			txt += "• ??? + ??? → ???\n"
	if not Meta.has_upgrade("recipes"):
		txt += "(Im Laborjournal freischalten)"
	_hint(txt.strip_edges(), Color(0.6, 0.7, 0.85))


func _on_fusion_pressed(i: int) -> void:
	if fusion_sel.has(i):
		fusion_sel.erase(i)
	else:
		fusion_sel.append(i)
		if fusion_sel.size() > 2:
			fusion_sel.pop_front()
	_refresh()


func _do_fusion() -> void:
	if fusion_sel.size() != 2:
		return
	var a: Dictionary = Run.inventory[fusion_sel[0]]
	var b: Dictionary = Run.inventory[fusion_sel[1]]
	var res := PartDB.fuse(a, b, Run.rng)
	if res.is_empty():
		return
	Run.inventory.erase(a)
	Run.inventory.erase(b)
	Run.inventory.append(res)
	fusion_sel.clear()
	selected = -1
	var note := str(res.get("_note", ""))
	res.erase("_note")
	_flash("Fusion gelungen: " + PartDB.inst_title(res) + ("  ·  " + note if note != "" else ""))
	if note != "":
		print("[Fusion] ", note)
		Meta.add_note("fusion_error")
	_refresh()


func _build_look() -> void:
	_hint("Name deiner Zelle (sie lebt als Ahne oder Champion weiter):")
	var le := LineEdit.new()
	le.text = design.cell_name
	le.max_length = 28
	le.text_changed.connect(func(s): design.cell_name = s)
	list_box.add_child(le)
	_hint("Membranfarbe:")
	var grid := GridContainer.new()
	grid.columns = 8
	list_box.add_child(grid)
	for c in SWATCHES:
		var sw := Button.new()
		sw.custom_minimum_size = Vector2(40, 32)
		var st := StyleBoxFlat.new()
		st.bg_color = c
		st.set_corner_radius_all(6)
		sw.add_theme_stylebox_override("normal", st)
		sw.add_theme_stylebox_override("hover", st)
		sw.pressed.connect(func():
			design.color = c
			queue_redraw())
		grid.add_child(sw)
	var cp := ColorPickerButton.new()
	cp.color = design.color
	cp.edit_alpha = false
	cp.custom_minimum_size = Vector2(0, 32)
	cp.color_changed.connect(func(c):
		design.color = c
		queue_redraw())
	list_box.add_child(cp)
	_hint("Membranbewegung:")
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 3.0
	sl.step = 0.1
	sl.value = design.wobble
	sl.value_changed.connect(func(v): design.wobble = v)
	list_box.add_child(sl)
	if design.rule() == "radial":
		return
	var cb := CheckBox.new()
	cb.text = "Spiegelsymmetrie beim Platzieren"
	cb.button_pressed = symmetry
	cb.toggled.connect(func(on):
		symmetry = on
		cap_label.text = _cap_text())
	list_box.add_child(cb)


func _update_info() -> void:
	var txt := ""
	preview_links = []
	if hover_inv >= 0 and hover_inv < Run.inventory.size() and hover_inv != selected:
		txt = PartDB.inst_rich(Run.inventory[hover_inv])
	elif selected >= 0 and selected < Run.inventory.size():
		txt = PartDB.inst_rich(Run.inventory[selected])
		if _in_grid(hover_hex) and design.can_place_group(hover_hex):
			var tmp := design.copy()
			tmp.add_part(PartDB.make_inst(Run.inventory[selected]["id"], 0), hover_hex.x, hover_hex.y, _place_rot(hover_hex))
			var ni: int = tmp.parts.size() - 1
			for l in tmp.links():
				if int(l["src"]) == ni or int(l["dst"]) == ni:
					preview_links.append(l)
			if not preview_links.is_empty():
				txt += "\n[color=#7fffd4][b]Verbindungen hier:[/b][/color]"
				for l in preview_links:
					txt += "\n[color=#7fffd4]• %s → %s: %s[/color]" % [_pname(tmp, int(l["src"])), _pname(tmp, int(l["dst"])), l["text"]]
			var pw: float = tmp.part_power(ni)
			if pw < 1.0:
				txt += "\n[color=#ff9977]Weit vom Kern: %d %% Kraft (Zytoskelett hilft)[/color]" % int(pw * 100.0)
	else:
		var idx := design.index_at(hover_hex.x, hover_hex.y)
		if idx >= 0:
			txt = PartDB.inst_rich(design.parts[idx]["inst"]) + _link_info(idx)
		else:
			txt = "[color=#8899aa]Fahre über ein Teil oder eine Kachel, um Details zu sehen.[/color]"
	info_label.text = txt


func _pname(d: CellDesign, i: int) -> String:
	return str(PartDB.PARTS[d.parts[i]["inst"]["id"]]["name"])


func _link_info(idx: int) -> String:
	var out := ""
	if idx > 0:
		if not design.is_active(idx):
			out += "\n[color=#ff6655]Inaktiv: nicht mit dem Kern verbunden oder abgeschossen.[/color]"
		elif design.part_power(idx) < 1.0:
			out += "\n[color=#ff9977]Weit vom Kern: %d %% Kraft (Zytoskelett hilft)[/color]" % int(design.part_power(idx) * 100.0)
	for l in design.links():
		if int(l["dst"]) == idx:
			out += "\n[color=#7fffd4]← %s: %s[/color]" % [_pname(design, int(l["src"])), l["text"]]
		elif int(l["src"]) == idx:
			out += "\n[color=#9fd8ff]→ verstärkt %s: %s[/color]" % [_pname(design, int(l["dst"])), l["text"]]
	return out


func _draw_links() -> void:
	var lst: Array = design.links().duplicate()
	for l in preview_links:
		lst.append(l)
	var seen := {}
	for l in lst:
		var a := CellDesign.hex_to_px((l["a"] as Vector2i).x, (l["a"] as Vector2i).y)
		var b := CellDesign.hex_to_px((l["b"] as Vector2i).x, (l["b"] as Vector2i).y)
		var key := "%s>%s" % [l["a"], l["b"]]
		if seen.has(key):
			continue
		seen[key] = true
		var col := Color(0.5, 2.0, 1.6, 0.85)
		draw_line(a, b, PartDraw.with_a(col, 0.35), 4.5, true)
		draw_line(a, b, col, 1.6, true)
		for o in 2:
			var k: float = fposmod(t * 1.2 + a.x * 0.01 + o * 0.5, 1.0)
			draw_circle(a.lerp(b, k), 2.2, Color(1.4, 2.2, 2.0))
		draw_circle(b, 3.0, PartDraw.with_a(col, 0.6))
	for i in range(1, design.parts.size()):
		var c := CellDesign.hex_to_px(int(design.parts[i]["q"]), int(design.parts[i]["r"]))
		if not design.is_active(i):
			draw_line(c + Vector2(-5, -5), c + Vector2(5, 5), Color(1.6, 0.3, 0.3), 1.5, true)
			draw_line(c + Vector2(-5, 5), c + Vector2(5, -5), Color(1.6, 0.3, 0.3), 1.5, true)
		elif design.part_power(i) < 1.0:
			draw_arc(c, CellDesign.HEX * 0.55, 0.0, TAU * design.part_power(i), 20, Color(1.6, 0.6, 0.3, 0.7), 1.2, true)


func _stats_text() -> String:
	var s := design.get_stats()
	var fwd := design.speed_in_dir(Vector2.RIGHT)
	var back := design.speed_in_dir(Vector2.LEFT)
	var side := (design.speed_in_dir(Vector2.UP) + design.speed_in_dir(Vector2.DOWN)) * 0.5
	var hp: float = float(s["hp"]) + Run.hp_bonus()
	var txt := "[color=#88ffcc]Mitose %d · Angriff %d · Stoffwechsel %d · Membran %d[/color]" % [Run.mito_level, int(Run.attr["atk"]), int(Run.attr["met"]), int(Run.attr["mem"])]
	if CellDesign.BODIES.has(design.body):
		txt += "  [color=#c8a8ff]%s[/color]" % CellDesign.BODIES[design.body]["name"]
	txt += "\n"
	txt += "♥ %d · Panzer %d · Ausweichen %d%% · Regen %.1f/s\n" % [int(hp), int(s["armor"]), int(s["dodge"]), float(s["regen"])]
	txt += "Energie %d (+%.1f/s) · Tempo %d/%d/%d · Drehen %.1f\n" % [int(s["energy"]), float(s["energy_regen"]), int(fwd), int(side), int(back), design.turn_rate()]
	txt += "Schaden +%d%% · Angriffstempo +%d%% · Krit %d%%\n" % [int(s["dmg_pct"]), int(s["rate_pct"]), int(s["crit"])]
	var extras: Array = []
	for k in ["lifesteal", "thorns", "reflect", "kill_heal", "explode_kill", "minion_kill", "proj_bonus", "pierce_bonus", "poison_pct"]:
		if float(s[k]) > 0.0:
			extras.append("%s %s" % [PartDB._fmt(float(s[k])), PartDB.STAT_NAMES[k]])
	if not extras.is_empty():
		txt += "[color=#ffdd66]" + ", ".join(PackedStringArray(extras)) + "[/color]\n"
	var weps := {"Kontakt": 0, "LMT": 0, "RMT": 0, "Aura": 0, "Sprint": 0, "Klone": 0}
	for w in s["weapons"]:
		match w["type"]:
			"spike":
				weps["Kontakt"] += 1
			"melee", "shooter":
				weps["LMT"] += 1
			"pulse":
				weps["RMT"] += 1
			"aura":
				weps["Aura"] += 1
			"dash":
				weps["Sprint"] += 1
			"spawner":
				weps["Klone"] += 1
	var wl: Array = []
	for k in weps:
		if int(weps[k]) > 0:
			wl.append("%s ×%d" % [k, int(weps[k])])
	txt += "Waffen: " + (", ".join(PackedStringArray(wl)) if not wl.is_empty() else "keine!")
	return txt


func _flash(msg: String) -> void:
	message = msg
	message_t = 3.0


# ------------------------------------------------------------------ Eingabe

func _layout() -> void:
	var left_w: float = size.x - PANEL_W
	grid_center = Vector2(left_w * 0.5, size.y * 0.46)
	grid_scale = minf(left_w * 0.8, size.y * 0.74) / (CellDesign.HEX * sqrt(3.0) * (design.max_r() * 2 + 2))


func _to_local(screen: Vector2) -> Vector2:
	return (screen - grid_center).rotated(PI / 2.0) / grid_scale


func _in_grid(h: Vector2i) -> bool:
	return CellDesign.hex_dist(h, Vector2i.ZERO) <= design.max_r()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_layout()
		var h := CellDesign.px_to_hex(_to_local(event.position))
		if h != hover_hex:
			hover_hex = h
			_update_info()
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_click_left()
			MOUSE_BUTTON_RIGHT:
				_click_right()
			MOUSE_BUTTON_WHEEL_UP:
				rot_offset = posmod(rot_offset + 1, 6)
				queue_redraw()
			MOUSE_BUTTON_WHEEL_DOWN:
				rot_offset = posmod(rot_offset - 1, 6)
				queue_redraw()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_R:
			rot_offset = posmod(rot_offset + 1, 6)
			queue_redraw()
		KEY_S:
			if design.rule() == "radial":
				return
			symmetry = not symmetry
			_flash("Symmetrie " + ("an" if symmetry else "aus"))
			_refresh()
		KEY_ESCAPE:
			_close()
	get_viewport().set_input_as_handled()


func _find_inv(id: String) -> int:
	for i in Run.inventory.size():
		if Run.inventory[i]["id"] == id:
			return i
	return -1


func _vorschau_teil(def: Dictionary, h: Vector2i, rot: int, farbe: Color, umriss: PackedVector2Array) -> void:
	var pos := CellDesign.hex_to_px(h.x, h.y)
	var dir := CellDesign.dir_vec(rot)
	if PartDraw.is_appendage(def["cat"], def["shape"]):
		pos = PartArt.anchor(umriss, pos, dir)
		if def["shape"] == "eye":
			pos += dir * CellDesign.HEX * 0.40
	var gewebe := design.color
	gewebe.a = farbe.a
	PartArt.draw(self, def["shape"], pos, dir, farbe, t, CellDesign.HEX, 0.0, gewebe)


func _place_rot(h: Vector2i) -> int:
	return posmod(CellDesign.outward_rot(h.x, h.y) + rot_offset, 6)


func _click_left() -> void:
	var h := hover_hex
	if not _in_grid(h):
		return
	var idx := design.index_at(h.x, h.y)
	if selected >= 0 and selected < Run.inventory.size():
		if idx != -1:
			_flash("Dieses Feld ist belegt.")
			return
		_place(selected, h)
	elif idx > 0:
		# Teil aufnehmen, um es zu versetzen
		var removed := design.remove_index(idx)
		Run.inventory.append_array(removed)
		selected = Run.inventory.size() - removed.size()
		if removed.size() > 1:
			_flash("%d abgetrennte Teile ins Inventar verschoben." % (removed.size() - 1))
	_refresh()


func _click_right() -> void:
	var idx := design.index_at(hover_hex.x, hover_hex.y)
	if idx > 0:
		var removed := design.remove_index(idx)
		Run.inventory.append_array(removed)
		_refresh()
	elif selected >= 0:
		selected = -1
		_refresh()


func _place(inv_idx: int, h: Vector2i) -> void:
	if design.count_parts() >= Run.capacity():
		_flash("Kapazität erreicht! Mehr Platz durch Zellwachstum oder das Laborjournal.")
		return
	if not design.can_place_group(h):
		match design.rule():
			"radial":
				_flash("Alle drei Kapsid-Plätze müssen frei sein und an die Zelle grenzen.")
			"free":
				_flash("Hier ist kein Platz im Zellplasma.")
			_:
				_flash("Teile müssen an die Zelle angrenzen.")
		return
	var inst: Dictionary = Run.inventory[inv_idx]
	var rot := _place_rot(h)
	design.add_group(inst, h.x, h.y, rot)
	Run.inventory.remove_at(inv_idx)
	if symmetry and design.rule() != "radial":
		var mh := CellDesign.mirror_hex(h)
		if mh != h and design.can_place(mh.x, mh.y) and design.count_parts() < Run.capacity():
			var j := _find_inv(inst["id"])
			if j >= 0:
				design.add_part(Run.inventory[j], mh.x, mh.y, CellDesign.mirror_rot(rot))
				Run.inventory.remove_at(j)
	selected = _find_inv(inst["id"])
	_refresh()


func _close() -> void:
	design.mark_dirty()
	if on_close.is_valid():
		on_close.call()


# ------------------------------------------------------------------ Zeichnen

func _process(delta: float) -> void:
	t += delta
	message_t = maxf(0.0, message_t - delta)
	queue_redraw()


func _draw() -> void:
	_layout()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.06, 0.94))
	var gr: int = design.max_r()
	var grid_px: float = CellDesign.HEX * sqrt(3.0) * (gr + 0.8) * grid_scale
	for k in 5:
		draw_circle(grid_center, grid_px * (1.25 - k * 0.12), Color(0.1, 0.4, 0.45, 0.035))
	draw_set_transform(grid_center, -PI / 2.0, Vector2(grid_scale, grid_scale))
	var placing: bool = selected >= 0 and selected < Run.inventory.size()
	for q in range(-gr, gr + 1):
		for r in range(-gr, gr + 1):
			var h := Vector2i(q, r)
			if not _in_grid(h):
				continue
			var c := CellDesign.hex_to_px(q, r)
			var col := Color(0.3, 0.6, 0.7, 0.13)
			if placing and design.can_place_group(h):
				col = Color(0.3, 1.0, 0.8, 0.35 + sin(t * 4.0) * 0.1)
			if h == hover_hex:
				col = Color(1.0, 1.0, 1.0, 0.5)
			draw_polyline(PartDraw.closed(PartDraw.hexagon(c, CellDesign.HEX * 0.98)), col, 1.0, true)
	PartDraw.draw_cell(self, design, t, {"shadow": Vector2(4, -6), "arrows": true})
	_draw_links()
	if placing and _in_grid(hover_hex) and design.is_free(hover_hex.x, hover_hex.y):
		var inst: Dictionary = Run.inventory[selected]
		var def: Dictionary = PartDB.PARTS[inst["id"]]
		var ok: bool = design.can_place_group(hover_hex) and design.count_parts() < Run.capacity()
		var pc: Color = def["col"] if ok else Color(1.0, 0.3, 0.3)
		pc.a = 0.75
		var rot := _place_rot(hover_hex)
		var umriss := design.outline(t)
		_vorschau_teil(def, hover_hex, rot, pc, umriss)
		var hp := CellDesign.hex_to_px(hover_hex.x, hover_hex.y)
		var dv := CellDesign.dir_vec(rot)
		if def.has("thrust") or (def.has("weapon") and def["weapon"]["type"] == "dash"):
			PartDraw.arrow(self, hp, hp - dv * CellDesign.HEX * 1.4, Color(0.4, 0.9, 1.8), 1.6)
		elif def.has("weapon"):
			PartDraw.arrow(self, hp, hp + dv * CellDesign.HEX * 1.8, Color(1.8, 0.45, 0.4), 1.6)
		if design.rule() == "radial":
			var spots: Array = design.group_spots(hover_hex)
			for k in range(1, spots.size()):
				var sp: Vector2i = spots[k]
				var rc2: Color = def["col"]
				rc2.a = 0.35
				_vorschau_teil(def, sp, posmod(rot + k * 2, 6), rc2, umriss)
		elif symmetry:
			var mh := CellDesign.mirror_hex(hover_hex)
			if mh != hover_hex and design.can_place(mh.x, mh.y) and _find_inv_except(inst["id"], selected) >= 0:
				var mc: Color = def["col"]
				mc.a = 0.35
				_vorschau_teil(def, mh, CellDesign.mirror_rot(rot), mc, umriss)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var font := ThemeDB.fallback_font
	var top := grid_center + Vector2(0, -grid_px - 12)
	var lbl := "▲ VORNE (zeigt im Spiel zur Maus)"
	draw_string(font, top - Vector2(font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 0.5, 0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.6, 1.0, 0.9))
	_draw_speed_chart(Vector2(150, size.y - 150), 105.0)
	# Bedienung in einer Zeile unter dem Raster statt als Textblock im Panel
	var keys := "LMT setzen/aufnehmen · RMT entfernen · R/Mausrad drehen" + ("" if design.rule() == "radial" else " · S Symmetrie") + " · Pfeile: blau Schub, rot Angriff"
	var kw: float = font.get_string_size(keys, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(font, Vector2(grid_center.x - kw * 0.5, size.y - 38), keys, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 0.65, 0.75))
	if message_t > 0.0:
		var a: float = minf(1.0, message_t)
		var w: float = font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(font, Vector2(grid_center.x - w * 0.5, size.y - 66), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.9, 0.5, a))


func _find_inv_except(id: String, skip: int) -> int:
	for i in Run.inventory.size():
		if i != skip and Run.inventory[i]["id"] == id:
			return i
	return -1


## Polardiagramm: wie schnell die Zelle in jede Richtung schwimmt (vorne = oben).
func _draw_speed_chart(c: Vector2, rad: float) -> void:
	var font := ThemeDB.fallback_font
	draw_circle(c, rad + 8.0, Color(0.05, 0.1, 0.15, 0.9))
	for k in 3:
		draw_arc(c, rad * (k + 1) / 3.0, 0, TAU, 32, Color(0.3, 0.5, 0.6, 0.35), 1.0, true)
	var vmax := 0.0
	var vals: Array = []
	for i in 48:
		var u := Vector2.from_angle(TAU * i / 48.0)
		var v := design.speed_in_dir(u)
		vals.append(v)
		vmax = maxf(vmax, v)
	vmax = maxf(vmax, 300.0)
	var pts := PackedVector2Array()
	for i in 48:
		var u := Vector2.from_angle(TAU * i / 48.0)
		pts.append(c + u.rotated(-PI / 2.0) * float(vals[i]) / vmax * rad)
	draw_colored_polygon(pts, Color(0.3, 0.9, 1.0, 0.25))
	draw_polyline(PartDraw.closed(pts), Color(0.5, 1.4, 1.6), 2.0, true)
	draw_line(c, c + Vector2(0, -rad), Color(0.6, 1.0, 0.9, 0.5), 1.0)
	var l1 := "Tempo je Richtung"
	draw_string(font, c + Vector2(-font.get_string_size(l1, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x * 0.5, -rad - 16), l1, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 0.9, 1.0))
