class_name CellDesign
extends RefCounted
## Bauplan einer Zelle: Teile auf einem Hex-Raster (axiale Koordinaten).
## Lokales "Vorne" ist +X (Rotation 0). Jede Rotation zeigt auf einen der 6 Nachbarn.

const HEX := 16.0
const BASE_SPEED := 110.0
const MAX_R := 5
const N_OUTLINE := 48
const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]

var parts: Array = []  # {inst: Dictionary, q: int, r: int, rot: int}
var color: Color = Color(0.3, 0.85, 0.75)
var cell_name: String = "Namenlose Zelle"
var wobble: float = 1.0

var _dirty := true
var _stats: Dictionary = {}
var _radii := PackedFloat32Array()
var _extent := HEX


static func hex_to_px(q: int, r: int) -> Vector2:
	return Vector2(HEX * sqrt(3.0) * (q + r * 0.5), HEX * 1.5 * r)


static func px_to_hex(p: Vector2) -> Vector2i:
	var qf: float = (sqrt(3.0) / 3.0 * p.x - p.y / 3.0) / HEX
	var rf: float = (2.0 / 3.0 * p.y) / HEX
	var sf: float = -qf - rf
	var rq: float = roundf(qf)
	var rr: float = roundf(rf)
	var rs: float = roundf(sf)
	var dq: float = absf(rq - qf)
	var dr: float = absf(rr - rf)
	var ds: float = absf(rs - sf)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))


static func dir_vec(rot: int) -> Vector2:
	return Vector2.from_angle(rot * PI / 3.0)


static func outward_rot(q: int, r: int) -> int:
	if q == 0 and r == 0:
		return 0
	var a: float = hex_to_px(q, r).angle()
	return posmod(int(roundf(a / (PI / 3.0))), 6)


static func mirror_hex(h: Vector2i) -> Vector2i:
	return Vector2i(h.x + h.y, -h.y)


static func mirror_rot(rot: int) -> int:
	return posmod(6 - rot, 6)


static func hex_dist(a: Vector2i, b: Vector2i) -> int:
	var dq: int = a.x - b.x
	var dr: int = a.y - b.y
	return (absi(dq) + absi(dr) + absi(dq + dr)) / 2


func init_nucleus() -> void:
	parts.clear()
	parts.append({"inst": PartDB.make_inst("nucleus", 0), "q": 0, "r": 0, "rot": 0})
	mark_dirty()


func mark_dirty() -> void:
	_dirty = true


func index_at(q: int, r: int) -> int:
	for i in parts.size():
		if int(parts[i]["q"]) == q and int(parts[i]["r"]) == r:
			return i
	return -1


func is_free(q: int, r: int) -> bool:
	return index_at(q, r) == -1


func can_place(q: int, r: int) -> bool:
	if hex_dist(Vector2i(q, r), Vector2i.ZERO) > MAX_R:
		return false
	if not is_free(q, r):
		return false
	for d in DIRS:
		var n := Vector2i(q, r) + (d as Vector2i)
		if not is_free(n.x, n.y):
			return true
	return false


func count_parts() -> int:
	return parts.size() - 1


func add_part(inst: Dictionary, q: int, r: int, rot: int) -> void:
	parts.append({"inst": inst, "q": q, "r": r, "rot": posmod(rot, 6)})
	mark_dirty()


## Entfernt ein Teil. Teile, die danach keine Verbindung mehr zum Kern haben,
## fallen ebenfalls ab. Gibt alle entfernten Teil-Instanzen zurück.
func remove_index(idx: int) -> Array:
	var out: Array = []
	if idx <= 0 or idx >= parts.size():
		return out
	out.append(parts[idx]["inst"])
	parts.remove_at(idx)
	var connected := {}
	var queue: Array = [Vector2i.ZERO]
	connected[Vector2i.ZERO] = true
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_back()
		for d in DIRS:
			var n: Vector2i = cur + (d as Vector2i)
			if not connected.has(n) and not is_free(n.x, n.y):
				connected[n] = true
				queue.append(n)
	var keep: Array = []
	for p in parts:
		if connected.has(Vector2i(int(p["q"]), int(p["r"]))):
			keep.append(p)
		else:
			out.append(p["inst"])
	parts = keep
	mark_dirty()
	return out


func copy() -> CellDesign:
	return CellDesign.from_dict(to_dict())


func to_dict() -> Dictionary:
	var arr: Array = []
	for p in parts:
		var inst: Dictionary = p["inst"]
		arr.append({"id": inst["id"], "rarity": int(inst["rarity"]), "mods": (inst["mods"] as Array).duplicate(true),
			"q": int(p["q"]), "r": int(p["r"]), "rot": int(p["rot"])})
	return {"name": cell_name, "color": color.to_html(false), "wobble": wobble, "parts": arr}


