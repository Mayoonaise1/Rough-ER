class_name CellDesign
extends RefCounted
## Bauplan einer Zelle: Teile auf einem Hex-Raster (axiale Koordinaten).
## Lokales "Vorne" ist +X (Rotation 0). Jede Rotation zeigt auf einen der 6 Nachbarn.
## Der Archetyp bestimmt die Bau-Regel (grid / free / radial) und die Membranform.

const HEX := 16.0
const BASE_SPEED := 110.0
const MAX_R := 5
const N_OUTLINE := 48
const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]

var parts: Array = []  # {inst, q, r, rot, grp, copy}
var color: Color = Color(0.3, 0.85, 0.75)
var cell_name: String = "Namenlose Zelle"
var wobble: float = 1.0
var arch: String = "bakterie"
var look: String = ""
var accent: Color = Color(0, 0, 0, 0)  # zweite Farbe (Kapselhälfte)
var imprint: String = ""  # Prägung auf Tabletten
var drug: String = ""  # Medikamenten-Boss: eigene Kreatur-Grafik
var form: String = ""  # Gegner aus dem Designpaket: eigene Gestalt (FormDraw)
var body: String = ""  # Zellform aus dem Designpaket: "", "pfeil", "schild", "knospe"
var attrs: Dictionary = {}  # Grundwerte des Spielers (atk, met, mem); leer bei Gegnern
var bonus: Dictionary = {}  # Zusatzwerte aus Mitose-Karten (bei Gegnern: Biom-Variante)
var role: String = ""  # Gegnerrolle (rammer, sniper, ...)

var _dirty := true
var _stats: Dictionary = {}
var _radii := PackedFloat32Array()
## Zeichen-Zwischenspeicher (Waffenindex je Teil, Ansatzkanten der Anhänge); leert sich bei jeder Designänderung
var draw_cache := {}
var _extent := HEX
var _active: Array = []
var _power: Array = []
var _links: Array = []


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


## Dreht eine Hex-Position um 60° um den Kern.
static func rot60(h: Vector2i) -> Vector2i:
	return Vector2i(-h.y, h.x + h.y)


static func hex_dist(a: Vector2i, b: Vector2i) -> int:
	var dq: int = a.x - b.x
	var dr: int = a.y - b.y
	return (absi(dq) + absi(dr) + absi(dq + dr)) / 2


# ------------------------------------------------------------------ Archetyp-Regeln

func _arch_def() -> Dictionary:
	if PartDB.ARCHETYPES.has(arch):
		return PartDB.ARCHETYPES[arch]
	return {}


func rule() -> String:
	return str(_arch_def().get("rule", "grid"))


func max_r() -> int:
	return int(_arch_def().get("max_r", MAX_R))


func style() -> String:
	if look != "":
		return look
	return str(_arch_def().get("style", "round"))


func init_nucleus() -> void:
	parts.clear()
	var inst := PartDB.make_inst("nucleus", 0)
	parts.append({"inst": inst, "q": 0, "r": 0, "rot": 0, "grp": int(inst["uid"]), "copy": false})
	mark_dirty()


func mark_dirty() -> void:
	_dirty = true
	draw_cache.clear()


func index_at(q: int, r: int) -> int:
	for i in parts.size():
		if int(parts[i]["q"]) == q and int(parts[i]["r"]) == r:
			return i
	return -1


func is_free(q: int, r: int) -> bool:
	return index_at(q, r) == -1


func _has_neighbor(h: Vector2i) -> bool:
	for d in DIRS:
		var n: Vector2i = h + (d as Vector2i)
		if not is_free(n.x, n.y):
			return true
	return false


func can_place(q: int, r: int) -> bool:
	var h := Vector2i(q, r)
	if hex_dist(h, Vector2i.ZERO) > max_r() or not is_free(q, r):
		return false
	if rule() == "free":
		return h != Vector2i.ZERO
	return _has_neighbor(h)


## Positionen einer Teilegruppe (beim Virus 3-fach rotiert, sonst nur eine).
func group_spots(h: Vector2i) -> Array:
	if rule() != "radial" or h == Vector2i.ZERO:
		return [h]
	var a := rot60(rot60(h))
	var b := rot60(rot60(a))
	return [h, a, b]


func can_place_group(h: Vector2i) -> bool:
	if rule() != "radial":
		return can_place(h.x, h.y)
	if h == Vector2i.ZERO:
		return false
	for s in group_spots(h):
		var sp: Vector2i = s
		if hex_dist(sp, Vector2i.ZERO) > max_r() or not is_free(sp.x, sp.y):
			return false
	return _has_neighbor(h)


