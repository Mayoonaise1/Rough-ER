class_name FormAI
extends RefCounted
## Angriffsmuster der Gegner aus dem Designpaket (Grundform / Eliteform):
## Zangengleiter / Doppelkiefer   Biss auf der Längsachse; die Elite beißt ein zweites
##                                Mal mit dem inneren Paar (t = 0,28 s).
## Stachelzyste / Kronenzyste     radiale Salve entlang der sichtbaren Stacheln; die Elite
##                                feuert danach verzögert in die Lücken.
## Perlenschnur / Gabelwurm       folgt der Spur der Spielzelle und schießt entlang dieser
##                                Spur vor; die Elite schert mit zwei Köpfen aus und kesselt ein.

var cell  # Cell
var arena
var form := ""
var elite := false
var t := 0.0
var driving := false

var state := ""  # "", "tele", "act", "rest"
var st_t := 2.0
var k := 0.0  # Fortschritt der Vorwarnung 0..1
var hit_a := false
var hit_b := false
var fired_b := false

# Spuren (Weltkoordinaten, neueste zuletzt)
var own_trail: Array = []
var player_trail: Array = []
var rec_t := 0.0
var path: Array = []  # Pfad für den Vorstoß
var path_s := 0.0
var last_fire_t := -9.0
var attacks := 0  # Zähler für Tests
var hits := 0

# Gabelwurm: zwei Köpfe in Weltkoordinaten
var heads: Array = [Vector2.ZERO, Vector2.ZERO]
var head_vel: Array = [Vector2.ZERO, Vector2.ZERO]
var head_hit: Array = [false, false]


func _init(p_cell, p_form: String, p_elite: bool) -> void:
	cell = p_cell
	arena = p_cell.arena
	form = p_form
	elite = p_elite
	st_t = randf_range(1.2, 2.4)
	if form == "perlenschnur":
		driving = true
		for i in 2:
			heads[i] = cell.global_position


func _player():
	var p = arena.player
	if p == null or not is_instance_valid(p) or p.dead:
		return null
	return p


func _hurt(p, dmg: float) -> void:
	hits += 1
	p.take_damage(dmg * float(cell.dmg_mult), cell, false, true, false, "contact")
	arena.fx.sparks(p.global_position, Color(2.0, 1.4, 0.8), 6)


## Länge R im lokalen Zeichenraum (wie FormDraw) in Weltpixeln
func unit() -> float:
	return FormDraw.unit(cell.design) * cell.scale.x


func tick(delta: float) -> void:
	t += delta
	rec_t -= delta
	if rec_t <= 0.0:
		rec_t = 0.05
		own_trail.append(cell.global_position)
		while own_trail.size() > 50:
			own_trail.pop_front()
		var p = _player()
		if p != null:
			player_trail.append(p.global_position)
			while player_trail.size() > 40:
				player_trail.pop_front()
	if cell.stun_t > 0.0:
		return
	match form:
		"zangengleiter":
			_jaw_tick(delta)
		"stachelzyste":
			_cyst_tick(delta)
			if state == "":
				cell.rotation += delta * 0.35
		"perlenschnur":
			_worm_tick(delta)


## Bewegung und Blickrichtung (ersetzt die allgemeine Gegner-KI); r = [move, aim, ...]
func steer(r: Array) -> Array:
	var p = _player()
	if p == null:
		return r
	var to: Vector2 = p.global_position - cell.global_position
	var dist: float = to.length()
	var dir: Vector2 = to / maxf(dist, 0.001)
	var move := Vector2.ZERO
	var aim: float = to.angle()
	match form:
		"zangengleiter":
			var want: float = cell.radius + unit() * 2.2 + p.radius
			if state == "tele" or state == "act":
				move = Vector2.ZERO
			elif dist > want:
				# gleitet in weichen Bögen heran
				move = dir + dir.orthogonal() * sin(t * 1.3) * 0.45
			else:
				move = dir.orthogonal() * signf(sin(t * 0.7)) * 0.5 + dir * 0.2
		"stachelzyste":
			aim = cell.rotation
			if state == "":
				if dist > 380.0:
					move = dir * 0.7
				elif dist < 230.0:
					move = -dir * 0.7
				else:
					move = dir.orthogonal() * 0.35
		_:
			aim = cell.rotation
	return [move.limit_length(1.0), aim, false, false, false]


