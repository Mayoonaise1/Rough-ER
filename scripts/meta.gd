extends Node
## Metaprogression: dauerhafte DNA, Freischaltungen, Kryo-Archiv (gescheiterte Zellen)
## und Champions (siegreiche Zellen, die später als Bosse auftreten).

const SAVE_PATH := "user://rough_er_meta.json"

const UPGRADES := [
	{"id": "hp1", "name": "Dicke Membran I", "desc": "+20 Start-Leben", "cost": 30},
	{"id": "cap1", "name": "Zellwachstum I", "desc": "+1 Teile-Kapazität", "cost": 40},
	{"id": "reroll", "name": "Mutagene Auslage", "desc": "Der Shop im Brutschrank kann neu gewürfelt werden.", "cost": 50},
	{"id": "recipes", "name": "Evolutionsrezepte", "desc": "Kreuz-Fusionen: zwei verschiedene Teile verschmelzen zu einem neuen Teil.", "cost": 60},
	{"id": "hp2", "name": "Dicke Membran II", "desc": "+20 Start-Leben", "cost": 70},
	{"id": "luck1", "name": "Glückliche Gene I", "desc": "Höhere Chance auf seltene Teile.", "cost": 80},
	{"id": "cap2", "name": "Zellwachstum II", "desc": "+1 Teile-Kapazität", "cost": 90},
	{"id": "third_exit", "name": "Strömungssinn", "desc": "Am Labortisch steht eine zusätzliche Probe zur Wahl.", "cost": 90},
	{"id": "start_part", "name": "Erbgut", "desc": "Starte jeden Lauf mit einem zufälligen ungewöhnlichen Teil.", "cost": 110},
	{"id": "start_rarity", "name": "Veredelte Startteile", "desc": "Deine Startteile sind ungewöhnlich.", "cost": 140},
	{"id": "hp3", "name": "Dicke Membran III", "desc": "+20 Start-Leben", "cost": 150},
	{"id": "cap3", "name": "Zellwachstum III", "desc": "+1 Teile-Kapazität", "cost": 160},
	{"id": "luck2", "name": "Glückliche Gene II", "desc": "Noch höhere Chance auf seltene Teile.", "cost": 200},
	{"id": "cap4", "name": "Zellwachstum IV", "desc": "+1 Teile-Kapazität", "cost": 260},
	{"id": "cap5", "name": "Zellwachstum V", "desc": "+1 Teile-Kapazität", "cost": 380},
]

var data: Dictionary = {}


func _ready() -> void:
	load_data()


func default_data() -> Dictionary:
	return {"dna": 0, "unlocked": [], "upgrades": [], "graveyard": [], "champions": [],
		"runs": 0, "wins": 0, "best_rooms": 0, "found_boss_parts": [], "archetypes": [],
		"bsl_max": 1, "notes": [], "lineage": [], "next_id": 1}


func load_data() -> void:
	data = default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		for k in parsed:
			data[k] = parsed[k]


func save_data() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t"))


func dna() -> int:
	return int(data["dna"])


func add_dna(v: int) -> void:
	data["dna"] = dna() + v


func has_upgrade(id: String) -> bool:
	return (data["upgrades"] as Array).has(id)


func buy_upgrade(id: String) -> bool:
	for u in UPGRADES:
		if u["id"] == id and not has_upgrade(id) and dna() >= int(u["cost"]):
			data["dna"] = dna() - int(u["cost"])
			data["upgrades"].append(id)
			save_data()
			return true
	return false


func arch_unlocked(id: String) -> bool:
	var a: Dictionary = PartDB.ARCHETYPES[id]
	return bool(a.get("start", false)) or (data.get("archetypes", []) as Array).has(id)


func part_unlocked(id: String) -> bool:
	var u := int(PartDB.PARTS[id]["unlock"])
	return u == 0 or (u > 0 and (data["unlocked"] as Array).has(id))


func buy_part(id: String) -> bool:
	var cost := int(PartDB.PARTS[id]["unlock"])
	if cost <= 0 or part_unlocked(id) or dna() < cost:
		return false
	data["dna"] = dna() - cost
	data["unlocked"].append(id)
	save_data()
	return true


