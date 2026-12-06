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
# Labor: Biosicherheitsstufe, Selektionsdruck
var bsl := 1
# Stammbaum
var ancestor_id := 0
var weakness := ""
var inherited := ""
var lineage_id := 0
var capsule_dna := 0  # beim Tod in der Sporenkapsel abgelegt
var capsule_found := 0  # in diesem Lauf geborgen
# Endosymbiose, Kolonie, Vielzelligkeit
var symbionts: Array = []
var colony := 0
var multicell := false
const MAX_SYMBIONTS := 3
var dmg_log := {"contact": 0.0, "proj": 0.0, "poison": 0.0, "area": 0.0}
var pressure := {}
var kills := 0
var rooms_cleared := 0
var hp := -1.0
var current: Dictionary = {}
var drugs_used: Array = []  # Medikamenten-Bosse dieses Laufs (keine Wiederholung)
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


const WEAKNESSES := {
	"hp": {"name": "Dünne Membran", "desc": "−15 Leben", "stats": {"hp": -15.0}},
	"speed": {"name": "Träge Erbanlage", "desc": "−10 % Tempo", "stats": {"speed_pct": -10.0}},
	"frag": {"name": "Brüchiges Gerüst", "desc": "Teile nehmen 50 % mehr Schaden", "stats": {"frag_pct": 50.0}},
}


## Bestes Erbstück eines Vorfahren: höchste Seltenheit, passend zum Archetyp.
static func best_heirloom(design_dict: Dictionary, arch_id: String) -> Dictionary:
	var best := {}
	for p in design_dict.get("parts", []):
		var id := str(p.get("id", ""))
		if id == "nucleus" or not PartDB.PARTS.has(id) or bool(p.get("copy", false)):
			continue
		if not PartDB.part_fits_arch(id, arch_id):
			continue
		if best.is_empty() or int(p.get("rarity", 0)) > int(best.get("rarity", 0)):
			best = p
	return best


func new_run(arch_id: String, p_bsl: int = 1, ancestor = null, p_body: String = "") -> void:
	clear_save()
	rng.randomize()
	bsl = clampi(p_bsl, 1, Meta.bsl_max())
	dmg_log = {"contact": 0.0, "proj": 0.0, "poison": 0.0, "area": 0.0}
	pressure = {}
	arch = arch_id
	var a: Dictionary = PartDB.ARCHETYPES[arch_id]
	var rar := 1 if Meta.has_upgrade("start_rarity") else 0
	design = build_start_design(arch_id, rar, rng)
	design.body = p_body if CellDesign.BODIES.has(p_body) else ""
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
	drugs_used = []
	rooms_cleared = 0
	ancestor_id = 0
	weakness = ""
	inherited = ""
	lineage_id = 0
	capsule_dna = 0
	capsule_found = 0
	symbionts = []
	colony = 0
	multicell = false
	if ancestor is Dictionary:
		ancestor_id = int(ancestor.get("id", 0))
		var gen := int(ancestor.get("gen", 1)) + 1
		design.cell_name = "%s %s" % [str(ancestor.get("name", "Zelle")).split(" ")[0], _roman(gen)]
		design.color = Color.html(str(ancestor.get("color", design.color.to_html(false))))
		var h := best_heirloom(ancestor.get("design", {}), arch_id)
		if not h.is_empty():
			var inst := PartDB.make_inst(str(h["id"]), maxi(0, int(h.get("rarity", 0)) - 1))
			inst["mods"] = (h.get("mods", []) as Array).duplicate(true)
			inventory.append(inst)
			inherited = str(PartDB.PARTS[str(h["id"])]["name"])
		var keys := WEAKNESSES.keys()
		weakness = keys[rng.randi() % keys.size()]
		for k in WEAKNESSES[weakness]["stats"]:
			bonus_stats[k] = float(bonus_stats.get(k, 0.0)) + float(WEAKNESSES[weakness]["stats"][k])
		design.mark_dirty()
	hp = -1.0
	active = true
	current = {"type": "combat", "biome": "ursuppe", "segment": 0, "room_index": 0}


