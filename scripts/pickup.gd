class_name Pickup
extends Node2D

var arena = null
var kind := "bio"  # bio, dna, part, heal
var value := 1
var inst: Dictionary = {}
var vel := Vector2.ZERO
var t := 0.0
var col := Color.WHITE


func _physics_process(delta: float) -> void:
	t += delta
	vel = vel.lerp(Vector2.ZERO, 1.0 - exp(-3.0 * delta))
	var p = arena.player
	if p != null and is_instance_valid(p) and not p.dead and t > 0.35:
		var to: Vector2 = p.global_position - global_position
		var mag: float = 110.0 + float(p.stats["pickup"])
		if kind == "part":
			mag = 50.0 + float(p.stats["pickup"]) * 0.5
		if to.length() < mag:
			vel += to.normalized() * 1600.0 * delta
		if to.length() < p.radius + 10.0:
			arena.collect(self)
			return
	position += vel * delta
	queue_redraw()


func _draw() -> void:
	var bob: float = sin(t * 4.0) * 2.0
	match kind:
		"bio":
			draw_circle(Vector2(0, bob), 6.0, Color(0.2, 0.6, 0.2, 0.8))
			draw_circle(Vector2(0, bob), 3.5, Color(0.6, 1.8, 0.5))
		"dna":
			for i in 6:
				var y: float = -8.0 + i * 3.2
				var x: float = sin(t * 5.0 + i * 0.9) * 5.0
				draw_line(Vector2(-x, y + bob), Vector2(x, y + bob), Color(0.5, 0.8, 1.8), 1.5, true)
				draw_circle(Vector2(x, y + bob), 1.8, Color(0.6, 1.0, 2.0))
		"plasmid":
			draw_arc(Vector2(0, bob), 8.0, t * 2.0, t * 2.0 + TAU * 0.85, 18, Color(0.5, 1.8, 1.6), 2.5, true)
			draw_arc(Vector2(0, bob), 4.0, -t * 3.0, -t * 3.0 + TAU * 0.7, 12, Color(1.6, 1.8, 0.6), 1.5, true)
		"heal":
			draw_circle(Vector2(0, bob), 8.0, Color(1.0, 0.3, 0.4, 0.5))
			draw_rect(Rect2(-5, -1.5 + bob, 10, 3), Color(2, 1.6, 1.6))
			draw_rect(Rect2(-1.5, -5 + bob, 3, 10), Color(2, 1.6, 1.6))
		"part":
			var rc: Color = PartDB.rarity_color(int(inst["rarity"]))
			var pulse: float = 1.0 + sin(t * 5.0) * 0.15
			draw_circle(Vector2(0, bob), 22.0 * pulse, Color(rc.r, rc.g, rc.b, 0.12))
			draw_arc(Vector2(0, bob), 18.0, t, t + TAU * 0.75, 24, PartDraw.glow(rc, 1.8), 2.0, true)
			var def: Dictionary = PartDB.PARTS[inst["id"]]
			PartDraw.draw_part(self, def["shape"], Vector2(0, bob), Vector2.UP, def["col"], t, 11.0)
			var font := ThemeDB.fallback_font
			var label: String = def["name"]
			var sz := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
			draw_string(font, Vector2(-sz.x * 0.5, -28 + bob), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, rc)