func draw_opts(opts: Dictionary) -> void:
	opts["state"] = state
	opts["k"] = k
	opts["st_t"] = st_t
	opts["fired_b"] = fired_b
	opts["since"] = t - last_fire_t
	if form == "perlenschnur":
		var loc: Array = []
		for w in own_trail:
			loc.append(cell.to_local(w))
		opts["trail"] = loc
		opts["heads"] = [cell.to_local(heads[0]), cell.to_local(heads[1])]


# ------------------------------------------------------------------ Zangengleiter / Doppelkiefer

func _jaw_tick(delta: float) -> void:
	var p = _player()
	match state:
		"":
			st_t -= delta
			if st_t <= 0.0 and p != null and p.global_position.distance_to(cell.global_position) < cell.radius + unit() * 4.0 + p.radius:
				state = "tele"
				k = 0.0
		"tele":
			k += delta / (0.35 if elite else 0.32)
			cell.vel *= exp(-8.0 * delta)
			if k >= 1.0:
				state = "act"
				attacks += 1
				st_t = 0.0
				hit_a = false
				hit_b = false
				fired_b = false
		"act":
			st_t += delta
			if p != null and not hit_a and st_t >= 0.09:
				hit_a = true
				if _in_jaw(p, unit() * (2.8 if elite else 2.3)):
					_hurt(p, 12.0)
					p.slow_t = maxf(p.slow_t, 0.35)
			if elite and st_t >= 0.37 and not fired_b:
				fired_b = true
				if p != null and _in_jaw(p, unit() * 1.3):
					_hurt(p, 9.0)
			if st_t >= (0.75 if elite else 0.5):
				state = ""
				st_t = randf_range(1.4, 2.0)


func _in_jaw(p, reach: float) -> bool:
	var fwd := Vector2.from_angle(cell.rotation)
	var to: Vector2 = p.global_position - cell.global_position
	var along: float = to.dot(fwd)
	var lat: float = absf(to.cross(fwd))
	return along > 0.0 and along < cell.radius + reach + p.radius and lat < unit() * 1.6 + p.radius


# ------------------------------------------------------------------ Stachelzyste / Kronenzyste

func _cyst_tick(delta: float) -> void:
	match state:
		"":
			st_t -= delta
			if st_t <= 0.0 and _player() != null:
				state = "tele"
				k = 0.0
		"tele":
			k += delta / (0.4 if elite else 0.3)
			if k >= 1.0:
				state = "act"
				st_t = 0.0
				fired_b = false
				var n := 6 if elite else 8
				last_fire_t = t
				_volley(n, 0.0)
		"act":
			st_t += delta
			if elite and not fired_b and st_t >= 0.32:
				fired_b = true
				_volley(6, PI / 6.0)
			if st_t >= (0.6 if elite else 0.3):
				state = ""
				st_t = randf_range(2.2, 3.0)


func _volley(n: int, off: float) -> void:
	var w := {"speed": 260.0, "dmg": 8.0 * float(cell.dmg_mult), "life": 2.4, "size": 6.0, "id": "spore"}
	var col := Color(1.6, 0.8, 1.3) if elite else Color(1.2, 0.85, 1.6)
	for i in n:
		var a: float = cell.rotation + off + TAU * i / n
		var pr = arena.spawn_projectile(cell, cell.global_position + Vector2.from_angle(a) * cell.radius, Vector2.from_angle(a), w)
		pr.vel = Vector2.from_angle(a) * float(w["speed"])
		pr.col = col
	arena.fx.ring(cell.global_position, cell.radius * 1.4, col, 0.25)


