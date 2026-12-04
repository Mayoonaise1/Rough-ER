extends Node
## Zustand des aktuellen Laufs (Run): Archetyp, Zelle, Inventar, Ressourcen und Weg durch die Proben.

var active := false
var autopilot := false  # nur für automatische Tests
var arch := "bakterie"
var design: CellDesign
var inventory: Array = []
var biomass := 0
var dna := 0
var growth := 0
var growth_hp := 0.0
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
	kills = 0
	rooms_cleared = 0
	hp = -1.0
	active = true
	current = {"type": "combat", "biome": "ursuppe", "segment": 0, "room_index": 0}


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
