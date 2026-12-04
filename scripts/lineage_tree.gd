class_name LineageTree
extends Control
## Stammbaum aller bisherigen Zellen: Generationen von links nach rechts, Linien zu den Vorfahren.

signal selected(rec: Dictionary)

const COL_W := 230.0
const ROW_H := 58.0
const PAD := Vector2(40, 30)

var recs: Array = []
var pos := {}  # id -> Vector2
var sel_id := 0
var hover_id := 0
var t := 0.0


func setup(p_recs: Array) -> void:
	recs = p_recs
	_layout()
	mouse_filter = Control.MOUSE_FILTER_STOP


func _layout() -> void:
	pos.clear()
	var ids := {}
	for r in recs:
		ids[int(r["id"])] = r
	var children := {}
	var roots: Array = []
	for r in recs:
		var p := int(r.get("parent", 0))
		if p > 0 and ids.has(p):
			if not children.has(p):
				children[p] = []
			children[p].append(r)
		else:
			roots.append(r)
	var row := [0]
	var max_depth := [0]
	var visit := func(self_ref: Callable, r: Dictionary, depth: int) -> void:
		pos[int(r["id"])] = PAD + Vector2(depth * COL_W + 20.0, row[0] * ROW_H + 24.0)
		max_depth[0] = maxi(max_depth[0], depth)
		var ch: Array = children.get(int(r["id"]), [])
		if ch.is_empty():
			row[0] += 1
		for c in ch:
			self_ref.call(self_ref, c, depth + 1)
	for r in roots:
		visit.call(visit, r, 0)
	custom_minimum_size = Vector2(PAD.x * 2.0 + (max_depth[0] + 1) * COL_W, PAD.y * 2.0 + maxi(1, row[0]) * ROW_H)
	queue_redraw()


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _rec_at(p: Vector2) -> int:
	for id in pos:
		if (pos[id] as Vector2).distance_to(p) < 20.0:
			return int(id)
	return 0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover_id = _rec_at(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := _rec_at(event.position)
		if id > 0:
			select(id)


func select(id: int) -> void:
	sel_id = id
	for r in recs:
		if int(r["id"]) == id:
			selected.emit(r)
			Sfx.play("ui")
			return


func _draw() -> void:
	var font := ThemeDB.fallback_font
	if recs.is_empty():
		draw_string(font, PAD + Vector2(0, 30), "Noch keine Zellen. Jeder Lauf wird hier eingetragen.", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.6, 0.7, 0.8))
		return
	# Linien zu Vorfahren
	for r in recs:
		var p := int(r.get("parent", 0))
		if p > 0 and pos.has(p) and pos.has(int(r["id"])):
			var a: Vector2 = pos[p]
			var b: Vector2 = pos[int(r["id"])]
			var mid := Vector2((a.x + b.x) * 0.5, a.y)
			draw_polyline(PackedVector2Array([a, mid, Vector2(mid.x, b.y), b]), Color(0.45, 0.8, 0.7, 0.6), 2.0, true)
	for r in recs:
		var id := int(r["id"])
		if not pos.has(id):
			continue
		var c: Vector2 = pos[id]
		var col := Color.html(str(r.get("color", "55ddcc")))
		var won := bool(r.get("won", false))
		var rad := 15.0 + (2.0 if id == hover_id else 0.0)
		if id == sel_id:
			draw_circle(c, rad + 8.0, Color(0.5, 1.0, 0.9, 0.18 + sin(t * 4.0) * 0.08))
		draw_circle(c, rad, Color(col.r * 0.45, col.g * 0.45, col.b * 0.45, 0.95))
		draw_arc(c, rad, 0, TAU, 28, col.lightened(0.2), 2.5, true)
		draw_circle(c + Vector2(2, -1), rad * 0.35, col.lightened(0.4))
		if won:
			draw_arc(c, rad + 4.0, 0, TAU, 28, Color(1.0, 0.85, 0.3), 2.0, true)
		var nm := str(r.get("name", "?"))
		draw_rect(Rect2(c + Vector2(20, -17), Vector2(COL_W - 54.0, 38)), Color(0.03, 0.06, 0.08, 0.92))
		var a_name := str(PartDB.ARCHETYPES.get(str(r.get("arch", "")), {}).get("name", "?"))
		draw_string(font, c + Vector2(24, -2), nm, HORIZONTAL_ALIGNMENT_LEFT, COL_W - 50.0, 15, Color(1.0, 0.85, 0.4) if won else Color(0.85, 0.92, 1.0))
		draw_string(font, c + Vector2(24, 15), "%s · %d Räume%s" % [a_name, int(r.get("rooms", 0)), " · ★" if won else ""], HORIZONTAL_ALIGNMENT_LEFT, COL_W - 50.0, 12, Color(0.6, 0.7, 0.8))