## Endosymbionten je Gegnerrolle: dauerhafte Organellen für den Rest des Laufs.
const SYMBIONTS := {
	"rammer": {"name": "Ramm-Symbiont", "stats": {"armor": 2.0, "thorns": 6.0}},
	"sniper": {"name": "Augen-Symbiont", "stats": {"crit": 6.0}},
	"schwarm": {"name": "Schwarm-Symbiont", "stats": {"speed_pct": 8.0}},
	"teiler": {"name": "Teilungs-Symbiont", "stats": {"minion_kill": 8.0}},
	"panzer": {"name": "Panzer-Symbiont", "stats": {"hp": 25.0}},
	"heiler": {"name": "Chloroplast-Symbiont", "stats": {"regen": 1.5}},
	"faenger": {"name": "Fang-Symbiont", "stats": {"pickup": 60.0, "lifesteal": 3.0}},
	"minenleger": {"name": "Spreng-Symbiont", "stats": {"explode_kill": 10.0}},
	"kaperer": {"name": "Prophagen-Symbiont", "stats": {"dmg_pct": 10.0}},
	"": {"name": "Mitochondrien-Symbiont", "stats": {"rate_pct": 8.0, "energy_regen": 3.0}},
}


func symbiont_def(role_id: String) -> Dictionary:
	return SYMBIONTS.get(role_id, SYMBIONTS[""])


func add_symbiont(role_id: String) -> String:
	if symbionts.size() >= MAX_SYMBIONTS:
		return ""
	var sd := symbiont_def(role_id)
	symbionts.append(role_id if SYMBIONTS.has(role_id) else "")
	for k in sd["stats"]:
		bonus_stats[k] = float(bonus_stats.get(k, 0.0)) + float(sd["stats"][k])
	design.bonus = bonus_stats
	design.mark_dirty()
	return str(sd["name"])


func symbiont_text(role_id: String) -> String:
	var sd := symbiont_def(role_id)
	var parts: Array = []
	for k in sd["stats"]:
		parts.append("+%s %s" % [PartDB._fmt(float(sd["stats"][k])), PartDB.STAT_NAMES.get(k, k)])
	return "%s (%s)" % [sd["name"], ", ".join(PackedStringArray(parts))]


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
		"phage":
			pool.append({"id": "stat", "stat": "lysis_pct", "v": 25.0, "w": 1.2, "title": "Holin-Gen", "desc": "+25 % Lyseschaden", "col": Color(0.75, 0.85, 1.0)})
	# Kolonie und Vielzelligkeit
	if mito_level >= 3 and colony < 2:
		pool.append({"id": "colony", "w": 1.3, "title": "Koloniebildung", "desc": "Eine Tochterzelle bleibt bei dir: Kopie deiner Zelle mit 30 %% Leben, kämpft mit und erscheint in jeder Probe neu (%d/2)" % (colony + 1), "col": Color(0.55, 1.0, 0.75)})
	if mito_level >= 6 and colony >= 2 and not multicell:
		pool.append({"id": "multicell", "w": 3.0, "title": "Vielzelligkeit", "desc": "Die Kolonie wird ein Organismus: Tochterzellen mit 60 % Leben, dritte Tochterzelle, du erhältst +15 % Schaden und +30 Leben", "col": Color(1.0, 0.9, 0.5)})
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
		"colony":
			colony += 1
			return "Koloniebildung! Tochterzellen: %d" % colony
		"multicell":
			multicell = true
			colony = 3
			bonus_stats["dmg_pct"] = float(bonus_stats.get("dmg_pct", 0.0)) + 15.0
			bonus_stats["hp"] = float(bonus_stats.get("hp", 0.0)) + 30.0
			design.bonus = bonus_stats
			design.mark_dirty()
			return "Vielzelligkeit! Ein neuer Organismus entsteht."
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


# ------------------------------------------------------------------ Biosicherheitsstufen (BSL)

