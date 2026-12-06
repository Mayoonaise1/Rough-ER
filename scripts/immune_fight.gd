class_name ImmuneFight
extends Node2D
## Endboss „Die letzte Schleuse“: das Immunsystem der forschenden Person.
## Eine Gefäßgabel unter dem Riss im Objektträger: Zulauf unten, zwei Äste um eine
## Gewebezunge, oben eine Kammer mit der Schleuse zum Auslauf.
## Die Fresszelle greift mit zwei stumpfen Armen zu. Nur nach einem Fehlgriff liegt ihre
## goldene Membranfalte frei – nur dort nimmt sie Schaden.
## Phasen: 1 Der erste Griff (100–70 %), 2 Die Treibjagd (70–40 %, zwei Granulozyten),
## 3 Das Serum (40–15 %, Antikörper in zwei Wellen), 4 Die letzte Schleuse (sechs Herzschläge,
## drei Kerben). Bricht die letzte Kerbe, muss die Spielzelle selbst durch den Auslauf.

const BEAT := 1.5
const MAC_R := 165.0
const NEU_R := 30.0
const REACH := 520.0
const NOTCH_HP := 100.0
const TELE := 0.8

# Gefäßgabel als Vereinigung von Kapseln [a, b, radius]
const SEGS := [
	[Vector2(0, 1350), Vector2(0, 700), 300.0],
	[Vector2(0, 700), Vector2(-490, 330), 240.0],
	[Vector2(-490, 330), Vector2(-520, -260), 240.0],
	[Vector2(-520, -260), Vector2(-170, -640), 240.0],
	[Vector2(0, 700), Vector2(490, 330), 240.0],
	[Vector2(490, 330), Vector2(520, -260), 240.0],
	[Vector2(520, -260), Vector2(170, -640), 240.0],
	[Vector2(-170, -640), Vector2(170, -640), 300.0],
]
const OUTLET := [Vector2(0, -900), Vector2(0, -1500), 125.0]
const MOUTH := Vector2(0, -930)
const WEDGE := Vector2(0, -900)
const ASIDE := Vector2(235, -730)
const ESCAPE_Y := -1090.0
const PATH_L := [Vector2(0, 1420), Vector2(0, 700), Vector2(-490, 330), Vector2(-520, -260), Vector2(-170, -640), Vector2(0, -800)]
const PATH_R := [Vector2(0, 1420), Vector2(0, 700), Vector2(490, 330), Vector2(520, -260), Vector2(170, -640), Vector2(0, -800)]
# Ring um die Gewebezunge für den Abfänger
const NODES := {"T": Vector2(0, -600), "L": Vector2(-515, 30), "B": Vector2(0, 640), "R": Vector2(515, 30)}
const RING := ["T", "L", "B", "R"]

var arena
var t := 0.0
var stage := "intro"  # intro, fight, open, escape, done
var intro_t := 0.0
var banner_t := -1.0
var beat_t := 0.0
var beats := 0
var pulse := 0.0  # Herzschlag-Puls 0..1 (Wände, Strömung)
var surge := 0.0
var over: Node2D

# Fresszelle
var mac: Cell = null
var mac_a := 0.0  # Einblendung beim Ablösen von der Wand
var mac_rot := PI / 2.0
var phase := 1
var m_state := "crawl"  # crawl, reach, close, fold, rest, transit, wedged
var st := 0.0
var grab_dir := PI / 2.0
var tip_a := Vector2.ZERO
var tip_b := Vector2.ZERO
var arm_k := 0.0
var close_k := 0.0
var fold_dir := 0.0
var fold_open := 0.0  # Restzeit des Fensters
var fold_k := 0.0  # Sichtbarkeit 0..1
var notches: Array = []
var p4_beat := 0
var reach_at := -1.0  # Phase 4: Zeitpunkt des nächsten Zugriffs
var deflect_t := 0.0
var squeeze_warn := 0.0
var open_t := 0.0
var final_reset := 0

# Granulozyten
var neus: Array = [null, null]  # 0 Verfolger, 1 Abfänger
var neu_respawn: Array = [0.0, 0.0]
var neu_data: Array = [{}, {}]
var trail: Array = []
var trail_t := 0.0

# Serum
var serum_t := -1.0
var shadow_k := -1.0
var ys: Array = []  # Antikörper im Wasser
var stuck: Array = []  # an der Spielzelle haftende Y
var stuck_t := 0.0

# Kulisse
var rbcs: Array = []
var rbc_a := 0.0
var tissue: Array = []
var lumen: Array = []
var rng := RandomNumberGenerator.new()

# Zähler für Tests
var grabs := 0
var misses := 0
var caught := 0


func setup(p_arena) -> void:
	arena = p_arena
	rng.randomize()
	z_index = -5
	over = Node2D.new()
	over.z_index = 7
	over.draw.connect(_draw_over)
	arena.add_child(over)
	for i in 70:
		tissue.append({"p": Vector2(rng.randf_range(-1500, 1500), rng.randf_range(-1800, 1700)), "r": rng.randf_range(60, 220),
			"c": Color(0.22, 0.05, 0.08).lerp(Color(0.12, 0.04, 0.09), rng.randf())})
	for i in 40:
		var s: Array = SEGS[rng.randi() % SEGS.size()]
		var p: Vector2 = (s[0] as Vector2).lerp(s[1], rng.randf()) + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * float(s[2]) * 0.7
		lumen.append({"p": p, "r": rng.randf_range(60, 180)})
	for i in 30:
		rbcs.append(_new_rbc(rng.randf()))
	for k in 3:
		notches.append(NOTCH_HP)


func _new_rbc(s0: float) -> Dictionary:
	var path: Array = PATH_L if rng.randf() < 0.5 else PATH_R
	return {"path": path, "s": s0 * _path_len(path), "off": rng.randf_range(-0.75, 0.75), "spd": rng.randf_range(55.0, 95.0),
		"depth": rng.randf_range(0.0, 1.0), "rot": rng.randf() * TAU, "spin": rng.randf_range(-0.6, 0.6)}


# ------------------------------------------------------------------ Geometrie

