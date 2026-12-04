extends Node
## Zustand des aktuellen Laufs (Run): Archetyp, Zelle, Inventar, Ressourcen und Weg durch die Proben.

var active := false
var autopilot := false  # nur für automatische Tests
var using_pad := false  # Controller zuletzt benutzt
var arch := "bakterie"
var design: CellDesign
var inventory: Array = []
var biomass := 0
var dna := 0
var growth := 0
var growth_hp := 0.0
# Mitose-Stufen und Grundwerte
var mito_xp := 0.0
var mito_level := 0
var pending_levels := 0
var attr := {"atk": 0, "met": 0, "mem": 0}
var bonus_stats := {}
var kills := 0
var rooms_cleared := 0
var hp := -1.0
var current: Dictionary = {}
var rng := RandomNumberGenerator.new()


func arch_def() -> Dictionary:
	return PartDB.ARCHETYPES[arch]


static func build_start_design(arch_id: String, rarity: int, p_rng: RandomNumberGenerator) -> CellDesign:
	var a: Dictionary = PartDB.ARCHETYPES[arch_id]
	var d := CellDesign.new()
	d.arch = arch_id
	d.init_nucleus()
	d.color = a["color"]
	d.wobble = float(a["wobble"])
	for p in a["parts"]:
		d.add_group(PartDB.make_inst(p[0], rarity, p_rng), p[1], p[2], p[3])
	return d


func new_run(arch_id: String) -> void:
	rng.randomize()
	arch = arch_id
	var a: Dictionary = PartDB.ARCHETYPES[arch_id]
	var rar := 1 if Meta.has_upgrade("start_rarity") else 0
	design = build_start_design(arch_id, rar, rng)
	design.cell_name = "%s #%d" % [a["name"], int(Meta.data["runs"]) + 1]
	inventory = []
	if Meta.has_upgrade("start_part"):
		inventory.append(PartDB.roll_part(rng, 0.0, 0.0, 1))
	biomass = 0
	dna = 0
	growth = 0
	growth_hp = 0.0
	mito_xp = 0.0
	mito_level = 0
	pending_levels = 0
	attr = {"atk": 0, "met": 0, "mem": 0}
	bonus_stats = {}
	design.attrs = attr
	design.bonus = bonus_stats
	kills = 0
	rooms_cleared = 0
	hp = -1.0
	active = true
	current = {"type": "combat", "biome": "ursuppe", "segment": 0, "room_index": 0}


## Biomasse, die bis zur nächsten Mitose-Stufe nötig ist.
func mito_need() -> float:
	return 22.0 + mito_level * 16.0


## Biomasse füllt den Wachstumsbalken. Gibt die Zahl neuer Stufen zurück.
func add_mito_xp(v: float) -> int:
	mito_xp += v
	var gained := 0
	while mito_xp >= mito_need():
		mito_xp -= mito_need()
		mito_level += 1
		gained += 1
	pending_levels += gained
	if gained > 0:
		Sfx.play("level")
	return gained


const ATTR_INFO := {
	"atk": {"name": "Angriff", "col": Color(1.0, 0.45, 0.4), "desc": "+8 % Wirkung aller Waffen-Teile"},
	"met": {"name": "Stoffwechsel", "col": Color(1.0, 0.85, 0.35), "desc": "+8 % Wirkung von Fortbewegung und Organellen, +0,3 Regeneration"},
	"mem": {"name": "Membran", "col": Color(0.45, 0.8, 1.0), "desc": "+8 % Wirkung von Schutz-Teilen, +8 Leben"},
}


## Drei Auswahlkarten für eine Mitose-Stufe; mindestens eine ist ein Grundwert.
func mitosis_choices() -> Array:
	var pool: Array = []
	for k in ["atk", "met", "mem"]:
		pool.append({"id": "attr", "attr": k, "w": 3.0, "title": "%s +1" % ATTR_INFO[k]["name"], "desc": ATTR_INFO[k]["desc"], "col": ATTR_INFO[k]["col"]})
	pool.append({"id": "cap", "w": 1.0, "title": "Zellvergrößerung", "desc": "+1 Kapazität für Teile", "col": Color(0.5, 1.0, 0.4)})
	pool.append({"id": "bud", "w": 1.4, "title": "Knospung", "desc": "Ein neues Teil (mindestens Ungewöhnlich) ins Inventar", "col": Color(0.6, 1.0, 0.9)})
	pool.append({"id": "mutate", "w": 1.0, "title": "Spontanmutation", "desc": "Ein zufälliges Teil steigt eine Raritätsstufe auf", "col": Color(1.0, 0.85, 0.4)})
	pool.append({"id": "rest", "w": 1.0 if hp < 0.0 else 2.0, "title": "Zellruhe", "desc": "Heilt 40 % Leben und lässt abgerissene Teile nachwachsen", "col": Color(1.0, 0.55, 0.65)})
	match arch:
		"bakterie":
			pool.append({"id": "stat", "stat": "resist_gain", "v": 30.0, "w": 1.2, "title": "Resistenzgene", "desc": "+30 % schnellerer Resistenzaufbau", "col": Color(0.5, 1.0, 0.8)})
		"amoebe":
			pool.append({"id": "stat", "stat": "engulf_pct", "v": 6.0, "w": 1.2, "title": "Große Nahrungsvakuole", "desc": "+6 % Phagozytose-Schwelle", "col": Color(1.0, 0.7, 0.5)})
		"virus":
			pool.append({"id": "stat", "stat": "host_cap", "v": 1.0, "w": 1.2, "title": "Replikase", "desc": "+1 gleichzeitiger Wirt", "col": Color(0.85, 0.6, 1.0)})
	var out: Array = []
	var attr_cards: Array = pool.filter(func(c): return c["id"] == "attr")
	out.append(attr_cards[rng.randi() % attr_cards.size()])
	pool.erase(out[0])
	while out.size() < 3 and not pool.is_empty():
		var tot := 0.0
		for c in pool:
			tot += float(c["w"])
		var r := rng.randf() * tot
		for c in pool:
			r -= float(c["w"])
			if r <= 0.0:
				out.append(c)
				pool.erase(c)
				break
	out.shuffle()
	return out