const BSL_INFO := {
	1: "Standard-Labor. Keine Zusatzregeln.",
	2: "Gegner +20 % Leben.",
	3: "Zusätzlich: Gegner +15 % Schaden, mehr kontaminierte Proben, stärkerer Selektionsdruck.",
	4: "Zusätzlich: Evolutionsknoten heilen nur halb so viel, Laborereignisse in jeder Probe.",
}


func bsl_text(level: int) -> String:
	if level <= 4:
		return BSL_INFO[level]
	return "BSL-4+%d: Zusätzlich je Stufe +15 %% Leben und Schaden der Gegner." % (level - 4)


func bsl_hp() -> float:
	var m := 1.0
	if bsl >= 2:
		m *= 1.2
	if bsl >= 5:
		m *= 1.0 + 0.15 * (bsl - 4)
	return m


func bsl_dmg() -> float:
	var m := 1.0
	if bsl >= 3:
		m *= 1.15
	if bsl >= 5:
		m *= 1.0 + 0.15 * (bsl - 4)
	return m


func bsl_dna_mult() -> float:
	return 1.0 + 0.25 * (bsl - 1)


func bsl_name() -> String:
	return "BSL-%d" % bsl if bsl <= 4 else "BSL-4+%d" % (bsl - 4)


# ------------------------------------------------------------------ Selektionsdruck

func log_damage(kind: String, amount: float) -> void:
	if dmg_log.has(kind):
		dmg_log[kind] = float(dmg_log[kind]) + amount


## Die Kulturen passen sich an die Schadensart an, mit der du am meisten tötest.
func update_pressure() -> void:
	pressure = {}
	var seg := int(current.get("segment", 0))
	var tot := 0.0
	for k in dmg_log:
		tot += float(dmg_log[k])
	if seg < 1 or tot < 200.0:
		return
	var top := ""
	var best := 0.0
	for k in dmg_log:
		if float(dmg_log[k]) > best:
			best = float(dmg_log[k])
			top = k
	var share := best / tot
	if share < 0.45:
		return
	var cap := 30.0 if bsl < 3 else 40.0
	pressure[top] = minf(cap, (share - 0.4) * 60.0 + seg * 4.0)


func pressure_mult(kind: String) -> float:
	return 1.0 - float(pressure.get(kind, 0.0)) / 100.0


const KIND_NAMES := {"contact": "Nahkampf", "proj": "Projektile", "poison": "Gift", "area": "Flächenschaden"}


func pressure_text() -> String:
	for k in pressure:
		return "Selektionsdruck: Kulturen resistent gegen %s (−%d %%)" % [KIND_NAMES[k], int(pressure[k])]
	return ""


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


## Legt beim Erzeugen der Probe fest, wer darin wartet (Champion, Medikament oder Biom-Boss),
## damit die Vorschau am Labortisch und der Kampf denselben Boss zeigen.
func pick_boss(info: Dictionary) -> Dictionary:
	info["boss_pick"] = true
	var seg := int(info.get("segment", 0))
	# Champions (eigene Siegerzellen) nur selten und erst ab Abschnitt 2
	var champ_chance: float = 0.0 if seg == 0 else (0.3 if info["biome"] == "kern" else 0.12)
	if rng.randf() < champ_chance:
		var champ = Meta.pick_champion(rng)
		if champ != null:
			info["champ"] = champ
			return info
	# Medikamente: in jedem Abschnitt gut möglich; spätestens im dritten Abschnitt garantiert einer
	var drug_chance: float = 0.3 if info["biome"] == "kern" else 0.5
	if drugs_used.is_empty() and seg == 2:
		drug_chance = 1.0
	if rng.randf() < drug_chance:
		var pool: Array = []
		for dg in PartDB.DRUG_BOSSES:
			if not drugs_used.has(dg):
				pool.append(dg)
		if pool.is_empty():
			pool = PartDB.DRUG_BOSSES.duplicate()
		var pick: String = pool[rng.randi() % pool.size()]
		drugs_used.append(pick)
		info["drug"] = pick
	return info


