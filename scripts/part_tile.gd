class_name PartTile
extends Button
## Kompakte Kachel für ein Teil: Grafik, Name, Rahmen in Raritätsfarbe.
## Details stehen im Tooltip bzw. im Infofeld des Editors.

var inst: Dictionary
var t := 0.0
var picked := false


func setup(p_inst: Dictionary) -> PartTile:
	inst = p_inst
	toggle_mode = true
	custom_minimum_size = Vector2(134, 84)
	clip_text = true
	text = ""
	tooltip_text = PartDB.inst_plain(inst)
	focus_mode = Control.FOCUS_NONE
	flat = true
	return self


func _process(delta: float) -> void:
	t += delta
	if is_hovered() or button_pressed:
		queue_redraw()


func _draw() -> void:
	var def: Dictionary = PartDB.PARTS[inst["id"]]
	var rc := PartDB.rarity_color(int(inst["rarity"]))
	var r := Rect2(Vector2(3, 3), size - Vector2(6, 6))
	var on: bool = button_pressed or picked
	draw_rect(r, Color(rc.r * 0.18, rc.g * 0.18, rc.b * 0.2, 0.9 if on else 0.55))
	draw_rect(r, Color(rc.r, rc.g, rc.b, 1.0 if on else 0.55), false, 2.5 if on else 1.2)
	# Teilegrafik
	var s := CellDesign.HEX * 0.9
	var c := Vector2(size.x * 0.5, 30)
	var dir := Vector2.RIGHT
	var p := c
	if PartDraw.is_appendage(def["cat"], def["shape"]):
		p = c - Vector2(s * 1.1, 0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	PartDraw.draw_part(self, def["shape"], p, dir, def["col"], t, s, 0.0)
	# Name (eine Zeile) und Raritäts-Punkte
	var font := get_theme_default_font()
	var nm: String = def["name"]
	var fs := 13
	while fs > 9 and font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 12:
		fs -= 1
	var tw: float = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2((size.x - tw) * 0.5, size.y - 18), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.92, 0.95, 1.0))
	var n: int = int(inst["rarity"]) + 1
	for k in n:
		draw_circle(Vector2(size.x * 0.5 + (k - (n - 1) * 0.5) * 9.0, size.y - 9), 2.6, rc)