func _count_prefix(prefix: String) -> int:
	var n := 0
	for u in data["upgrades"]:
		if str(u).begins_with(prefix):
			n += 1
	return n


func cap_bonus() -> int:
	return _count_prefix("cap")


func start_hp_bonus() -> float:
	return 20.0 * _count_prefix("hp")


func luck() -> float:
	return 0.5 * _count_prefix("luck")


func record_death(design: Dictionary, depth: float) -> void:
	var g: Array = data["graveyard"]
	g.append({"design": design, "depth": depth})
	while g.size() > 40:
		g.pop_front()


# ------------------------------------------------------------------ Stammbaum

func add_lineage(rec: Dictionary) -> int:
	var id := int(data.get("next_id", 1))
	data["next_id"] = id + 1
	rec["id"] = id
	var l: Array = data.get("lineage", [])
	data["lineage"] = l
	l.append(rec)
	while l.size() > 60:
		l.pop_front()
	return id


func lineage_get(id: int):
	for r in data.get("lineage", []):
		if int(r["id"]) == id:
			return r
	return null


## Archetypen entdecken: gibt den Namen zurück, wenn neu.
func discover_arch(id: String) -> String:
	var a: Array = data.get("archetypes", [])
	data["archetypes"] = a
	if a.has(id) or bool(PartDB.ARCHETYPES[id].get("start", false)):
		return ""
	a.append(id)
	save_data()
	return str(PartDB.ARCHETYPES[id]["name"])


# ------------------------------------------------------------------ Zellcodes

const CODE_PREFIX := "RER1:"


func encode_design(d: Dictionary) -> String:
	var raw := JSON.stringify(d).to_utf8_buffer()
	return CODE_PREFIX + Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))