## Bauplan des Bosses einer Probe (für Vorschau und Kampf)
func boss_design(info: Dictionary, diff: float, p_rng: RandomNumberGenerator) -> CellDesign:
	if info.get("champ") != null:
		return CellDesign.from_dict(info["champ"]["design"])
	var drug := str(info.get("drug", ""))
	if PartDB.DRUG_DEFS.has(drug):
		return PartDB.gen_handmade_boss(drug, diff, p_rng)
	if PartDB.BOSS_DEFS.has(info["biome"]):
		return PartDB.gen_handmade_boss(info["biome"], diff, p_rng)
	return PartDB.gen_boss_design(info["biome"], diff, p_rng)


func exits_after(info: Dictionary) -> Array:
	var typ: String = info["type"]
	var seg := int(info["segment"])
	var ri := int(info["room_index"])
	if typ == "boss":
		if seg >= 3:
			return [{"type": "victory", "biome": info["biome"], "segment": seg, "room_index": ri + 1}]
		Meta.add_note("boss_" + str(info["biome"]))
		return [{"type": "hub", "biome": info["biome"], "segment": seg, "room_index": ri + 1}]
	if typ == "hub":
		var out: Array = []
		for b in PartDB.SEG_BIOMES[seg + 1]:
			out.append({"type": "combat", "biome": b, "segment": seg + 1, "room_index": 0})
		return out
	if ri >= rooms_in_seg(seg) - 1:
		return [pick_boss({"type": "boss", "biome": info["biome"], "segment": seg, "room_index": ri + 1})]
	var pool := ["combat", "elite", "treasure", "mutagen", "combat"]
	if ri >= 1 and rng.randf() < 0.35:
		pool.append("merchant")
	pool.shuffle()
	var count := 3 if Meta.has_upgrade("third_exit") else 2
	var res: Array = []
	var used := {}
	for typ2 in pool:
		if res.size() >= count:
			break
		if used.has(typ2):
			continue
		used[typ2] = true
		res.append(_decorate_exit({"type": typ2, "biome": info["biome"], "segment": seg, "room_index": ri + 1}))
	# Geheimprobe: unbeschriftet, mit Bonus
	if rng.randf() < 0.15:
		var sec: Dictionary = res[rng.randi() % res.size()]
		sec["secret"] = true
	return res


const REWARDS := ["bio", "dna", "part", "heal"]
const REWARD_NAMES := {"bio": "+Biomasse", "dna": "+DNA", "part": "+Teil", "heal": "+Heilung"}
const CURSE_SHORT := {"regen": "Schimmel", "frail": "Lysierend", "swarm": "Überwuchert", "spores": "Sporenregen"}
const CURSES := {
	"regen": "Schimmelbefall: Gegner regenerieren",
	"frail": "Lysierend: −25 % max. Leben in dieser Probe",
	"swarm": "Überwuchert: eine zusätzliche Welle",
	"spores": "Sporenregen: zufällige Minen",
}


## Belohnungsvorschau, Kontamination und Vergrößerung für einen Ausgang.
func _decorate_exit(e: Dictionary) -> Dictionary:
	e["mag"] = 40
	if e["type"] in ["combat", "elite"]:
		e["reward"] = REWARDS[rng.randi() % REWARDS.size()]
		var cchance := 0.22 if bsl < 3 else 0.4
		if rng.randf() < cchance:
			var keys := CURSES.keys()
			e["curse"] = keys[rng.randi() % keys.size()]
	return e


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


# ------------------------------------------------------------------ Spielstand des Laufs

const SAVE_PATH := "user://rough_er_run.save"
const SAVE_KEYS := ["arch", "biomass", "dna", "growth", "growth_hp", "mito_xp", "mito_level", "pending_levels",
	"attr", "bonus_stats", "bsl", "ancestor_id", "weakness", "inherited", "lineage_id", "capsule_dna", "capsule_found",
	"symbionts", "colony", "multicell", "dmg_log", "pressure", "kills", "rooms_cleared", "hp", "current", "drugs_used"]