## Wendet eine Mitose-Karte an. Gibt einen Toast-Text zurück.
func apply_mitosis(c: Dictionary) -> String:
	pending_levels = maxi(0, pending_levels - 1)
	match c["id"]:
		"attr":
			attr[c["attr"]] = int(attr[c["attr"]]) + 1
			design.attrs = attr
			design.mark_dirty()
			return "%s steigt auf %d" % [ATTR_INFO[c["attr"]]["name"], int(attr[c["attr"]])]
		"cap":
			growth += 1
			return "Zellvergrößerung! Kapazität: %d" % capacity()
		"bud":
			var inst := PartDB.roll_part(rng, difficulty(current) + 2.0, Meta.luck(), 1)
			inventory.append(inst)
			return "Knospung: " + PartDB.inst_title(inst)
		"mutate":
			return mutate_random()
		"rest":
			design.repair_all()
			return "Zellruhe"
		"stat":
			bonus_stats[c["stat"]] = float(bonus_stats.get(c["stat"], 0.0)) + float(c["v"])
			design.bonus = bonus_stats
			design.mark_dirty()
			return c["title"]
	return ""


func capacity() -> int:
	return int(arch_def()["cap"]) + Meta.cap_bonus() + growth


func hp_bonus() -> float:
	return float(arch_def()["hp"]) + Meta.start_hp_bonus() + growth_hp


func rooms_in_seg(seg: int) -> int:
	return 1 if seg >= 3 else 3


func difficulty(info: Dictionary) -> float:
	var d: float = int(info.get("segment", 0)) * 3.5 + int(info.get("room_index", 0))
	match info.get("type", ""):
		"elite":
			d += 0.5
		"boss":
			d += 0.5
	return d


func exits_after(info: Dictionary) -> Array:
	var typ: String = info["type"]
	var seg := int(info["segment"])
	var ri := int(info["room_index"])
	if typ == "boss":
		if seg >= 3:
			return [{"type": "victory", "biome": info["biome"], "segment": seg, "room_index": ri + 1}]
		return [{"type": "hub", "biome": info["biome"], "segment": seg, "room_index": ri + 1}]
	if typ == "hub":
		var out: Array = []
		for b in PartDB.SEG_BIOMES[seg + 1]:
			out.append({"type": "combat", "biome": b, "segment": seg + 1, "room_index": 0})
		return out
	if ri >= rooms_in_seg(seg) - 1:
		return [{"type": "boss", "biome": info["biome"], "segment": seg, "room_index": ri + 1}]
	var pool := ["combat", "elite", "treasure", "mutagen"]
	pool.shuffle()
	var count := 3 if Meta.has_upgrade("third_exit") else 2
	var res: Array = []
	for i in count:
		res.append({"type": pool[i], "biome": info["biome"], "segment": seg, "room_index": ri + 1})
	return res


func _own_parts() -> Array:
	var out: Array = []
	for i in range(1, design.parts.size()):
		if not bool(design.parts[i].get("copy", false)):
			out.append(design.parts[i]["inst"])
	return out


## Mutagen: ein zufälliges Teil (Inventar oder angebaut) steigt eine Raritätsstufe auf.
func mutate_random() -> String:
	var cands: Array = []
	for inst in inventory + _own_parts():
		if int(inst["rarity"]) < 4:
			cands.append(inst)
	if cands.is_empty():
		biomass += 60
		return "Keine Teile zum Mutieren – +60 Biomasse"
	var inst: Dictionary = cands[rng.randi() % cands.size()]
	inst["rarity"] = int(inst["rarity"]) + 1
	inst["mods"].append(PartDB.roll_mod(rng, int(inst["rarity"])))
	design.mark_dirty()
	return "Mutation! " + PartDB.inst_title(inst)


## Bakterie: horizontaler Gentransfer – ein angebautes Teil erhält eine neue Mutation.
func apply_plasmid() -> String:
	var cands: Array = []
	for inst in _own_parts():
		if (inst["mods"] as Array).size() < 6:
			cands.append(inst)
	if cands.is_empty():
		dna += 3
		return "Plasmid: kein Platz für neue Gene – +3 DNA"
	var inst: Dictionary = cands[rng.randi() % cands.size()]
	var mod: Array = PartDB.roll_mod(rng, int(inst["rarity"]))
	inst["mods"].append(mod)
	design.mark_dirty()
	return "Gentransfer: %s erhält +%s %s" % [PartDB.PARTS[inst["id"]]["name"], PartDB._fmt(float(mod[1])), PartDB.STAT_NAMES.get(mod[0], mod[0])]


func end_run(victory: bool) -> void:
	if not active:
		return
	active = false
	Meta.add_dna(dna)
	Meta.data["runs"] = int(Meta.data["runs"]) + 1
	Meta.data["best_rooms"] = maxi(int(Meta.data["best_rooms"]), rooms_cleared)
	if victory:
		Meta.record_win(design.to_dict())
	else:
		Meta.record_death(design.to_dict(), difficulty(current))
	Meta.save_data()