# ------------------------------------------------------------------ Perlenschnur / Gabelwurm

func _worm_tick(delta: float) -> void:
	var p = _player()
	match state:
		"":
			st_t -= delta
			if st_t <= 0.0 and p != null and player_trail.size() > 8:
				state = "tele"
				k = 0.0
		"tele":
			k += delta / (0.45 if elite else 0.32)
			if k >= 1.0:
				state = "act"
				st_t = 0.0
				path = player_trail.slice(maxi(0, player_trail.size() - 16))
				path_s = 0.0
				hit_a = false
				head_hit = [false, false]
		"act":
			st_t += delta
			if st_t >= 0.65:
				state = "rest"
				st_t = 0.5
		"rest":
			st_t -= delta
			if st_t <= 0.0:
				state = ""
				st_t = randf_range(1.8, 2.6)
	# Köpfe des Gabelwurms
	if elite:
		var fwd := Vector2.from_angle(cell.rotation)
		var side := fwd.orthogonal()
		for i in 2:
			var sg: float = -1.0 if i == 0 else 1.0
			var target: Vector2
			if state == "act" and p != null:
				# zwei seitlich versetzte Punkte neben der Spielzelle, dann nach innen
				var to_p: Vector2 = (p.global_position - cell.global_position).normalized()
				var lat: float = unit() * 3.2 * clampf(1.0 - (st_t - 0.35) / 0.3, 0.0, 1.0)
				target = p.global_position + to_p.orthogonal() * sg * lat
			else:
				var spread: float = lerpf(1.95, 2.85, k if state == "tele" else 0.0)
				target = cell.global_position + fwd * unit() * 4.2 + side * sg * unit() * spread
			var spd: float = 9.0 if state == "act" else 7.0
			heads[i] = (heads[i] as Vector2).lerp(target, 1.0 - exp(-spd * delta))
			if state == "act" and p != null and not bool(head_hit[i]) and (heads[i] as Vector2).distance_to(p.global_position) < unit() + p.radius:
				head_hit[i] = true
				_hurt(p, 10.0)
	elif state == "act" and p != null and not hit_a:
		var head: Vector2 = cell.global_position + Vector2.from_angle(cell.rotation) * cell.radius
		if head.distance_to(p.global_position) < unit() * 1.2 + p.radius:
			hit_a = true
			_hurt(p, 12.0)


func drive(delta: float) -> void:
	var p = _player()
	var goal: Vector2 = cell.global_position
	var spd: float = 190.0
	if state == "act" and not path.is_empty():
		# entlang der aufgezeichneten Spur der Spielzelle vorschießen
		spd = 520.0
		while path.size() > 1 and (path[0] as Vector2).distance_to(cell.global_position) < 30.0:
			path.pop_front()
		goal = path[0]
		if path.size() <= 1 and p != null:
			goal = p.global_position
	elif state == "tele":
		spd = 60.0
		if p != null:
			goal = p.global_position
	elif not player_trail.is_empty():
		# der Spur folgen, nicht direkt auf die Zelle zu
		var idx: int = maxi(0, player_trail.size() - 12)
		goal = player_trail[idx]
		if p != null and goal.distance_to(cell.global_position) < 60.0:
			goal = p.global_position
	var dir: Vector2 = goal - cell.global_position
	if dir.length() > 1.0:
		dir = dir.normalized()
	spd *= float(cell.speed_mult) * arena.temp_speed * (0.45 if cell.slow_t > 0.0 else 1.0)
	cell.vel = cell.vel.lerp(dir * spd, 1.0 - exp(-6.0 * delta))
	cell.position += cell.vel * delta
	if cell.vel.length() > 20.0:
		cell.rotation = lerp_angle(cell.rotation, cell.vel.angle(), 1.0 - exp(-8.0 * delta))