## Speichert den Lauf am Labortisch (zwischen zwei Proben); exits sind die angebotenen Proben.
func save_run(exits: Array) -> void:
	if not active or autopilot:
		return
	var data := {"version": 1, "design": design.to_dict(), "inventory": inventory.duplicate(true), "exits": exits.duplicate(true),
		"rng_seed": rng.seed, "rng_state": rng.state, "time": Time.get_datetime_string_from_system(false, true)}
	for k in SAVE_KEYS:
		var v = get(k)
		data[k] = v.duplicate(true) if (v is Dictionary or v is Array) else v
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Lauf konnte nicht gespeichert werden")
		return
	f.store_var(data)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) and not save_summary().is_empty()


func _read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var v = f.get_var()
	return v if v is Dictionary and int(v.get("version", 0)) == 1 else {}


## Kurzinfo für das Hauptmenü, z. B. "Bakterie #3 · Probe 2 · 4 Proben geschafft"
func save_summary() -> String:
	var d := _read_save()
	if d.is_empty() or not PartDB.ARCHETYPES.has(str(d.get("arch", ""))):
		return ""
	var nm: String = str((d["design"] as Dictionary).get("name", "Zelle"))
	var cur: Dictionary = d.get("current", {})
	return "%s · Abschnitt %d · %d Proben geschafft" % [nm, int(cur.get("segment", 0)) + 1, int(d.get("rooms_cleared", 0))]


## Lädt den gespeicherten Lauf. Gibt die Proben am Labortisch zurück (leer bei Fehler).
func load_run() -> Array:
	var d := _read_save()
	if d.is_empty():
		return []
	for k in SAVE_KEYS:
		if d.has(k):
			set(k, d[k])
	design = CellDesign.from_dict(d["design"])
	design.attrs = attr
	design.bonus = bonus_stats
	design.mark_dirty()
	inventory = d.get("inventory", [])
	# Teile-IDs fortsetzen, damit neue Teile nicht mit geladenen Gruppen kollidieren
	var mx: int = int(PartDB._uid)
	for inst in inventory:
		mx = maxi(mx, int(inst.get("uid", 0)))
	for p in design.parts:
		mx = maxi(mx, maxi(int(p.get("grp", 0)), int(p["inst"].get("uid", 0))))
	PartDB._uid = mx + 1
	rng.seed = int(d.get("rng_seed", 0))
	rng.state = int(d.get("rng_state", 0))
	active = true
	return d.get("exits", [])


func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func end_run(victory: bool) -> void:
	if not active:
		return
	active = false
	clear_save()
	dna = int(round(dna * bsl_dna_mult()))
	if not victory:
		# Sporenkapsel: ein Teil der DNA bleibt in der Probe zurück und kann im nächsten Lauf geborgen werden.
		capsule_dna = int(dna * 0.4) + int(biomass / 10)
		dna -= int(dna * 0.4)
		if capsule_dna > 0:
			Meta.data["capsule"] = {"dna": capsule_dna, "segment": int(current.get("segment", 0)),
				"room": int(current.get("room_index", 0)), "name": design.cell_name, "color": design.color.to_html(false)}
	Meta.add_dna(dna)
	var parent = Meta.lineage_get(ancestor_id) if ancestor_id > 0 else null
	lineage_id = Meta.add_lineage({"name": design.cell_name, "arch": arch, "parent": ancestor_id,
		"gen": (int(parent.get("gen", 1)) + 1) if parent != null else 1,
		"rooms": rooms_cleared, "won": victory, "bsl": bsl, "kills": kills, "color": design.color.to_html(false),
		"weak": weakness, "design": design.to_dict()})
	Meta.data["runs"] = int(Meta.data["runs"]) + 1
	Meta.data["best_rooms"] = maxi(int(Meta.data["best_rooms"]), rooms_cleared)
	if victory:
		Meta.record_win(design.to_dict())
	else:
		Meta.record_death(design.to_dict(), difficulty(current))
	Meta.save_data()


static func _roman(n: int) -> String:
	var vals := [[10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]
	var out := ""
	for v in vals:
		while n >= int(v[0]):
			out += str(v[1])
			n -= int(v[0])
	return out