func count_parts() -> int:
	var n := 0
	for i in range(1, parts.size()):
		if not bool(parts[i].get("copy", false)) and not PartDB.PARTS[parts[i]["inst"]["id"]].get("free_slot", false):
			n += 1
	return n


func add_part(inst: Dictionary, q: int, r: int, rot: int) -> void:
	parts.append({"inst": inst, "q": q, "r": r, "rot": posmod(rot, 6), "grp": int(inst["uid"]), "copy": false})
	mark_dirty()


## Platziert ein Teil nach Archetyp-Regel (Virus: drei Kopien, die dieselbe Instanz teilen).
func add_group(inst: Dictionary, q: int, r: int, rot: int) -> void:
	var spots := group_spots(Vector2i(q, r))
	var grp: int = int(inst["uid"])
	for k in spots.size():
		var s: Vector2i = spots[k]
		parts.append({"inst": inst, "q": s.x, "r": s.y, "rot": posmod(rot + k * 2, 6), "grp": grp, "copy": k > 0})
	mark_dirty()


## Entfernt ein Teil (und seine Gruppe). Bei Raster-Regeln fallen abgetrennte Teile mit ab.
## Gibt die entfernten Original-Instanzen zurück.
func remove_index(idx: int) -> Array:
	if idx <= 0 or idx >= parts.size():
		return []
	var removed := {}
	removed[int(parts[idx].get("grp", -1))] = true
	var snapshot: Array = parts.duplicate()
	parts = parts.filter(func(p): return not removed.has(int(p.get("grp", -2))))
	if rule() != "free":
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
		for p in parts:
			if not connected.has(Vector2i(int(p["q"]), int(p["r"]))):
				removed[int(p.get("grp", -2))] = true
		parts = parts.filter(func(p): return not removed.has(int(p.get("grp", -2))))
	var out: Array = []
	for p in snapshot:
		if removed.has(int(p.get("grp", -2))) and not bool(p.get("copy", false)):
			out.append(p["inst"])
	mark_dirty()
	return out


func copy() -> CellDesign:
	return CellDesign.from_dict(to_dict())


func to_dict() -> Dictionary:
	var arr: Array = []
	for p in parts:
		var inst: Dictionary = p["inst"]
		arr.append({"id": inst["id"], "rarity": int(inst["rarity"]), "mods": (inst["mods"] as Array).duplicate(true),
			"q": int(p["q"]), "r": int(p["r"]), "rot": int(p["rot"]),
			"grp": int(p.get("grp", -1)), "copy": bool(p.get("copy", false))})
	return {"name": cell_name, "color": color.to_html(false), "wobble": wobble, "arch": arch, "look": look, "body": body, "parts": arr}


static func from_dict(data: Dictionary) -> CellDesign:
	var d := CellDesign.new()
	d.cell_name = str(data.get("name", "Unbekannt"))
	d.color = Color.html(str(data.get("color", "55ddcc")))
	d.wobble = float(data.get("wobble", 1.0))
	d.arch = str(data.get("arch", ""))
	d.look = str(data.get("look", ""))
	d.body = str(data.get("body", ""))
	d.parts.clear()
	var grp_map := {}
	var copies: Array = []
	for p in data.get("parts", []):
		var id: String = str(p["id"])
		if not PartDB.PARTS.has(id):
			continue
		var old_grp: int = int(p.get("grp", -1))
		var entry := {"q": int(p["q"]), "r": int(p["r"]), "rot": int(p["rot"]), "copy": bool(p.get("copy", false))}
		if entry["copy"]:
			entry["old_grp"] = old_grp
			copies.append(entry)
			continue
		var inst := PartDB.make_inst(id, int(p["rarity"]))
		inst["mods"] = (p.get("mods", []) as Array).duplicate(true)
		entry["inst"] = inst
		entry["grp"] = int(inst["uid"])
		if old_grp != -1:
			grp_map[old_grp] = inst
		d.parts.append(entry)
	for c in copies:
		if grp_map.has(c["old_grp"]):
			var inst2: Dictionary = grp_map[c["old_grp"]]
			d.parts.append({"inst": inst2, "q": c["q"], "r": c["r"], "rot": c["rot"], "grp": int(inst2["uid"]), "copy": true})
	if d.index_at(0, 0) == -1:
		var n := PartDB.make_inst("nucleus", 0)
		d.parts.insert(0, {"inst": n, "q": 0, "r": 0, "rot": 0, "grp": int(n["uid"]), "copy": false})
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


