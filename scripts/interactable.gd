class_name Interactable
extends Node2D
## Objekte in der Welt: Ausgänge (Strömungen), Evolutionsknoten, Shop-Blasen usw.

var kind := "portal"  # portal, evo, shop, grow, reroll, chest, mutagen, victory
var data: Dictionary = {}
var title := ""
var sub := ""
var radius := 55.0
var col := Color(0.4, 1.0, 0.9)
var price := 0
var used := false
var t := 0.0


func prompt_text() -> String:
	match kind:
		"portal":
			return "[E] Strömung folgen: %s" % title
		"victory":
			return "[E] Aufsteigen – den Lauf gewinnen"
		"evo":
			return "[E] Evolution – Zelle bearbeiten"
		"shop":
			return "[E] Kaufen: %s – %d Biomasse" % [PartDB.inst_title(data["inst"]), price]
		"grow":
			return "[E] Zellwachstum (+1 Teile-Kapazität) – %d Biomasse" % price
		"reroll":
			return "[E] Auslage neu würfeln – %d Biomasse" % price
		"chest":
			return "[E] Zyste öffnen"
		"mutagen":
			return "[E] Mutagen aufnehmen – ein Teil mutiert aufwärts"
		"capsule":
			return "[E] Sporenkapsel bergen – %d DNA" % int(data.get("dna", 0))
	return ""


func prompt_detail() -> String:
	if kind == "shop":
		return PartDB.inst_plain(data["inst"])
	return sub


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	match kind:
		"portal", "victory":
			for i in 4:
				var r: float = radius * (1.0 - i * 0.2)
				draw_arc(Vector2.ZERO, r, t * (1.5 + i), t * (1.5 + i) + TAU * 0.7, 36, PartDraw.glow(col, 1.2 + i * 0.3), 3.0, true)
			draw_circle(Vector2.ZERO, radius * 0.35, Color(col.r, col.g, col.b, 0.25))
			for i in 10:
				var a: float = t * 2.0 + i * TAU / 10.0
				var rr: float = fposmod(t * 40.0 + i * 13.0, radius)
				draw_circle(Vector2.from_angle(a) * (radius - rr), 2.0, PartDraw.glow(col, 1.5))
		"evo":
			draw_circle(Vector2.ZERO, radius, Color(0.3, 1.0, 0.8, 0.1))
			for i in 12:
				var y: float = -radius * 0.7 + i * radius * 0.13
				var x: float = sin(t * 3.0 + i * 0.7) * radius * 0.45
				draw_line(Vector2(-x, y), Vector2(x, y), Color(0.6, 1.6, 1.3, 0.8), 2.0, true)
				draw_circle(Vector2(x, y), 3.5, Color(0.5, 2.0, 1.4))
				draw_circle(Vector2(-x, y), 3.5, Color(1.6, 0.6, 1.8))
			draw_arc(Vector2.ZERO, radius, -t, -t + TAU * 0.9, 40, Color(0.5, 1.8, 1.5), 2.0, true)
		"shop":
			var inst: Dictionary = data["inst"]
			var rc: Color = PartDB.rarity_color(int(inst["rarity"]))
			draw_circle(Vector2.ZERO, radius * 0.8, Color(rc.r, rc.g, rc.b, 0.12))
			draw_arc(Vector2.ZERO, radius * 0.8, 0, TAU, 32, PartDraw.glow(rc, 1.5), 2.0, true)
			var def: Dictionary = PartDB.PARTS[inst["id"]]
			PartDraw.draw_part(self, def["shape"], Vector2(0, sin(t * 2.0) * 3.0), Vector2.UP, def["col"], t, 16.0)
		"capsule":
			var pulse2: float = 1.0 + sin(t * 2.0) * 0.06
			draw_circle(Vector2.ZERO, radius * 0.9, Color(col.r, col.g, col.b, 0.1))
			for i in 14:
				var a2: float = i * TAU / 14.0 + t * 0.3
				var d2 := Vector2.from_angle(a2)
				draw_line(d2 * radius * 0.42 * pulse2, d2 * radius * 0.62 * pulse2, PartDraw.glow(col, 1.3), 2.0, true)
			draw_circle(Vector2.ZERO, radius * 0.42 * pulse2, Color(col.r * 0.5, col.g * 0.5, col.b * 0.5, 0.9))
			draw_arc(Vector2.ZERO, radius * 0.42 * pulse2, 0, TAU, 28, PartDraw.glow(col, 1.6), 2.5, true)
			for i in 3:
				draw_circle(Vector2.from_angle(t * 1.5 + i * TAU / 3.0) * radius * 0.18, 3.5, Color(0.6, 1.2, 2.0))
		"grow", "reroll", "mutagen", "chest":
			var c := col
			var pulse: float = 1.0 + sin(t * 3.0) * 0.08
			draw_circle(Vector2.ZERO, radius * 0.75 * pulse, Color(c.r, c.g, c.b, 0.2))
			draw_circle(Vector2.ZERO, radius * 0.45 * pulse, Color(c.r, c.g, c.b, 0.6))
			draw_circle(Vector2.ZERO, radius * 0.2, PartDraw.glow(c, 2.0))
			draw_arc(Vector2.ZERO, radius * 0.75 * pulse, t, t + TAU * 0.6, 30, PartDraw.glow(c, 1.6), 2.0, true)
	var sz := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	draw_string(font, Vector2(-sz.x * 0.5, -radius - 14.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col.lightened(0.3))
	if sub != "":
		var sz2 := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		draw_string(font, Vector2(-sz2.x * 0.5, -radius + 4.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.8, 0.85, 0.9))
