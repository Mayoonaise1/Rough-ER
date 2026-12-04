extends Node
## Zustand des aktuellen Laufs (Run): Zelle, Inventar, Ressourcen und Weg durch die Welt.

const STARTS := {
	"swimmer": {"name": "Schwimmer", "desc": "Schnell nach vorn, rammt Gegner mit dem Stachel. Rückwärts träge.",
		"color": Color(0.3, 0.85, 1.0),
		"parts": [["flagellum", -1, 0, 3], ["spike", 1, 0, 0], ["cilia", 0, 1, 1], ["cilia", 1, -1, 5]]},
	"predator": {"name": "Räuber", "desc": "Wendiger Nahkämpfer mit Kiefer. Heilt sich durch Bisse.",
		"color": Color(1.0, 0.55, 0.35),
		"parts": [["mouth", 1, 0, 0], ["cilia", 0, 1, 1], ["cilia", 1, -1, 5]]},
	"toxic": {"name": "Toxiker", "desc": "Fernkämpfer: Giftblasen aus sicherer Distanz.",
		"color": Color(0.6, 1.0, 0.35),
		"parts": [["toxin", 1, 0, 0], ["flagellum", -1, 0, 3], ["mito", 0, 1, 1]]},
}
const BASE_CAPACITY := 6

var active := false
var design: CellDesign
var inventory: Array = []
var biomass := 0
var dna := 0
var growth := 0
var kills := 0
var rooms_cleared := 0
var hp := -1.0
var start_id := ""
var current: Dictionary = {}
var rng := RandomNumberGenerator.new()


func new_run(sid: String) -> void:
	rng.randomize()
	start_id = sid
	var st: Dictionary = STARTS[sid]
	design = CellDesign.new()
	design.init_nucleus()
	design.color = st["color"]
	design.cell_name = "%s #%d" % [st["name"], int(Meta.data["runs"]) + 1]
	var rar := 1 if Meta.has_upgrade("start_rarity") else 0
	for p in st["parts"]:
		design.add_part(PartDB.make_inst(p[0], rar, rng), p[1], p[2], p[3])
	inventory = []
	if Meta.has_upgrade("start_part"):
		inventory.append(PartDB.roll_part(rng, 0.0, 0.0, 1))
	biomass = 0
	dna = 0
	growth = 0
	kills = 0
	rooms_cleared = 0
	hp = -1.0
	active = true
	current = {"type": "combat", "biome": "ursuppe", "segment": 0, "room_index": 0}


func capacity() -> int:
	return BASE_CAPACITY + Meta.cap_bonus() + growth


func hp_bonus() -> float:
	return 40.0 + Meta.start_hp_bonus()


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
			return [{"type": "victory"}]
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


## Mutagen: ein zufälliges Teil (Inventar oder angebaut) steigt eine Raritätsstufe auf.
func mutate_random() -> String:
	var cands: Array = []
	for inst in inventory:
		if int(inst["rarity"]) < 4:
			cands.append(inst)
	for i in range(1, design.parts.size()):
		var inst: Dictionary = design.parts[i]["inst"]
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