## Verbindung vom Kern: Pfadlänge über angebaute Teile (Zytoskelett kostet nichts).
## Abgeschossene Teile leiten nicht; abgetrennte Teile sind inaktiv (-1).
func _power_dist() -> Dictionary:
	var dist := {}
	if rule() != "grid":
		dist[Vector2i.ZERO] = 0
		for p in parts:
			var h := Vector2i(int(p["q"]), int(p["r"]))
			if not bool(p.get("broken", false)):
				dist[h] = 0 if PartDB.PARTS[p["inst"]["id"]]["cat"] == "struct" else hex_dist(h, Vector2i.ZERO)
		return dist
	var occ := {}
	for p in parts:
		if not bool(p.get("broken", false)):
			occ[Vector2i(int(p["q"]), int(p["r"]))] = PartDB.PARTS[p["inst"]["id"]]["cat"] == "struct"
	dist[Vector2i.ZERO] = 0
	var dq: Array = [Vector2i.ZERO]
	while not dq.is_empty():
		var cur: Vector2i = dq.pop_front()
		for d in DIRS:
			var n: Vector2i = cur + (d as Vector2i)
			if not occ.has(n):
				continue
			var cost: int = 0 if occ[n] else 1
			var nd: int = int(dist[cur]) + cost
			if not dist.has(n) or nd < int(dist[n]):
				dist[n] = nd
				if cost == 0:
					dq.push_front(n)
				else:
					dq.push_back(n)
	return dist


## Kraftfaktor eines Teils nach Entfernung vom Kern.
static func power_factor(d: int) -> float:
	return clampf(1.0 - 0.1 * float(maxi(0, d - 2)), 0.6, 1.0)


func is_active(idx: int) -> bool:
	get_stats()
	return idx < _active.size() and _active[idx]


func part_power(idx: int) -> float:
	get_stats()
	return _power[idx] if idx < _power.size() else 1.0


func links() -> Array:
	get_stats()
	return _links


func part_links(idx: int) -> Array:
	get_stats()
	var out: Array = []
	for l in _links:
		if int(l["dst"]) == idx:
			out.append(l)
	return out


func any_broken() -> bool:
	for p in parts:
		if bool(p.get("broken", false)):
			return true
	return false


func repair_all() -> int:
	var n := 0
	for p in parts:
		p.erase("hijack")
		if bool(p.get("broken", false)):
			p.erase("broken")
			n += 1
	if n > 0:
		mark_dirty()
	return n


func _attr_mult(cat: String) -> float:
	match cat:
		"weapon":
			return 1.0 + 0.08 * float(attrs.get("atk", 0))
		"move", "utility":
			return 1.0 + 0.08 * float(attrs.get("met", 0))
		"defense":
			return 1.0 + 0.08 * float(attrs.get("mem", 0))
	return 1.0