static func from_dict(data: Dictionary) -> CellDesign:
	var d := CellDesign.new()
	d.cell_name = str(data.get("name", "Unbekannt"))
	d.color = Color.html(str(data.get("color", "55ddcc")))
	d.wobble = float(data.get("wobble", 1.0))
	d.parts.clear()
	for p in data.get("parts", []):
		var id: String = str(p["id"])
		if not PartDB.PARTS.has(id):
			continue
		var inst := PartDB.make_inst(id, int(p["rarity"]))
		inst["mods"] = (p.get("mods", []) as Array).duplicate(true)
		d.parts.append({"inst": inst, "q": int(p["q"]), "r": int(p["r"]), "rot": int(p["rot"])})
	if d.index_at(0, 0) == -1:
		d.parts.insert(0, {"inst": PartDB.make_inst("nucleus", 0), "q": 0, "r": 0, "rot": 0})
	d.mark_dirty()
	return d


# ------------------------------------------------------------------ Werte

func get_stats() -> Dictionary:
	if _dirty:
		_recompute()
	return _stats


func extent() -> float:
	get_stats()
	return _extent


func _recompute() -> void:
	var s := {}
	for k in PartDB.STAT_NAMES.keys():
		s[k] = 0.0
	var thrust: Array = []
	var weapons: Array = []
	var mass := 0.0
	for p in parts:
		var inst: Dictionary = p["inst"]
		var def: Dictionary = PartDB.PARTS[inst["id"]]
		var m: float = PartDB.rarity_mult(int(inst["rarity"]))
		var pos := hex_to_px(int(p["q"]), int(p["r"]))
		var dir := dir_vec(int(p["rot"]))
		var st: Dictionary = def.get("stats", {})
		for k in st:
			var v: float = float(st[k])
			s[k] = float(s.get(k, 0.0)) + (v * m if v > 0.0 else v)
		for mod in inst["mods"]:
			s[mod[0]] = float(s.get(mod[0], 0.0)) + float(mod[1])
		if def.has("thrust"):
			thrust.append(-dir * float(def["thrust"]) * m)
		mass += float(def.get("mass", 1.0))
		if def.has("weapon"):
			var w: Dictionary = (def["weapon"] as Dictionary).duplicate()
			for key in ["dmg", "dps", "poison", "power", "pulse_dmg"]:
				if w.has(key):
					w[key] = float(w[key]) * m
			if w.has("radius"):
				w["radius"] = float(w["radius"]) * (1.0 + (m - 1.0) * 0.3)
			if w["type"] == "shooter":
				w["pierce"] = int(w["pierce"])
			w["pos"] = pos + dir * HEX * 0.7
			w["dir"] = dir
			w["id"] = inst["id"]
			weapons.append(w)
	s["thrust_vecs"] = thrust
	s["weapons"] = weapons
	s["mass_factor"] = 1.0 + maxf(0.0, mass - 2.0) * 0.055
	_stats = s
	_compute_outline()
	_dirty = false


func _compute_outline() -> void:
	_radii = PackedFloat32Array()
	_radii.resize(N_OUTLINE)
	for i in N_OUTLINE:
		var u := Vector2.from_angle(TAU * i / N_OUTLINE)
		var best := HEX * 0.9
		for p in parts:
			var c := hex_to_px(int(p["q"]), int(p["r"]))
			var big: bool = int(p["q"]) == 0 and int(p["r"]) == 0
			var rad: float = HEX * (1.35 if big else 1.05)
			var proj: float = c.dot(u)
			var perp: float = absf(c.cross(u))
			if perp < rad:
				var far: float = proj + sqrt(rad * rad - perp * perp)
				if far > best:
					best = far
		_radii[i] = best
	var sm := PackedFloat32Array()
	sm.resize(N_OUTLINE)
	_extent = HEX
	for i in N_OUTLINE:
		sm[i] = (_radii[(i - 1 + N_OUTLINE) % N_OUTLINE] + _radii[i] * 2.0 + _radii[(i + 1) % N_OUTLINE]) * 0.25
		_extent = maxf(_extent, sm[i])
	_radii = sm


func outline(t: float) -> PackedVector2Array:
	get_stats()
	var pts := PackedVector2Array()
	for i in N_OUTLINE:
		var a: float = TAU * i / N_OUTLINE
		var r: float = _radii[i] + (sin(a * 3.0 + t * 2.1) * 1.6 + sin(a * 5.0 - t * 2.7) * 1.0) * wobble
		pts.append(Vector2.from_angle(a) * r)
	return pts


## Tempo in eine lokale Richtung (Einheitsvektor). Hier entscheidet die Platzierung
## der Fortbewegungsorgane darüber, wohin die Zelle schnell schwimmen kann.
func speed_in_dir(ld: Vector2) -> float:
	var s := get_stats()
	var v: float = BASE_SPEED + float(s["omni"])
	for tv in s["thrust_vecs"]:
		v += maxf(0.0, (tv as Vector2).dot(ld))
	v *= 1.0 + float(s["speed_pct"]) / 100.0
	return maxf(40.0, v / float(s["mass_factor"]))


func turn_rate() -> float:
	var s := get_stats()
	return (2.6 + float(s["turn"])) / float(s["mass_factor"])
