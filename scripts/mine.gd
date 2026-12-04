class_name Mine
extends Node2D
## Zellmine: wird scharf, explodiert bei Annäherung oder nach Ablauf der Zeit.

var arena = null
var src = null
var team := 1
var dmg := 12.0
var t := 0.0
var life := 7.0
var col := Color(1.0, 0.45, 0.3)
const ARM := 0.8
const TRIGGER := 48.0
const BLAST := 85.0


func _physics_process(delta: float) -> void:
	if t < ARM and t + delta >= ARM:
		Sfx.play("mine", -8.0)
	t += delta
	if t >= ARM:
		var boom := t >= life
		if not boom:
			for h in arena.hostiles_of(team):
				if h.global_position.distance_to(global_position) < TRIGGER + h.radius:
					boom = true
					break
		if boom:
			var s = src if (src != null and is_instance_valid(src) and not src.dead) else null
			arena.explosion(global_position, BLAST, dmg, team, s)
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	var armed: bool = t >= ARM
	var blink: float = 0.5 + 0.5 * sin(t * (14.0 if t > life - 1.5 else 6.0))
	draw_circle(Vector2.ZERO, 9.0, Color(col.r * 0.4, col.g * 0.3, col.b * 0.3, 0.9))
	draw_circle(Vector2.ZERO, 5.0, PartDraw.glow(col, 1.0 + blink * (1.5 if armed else 0.3)))
	for k in 6:
		var u := Vector2.from_angle(k * TAU / 6.0 + t)
		draw_line(u * 9.0, u * 13.0, PartDraw.with_a(col, 0.8), 1.5, true)
	if armed:
		draw_arc(Vector2.ZERO, TRIGGER, 0.0, TAU, 32, PartDraw.with_a(col, 0.12 + blink * 0.1), 1.5, true)