func _recompute() -> void:
	var s := {}
	for k in PartDB.STAT_NAMES.keys():
		s[k] = 0.0
	var base: Dictionary = _arch_def().get("base_stats", {})
	for k in base:
		s[k] = float(s.get(k, 0.0)) + float(base[k])
	var thrust: Array = []
	var weapons: Array = []
	var mass := 0.0
	var dist := _power_dist()
	var by_hex := {}
	for i in parts.size():
		by_hex[Vector2i(int(parts[i]["q"]), int(parts[i]["r"]))] = i
	_active.resize(parts.size())
	_power.resize(parts.size())
	_links = []
	# Nachbarschaftseffekte sammeln
	var fx_of: Array = []
	for i in parts.size():
		var h := Vector2i(int(parts[i]["q"]), int(parts[i]["r"]))
		var alive: bool = not bool(parts[i].get("broken", false)) and dist.has(h)
		_active[i] = alive
		_power[i] = power_factor(int(dist.get(h, 0))) if alive else 0.0
		fx_of.append({})
	for i in parts.size():
		if not _active[i]:
			continue
		var h := Vector2i(int(parts[i]["q"]), int(parts[i]["r"]))
		var dst_inst: Dictionary = parts[i]["inst"]
		for d in DIRS:
			var nh: Vector2i = h + (d as Vector2i)
			if not by_hex.has(nh):
				continue
			var j: int = by_hex[nh]
			if not _active[j]:
				continue
			var sid: String = parts[j]["inst"]["id"]
			for rule_d in PartDB.LINK_RULES:
				var srcs: Array = rule_d["src"]
				if not srcs.has(sid) or not PartDB.link_match(str(rule_d["dst"]), sid, srcs, dst_inst):
					continue
				var f: Dictionary = fx_of[i]
				for k in rule_d["fx"]:
					var v: float = float(rule_d["fx"][k])
					if k.ends_with("_mult"):
						f[k] = float(f.get(k, 1.0)) * v
					else:
						f[k] = float(f.get(k, 0.0)) + v
				_links.append({"src": j, "dst": i, "a": nh, "b": h, "text": rule_d["text"]})
	for i in parts.size():
		if not _active[i]:
			continue
		var p: Dictionary = parts[i]
		var inst: Dictionary = p["inst"]
		var def: Dictionary = PartDB.PARTS[inst["id"]]
		var f: Dictionary = fx_of[i]
		var pw: float = _power[i]
		var m: float = PartDB.rarity_mult(int(inst["rarity"]))
		var pos := hex_to_px(int(p["q"]), int(p["r"]))
		var dir := dir_vec(int(p["rot"]))
		var st: Dictionary = def.get("stats", {})
		var cat_m: float = _attr_mult(def["cat"])
		var sm: float = float(f.get("stat_mult", 1.0)) * pw * cat_m
		for k in st:
			var v: float = float(st[k])
			s[k] = float(s.get(k, 0.0)) + (v * m * sm if v > 0.0 else v)
		var mm: float = float(f.get("mods_mult", 1.0))
		for mod in inst["mods"]:
			s[mod[0]] = float(s.get(mod[0], 0.0)) + float(mod[1]) * mm
		s["armor"] = float(s.get("armor", 0.0)) + float(f.get("armor_add", 0.0))
		if def.has("thrust"):
			thrust.append(-dir * float(def["thrust"]) * m * pw * cat_m * float(f.get("thrust_mult", 1.0)))
		mass += float(def.get("mass", 1.0))
		if def.has("weapon"):
			var w: Dictionary = (def["weapon"] as Dictionary).duplicate()
			var dm: float = m * pw * cat_m * float(f.get("dmg_mult", 1.0))
			for key in ["dmg", "dps", "poison", "power", "pulse_dmg"]:
				if w.has(key):
					w[key] = float(w[key]) * dm
			if w.has("radius"):
				w["radius"] = float(w["radius"]) * (1.0 + (m - 1.0) * 0.3)
			if w.has("cd") and w["type"] != "dash":
				w["cd"] = float(w["cd"]) * float(f.get("cd_mult", 1.0))
			if w.has("size"):
				w["size"] = float(w["size"]) * float(f.get("size_mult", 1.0))
			if f.has("poison_add"):
				w["poison"] = float(w.get("poison", 0.0)) + float(f["poison_add"]) * m
			if f.has("stun_add"):
				w["stun"] = float(w.get("stun", 0.0)) + float(f["stun_add"])
			if f.has("heal_add"):
				w["heal"] = float(w.get("heal", 0.0)) + float(f["heal_add"])
			if f.has("crit_add"):
				w["crit"] = float(f["crit_add"])
			if w["type"] == "shooter":
				w["pierce"] = int(w["pierce"])
			w["pos"] = pos + dir * HEX * 0.7
			w["dir"] = dir
			w["id"] = inst["id"]
			w["part"] = i
			weapons.append(w)
	s["hp"] = float(s["hp"]) + 8.0 * float(attrs.get("mem", 0))
	s["regen"] = float(s["regen"]) + 0.3 * float(attrs.get("met", 0))
	for k in bonus:
		s[k] = float(s.get(k, 0.0)) + float(bonus[k])
	if BODIES.has(body):
		var bs: Dictionary = BODIES[body]["stats"]
		for k in bs:
			s[k] = float(s.get(k, 0.0)) + float(bs[k])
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
	var passes := 3 if style() == "rod" else 1
	for _k in passes:
		var sm := PackedFloat32Array()
		sm.resize(N_OUTLINE)
		for i in N_OUTLINE:
			sm[i] = (_radii[(i - 1 + N_OUTLINE) % N_OUTLINE] + _radii[i] * 2.0 + _radii[(i + 1) % N_OUTLINE]) * 0.25
		_radii = sm
	if BODIES.has(body):
		_apply_body()
	_extent = HEX
	for i in N_OUTLINE:
		_extent = maxf(_extent, _radii[i])


