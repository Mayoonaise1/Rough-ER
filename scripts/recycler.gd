class_name Recycler
extends Control
## Mutationsstation (Tauschprobe und Brutschrank): drei Teile aus dem Inventar
## auswählen und zu einem neuen Teil mutieren lassen.

var on_close: Callable
var sel: Array = []
var grid: GridContainer
var info: RichTextLabel
var preview: Label
var go_btn: Button
var last: Dictionary = {}
var hover := -1


func setup(p_on_close: Callable) -> void:
	on_close = p_on_close
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.03, 0.04, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 0)
	cc.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var title := Label.new()
	title.text = "MUTATIONSSTATION"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.85, 0.6, 1.0))
	vb.add_child(title)
	var sub := Label.new()
	sub.text = "Drei unbrauchbare Teile auswählen → sie mutieren zu einem neuen Teil."
	sub.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	vb.add_child(sub)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 290)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	info = RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.scroll_active = false
	info.custom_minimum_size = Vector2(0, 80)
	vb.add_child(info)
	preview = Label.new()
	preview.add_theme_font_size_override("font_size", 18)
	vb.add_child(preview)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)
	go_btn = Button.new()
	go_btn.text = "Mutieren"
	go_btn.custom_minimum_size = Vector2(0, 46)
	go_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go_btn.pressed.connect(_mutate)
	hb.add_child(go_btn)
	var close := Button.new()
	close.text = "Schließen"
	close.custom_minimum_size = Vector2(200, 46)
	close.pressed.connect(_close)
	hb.add_child(close)
	_refresh()


func _refresh() -> void:
	for c in grid.get_children():
		c.queue_free()
	for i in Run.inventory.size():
		var tile := PartTile.new().setup(Run.inventory[i])
		tile.tooltip_text = ""
		tile.button_pressed = sel.has(i)
		tile.pressed.connect(_toggle.bind(i))
		tile.mouse_entered.connect(func():
			hover = i
			_update_info())
		grid.add_child(tile)
	if Run.inventory.size() < 3:
		preview.text = "Du brauchst mindestens drei Teile im Inventar."
	else:
		var parts: Array = []
		for i in sel:
			parts.append(Run.inventory[i])
		var pv := PartDB.mutate_preview(parts)
		preview.text = ("%d / 3 gewählt" % sel.size()) if not pv["ok"] else str(pv["text"])
	preview.add_theme_color_override("font_color", Color(0.6, 1.0, 0.75) if sel.size() == 3 else Color(0.8, 0.8, 0.9))
	go_btn.disabled = sel.size() != 3
	_update_info()


func _update_info() -> void:
	if hover >= 0 and hover < Run.inventory.size():
		info.text = PartDB.inst_rich(Run.inventory[hover])
	elif not last.is_empty():
		info.text = "[color=#c8a8ff][b]Neu entstanden:[/b][/color]\n" + PartDB.inst_rich(last)
	else:
		info.text = "[color=#8899aa]Fahre über ein Teil, um Details zu sehen.[/color]"


func _toggle(i: int) -> void:
	if sel.has(i):
		sel.erase(i)
	elif sel.size() < 3:
		sel.append(i)
	_refresh()


func _mutate() -> void:
	if sel.size() != 3:
		return
	var parts: Array = []
	for i in sel:
		parts.append(Run.inventory[i])
	var res := PartDB.mutate(parts, Run.rng)
	if res.is_empty():
		return
	for p in parts:
		Run.inventory.erase(p)
	Run.inventory.append(res)
	last = res
	sel.clear()
	hover = -1
	Sfx.play("level")
	Meta.add_note("mutation_station")
	print("[Mutationsstation] ", PartDB.inst_title(res))
	_refresh()


func _close() -> void:
	if on_close.is_valid():
		on_close.call()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_close()