static func closest_on(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.001:
		return a
	return a + ab * clampf((p - a).dot(ab) / l2, 0.0, 1.0)


func outlet_open() -> bool:
	return stage == "open" or stage == "escape" or stage == "done"


## Hält eine Zelle im Gefäß (ersetzt den runden Glasrand).
func clamp_cell(c) -> void:
	var allow: bool = c == mac or outlet_open()
	var margin: float = c.radius * 0.6
	var best := -INF
	var bcp := Vector2.ZERO
	var br := 0.0
	var segs: Array = SEGS.duplicate()
	if allow:
		segs.append(OUTLET)
	for s in segs:
		var r: float = float(s[2]) + pulse * 5.0
		var cp := closest_on(c.position, s[0], s[1])
		var v: float = r - margin - c.position.distance_to(cp)
		if v > best:
			best = v
			bcp = cp
			br = r
	if best >= 0.0:
		return
	var dir: Vector2 = c.position - bcp
	var l: float = dir.length()
	if l < 0.01:
		return
	var nrm: Vector2 = dir / l
	c.position = bcp + nrm * maxf(br - margin, 0.0)
	var vn: float = c.vel.dot(nrm)
	if vn > 0.0:
		c.vel -= nrm * vn * 1.5


func inside(p: Vector2, r: float = 0.0) -> bool:
	for s in SEGS:
		if p.distance_to(closest_on(p, s[0], s[1])) < float(s[2]) - r:
			return true
	if outlet_open() and p.distance_to(closest_on(p, OUTLET[0], OUTLET[1])) < float(OUTLET[2]) - r:
		return true
	return false


func _path_len(path: Array) -> float:
	var l := 0.0
	for i in range(1, path.size()):
		l += (path[i] as Vector2).distance_to(path[i - 1])
	return l


## Punkt und Richtung auf einem Pfad bei Bogenlänge s
func _path_at(path: Array, s: float) -> Array:
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		var l: float = a.distance_to(b)
		if s <= l or i == path.size() - 1:
			var d: Vector2 = (b - a) / maxf(l, 0.001)
			return [a + d * clampf(s, 0.0, l), d]
		s -= l
	return [path[-1], Vector2.UP]


## Halbe Breite des Gefäßes an einem Pfadpunkt (für Abstand quer zur Strömung)
func _width_at(p: Vector2) -> float:
	var best := 0.0
	for s in SEGS:
		var r: float = float(s[2])
		if p.distance_to(closest_on(p, s[0], s[1])) < r:
			best = maxf(best, r)
	return best if best > 0.0 else 200.0


# ------------------------------------------------------------------ Ablauf

func player():
	var p = arena.player
	if p == null or not is_instance_valid(p) or p.dead:
		return null
	return p


func _process(delta: float) -> void:
	t += delta
	_heart(delta)
	_tick_rbcs(delta)
	var p = player()
	if p != null:
		trail_t -= delta
		if trail_t <= 0.0:
			trail_t = 0.1
			trail.append(p.global_position)
			while trail.size() > 40:
				trail.pop_front()
	match stage:
		"intro":
			_intro(delta)
		"fight":
			_fight(delta)
		"open":
			_open(delta)
		"escape":
			_escape(delta)
	_tick_neus(delta)
	_tick_serum(delta)
	if banner_t >= 0.0:
		banner_t += delta
	fold_k = move_toward(fold_k, 1.0 if fold_open > 0.0 else 0.0, delta * 5.0)
	deflect_t = maxf(0.0, deflect_t - delta)
	queue_redraw()
	over.queue_redraw()


func _heart(delta: float) -> void:
	beat_t += delta
	pulse = maxf(0.0, pulse - delta * 2.2)
	surge = maxf(0.0, surge - delta * 1.2)
	var period: float = BEAT * (1.5 if stage == "open" else 1.0)
	if stage == "intro" and beats == 0 and beat_t < 0.8:
		return
	if beat_t >= period or (stage == "intro" and beats == 0):
		beat_t = 0.0
		beats += 1
		pulse = 1.0
		surge = 1.0
		var vol: float = -2.0
		if stage == "escape" or stage == "done":
			vol = -16.0
		Sfx.play("heart", vol, 0.02)
		_on_beat()


func _on_beat() -> void:
	if stage == "intro":
		match beats:
			2:
				var tw := create_tween()
				tw.tween_property(self, "rbc_a", 1.0, 1.2)
			3:
				_spawn_mac()
		return
	if phase == 4 and m_state == "wedged" and stage == "fight":
		p4_beat += 1
		if p4_beat > 6:
			_squeeze()
			p4_beat = 1
		if p4_beat in [1, 3, 5]:
			reach_at = t + BEAT - TELE


func _intro(delta: float) -> void:
	intro_t += delta
	if mac != null:
		mac_a = minf(1.0, mac_a + delta / 1.6)
		_crawl(delta, 110.0)
	if mac != null and intro_t > 5.6 and banner_t < 0.0:
		banner_t = 0.0
		arena.boss = mac
		Sfx.music_mute = false
		Sfx.set_intensity(1.0)
		stage = "fight"
		m_state = "crawl"
		st = 0.6


func _spawn_mac() -> void:
	var d := CellDesign.new()
	d.arch = "amoebe"
	d.init_nucleus()
	d.color = Color(0.85, 0.9, 1.0)
	d.cell_name = "Fresszelle"
	mac = Cell.new()
	mac.ext_ai = self
	arena.ents.add_child(mac)
	mac.setup(d, 1, arena, {"boss": true, "name": "Fresszelle"})
	mac.scale = Vector2.ONE * (MAC_R / maxf(d.extent(), 1.0))
	mac.radius = MAC_R
	mac.max_hp = 1700.0 * Run.bsl_hp()
	mac.hp = mac.max_hp
	mac.position = Vector2(-330, -800)
	mac.z_index = 6
	arena.cells.append(mac)
	mac_rot = (Vector2(0, 600) - mac.position).angle()
	arena.fx.ring(mac.position, MAC_R * 1.4, Color(1.2, 1.3, 1.5, 0.6), 1.0)


func _spawn_neu(i: int) -> void:
	var d := CellDesign.new()
	d.arch = "amoebe"
	d.init_nucleus()
	d.color = Color(0.7, 0.8, 0.95)
	var c := Cell.new()
	c.ext_ai = self
	arena.ents.add_child(c)
	var nm: String = "Granulozyt (Verfolger)" if i == 0 else "Granulozyt (Abfänger)"
	c.setup(d, 1, arena, {"name": nm, "spawn_delay": 0.6})
	c.scale = Vector2.ONE * (NEU_R / maxf(d.extent(), 1.0))
	c.radius = NEU_R
	c.max_hp = 140.0 * Run.bsl_hp()
	c.hp = c.max_hp
	# aus den beiden Gefäßästen
	c.position = Vector2(-520 if i == 0 else 520, -150)
	c.z_index = 6
	arena.cells.append(c)
	neus[i] = c
	neu_data[i] = {"st": "", "k": 0.0, "cd": rng.randf_range(2.0, 3.0), "hit_cd": 0.0, "lunge_t": 0.0, "dir": Vector2.ZERO,
		"route": [], "hold": 0.0}
	arena.fx.ring(c.position, 60.0, Color(0.9, 0.7, 1.6), 0.5)


func _remove_neu(i: int, eaten: bool) -> void:
	var c = neus[i]
	neus[i] = null
	neu_respawn[i] = 7.0
	if c == null or not is_instance_valid(c):
		return
	if eaten:
		arena.fx.burst(c.global_position, Color(0.8, 0.7, 1.0), c.radius)
		arena.cells.erase(c)
		c.dead = true
		c.queue_free()


func _set_phase(n: int) -> void:
	if n <= phase:
		return
	phase = n
	arena.add_shake(8.0)
	match n:
		2:
			arena.main.hud.toast("Die Treibjagd: zwei Granulozyten kommen aus den Gefäßästen.", Color(0.85, 0.7, 1.0))
			_spawn_neu(0)
			_spawn_neu(1)
		3:
			arena.main.hud.toast("Ein Schatten über dem Okular … ein Kolben klickt.", Color(1.0, 0.85, 0.45))
			serum_t = 0.5
		4:
			arena.main.hud.toast("Die Fresszelle verkeilt sich im Auslauf. Sechs Herzschläge.", Color(1.0, 0.8, 0.4))
			m_state = "transit"
			fold_open = 0.0
			arm_k = 0.0
			serum_t = -1.0


func _fight(delta: float) -> void:
	if mac == null or not is_instance_valid(mac):
		return
	_mac_poison(delta)
	var r: float = mac.hp / mac.max_hp
	if phase == 1 and r < 0.7:
		_set_phase(2)
	elif phase == 2 and r < 0.4:
		_set_phase(3)
	if phase == 4:
		_phase4(delta)
		return
	var p = player()
	st -= delta
	match m_state:
		"crawl", "rest":
			if p != null:
				_crawl(delta, 145.0 if phase == 1 else 165.0)
				mac_rot = lerp_angle(mac_rot, (p.global_position - mac.position).angle(), 1.0 - exp(-2.5 * delta))
			if st <= 0.0 and p != null and p.global_position.distance_to(mac.position) < REACH + 120.0:
				_start_reach(p)
		"reach":
			_reach_tick(delta, p)
		"close":
			_close_tick(delta)
		"fold":
			fold_open -= delta
			arm_k = maxf(0.0, arm_k - delta * 2.5)
			if fold_open <= 0.0:
				fold_open = 0.0
				m_state = "rest"
				st = 0.5


func _crawl(delta: float, spd: float) -> void:
	var p = player()
	if p == null:
		return
	var to: Vector2 = p.global_position - mac.position
	var want: float = MAC_R + p.radius + 150.0
	var v := Vector2.ZERO
	if to.length() > want:
		v = to.normalized() * spd
	mac.vel = mac.vel.lerp(v, 1.0 - exp(-3.0 * delta))
	mac.position += mac.vel * delta


func _start_reach(p) -> void:
	m_state = "reach"
	st = TELE
	grabs += 1
	arm_k = 0.0
	close_k = 0.0
	var to: Vector2 = p.global_position - mac.position
	grab_dir = to.angle()
	tip_a = mac.position + to.limit_length(REACH)
	tip_b = tip_a + (p.vel * 0.6).limit_length(160.0)
	tip_b = mac.position + (tip_b - mac.position).limit_length(REACH)
	Sfx.play("engulf", -6.0, 0.05)


func _reach_tick(delta: float, p) -> void:
	var k: float = 1.0 - st / TELE
	arm_k = minf(1.0, arm_k + delta / (TELE * 0.6))
	mac_rot = lerp_angle(mac_rot, grab_dir, 1.0 - exp(-6.0 * delta))
	# der zweite Arm folgt frühen Ausweichbewegungen
	if p != null and k < 0.6:
		var lead: Vector2 = p.global_position + (p.vel * 0.35).limit_length(140.0)
		tip_b = tip_b.lerp(mac.position + (lead - mac.position).limit_length(REACH), 1.0 - exp(-5.0 * delta))
	close_k = clampf((k - 0.75) / 0.25, 0.0, 1.0)
	mac.vel *= exp(-6.0 * delta)
	if st <= 0.0:
		_do_close()


func _close_tick(delta: float) -> void:
	close_k = 1.0
	if st <= 0.0:
		m_state = "rest"
		st = 1.0


## Die Arme schließen: Treffer, Fang des Verfolgers oder Fehlgriff (Falte öffnet sich).
func _do_close() -> void:
	close_k = 1.0
	var mid: Vector2 = (tip_a + tip_b) * 0.5
	var p = player()
	var hit := false
	if p != null and _in_grab(p.global_position, p.radius, mid):
		hit = true
		caught += 1
		p.take_damage(p.max_hp * 0.24, mac, false, true, false, "contact")
		p.stun_t = maxf(p.stun_t, 0.35)
		p.vel += (p.global_position - mac.position).normalized() * 420.0
		arena.add_shake(10.0)
	var ate := false
	for i in 2:
		var c = neus[i]
		if c != null and is_instance_valid(c) and not c.dead and _in_grab(c.global_position, c.radius, mid):
			_remove_neu(i, true)
			ate = true
	Sfx.play("bite", 2.0, 0.05)
	arena.fx.ring(mid, 70.0, Color(1.3, 1.3, 1.5, 0.7), 0.3)
	if hit:
		m_state = "close"
		st = 0.35
		return
	misses += 1
	var win: float = 1.4
	if phase == 4:
		win = 1.2
	if ate:
		win = 2.0
		arena.main.hud.toast("Die Fresszelle hat den Granulozyten erwischt! Langes Fenster.", Color(1.0, 0.85, 0.4))
	# Falte an der hinteren Flanke, auf der Seite, zu der die Spielzelle ausgebrochen ist
	var side := 1.0
	if p != null:
		var to: Vector2 = p.global_position - mac.position
		side = signf(Vector2.from_angle(grab_dir).cross(to))
		if side == 0.0:
			side = 1.0
	fold_dir = grab_dir + side * (1.2 if phase == 4 else 1.85)
	fold_open = win
	m_state = "fold"
	Sfx.play("level", -10.0, 0.0)


func _in_grab(pos: Vector2, r: float, mid: Vector2) -> bool:
	var cp := closest_on(pos, tip_a, tip_b)
	return pos.distance_to(cp) < 62.0 + r or pos.distance_to(mid) < 85.0 + r


## Gift wirkt auf die Fresszelle nur bei offener Falte.
func _mac_poison(delta: float) -> void:
	if mac.poison_t <= 0.0:
		return
	mac.poison_t -= delta
	if fold_open > 0.0:
		_apply_damage(mac.poison_dps * delta)


func _apply_damage(d: float) -> float:
	if phase == 4:
		var left := d
		for i in notches.size():
			if left <= 0.0:
				break
			if float(notches[i]) <= 0.0:
				continue
			var take: float = minf(left, float(notches[i]))
			notches[i] = float(notches[i]) - take
			left -= take
			if float(notches[i]) <= 0.0:
				_notch_broken(i)
		return 0.0
	var floor_hp: float = mac.max_hp * 0.15
	if mac.hp - d <= floor_hp:
		d = maxf(0.0, mac.hp - floor_hp)
		mac.hp -= d
		_set_phase(4)
		return 0.0
	mac.hp -= d
	return 0.0


func _notch_broken(i: int) -> void:
	Sfx.play("break", 2.0, 0.05)
	arena.add_shake(9.0)
	arena.hitstop(0.08)
	arena.fx.burst(_fold_point(), Color(2.0, 1.5, 0.5), 30.0)
	var left := 0
	for n in notches:
		if float(n) > 0.0:
			left += 1
	if left == 0:
		_start_open()
	else:
		arena.fx.text(_fold_point() + Vector2(0, -30), "Kerbe gebrochen!", Color(2.0, 1.6, 0.6), 18)


## Schadensfilter für Fresszelle und Granulozyten (von Cell.take_damage aufgerufen).
func filter_damage(c, dmg: float, src, kind: String) -> float:
	if c != mac:
		return dmg
	if stage == "open":
		# wer jetzt noch einmal zubeißt, wird eingeschlossen (Geschosse zählen nicht)
		if kind == "contact" and src == arena.player:
			_enclose()
		return 0.0
	if stage != "fight":
		return 0.0
	var hp_: Vector2
	if c.last_hit_pos != null:
		hp_ = c.last_hit_pos
	elif src != null and is_instance_valid(src) and src is Node2D:
		hp_ = src.global_position
	else:
		hp_ = mac.position + Vector2.from_angle(fold_dir) * MAC_R
	var ang: float = absf(wrapf((hp_ - mac.position).angle() - fold_dir, -PI, PI))
	if fold_open > 0.0 and ang < 0.8:
		var d: float = dmg
		if phase == 4:
			arena.fx.number(_fold_point(), d, false, false)
		_apply_damage(d)
		c.flash = 1.0
		arena.fx.sparks(_fold_point(), Color(2.0, 1.5, 0.5), 4)
		Sfx.play("hit", -6.0, 0.2)
		return 0.0
	if deflect_t <= 0.0:
		deflect_t = 0.5
		arena.fx.text(hp_, "abgeprallt", Color(0.8, 0.85, 1.0), 12)
	arena.fx.sparks(hp_, Color(0.9, 0.95, 1.2), 2)
	return 0.0


func _fold_point() -> Vector2:
	if mac == null:
		return Vector2.ZERO
	return mac.position + Vector2.from_angle(fold_dir) * MAC_R * 0.95


# ------------------------------------------------------------------ Phase 4

func _phase4(delta: float) -> void:
	var p = player()
	match m_state:
		"transit":
			var to: Vector2 = WEDGE - mac.position
			mac.position += to.limit_length(280.0 * delta)
			mac_rot = lerp_angle(mac_rot, PI / 2.0, 1.0 - exp(-3.0 * delta))
			fold_open = 0.0
			if to.length() < 4.0:
				m_state = "wedged"
				p4_beat = 0
				reach_at = -1.0
				arena.add_shake(12.0)
				Sfx.play("boom", -4.0)
		"wedged":
			mac.position = WEDGE + Vector2(sin(t * 7.0), 0) * 2.0
			mac.vel = Vector2.ZERO
			if fold_open > 0.0:
				fold_open -= delta
				arm_k = maxf(0.0, arm_k - delta * 2.5)
			elif arm_k > 0.0 and st <= 0.0:
				arm_k = maxf(0.0, arm_k - delta * 2.5)
			mac_rot = lerp_angle(mac_rot, PI / 2.0 if p == null else clampf((p.global_position - mac.position).angle(), 0.5, PI - 0.5), 1.0 - exp(-3.0 * delta))
			if reach_at > 0.0 and t >= reach_at and p != null:
				reach_at = -1.0
				_start_reach(p)
				m_state = "w_reach"
			squeeze_warn = maxf(0.0, squeeze_warn - delta)
		"w_reach":
			mac.vel = Vector2.ZERO
			st -= delta
			_reach_tick(delta, p)
			if m_state == "fold":
				m_state = "wedged"
			elif m_state == "close":
				m_state = "wedged"
				st = 0.35
	if m_state != "w_reach":
		st -= delta


## Nach sechs Herzschlägen ohne Durchbruch presst sich die Kammer zusammen.
func _squeeze() -> void:
	var p = player()
	arena.fx.ring(Vector2(0, -640), 420.0, Color(1.6, 0.5, 0.5, 0.7), 0.6)
	arena.add_shake(10.0)
	Sfx.play("boom", -2.0)
	arena.main.hud.toast("Die Schleuse hält. Die Kammer zieht sich zusammen.", Color(1.0, 0.55, 0.5))
	if p != null and p.global_position.y < -330.0:
		p.take_damage(p.max_hp * 0.18, mac, false, false, false, "area")


func _start_open() -> void:
	stage = "open"
	open_t = BEAT * 1.6
	fold_open = 0.0
	arm_k = 0.0
	Sfx.music_mute = true
	arena.main.hud.toast("Die Arme lösen sich von der Gefäßwand …", Color(0.85, 0.95, 1.0))


func _open(delta: float) -> void:
	if mac == null:
		return
	mac.position = mac.position.lerp(ASIDE, 1.0 - exp(-4.0 * delta))
	mac_rot = lerp_angle(mac_rot, PI * 0.75, 1.0 - exp(-3.0 * delta))
	open_t -= delta
	var p = player()
	if p != null and p.global_position.y < MOUTH.y - 40.0:
		stage = "escape"
		open_t = 0.0
		arena.main.hud.toast("", Color.WHITE)
		return
	if open_t <= 0.0:
		_reclose(false)


## Die Schleuse schließt sich wieder (Zeit abgelaufen oder zugebissen).
func _reclose(bitten: bool) -> void:
	stage = "fight"
	phase = 4
	m_state = "transit"
	notches[notches.size() - 1] = NOTCH_HP * 0.5
	final_reset += 1
	Sfx.music_mute = false
	if bitten:
		arena.main.hud.toast("Eingeschlossen! Die Schleuse ist wieder zu.", Color(1.0, 0.5, 0.45))
	else:
		arena.main.hud.toast("Zu spät – die Schleuse schließt sich wieder.", Color(1.0, 0.6, 0.45))
	# die Spielzelle aus dem Auslauf zurückschieben
	var p = player()
	if p != null and p.global_position.y < -820.0:
		p.position = Vector2(p.position.x * 0.5, -760.0)


func _enclose() -> void:
	var p = player()
	if p != null:
		p.take_damage(p.max_hp * 0.3, mac, false, true, false, "contact")
		p.stun_t = maxf(p.stun_t, 0.5)
	arena.add_shake(12.0)
	_reclose(true)


func _escape(delta: float) -> void:
	open_t += delta
	if mac != null:
		mac.position = mac.position.lerp(ASIDE, 1.0 - exp(-3.0 * delta))
	var p = player()
	if p != null and p.global_position.y < ESCAPE_Y and stage == "escape":
		stage = "done"
		arena.main.immune_escaped()


# ------------------------------------------------------------------ Granulozyten

## Bewegung und Statuswerte der fremdgesteuerten Zellen (von Cell._physics_process).
func cell_tick(c, delta: float) -> void:
	if c == mac:
		mac.stun_t = 0.0
		return
	c.iframe_t = maxf(0.0, c.iframe_t - delta)
	c._statuses(delta)


func _tick_neus(delta: float) -> void:
	if phase < 2 or stage == "intro":
		return
	for i in 2:
		var c = neus[i]
		if c != null and (not is_instance_valid(c) or c.dead):
			_remove_neu(i, false)
			c = null
		if c == null:
			if stage == "fight":
				neu_respawn[i] -= delta
				if neu_respawn[i] <= 0.0:
					_spawn_neu(i)
			continue
		if c.spawn_t > 0.0:
			continue
		var d: Dictionary = neu_data[i]
		d["hit_cd"] = maxf(0.0, float(d["hit_cd"]) - delta)
		if c.stun_t > 0.0:
			c.vel *= exp(-5.0 * delta)
			c.position += c.vel * delta
			continue
		if i == 0:
			_chaser(c, d, delta)
		else:
			_interceptor(c, d, delta)
		var p = player()
		if p != null and float(d["hit_cd"]) <= 0.0 and c.global_position.distance_to(p.global_position) < c.radius + p.radius + 2.0:
			d["hit_cd"] = 0.9
			var dmg: float = (14.0 if d["st"] == "lunge" else 9.0) * Run.bsl_dmg()
			p.take_damage(dmg, c, false, true, false, "contact")
			p.vel += (p.global_position - c.global_position).normalized() * 260.0


func _chaser(c, d: Dictionary, delta: float) -> void:
	var p = player()
	if p == null:
		return
	var spd: float = 205.0 * (0.45 if c.slow_t > 0.0 else 1.0)
	match str(d["st"]):
		"":
			d["cd"] = float(d["cd"]) - delta
			# folgt der letzten Schwimmspur, nicht direkt der Zelle
			var goal: Vector2 = p.global_position
			if trail.size() > 12:
				goal = trail[trail.size() - 12]
				if goal.distance_to(c.global_position) < 50.0:
					goal = p.global_position
			_steer(c, goal, spd, delta)
			if float(d["cd"]) <= 0.0 and p.global_position.distance_to(c.global_position) < 420.0:
				_chaser_tele(d)
		"tele":
			# verdichtet den Kern vor dem Vorstoß
			d["k"] = float(d["k"]) + delta / 0.5
			c.vel *= exp(-6.0 * delta)
			c.position += c.vel * delta
			if float(d["k"]) >= 1.0:
				d["st"] = "lunge"
				d["lunge_t"] = 0.4
				d["dir"] = (p.global_position - c.global_position).normalized()
				Sfx.play("dash", -6.0)
		"lunge":
			d["lunge_t"] = float(d["lunge_t"]) - delta
			c.vel = (d["dir"] as Vector2) * 640.0
			c.position += c.vel * delta
			if float(d["lunge_t"]) <= 0.0:
				d["st"] = ""
				d["k"] = 0.0
				d["cd"] = rng.randf_range(3.0, 4.0)
	c.rotation = lerp_angle(c.rotation, c.vel.angle(), 1.0 - exp(-6.0 * delta)) if c.vel.length() > 10.0 else c.rotation


func _chaser_tele(d: Dictionary) -> void:
	if str(d["st"]) != "":
		return
	d["st"] = "tele"
	d["k"] = 0.0


func _steer(c, goal: Vector2, spd: float, delta: float) -> void:
	var dir: Vector2 = goal - c.global_position
	if dir.length() > 1.0:
		dir = dir.normalized()
	c.vel = c.vel.lerp(dir * spd, 1.0 - exp(-5.0 * delta))
	c.position += c.vel * delta


func _ring_node(p: Vector2) -> String:
	var best := "T"
	var bd := INF
	for k in NODES:
		var dd: float = p.distance_to(NODES[k])
		if dd < bd:
			bd = dd
			best = k
	return best


## Welche Gabelung die Spielzelle als Nächstes erreicht und in welchem Ast sie ist.
func _player_next() -> Array:
	var p = player()
	if p == null:
		return ["T", ""]
	var pos: Vector2 = p.global_position
	var v: Vector2 = p.vel
	if pos.y < -420.0:
		return ["L" if pos.x < 0.0 else "R", ""]
	if pos.y > 520.0:
		return ["L" if pos.x < 0.0 else "R", ""]
	var br := "L" if pos.x < 0.0 else "R"
	return ["T" if v.y < 0.0 else "B", br]


func _interceptor(c, d: Dictionary, delta: float) -> void:
	var nx: Array = _player_next()
	var target: String = nx[0]
	var avoid: String = nx[1]
	var cur := _ring_node(c.global_position)
	var spd: float = 250.0 * (0.45 if c.slow_t > 0.0 else 1.0)
	var goal: Vector2 = NODES[target]
	if cur != target:
		# außen um die Gewebezunge: den Ast der Spielzelle meiden
		var i0: int = RING.find(cur)
		var i1: int = RING.find(target)
		var cw: Array = []
		var ccw: Array = []
		var k := i0
		while k != i1:
			k = (k + 1) % RING.size()
			cw.append(RING[k])
		k = i0
		while k != i1:
			k = (k - 1 + RING.size()) % RING.size()
			ccw.append(RING[k])
		var route: Array = cw if cw.size() <= ccw.size() else ccw
		if avoid != "" and route.has(avoid) and route != ccw and not ccw.has(avoid):
			route = ccw
		elif avoid != "" and route.has(avoid) and route != cw and not cw.has(avoid):
			route = cw
		goal = NODES[route[0]]
		d["hold"] = 0.0
	else:
		d["hold"] = float(d["hold"]) + delta
	var dist: float = goal.distance_to(c.global_position)
	if cur == target and dist < 90.0:
		# bremst sichtbar an der Gabelung und hält die Stellung
		spd *= clampf(dist / 90.0, 0.15, 1.0)
	_steer(c, goal, spd, delta)
	var p = player()
	if p != null:
		c.rotation = lerp_angle(c.rotation, (p.global_position - c.global_position).angle(), 1.0 - exp(-4.0 * delta))


# ------------------------------------------------------------------ Serum

func _tick_serum(delta: float) -> void:
	if serum_t >= 0.0 and stage == "fight" and phase == 3:
		serum_t -= delta
		if serum_t <= 0.0:
			serum_t = 8.0
			shadow_k = 0.0
	if shadow_k >= 0.0:
		shadow_k += delta / 1.3
		if shadow_k >= 1.0:
			shadow_k = -1.0
			Sfx.play("click", 0.0, 0.0)
			var first := rng.randf() < 0.5
			_spawn_wave(PATH_L if first else PATH_R, 0.0)
			_spawn_wave(PATH_R if first else PATH_L, 0.9)
	var p = player()
	for y in ys.duplicate():
		if float(y["delay"]) > 0.0:
			y["delay"] = float(y["delay"]) - delta
			continue
		y["s"] = float(y["s"]) + float(y["spd"]) * delta
		y["spd"] = minf(430.0, float(y["spd"]) + delta * 260.0)
		y["rot"] = float(y["rot"]) + delta * 2.0
		var at: Array = _path_at(y["path"], float(y["s"]))
		var nrm: Vector2 = (at[1] as Vector2).orthogonal()
		y["pos"] = (at[0] as Vector2) + nrm * float(y["off"]) * _width_at(at[0]) * 0.92
		if float(y["s"]) > _path_len(y["path"]) - 20.0:
			ys.erase(y)
			continue
		if p != null and (y["pos"] as Vector2).distance_to(p.global_position) < p.radius + 10.0:
			ys.erase(y)
			_stick(p)
	if not stuck.is_empty():
		stuck_t -= delta
		if stuck_t <= 0.0:
			stuck.clear()


func _spawn_wave(path: Array, delay: float) -> void:
	for i in 11:
		ys.append({"path": path, "s": 0.0, "spd": 140.0, "delay": delay + rng.randf_range(0.0, 0.12),
			"off": lerpf(-1.0, 1.0, i / 10.0) + rng.randf_range(-0.03, 0.03), "rot": rng.randf() * TAU, "pos": path[0]})


func _stick(p) -> void:
	stuck.append(rng.randf() * TAU)
	stuck_t = 6.0
	p.take_damage(4.0 * Run.bsl_dmg(), null, false, false, true, "proj")
	Sfx.play("pickup", -6.0, 0.1)
	if stuck.size() >= 3:
		p.slow_t = maxf(p.slow_t, 1.3)
		stuck_t = 1.3
		arena.fx.text(p.global_position + Vector2(0, -50), "Antikörper!", Color(2.0, 1.6, 0.6), 16)
		var c = neus[0]
		if c != null and is_instance_valid(c) and not c.dead:
			_chaser_tele(neu_data[0])


# ------------------------------------------------------------------ Kulisse

func _tick_rbcs(delta: float) -> void:
	for i in rbcs.size():
		var b: Dictionary = rbcs[i]
		b["s"] = float(b["s"]) + float(b["spd"]) * (1.0 + surge * 0.9) * delta
		b["rot"] = float(b["rot"]) + float(b["spin"]) * delta
		if float(b["s"]) > _path_len(b["path"]):
			rbcs[i] = _new_rbc(0.0)


func _draw_capsule(a: Vector2, b: Vector2, r: float, col: Color) -> void:
	draw_circle(a, r, col)
	draw_circle(b, r, col)
	var n: Vector2 = (b - a).orthogonal().normalized() * r
	draw_colored_polygon(PackedVector2Array([a + n, b + n, b - n, a - n]), col)


## Organische Gefäßwand: Kreise entlang der Kapsel, deren Radius mit der Position wogt.
func _wob(p: Vector2) -> float:
	return 11.0 * sin(p.x * 0.011 + p.y * 0.007) + 6.0 * sin(p.y * 0.021 - p.x * 0.005 + t * 0.4)


func _draw_tube(a: Vector2, b: Vector2, r: float, col: Color) -> void:
	var l: float = a.distance_to(b)
	var n: int = maxi(2, int(l / 26.0))
	for i in n + 1:
		var p: Vector2 = a.lerp(b, float(i) / n)
		draw_circle(p, r + _wob(p), col)


func _draw() -> void:
	# Gewebe außerhalb des Gefäßes
	draw_rect(Rect2(-3200, -3200, 6400, 6400), Color(0.07, 0.02, 0.035))
	for b in tissue:
		Vis.blob(self, b["p"], float(b["r"]), Color(b["c"].r, b["c"].g, b["c"].b, 0.55))
	var pr: float = pulse * 5.0
	# Auslauf hinter der Schleuse: dunkles Wasser
	_draw_tube(OUTLET[0], OUTLET[1], float(OUTLET[2]) + 26.0, Color(0.3, 0.07, 0.1))
	_draw_tube(OUTLET[0], OUTLET[1], float(OUTLET[2]), Color(0.008, 0.05, 0.065))
	# Gefäßwand (Endothel), dann Lumen
	for s in SEGS:
		_draw_tube(s[0], s[1], float(s[2]) + 40.0 + pr, Color(0.24, 0.05, 0.08))
	for s in SEGS:
		_draw_tube(s[0], s[1], float(s[2]) + 22.0 + pr, Color(0.42, 0.11, 0.15))
	for s in SEGS:
		_draw_tube(s[0], s[1], float(s[2]) + 10.0 + pr, Color(0.58, 0.2, 0.24))
	for s in SEGS:
		_draw_tube(s[0], s[1], float(s[2]) + pr, Color(0.02, 0.12, 0.14))
	for l in lumen:
		Vis.blob(self, l["p"], float(l["r"]), Color(0.06, 0.28, 0.3, 0.16))
	Vis.blob(self, Vector2(0, -500), 700.0, Color(0.1, 0.35, 0.38, 0.12))
	# rote Blutkörperchen, unscharf in der Tiefe
	if rbc_a > 0.0:
		for b in rbcs:
			var at: Array = _path_at(b["path"], float(b["s"]))
			var pos: Vector2 = (at[0] as Vector2) + (at[1] as Vector2).orthogonal() * float(b["off"]) * _width_at(at[0]) * 0.85
			var dp: float = float(b["depth"])
			var rr: float = lerpf(26.0, 40.0, dp)
			var a: float = rbc_a * lerpf(0.32, 0.6, dp)
			var rot: float = float(b["rot"])
			Vis.blob_ellipse(self, pos, rr * 1.5, rr * 1.25, Color(0.55, 0.06, 0.12, a * 0.6))
			draw_colored_polygon(PartDraw.ellipse(pos, rr, rr * 0.78, rot, 20), Color(0.5, 0.06, 0.1, a))
			draw_colored_polygon(PartDraw.ellipse(pos, rr * 0.5, rr * 0.38, rot, 14), Color(0.32, 0.03, 0.07, a))
	# Schleuse am Übergang zum Auslauf
	_draw_valve()


func _draw_valve() -> void:
	var open: float = 1.0 if outlet_open() else 0.0
	var w: float = float(OUTLET[2]) + 20.0
	for sg in [-1.0, 1.0]:
		# zwei fleischige Lippen, die den Auslauf verschließen
		var reach: float = lerpf(w * 0.55, w * 0.18, open)
		var c: Vector2 = MOUTH + Vector2(sg * (w - reach), sin(t * 2.0 + sg) * 3.0)
		var lip := PartDraw.ellipse(c, reach + 6.0, 30.0, 0.0, 24)
		draw_colored_polygon(lip, Color(0.46, 0.13, 0.17))
		draw_colored_polygon(PartDraw.ellipse(c + Vector2(0, -6), reach * 0.8, 14.0, 0.0, 20), Color(0.62, 0.24, 0.28, 0.7))
		draw_polyline(PartDraw.closed(lip), Color(0.8, 0.35, 0.4, 0.7), 2.0, true)


# ------------------------------------------------------------------ Zeichnen: Zellen, Antikörper

func _draw_over() -> void:
	for y in ys:
		if float(y["delay"]) > 0.0:
			continue
		_draw_y(over, y["pos"], float(y["rot"]), 1.0)
	for i in 2:
		var c = neus[i]
		if c != null and is_instance_valid(c) and not c.dead:
			_draw_neu(c, neu_data[i], i)
	if mac != null and is_instance_valid(mac):
		_draw_mac()
	var p = player()
	if p != null:
		for a in stuck:
			var pos: Vector2 = p.global_position + Vector2.from_angle(float(a) + t * 0.3) * p.radius * 0.9
			_draw_y(over, pos, float(a) + PI / 2.0, 0.9)


static func _draw_y(ci: CanvasItem, pos: Vector2, rot: float, s: float) -> void:
	var col := Color(2.0, 1.5, 0.5)
	var up := Vector2.from_angle(rot) * 9.0 * s
	var l := Vector2.from_angle(rot - 0.6) * 9.0 * s
	var r := Vector2.from_angle(rot + 0.6) * 9.0 * s
	Vis.blob(ci, pos, 16.0 * s, Color(1.0, 0.75, 0.25, 0.18))
	ci.draw_line(pos, pos - up, col, 2.5 * s, true)
	ci.draw_line(pos, pos + l, col, 2.5 * s, true)
	ci.draw_line(pos, pos + r, col, 2.5 * s, true)


func _draw_neu(c, d: Dictionary, i: int) -> void:
	var pos: Vector2 = c.global_position
	var r: float = c.radius
	var k: float = float(d.get("k", 0.0)) if str(d.get("st", "")) == "tele" else 0.0
	if c.spawn_t > 0.0:
		r *= 1.0 - clampf(c.spawn_t, 0.0, 1.0) * 0.6
	var pts := PackedVector2Array()
	for j in 28:
		var a: float = TAU * j / 28.0
		var rr: float = r * (1.0 + 0.07 * sin(a * 9.0 + t * 3.0 + i) + 0.05 * sin(a * 4.0 - t * 2.0))
		if str(d.get("st", "")) == "lunge":
			rr *= 1.0 + 0.25 * maxf(0.0, Vector2.from_angle(a).dot(d["dir"]))
		pts.append(pos + Vector2.from_angle(a) * rr)
	Vis.blob(over, pos, r * 2.0, Color(0.6, 0.7, 1.0, 0.12))
	over.draw_colored_polygon(pts, Color(0.62, 0.74, 0.92, 0.42 + c.flash * 0.3))
	over.draw_polyline(PartDraw.closed(pts), Color(0.85, 0.95, 1.3, 0.75), 2.0, true)
	# Granula
	for j in 7:
		var gp: Vector2 = pos + Vector2.from_angle(j * 2.4 + i) * r * 0.62
		over.draw_circle(gp, 2.2, Color(0.95, 0.95, 1.1, 0.5))
	# gelappter violetter Kern; vor dem Vorstoß verdichtet
	var lob: float = r * lerpf(0.42, 0.18, k)
	var base_a: float = c.rotation + PI
	for j in 4:
		var a: float = base_a + (j - 1.5) * 0.9
		var lp: Vector2 = pos + Vector2.from_angle(a) * lob
		over.draw_circle(lp, r * lerpf(0.24, 0.28, k), Color(0.5, 0.22, 0.8, 0.9))
		over.draw_circle(lp + Vector2(-1.5, -1.5), r * 0.1, Color(0.8, 0.55, 1.2, 0.8))
	if k > 0.0:
		over.draw_arc(pos, r * (1.6 - k * 0.5), 0, TAU, 24, Color(1.5, 0.7, 1.8, 0.3 + k * 0.5), 2.0, true)
	if i == 1 and float(d.get("hold", 0.0)) > 0.3:
		over.draw_arc(pos, r * 1.4, 0, TAU, 24, Color(1.2, 0.8, 1.6, 0.35), 1.5, true)


## Umriss der Fresszelle in Weltkoordinaten (mit dünnem Hinterrand während des Zugriffs)
func _mac_outline() -> PackedVector2Array:
	var pts := PackedVector2Array()
	var pos: Vector2 = mac.position
	var n := 72
	for j in n:
		var a: float = TAU * j / n
		var la: float = a - mac_rot
		var rr: float = MAC_R * (1.0 + 0.08 * sin(3.0 * a + t * 0.9) + 0.06 * sin(5.0 * a - t * 1.3) + 0.03 * sin(9.0 * a + t * 2.0) + 0.018 * sin(17.0 * a - t * 3.0))
		# Ausläufer nach vorn, hinten dünner (das Innere fließt in die Arme)
		var fwd: float = cos(la)
		rr *= 1.0 + 0.1 * fwd - arm_k * 0.14 * maxf(0.0, -fwd)
		rr *= 1.0 + pulse * 0.02
		pts.append(pos + Vector2.from_angle(a) * rr)
	return pts


func _arm_poly(base_ang: float, tip: Vector2, side: float) -> PackedVector2Array:
	var pos: Vector2 = mac.position
	var b: Vector2 = pos + Vector2.from_angle(base_ang) * MAC_R * 0.8
	# geöffnete Arme klappen beim Schließen zur Mitte
	var tp: Vector2 = b.lerp(tip + (tip - b).orthogonal().normalized() * side * 60.0 * (1.0 - close_k), arm_k)
	var ctrl: Vector2 = (b + tp) * 0.5 + (tp - b).orthogonal().normalized() * side * 40.0
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var steps := 10
	for k in steps + 1:
		var s: float = float(k) / steps
		var q: Vector2 = b.lerp(ctrl, s).lerp(ctrl.lerp(tp, s), s)
		var q2: Vector2 = b.lerp(ctrl, minf(1.0, s + 0.05)).lerp(ctrl.lerp(tp, minf(1.0, s + 0.05)), minf(1.0, s + 0.05))
		var dir: Vector2 = (q2 - q).normalized() if q2.distance_to(q) > 0.01 else (tp - b).normalized()
		var w: float = lerpf(44.0, 30.0, s)
		left.append(q + dir.orthogonal() * w)
		right.append(q - dir.orthogonal() * w)
	var out := PackedVector2Array()
	out.append_array(left)
	# stumpfes Ende
	var end_dir: Vector2 = (tp - ctrl).normalized()
	for k in range(1, 8):
		var a: float = end_dir.orthogonal().angle() - PI * k / 8.0
		out.append(tp + Vector2.from_angle(a) * 30.0)
	right.reverse()
	out.append_array(right)
	return out


func _draw_mac() -> void:
	var pos: Vector2 = mac.position
	var a: float = mac_a
	var body := _mac_outline()
	if arm_k > 0.02:
		var arms: Array = [_arm_poly(grab_dir - 0.45, tip_a, -1.0), _arm_poly(grab_dir + 0.45, tip_b, 1.0)]
		for ap in arms:
			var merged := Geometry2D.merge_polygons(body, ap)
			var best_a := 0.0
			for m in merged:
				var ar: float = absf(_area(m))
				if ar > best_a:
					best_a = ar
					body = m
	# Leuchthof und Schatten
	Vis.blob(over, pos + Vector2(14, 22), MAC_R * 1.7, Color(0, 0, 0, 0.35 * a))
	Vis.blob(over, pos, MAC_R * 2.2, Color(0.6, 0.75, 1.0, 0.1 * a))
	# milchig durchscheinender Körper in Schichten
	over.draw_colored_polygon(body, Color(0.75, 0.84, 0.95, 0.3 * a + mac.flash * 0.15))
	var inner := PackedVector2Array()
	for q in body:
		inner.append(pos + (q - pos) * 0.84)
	over.draw_colored_polygon(inner, Color(0.82, 0.8, 1.0, 0.16 * a))
	# irisierende Schlieren
	for j in 5:
		var ang: float = mac_rot + j * 1.3 + sin(t * 0.4 + j) * 0.3
		var sc: Color = [Color(0.6, 1.0, 1.0), Color(0.9, 0.7, 1.2), Color(1.0, 1.0, 0.85)][j % 3]
		over.draw_arc(pos + Vector2.from_angle(ang) * MAC_R * 0.3, MAC_R * (0.45 + j * 0.06), ang, ang + 1.2, 16, Color(sc.r, sc.g, sc.b, 0.22 * a), 3.0, true)
	# Vakuolen und Granula
	for j in 7:
		var vp: Vector2 = pos + Vector2.from_angle(mac_rot + 0.6 + j * 0.85 + sin(t * 0.5 + j) * 0.1) * MAC_R * (0.5 + 0.2 * sin(j * 1.7))
		var vr: float = 8.0 + (j % 3) * 5.0
		over.draw_circle(vp, vr, Color(0.7, 0.85, 1.0, 0.22 * a))
		over.draw_arc(vp, vr, 0, TAU, 14, Color(0.95, 1.0, 1.2, 0.5 * a), 1.2, true)
		over.draw_circle(vp + Vector2(-vr * 0.35, -vr * 0.35), vr * 0.25, Color(1, 1, 1, 0.55 * a))
	var gc: Vector2 = pos + Vector2.from_angle(mac_rot + 2.4) * MAC_R * 0.42
	for j in 9:
		over.draw_circle(gc + Vector2.from_angle(j * 0.7) * (4.0 + (j % 3) * 5.0), 4.5, Color(1.0, 0.97, 0.85, 0.5 * a))
	# großer violetter Kern, hinten
	var nc: Vector2 = pos - Vector2.from_angle(mac_rot) * MAC_R * 0.18
	over.draw_colored_polygon(PartDraw.ellipse(nc, MAC_R * 0.42, MAC_R * 0.34, mac_rot + 0.4, 24), Color(0.55, 0.38, 0.85, 0.42 * a))
	over.draw_colored_polygon(PartDraw.ellipse(nc, MAC_R * 0.3, MAC_R * 0.24, mac_rot + 0.4, 20), Color(0.7, 0.5, 1.0, 0.35 * a))
	Vis.blob(over, nc, MAC_R * 0.45, Color(1.5, 1.15, 1.9, 0.55 * a))
	Vis.blob(over, nc, MAC_R * 0.16, Color(2.2, 2.0, 2.4, 0.6 * a))
	# Membran
	over.draw_polyline(PartDraw.closed(body), Color(0.92, 0.96, 1.25, 0.75 * a), 2.5, true)
	over.draw_polyline(PartDraw.closed(inner), Color(0.8, 0.9, 1.1, 0.18 * a), 1.5, true)
	# goldene Membranfalte (Trefferzone)
	_draw_fold(a)
	# Vorwarnung beim Zugriff: Zielzone
	if m_state in ["reach", "w_reach"]:
		var mid: Vector2 = (tip_a + tip_b) * 0.5
		var kk: float = 1.0 - clampf(st / TELE, 0.0, 1.0)
		over.draw_arc(mid, 85.0, 0, TAU, 32, Color(1.6, 1.6, 1.8, 0.15 + kk * 0.35), 2.0, true)
		over.draw_line(tip_a, tip_b, Color(1.4, 1.4, 1.6, 0.12 + kk * 0.25), 2.0, true)


static func _area(pts: PackedVector2Array) -> float:
	var s := 0.0
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


func _draw_fold(a: float) -> void:
	var pos: Vector2 = mac.position
	var fd: float = fold_dir
	var open: float = fold_k
	var show_dir: bool = open > 0.01 or phase == 4
	if not show_dir:
		# geschlossen: nur eine schwache Goldnaht an der Flanke hinter der Blickrichtung
		fd = mac_rot + PI * 0.75
	var r0: float = MAC_R * 0.97
	var half: float = 0.55
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var n := 14
	for j in n + 1:
		var ang: float = fd - half + 2.0 * half * j / n
		var thick: float = sin(PI * j / n) * MAC_R * (0.1 + 0.12 * open)
		outer.append(pos + Vector2.from_angle(ang) * r0)
		inner.append(pos + Vector2.from_angle(ang) * (r0 - thick))
	var poly := PackedVector2Array()
	poly.append_array(outer)
	var rin := inner.duplicate()
	rin.reverse()
	poly.append_array(rin)
	var col: Color = Color(0.85, 0.55, 0.2, 0.35 * a).lerp(Color(2.3, 1.45, 0.45, 0.95 * a), open)
	if open > 0.0:
		Vis.blob(over, pos + Vector2.from_angle(fd) * r0 * 0.92, MAC_R * 0.55, Color(1.0, 0.65, 0.2, 0.3 * open * a))
	over.draw_colored_polygon(poly, col)
	over.draw_polyline(outer, Color(2.4, 1.8, 0.8, (0.3 + 0.6 * open) * a), 2.0, true)
	if phase == 4:
		# drei Kerben zeigen den Fortschritt im letzten Angriff
		for j in notches.size():
			var ang: float = fd - half * 0.6 + half * 0.6 * j
			var p0: Vector2 = pos + Vector2.from_angle(ang) * (r0 + 6.0)
			var p1: Vector2 = pos + Vector2.from_angle(ang) * (r0 - MAC_R * 0.2)
			var hpk: float = clampf(float(notches[j]) / NOTCH_HP, 0.0, 1.0)
			if hpk <= 0.0:
				over.draw_line(p0, p1, Color(0.05, 0.02, 0.0, 0.9), 6.0, true)
				over.draw_circle(p0.lerp(p1, 0.5), 5.0, Color(2.5, 1.2, 0.3, 0.6))
			else:
				over.draw_line(p0, p1, Color(0.35, 0.18, 0.05, 0.9), 3.0, true)
				over.draw_line(p0, p0.lerp(p1, 1.0 - hpk), Color(2.4, 1.8, 0.8, 0.9), 3.0, true)


# ------------------------------------------------------------------ HUD

func draw_hud(hud, vs: Vector2) -> void:
	# Schatten über dem Okular: die Hand mit der Spritze
	if shadow_k >= 0.0:
		var x: float = lerpf(-vs.x * 0.6, vs.x * 1.1, shadow_k)
		for j in 8:
			var w: float = vs.x * (0.5 - j * 0.04)
			hud.draw_rect(Rect2(x - w * 0.5, 0, w, vs.y), Color(0, 0, 0, 0.07))
	# Titel nach dem dritten Herzschlag
	if banner_t >= 0.0 and banner_t < 5.0:
		var ba: float = clampf(banner_t / 0.8, 0.0, 1.0) * clampf((5.0 - banner_t) / 1.0, 0.0, 1.0)
		hud._text(Vector2(vs.x * 0.5, vs.y * 0.3), "DIE LETZTE SCHLEUSE", 54, Color(1.0, 0.95, 0.9, ba), true)
		hud._text(Vector2(vs.x * 0.5, vs.y * 0.3 + 46), "Die Fresszelle des Immunsystems", 22, Color(1.0, 0.8, 0.45, ba), true)
	# sechs Herzschläge in Phase 4
	if phase == 4 and m_state != "transit" and stage == "fight":
		var cx: float = vs.x * 0.5
		var y: float = vs.y - 104.0
		for j in 6:
			var px: float = cx + (j - 2.5) * 30.0
			var done: bool = j < p4_beat
			var grab: bool = j % 2 == 1
			var col: Color = Color(1.0, 0.35, 0.4, 0.95) if done else Color(1.0, 0.6, 0.6, 0.3)
			hud.draw_circle(Vector2(px, y), 9.0 if grab else 6.0, col)
			if grab:
				hud.draw_arc(Vector2(px, y), 12.0, 0, TAU, 16, Color(1.0, 0.85, 0.4, 0.6), 1.5, true)
		var left := 0
		for n in notches:
			if float(n) > 0.0:
				left += 1
		hud._text(Vector2(cx, y - 18), "Kerben: %d / 3" % left, 16, Color(1.0, 0.85, 0.45), true)
	if stage == "open":
		hud._text(Vector2(vs.x * 0.5, vs.y * 0.24), "Der Auslauf ist offen – schwimm hindurch!", 26, Color(0.85, 1.0, 0.95, 0.7 + sin(t * 6.0) * 0.3), true)