## Zellformen aus dem Designpaket: formen den Umriss um die Bauteile herum (nie enger als die Teile).
const BODIES := {
	"pfeil": {"name": "Pfeilzelle", "desc": "Schmal, eine Spitze vorn: schnell und wendig, aber zerbrechlich.",
		"stats": {"speed_pct": 14.0, "turn": 1.0, "crit": 5.0, "hp": -15.0}},
	"schild": {"name": "Schildzelle", "desc": "Breiter Schild mit Rückenzacken: zäh und gepanzert, aber träge.",
		"stats": {"armor": 5.0, "hp": 30.0, "thorns": 4.0, "speed_pct": -10.0, "turn": -0.4}},
	"knospe": {"name": "Knospenzelle", "desc": "Drei Lappen um einen Kern: regeneriert, weicht aus und sammelt weiter.",
		"stats": {"regen": 1.5, "dodge": 7.0, "pickup": 40.0, "dmg_pct": -8.0}},
}


## Kurzfassung der Zellform-Werte, z. B. "Tempo +14 % · Drehen +1.0 · Leben −15"
static func body_stats_text(id: String) -> String:
	if not BODIES.has(id):
		return "keine Zusatzwerte"
	var out: Array = []
	var bs: Dictionary = BODIES[id]["stats"]
	for k in bs:
		var v: float = float(bs[k])
		var nm: String = str(PartDB.STAT_NAMES.get(k, k))
		var num: String = ("+" if v > 0 else "−") + (str(int(absf(v))) if absf(v) >= 1.0 else "%.1f" % absf(v))
		if nm.begins_with("% "):
			out.append("%s %s %%" % [nm.substr(2), num])
		else:
			out.append("%s %s" % [nm, num])
	return " · ".join(out)


static func _bump(a: float, c: float, w: float) -> float:
	var da: float = wrapf(a - c, -PI, PI)
	return exp(-(da * da) / (w * w))


func _apply_body() -> void:
	var mean := 0.0
	var mx := 0.0
	for i in N_OUTLINE:
		mean += _radii[i]
		mx = maxf(mx, _radii[i])
	mean /= N_OUTLINE
	for i in N_OUTLINE:
		var a: float = TAU * i / N_OUTLINE
		var r: float = _radii[i]
		var ca: float = cos(a)
		match body:
			"pfeil":
				# genau eine Spitze vorn, flache Einbuchtung am Heck
				var cone: float = maxf(0.0, 1.0 - absf(wrapf(a, -PI, PI)) / 0.75)
				r += mean * 0.5 * pow(cone, 1.6)
				r -= mean * 0.12 * _bump(a, PI, 0.22)
			"schild":
				# gerade Montageflanken oben und unten, kurze Nase, drei Rückenzacken
				var sa: float = absf(sin(a))
				var flank: float = mx * 1.05 / maxf(sa, 0.05)
				r = maxf(r, minf(flank, r * 1.35)) if sa > 0.55 else r * 1.08
				r += mean * 0.18 * pow(maxf(0.0, ca), 8.0)
				if ca < -0.35:
					var saw: float = fposmod((a - PI * 0.62) / (PI * 0.76) * 3.0, 1.0)
					r += mean * 0.22 * (1.0 - absf(saw * 2.0 - 1.0))
			"knospe":
				# zwei Knospen links oben und unten, Hälse als Engstellen
				r += mean * 0.42 * (_bump(a, 2.58, 0.33) + _bump(a, -2.58, 0.33))
				r += mean * 0.12 * pow(maxf(0.0, ca), 4.0)
				r -= mean * 0.08 * (_bump(a, 2.05, 0.12) + _bump(a, -2.05, 0.12))
				r = maxf(r, _radii[i] * 0.96)
		_radii[i] = r


func capsid_r() -> float:
	return extent() * 1.06


func is_pill() -> bool:
	return style() in ["capsule", "tablet", "oval"]


## Starre Medikamentenform: Kapsel (Stadion), runde Tablette oder ovale Dragee.
func _pill_r(st: String, a: float) -> float:
	var e: float = maxf(extent(), HEX * 2.2)
	var dv := Vector2.from_angle(a)
	match st:
		"tablet":
			return e * 1.05
		"oval":
			var ea: float = e * 1.3
			var eb: float = e * 0.82
			return 1.0 / sqrt(pow(dv.x / ea, 2.0) + pow(dv.y / eb, 2.0))
	# Kapsel: Abstand zur Mittelstrecke = Radius
	var half: float = e * 0.75
	var rr: float = e * 0.62
	var lo := 0.0
	var hi: float = half + rr
	for k in 18:
		var mid: float = (lo + hi) * 0.5
		var p: Vector2 = dv * mid
		var q := Vector2(clampf(p.x, -half, half), 0.0)
		if p.distance_to(q) < rr:
			lo = mid
		else:
			hi = mid
	return lo