func decode_design(code: String):
	code = code.strip_edges()
	if not code.begins_with(CODE_PREFIX):
		return null
	var body := code.substr(CODE_PREFIX.length())
	if body.length() % 4 != 0 or body.length() < 8:
		return null
	var b := Marshalls.base64_to_raw(body)
	if b.is_empty():
		return null
	var raw := b.decompress_dynamic(200000, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty():
		return null
	var parsed = JSON.parse_string(raw.get_string_from_utf8())
	if not (parsed is Dictionary) or not parsed.has("parts") or not (parsed["parts"] is Array):
		return null
	if (parsed["parts"] as Array).size() > 60:
		return null
	return parsed


func import_champion(d: Dictionary) -> void:
	d["name"] = str(d.get("name", "Import")).left(40)
	var c: Array = data["champions"]
	c.append({"design": d, "imported": true})
	while c.size() > 20:
		c.pop_front()
	save_data()


func bsl_max() -> int:
	return maxi(1, int(data.get("bsl_max", 1)))


## Laborjournal-Notizen: kurze Einträge, die man durch Entdeckungen freischaltet.
const NOTES := {
	"start": "Tag 1. Die Kulturen reagieren auf jede Veränderung. Ich protokolliere alles.",
	"death": "Eine Zelle ist zerfallen. Ich friere die Reste ein, vielleicht taucht ihr Erbgut wieder auf.",
	"pressure": "Selektionsdruck: Die Kulturen werden resistent gegen das, womit ich sie am häufigsten töte. Abwechslung hilft.",
	"contaminated": "Kontaminierte Proben sind gefährlich, aber die Ausbeute ist doppelt so hoch.",
	"merchant": "Ein Kollege hat eine Tauschprobe dagelassen. Biomasse gegen Teile, keine Fragen.",
	"secret": "Unbeschriftete Probe. Wer sie verwechselt hat, weiß niemand. Der Inhalt ist meist wertvoll.",
	"mag": "Objektivwechsel: 10× zeigt viele kleine Zellen, 100× wenige riesige. Die Ausbeute steigt mit der Vergrößerung.",
	"event_stain": "Gram-Färbung: Gefärbte Zellen sind leichter zu treffen. Sie nehmen mehr Schaden.",
	"event_pipette": "Pipette: Saugt alles in der Nähe an oder tropft frisches Nährmedium auf.",
	"event_uv": "UV-Lampe: Der Lichtstreifen verbrennt alles. Wer zu lange darin bleibt, mutiert.",
	"event_temp": "Temperatur: Wärme beschleunigt alle Zellen, Kälte macht sie träge.",
	"boss_ursuppe": "Die Ur-Amöbe ist besiegt. Ihr Tentakel peitscht noch im Probenglas.",
	"boss_schlot": "Der Schlotwurm wirft seinen Panzer ab, wenn er verzweifelt.",
	"boss_eis": "Die Frostdiatomee kristallisiert in Wellen. Zwischen den Novas ist sie verwundbar.",
	"boss_saeure": "Die Prionenkönigin heilt sich einmal. Schaden aufsparen.",
	"boss_blut": "Die Makrophage zieht ihre Beute heran. Abstand halten und Fänger zuerst töten.",
	"bsl_2": "Freigabe für BSL-2 erteilt. Strengere Auflagen, mehr DNA.",
	"bsl_3": "Freigabe für BSL-3. Die Kulturen sind aggressiver.",
	"bsl_4": "BSL-4. Nur mit Vollschutz. Jeder Fehler ist tödlich.",
	"symbiosis": "Endosymbiose beobachtet: Eine geschwächte Zelle wurde aufgenommen und lebt als Organelle weiter. So entstanden einst die Mitochondrien.",
	"colony": "Die Tochterzellen trennen sich nicht mehr. Eine Kolonie entsteht.",
	"multicell": "Vielzelligkeit! Die Kolonie arbeitet als ein Organismus.",
	"kaperer": "Kaperer-Phagen injizieren ihr Erbgut in fremde Organellen und legen sie lahm. Sie zuerst bekämpfen.",
	"drug_penicillin": "Penicillin (1928, Alexander Fleming) blockiert den Aufbau der bakteriellen Zellwand. Viren haben keine Zellwand, deshalb hilft es gegen sie nicht.",
	"drug_paracetamol": "Paracetamol lindert Schmerzen und senkt Fieber. In hoher Dosis entsteht in der Leber das giftige Abbauprodukt NAPQI.",
	"drug_ibuprofen": "Ibuprofen hemmt die Enzyme COX-1 und COX-2 und damit Entzündungsbotenstoffe. Es wirkt schmerzstillend und entzündungshemmend.",
	"drug_aciclovir": "Aciclovir wird nur in virusinfizierten Zellen aktiviert und stoppt dort die Vermehrung des Erbguts. Gegen Bakterien wirkt es nicht.",
	"drug_cortison": "Cortison dämpft das Immunsystem. Entzündungen klingen ab, aber Erreger haben es leichter.",
	"fusion_error": "Fusionsfehler: Die Replikation ist nicht fehlerfrei. Manchmal schadet die Mutation, selten hilft sie.",
}


func add_note(id: String) -> bool:
	var n: Array = data.get("notes", [])
	data["notes"] = n
	if n.has(id) or not NOTES.has(id):
		return false
	n.append(id)
	save_data()
	return true


func record_win(design: Dictionary) -> void:
	var nb := maxi(bsl_max(), Run.bsl + 1)
	if nb > bsl_max():
		data["bsl_max"] = nb
		add_note("bsl_%d" % mini(nb, 4))
	var c: Array = data["champions"]
	c.append({"design": design})
	while c.size() > 20:
		c.pop_front()
	data["wins"] = int(data["wins"]) + 1


func pick_ghost(diff: float, rng: RandomNumberGenerator):
	var fit: Array = []
	for g in data["graveyard"]:
		if float(g["depth"]) <= diff + 2.5:
			fit.append(g)
	if fit.is_empty():
		return null
	return fit[rng.randi() % fit.size()]


func pick_champion(rng: RandomNumberGenerator):
	var c: Array = data["champions"]
	if c.is_empty():
		return null
	return c[rng.randi() % c.size()]
