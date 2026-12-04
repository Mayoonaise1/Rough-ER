class_name Projectile
extends Node2D

var arena = null
var owner_cell = null
var team := 0
var vel := Vector2.ZERO
var dmg := 10.0
var pierce := 0
var life := 1.0
var poison := 0.0
var slow := 0.0
var stun := 0.0
var crit := 0.0
var pull := 0.0
var homing := false
var size := 6.0
var col := Color.WHITE
var hit := {}
var t := 0.0
var reflected := false
var curve := 0.0  # Drehung der Flugbahn (rad/s), für gebogene Sporenvorhänge


func _physics_process(delta: float) -> void:
	t += delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if homing:
		var h = arena.nearest_hostile_at(team, global_position, 420.0)
		if h != null:
			var ang: float = vel.angle_to(h.global_position - global_position)
			vel = vel.rotated(clampf(ang, -5.0 * delta, 5.0 * delta))
	if curve != 0.0:
		vel = vel.rotated(curve * delta)
	position += vel * delta
	if arena.point_in_obstacle(position, size):
		arena.fx.sparks(position, col, 4)
		queue_free()
		return
	for h in arena.hostiles_of(team):
		var id: int = h.get_instance_id()
		if hit.has(id):
			continue
		if position.distance_to(h.global_position) < h.radius + size:
			if not reflected and randf() * 100.0 < float(h.stats["reflect"]):
				reflected = true
				team = h.team
				owner_cell = h
				vel = -vel
				hit.clear()
				col = Color(1.6, 1.6, 2.0)
				arena.fx.text(position, "Reflektiert!", Color(0.8, 0.9, 1.6), 13)
				return
			hit[id] = true
			var extra := {"poison": poison, "slow": slow, "stun": stun, "crit": crit, "pull": pull, "at": position, "knock": vel.normalized() * 110.0, "kind": "proj"}
			if owner_cell != null and is_instance_valid(owner_cell) and not owner_cell.dead:
				owner_cell.deal(h, dmg, extra)
			else:
				h.last_hit_pos = position
				h.take_damage(dmg, null, false, false, false, "proj")
			arena.fx.sparks(position, col, 5)
			pierce -= 1
			if pierce < 0:
				queue_free()
				return
	queue_redraw()


func _draw() -> void:
	var back := -vel.normalized() * size * 2.2
	draw_line(back, Vector2.ZERO, Color(col.r, col.g, col.b, 0.35), size * 0.9, true)
	draw_circle(Vector2.ZERO, size, Color(col.r * 0.6, col.g * 0.6, col.b * 0.6, 0.9))
	draw_circle(Vector2.ZERO, size * 0.6, PartDraw.glow(col, 1.8))