## Winkeltabellen für outline(): Richtung und sin/cos der Vielfachen 2a, 3a, 5a je Umrisspunkt.
## Die Welle sin(k*a + w*t) wird damit pro Punkt aus zwei Multiplikationen gebildet,
## statt in jedem Frame für jeden Punkt neu sin() zu rechnen (gleiches Ergebnis).
static var _tab_u := PackedVector2Array()
static var _tab_s := {}
static var _tab_c := {}


static func _tabellen() -> void:
	if not _tab_u.is_empty():
		return
	# Packed-Arrays sind Werttypen: erst lokal füllen, dann ablegen
	for k in [2, 3, 5]:
		var sk := PackedFloat32Array()
		var ck := PackedFloat32Array()
		for i in N_OUTLINE:
			var a: float = TAU * i / N_OUTLINE
			sk.append(sin(a * k))
			ck.append(cos(a * k))
		_tab_s[k] = sk
		_tab_c[k] = ck
	var u := PackedVector2Array()
	for i in N_OUTLINE:
		u.append(Vector2.from_angle(TAU * i / N_OUTLINE))
	_tab_u = u


func outline(t: float) -> PackedVector2Array:
	get_stats()
	var st := style()
	var pts := PackedVector2Array()
	if is_pill():
		for i in N_OUTLINE:
			var a2: float = TAU * i / N_OUTLINE
			pts.append(Vector2.from_angle(a2) * _pill_r(st, a2))
		return pts
	pts.resize(N_OUTLINE)
	if st == "capsid":
		var cr := capsid_r() * cos(PI / 6.0)
		var wob := sin(t * 3.0) * 0.4
		for i in N_OUTLINE:
			var a: float = TAU * i / N_OUTLINE
			var x: float = fposmod(a, PI / 3.0) - PI / 6.0
			pts[i] = Vector2.from_angle(a) * (cr / cos(x) + wob)
		return pts
	if st == "phage":
		# langgestreckter, spitzer Kopf (Doppelpyramide) statt rundem Kapsid
		var rk := extent() * 0.98 * cos(PI / 6.0)
		var pul := 1.0 + sin(t * 2.0) * 0.01
		for i in N_OUTLINE:
			var a: float = TAU * i / N_OUTLINE
			var x2: float = fposmod(a, PI / 3.0) - PI / 6.0
			var rh: float = rk / cos(x2)
			pts[i] = Vector2(cos(a) * rh * 1.32, sin(a) * rh * 0.86) * pul
		return pts
	_tabellen()
	var s3: PackedFloat32Array = _tab_s[3]
	var c3: PackedFloat32Array = _tab_c[3]
	var s5: PackedFloat32Array = _tab_s[5]
	var c5: PackedFloat32Array = _tab_c[5]
	if st == "blob":
		# sin(k*a + w*t) = sin(k*a)*cos(w*t) + cos(k*a)*sin(w*t)
		var s2: PackedFloat32Array = _tab_s[2]
		var c2: PackedFloat32Array = _tab_c[2]
		var ca := cos(t * 1.1) * 3.5 * wobble
		var sa := sin(t * 1.1) * 3.5 * wobble
		var cb := cos(-t * 1.7) * 2.5 * wobble
		var sb := sin(-t * 1.7) * 2.5 * wobble
		var cc := cos(t * 2.3) * 1.2 * wobble
		var sc := sin(t * 2.3) * 1.2 * wobble
		for i in N_OUTLINE:
			var r: float = _radii[i] + s2[i] * ca + c2[i] * sa + s3[i] * cb + c3[i] * sb + s5[i] * cc + c5[i] * sc
			pts[i] = _tab_u[i] * r
		return pts
	var ca2 := cos(t * 2.1) * 1.6 * wobble
	var sa2 := sin(t * 2.1) * 1.6 * wobble
	var cb2 := cos(-t * 2.7) * 1.0 * wobble
	var sb2 := sin(-t * 2.7) * 1.0 * wobble
	for i in N_OUTLINE:
		var r2: float = _radii[i] + s3[i] * ca2 + c3[i] * sa2 + s5[i] * cb2 + c5[i] * sb2
		pts[i] = _tab_u[i] * r2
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
