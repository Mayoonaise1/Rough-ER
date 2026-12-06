extends Node
## Zentrale Datenbank: Teile, Raritäten, Mutationen, Fusionsrezepte, Biome
## und Generatoren für Gegner- und Boss-Zellen.

const RARITY_NAMES := ["Gewöhnlich", "Ungewöhnlich", "Selten", "Episch", "Legendär"]
const RARITY_MULT := [1.0, 1.3, 1.7, 2.25, 3.0]
const RARITY_MODS := [0, 1, 1, 2, 3]
var RARITY_COLORS := [
	Color(0.85, 0.88, 0.9), Color(0.35, 0.95, 0.45), Color(0.35, 0.6, 1.0),
	Color(0.78, 0.4, 1.0), Color(1.0, 0.62, 0.15)]

const STAT_NAMES := {
	"hp": "Leben", "armor": "Panzerung", "regen": "Regeneration/s", "energy": "Max. Energie",
	"energy_regen": "Energie/s", "dmg_pct": "% Schaden", "rate_pct": "% Angriffstempo",
	"lifesteal": "% Lebensraub", "crit": "% Krit-Chance", "dodge": "% Ausweichen",
	"thorns": "Dornen-Schaden", "reflect": "% Projektil-Reflexion", "omni": "Rundum-Tempo",
	"turn": "Drehtempo", "pickup": "Sammelradius", "dna_pct": "% DNA", "bio_pct": "% Biomasse",
	"kill_heal": "Heilung pro Kill", "explode_kill": "% Explosion bei Kill",
	"minion_kill": "% Klon bei Kill", "proj_bonus": "Zusatz-Projektile",
	"pierce_bonus": "Durchschlag", "speed_pct": "% Tempo", "poison_pct": "% Giftschaden",
	"resist_gain": "% Resistenz-Aufbau", "engulf_pct": "% Verschlingen-Schwelle", "digest_heal": "% Verdauungsheilung",
	"host_cap": "max. Wirte", "host_pct": "% Wirt-Stärke", "infect_amp": "% Schaden gegen Infizierte",
	"cheat_death": "Todesrettung pro Raum", "lysis_pct": "% Lyseschaden", "lysis_clones": "Lyse-Klone", "frag_pct": "% Teilschaden",
	"dash_cdr": "% kürzere Sprint-Abklingzeit",
}

const MOD_POOL := [
	["dmg_pct", 8, 16], ["rate_pct", 6, 12], ["hp", 10, 25], ["crit", 3, 8], ["speed_pct", 4, 9],
	["regen", 0.5, 1.5], ["lifesteal", 2, 5], ["armor", 1, 3], ["energy_regen", 2, 5],
	["thorns", 4, 10], ["pickup", 25, 60], ["explode_kill", 8, 16], ["poison_pct", 15, 30],
	["dodge", 2, 5],
]
const RARE_MODS := [["proj_bonus", 1, 1], ["pierce_bonus", 1, 1], ["minion_kill", 6, 12]]

# unlock: 0 = von Anfang an, >0 = DNA-Kosten im Laborjournal, -1 = Kern, -2 = nur Fusion, -3 = nur Boss
var PARTS := {
	"nucleus": {"name": "Zellkern", "desc": "Das Herz deiner Zelle. Kann nicht entfernt werden.", "cat": "core",
		"col": Color(0.95, 0.85, 0.4), "shape": "nucleus", "unlock": -1,
		"stats": {"hp": 60.0, "energy": 50.0, "energy_regen": 10.0}, "mass": 2.0},

	# ---------- Fortbewegung ----------
	"flagellum": {"name": "Geißel", "desc": "Schiebt die Zelle entgegen der Schwanzrichtung. Hinten angebracht = schnell vorwärts.",
		"cat": "move", "col": Color(0.4, 1.0, 0.8), "shape": "flagellum", "unlock": 0, "thrust": 160.0, "mass": 0.6},
	"cilia": {"name": "Wimpern", "desc": "Feine Härchen: Tempo in alle Richtungen und mehr Wendigkeit.",
		"cat": "move", "col": Color(0.6, 0.9, 1.0), "shape": "cilia", "unlock": 0,
		"stats": {"omni": 38.0, "turn": 1.2}, "mass": 0.4},
	"pseudopod": {"arch": ["amoebe"], "name": "Scheinfüßchen", "desc": "Zäher Fortsatz: etwas Schub, etwas Leben.",
		"cat": "move", "col": Color(0.9, 0.7, 1.0), "shape": "pseudopod", "unlock": 0, "thrust": 70.0,
		"stats": {"omni": 15.0, "hp": 12.0}, "mass": 0.8},
	"jet": {"name": "Kontraktile Düse", "desc": "[Leertaste] Stoßartiger Sprint – in Schubrichtung der Düse.",
		"cat": "move", "col": Color(0.5, 0.8, 1.0), "shape": "jet", "unlock": 40,
		"weapon": {"type": "dash", "power": 680.0, "cd": 1.5}, "mass": 0.7},
	"twin_flagellum": {"arch": ["bakterie"], "name": "Doppelgeißel", "desc": "Zwei verdrillte Geißeln: enormer Schub, kostet Energie-Regeneration.",
		"cat": "move", "col": Color(0.3, 1.0, 0.6), "shape": "twin", "unlock": 70, "thrust": 260.0,
		"stats": {"energy_regen": -2.0}, "mass": 0.9},
	"fin": {"name": "Gleitmembran", "desc": "Flossensaum: Schub, Wendigkeit und Ausweichen.",
		"cat": "move", "col": Color(0.4, 0.9, 1.0), "shape": "fin", "unlock": 55, "thrust": 80.0,
		"stats": {"turn": 1.5, "dodge": 4.0}, "mass": 0.5},

	"schubgeissel": {"name": "Schubgeißel", "desc": "Kräftige S-Geißel: Schub und [Leertaste] Sprint in Gegenrichtung der Geißel.",
		"cat": "move", "col": Color("5ce4cc"), "shape": "schubgeissel", "unlock": 35, "thrust": 140.0,
		"weapon": {"type": "dash", "power": 560.0, "cd": 1.4}, "mass": 0.6},

	# ---------- Waffen ----------
	"sichelkiefer": {"name": "Sichelkiefer", "desc": "[LMT] Zwei Sicheln an einem Gelenk: schließen blitzschnell und halten das Ziel kurz fest.",
		"cat": "weapon", "col": Color("5ce4cc"), "shape": "sichelkiefer", "unlock": 45,
		"weapon": {"type": "melee", "dmg": 22.0, "cd": 0.8, "range": 50.0, "arc": 1.1, "heal": 0.0, "knock": 0.0, "stun": 0.35}, "mass": 0.7},
	"widerhakendorn": {"name": "Widerhakendorn", "desc": "[LMT] Schnellt weit vor und zieht das getroffene Ziel mit den Widerhaken heran.",
		"cat": "weapon", "col": Color("f75366"), "shape": "widerhakendorn", "unlock": 55,
		"weapon": {"type": "melee", "dmg": 18.0, "cd": 0.9, "range": 74.0, "arc": 0.45, "heal": 0.0, "knock": -280.0}, "mass": 0.8},
	"sporentrichter": {"name": "Sporentrichter", "desc": "[LMT] Stößt eine kurze, giftige Sporenwolke in einem breiten Fächer aus.",
		"cat": "weapon", "col": Color("ae73ef"), "shape": "sporentrichter", "unlock": 50,
		"weapon": {"type": "shooter", "dmg": 5.0, "cd": 0.9, "speed": 320.0, "count": 5, "spread": 0.6, "pierce": 1,
			"energy": 7.0, "poison": 4.0, "slow": 0.0, "homing": false, "radial": false, "life": 0.45, "size": 8.0}, "mass": 0.6},
	"pulsvakuole": {"name": "Pulsvakuole", "desc": "[RMT] Baut Druck auf und stößt Gegner mit einer Ringwelle weit weg.",
		"cat": "weapon", "col": Color("5ce4cc"), "shape": "pulsvakuole", "unlock": 50,
		"weapon": {"type": "pulse", "dmg": 12.0, "cd": 2.0, "radius": 125.0, "energy": 18.0, "knock": 560.0, "stun": 0.0}, "mass": 0.6},
	"spike": {"name": "Stachel", "desc": "Kontaktschaden in Spitzenrichtung. Je schneller du bist, desto härter – rammen!",
		"cat": "weapon", "col": Color(1.0, 0.45, 0.45), "shape": "spike", "unlock": 0,
		"weapon": {"type": "spike", "dmg": 14.0}, "mass": 0.5},
	"mouth": {"name": "Kiefer", "desc": "[LMT] Beißt in seine Richtung. Heilt um einen Teil des Schadens.",
		"cat": "weapon", "col": Color(1.0, 0.6, 0.3), "shape": "mouth", "unlock": 0,
		"weapon": {"type": "melee", "dmg": 20.0, "cd": 0.55, "range": 36.0, "arc": 1.4, "heal": 0.25, "knock": 180.0}, "mass": 0.7},
	"claw": {"name": "Chitinklaue", "desc": "[LMT] Schnelle Hiebe in weitem Bogen.",
		"cat": "weapon", "col": Color(1.0, 0.8, 0.4), "shape": "claw", "unlock": 30,
		"weapon": {"type": "melee", "dmg": 11.0, "cd": 0.28, "range": 42.0, "arc": 2.0, "heal": 0.0, "knock": 90.0}, "mass": 0.6},
	"toxin": {"arch": ["bakterie"], "name": "Toxinvakuole", "desc": "[LMT] Verschießt Giftblasen in ihre Richtung.",
		"cat": "weapon", "col": Color(0.6, 1.0, 0.2), "shape": "toxin", "unlock": 0,
		"weapon": {"type": "shooter", "dmg": 9.0, "cd": 0.5, "speed": 520.0, "count": 1, "spread": 0.0, "pierce": 0,
			"energy": 4.0, "poison": 5.0, "slow": 0.0, "homing": false, "radial": false, "life": 1.2, "size": 7.0}, "mass": 0.6},
	"spore": {"name": "Sporenkanone", "desc": "[LMT] Streut drei Sporen in einem Fächer.",
		"cat": "weapon", "col": Color(1.0, 0.9, 0.3), "shape": "spore", "unlock": 35,
		"weapon": {"type": "shooter", "dmg": 7.0, "cd": 0.7, "speed": 480.0, "count": 3, "spread": 0.35, "pierce": 0,
			"energy": 6.0, "poison": 0.0, "slow": 0.0, "homing": false, "radial": false, "life": 1.0, "size": 5.0}, "mass": 0.6},
	"needle": {"arch": ["bakterie"], "name": "Nadelwerfer", "desc": "[LMT] Sehr schnelle Kalknadeln.",
		"cat": "weapon", "col": Color(0.9, 0.95, 1.0), "shape": "needle", "unlock": 45,
		"weapon": {"type": "shooter", "dmg": 6.0, "cd": 0.16, "speed": 820.0, "count": 1, "spread": 0.06, "pierce": 0,
			"energy": 2.0, "poison": 0.0, "slow": 0.0, "homing": false, "radial": false, "life": 0.8, "size": 4.0}, "mass": 0.5},
	"electro": {"name": "Elektrozyt", "desc": "[RMT] Elektrischer Puls um das Organ, betäubt kurz.",
		"cat": "weapon", "col": Color(0.5, 0.8, 1.0), "shape": "electro", "unlock": 50,
		"weapon": {"type": "pulse", "dmg": 28.0, "cd": 2.5, "radius": 110.0, "energy": 25.0, "knock": 320.0, "stun": 0.6}, "mass": 0.7},
	"acid": {"name": "Säurehülle", "desc": "Ätzende Aura: schadet allen Gegnern in der Nähe des Organs.",
		"cat": "weapon", "col": Color(0.8, 1.0, 0.3), "shape": "acid", "unlock": 60,
		"weapon": {"type": "aura", "dps": 10.0, "radius": 60.0}, "mass": 0.6},
	"harpoon": {"arch": ["bakterie"], "name": "Pilus-Harpune", "desc": "[LMT] Langsamer, durchschlagender Pfeil.",
		"cat": "weapon", "col": Color(0.9, 0.6, 1.0), "shape": "harpoon", "unlock": 65,
		"weapon": {"type": "shooter", "dmg": 24.0, "cd": 0.9, "speed": 700.0, "count": 1, "spread": 0.0, "pierce": 3,
			"energy": 8.0, "poison": 0.0, "slow": 0.0, "homing": false, "radial": false, "life": 1.1, "size": 6.0}, "mass": 0.7},
	"lance": {"name": "Kalkdorn", "desc": "Riesiger Stachel: brutaler Rammschaden, aber schwer.",
		"cat": "weapon", "col": Color(1.0, 0.3, 0.5), "shape": "lance", "unlock": 80,
		"weapon": {"type": "spike", "dmg": 30.0}, "mass": 1.4},
	"stinger": {"name": "Nesselkapsel", "desc": "[LMT] Schwerer Nesselschuss, verlangsamt stark.",
		"cat": "weapon", "col": Color(1.0, 0.5, 0.8), "shape": "stinger", "unlock": 55,
		"weapon": {"type": "shooter", "dmg": 32.0, "cd": 1.3, "speed": 600.0, "count": 1, "spread": 0.0, "pierce": 0,
			"energy": 10.0, "poison": 0.0, "slow": 1.5, "homing": false, "radial": false, "life": 1.2, "size": 9.0}, "mass": 0.8},

	# ---------- Verteidigung ----------
	"wall": {"name": "Zellwand", "desc": "Robuste Wand: Leben und Panzerung. Schwer.",
		"cat": "defense", "col": Color(0.7, 0.75, 0.6), "shape": "wall", "unlock": 0,
		"stats": {"hp": 30.0, "armor": 3.0}, "mass": 1.3},
	"slime": {"name": "Schleimkapsel", "desc": "Glitschige Hülle: Leben und Ausweichen.",
		"cat": "defense", "col": Color(0.6, 1.0, 0.8), "shape": "slime", "unlock": 30,
		"stats": {"hp": 16.0, "dodge": 6.0}, "mass": 0.6},
	"mirror": {"name": "Spiegelmembran", "desc": "Reflektiert Projektile und verletzt Angreifer im Nahkampf.",
		"cat": "defense", "col": Color(0.8, 0.9, 1.0), "shape": "mirror", "unlock": 75,
		"stats": {"thorns": 8.0, "reflect": 15.0}, "mass": 0.8},
	"chitin": {"name": "Chitinpanzer", "desc": "Dicke Panzerung, macht etwas träge.",
		"cat": "defense", "col": Color(0.8, 0.6, 0.3), "shape": "chitin", "unlock": 40,
		"stats": {"armor": 7.0, "omni": -6.0}, "mass": 1.5},

	# ---------- Organellen ----------
	"faltenkraftwerk": {"name": "Faltenkraftwerk", "desc": "Fünf Falten laden den Sprint: Energie-Regeneration und kürzere Sprint-Abklingzeit.",
		"cat": "utility", "col": Color("ed9660"), "shape": "faltenkraftwerk", "unlock": 45,
		"stats": {"energy_regen": 6.0, "dash_cdr": 20.0}, "mass": 0.5},
	"mito": {"name": "Mitochondrium", "desc": "Kraftwerk: Energie-Regeneration und Angriffstempo.",
		"cat": "utility", "col": Color(1.0, 0.5, 0.4), "shape": "mito", "unlock": 0,
		"stats": {"energy_regen": 9.0, "rate_pct": 6.0}, "mass": 0.5},
	"chloro": {"name": "Chloroplast", "desc": "Photosynthese: regeneriert Leben.",
		"cat": "utility", "col": Color(0.3, 0.95, 0.3), "shape": "chloro", "unlock": 0,
		"stats": {"regen": 1.6}, "mass": 0.5},
	"vacuole": {"name": "Speichervakuole", "desc": "Mehr Energie und größerer Sammelradius.",
		"cat": "utility", "col": Color(0.5, 0.75, 1.0), "shape": "vacuole", "unlock": 25,
		"stats": {"energy": 40.0, "pickup": 50.0}, "mass": 0.5},
	"ribosome": {"name": "Ribosom", "desc": "Proteinfabrik: mehr Schaden.",
		"cat": "utility", "col": Color(0.9, 0.4, 0.6), "shape": "ribosome", "unlock": 35,
		"stats": {"dmg_pct": 14.0}, "mass": 0.4},
	"lyso": {"arch": ["amoebe"], "name": "Lysosom", "desc": "Verdaut Beute: Heilung pro Kill und Lebensraub.",
		"cat": "utility", "col": Color(0.85, 0.3, 0.9), "shape": "lyso", "unlock": 0,
		"stats": {"kill_heal": 5.0, "lifesteal": 2.0}, "mass": 0.4},
	"eye": {"name": "Augenfleck", "desc": "Lichtsinn: höhere kritische Trefferchance.",
		"cat": "utility", "col": Color(1.0, 0.3, 0.3), "shape": "eye", "unlock": 40,
		"stats": {"crit": 9.0}, "mass": 0.3},
	"golgi": {"name": "Golgi-Apparat", "desc": "Verpackt Wirkstoffe schneller: Angriffstempo.",
		"cat": "utility", "col": Color(1.0, 0.75, 0.4), "shape": "golgi", "unlock": 50,
		"stats": {"rate_pct": 16.0}, "mass": 0.4},
	"mitosis": {"name": "Mitosekern", "desc": "Schnürt regelmäßig einen kleinen Kampfklon ab.",
		"cat": "utility", "col": Color(0.7, 1.0, 0.9), "shape": "mitosis", "unlock": 90,
		"weapon": {"type": "spawner", "cd": 9.0}, "mass": 0.8},
	"plasmid": {"arch": ["bakterie"], "name": "Plasmid", "desc": "Fremde Gene: mehr DNA und Biomasse.",
		"cat": "utility", "col": Color(0.4, 1.0, 1.0), "shape": "plasmid", "unlock": 60,
		"stats": {"dna_pct": 25.0, "bio_pct": 15.0}, "mass": 0.2},
	"peroxi": {"arch": ["bakterie"], "name": "Peroxisom", "desc": "Reaktive Stoffe: mehr Giftschaden, Gegner explodieren manchmal.",
		"cat": "utility", "col": Color(1.0, 1.0, 0.5), "shape": "peroxi", "unlock": 85,
		"stats": {"poison_pct": 40.0, "explode_kill": 8.0}, "mass": 0.4},

	# ---------- Struktur ----------
	"zyto": {"name": "Zytoskelett", "desc": "Leitbahn: Teile, die über sie mit dem Kern verbunden sind, verlieren keine Kraft durch Entfernung. Belegt keinen Platz.",
		"cat": "struct", "col": Color(0.55, 0.95, 0.85), "shape": "zyto", "unlock": 0, "free_slot": true, "mass": 0.1},

	# ---------- Archetyp-Teile ----------
	"endospore": {"arch": ["bakterie"], "name": "Endospore", "desc": "Überdauerungsform: rettet dich einmal pro Raum vor dem Tod.",
		"cat": "defense", "col": Color(0.95, 0.85, 0.55), "shape": "endospore", "unlock": 50,
		"stats": {"cheat_death": 1.0, "hp": 10.0}, "mass": 0.6},
	"efflux": {"arch": ["bakterie"], "name": "Effluxpumpe", "desc": "Pumpt Schadstoffe hinaus: Resistenzen bauen sich schneller und höher auf.",
		"cat": "utility", "col": Color(0.4, 0.9, 0.9), "shape": "efflux", "unlock": 40,
		"stats": {"resist_gain": 60.0, "regen": 0.5}, "mass": 0.4},
	"food_vac": {"arch": ["amoebe"], "name": "Nahrungsvakuole", "desc": "Verschlingt größere Beute und verdaut sie nahrhafter.",
		"cat": "utility", "col": Color(1.0, 0.75, 0.5), "shape": "vacuole", "unlock": 0,
		"stats": {"engulf_pct": 10.0, "digest_heal": 40.0}, "mass": 0.5},
	"ecto": {"arch": ["amoebe"], "name": "Ektoplasma", "desc": "Zähflüssige Außenschicht: viel Leben und Regeneration.",
		"cat": "defense", "col": Color(1.0, 0.65, 0.55), "shape": "ecto", "unlock": 30,
		"stats": {"hp": 35.0, "regen": 0.8}, "mass": 1.2},
	"virion": {"arch": ["virus"], "name": "Virionwerfer", "desc": "[LMT] Verschießt infektiöse Virionen.",
		"cat": "weapon", "col": Color(0.85, 0.5, 1.0), "shape": "virion", "unlock": 0,
		"weapon": {"type": "shooter", "dmg": 5.0, "cd": 0.5, "speed": 560.0, "count": 1, "spread": 0.0, "pierce": 0,
			"energy": 2.0, "poison": 0.0, "slow": 0.0, "homing": false, "radial": false, "life": 1.0, "size": 5.0}, "mass": 0.5},
	"spikeprot": {"arch": ["virus"], "name": "Spike-Protein", "desc": "Andock-Stachel: Kontaktschaden beim Rammen, infiziert.",
		"cat": "weapon", "col": Color(1.0, 0.5, 0.8), "shape": "spikeprot", "unlock": 0,
		"weapon": {"type": "spike", "dmg": 8.0}, "mass": 0.3},
	"envelope": {"arch": ["virus"], "name": "Virushülle", "desc": "Lipidhülle aus dem letzten Wirt: Leben und Ausweichen.",
		"cat": "defense", "col": Color(0.8, 0.6, 1.0), "shape": "slime", "unlock": 0,
		"stats": {"hp": 12.0, "dodge": 4.0}, "mass": 0.4},
	"capsomer": {"arch": ["virus"], "name": "Kapsomer", "desc": "Kapsid-Baustein: Panzerung und Dornen.",
		"cat": "defense", "col": Color(0.7, 0.7, 1.0), "shape": "capsomer", "unlock": 35,
		"stats": {"armor": 3.0, "thorns": 4.0}, "mass": 0.6},
	"rtase": {"arch": ["virus"], "name": "Reverse Transkriptase", "desc": "Mehr und stärkere Wirte, mehr Schaden gegen Infizierte.",
		"cat": "utility", "col": Color(1.0, 0.6, 1.0), "shape": "rtase", "unlock": 45,
		"stats": {"host_cap": 1.0, "host_pct": 20.0, "infect_amp": 8.0}, "mass": 0.3},

	"phage_tail": {"arch": ["phage"], "name": "Schwanzrohr", "desc": "Injektionsnadel: Rammtreffer injizieren Erbgut (Lyse).",
		"cat": "weapon", "col": Color(0.75, 0.85, 1.0), "shape": "lance", "unlock": 0,
		"weapon": {"type": "spike", "dmg": 12.0, "inject": true}, "mass": 0.5},
	"tail_fiber": {"arch": ["phage"], "name": "Schwanzfasern", "desc": "Dünne Beinchen: Schub und Wendigkeit.",
		"cat": "move", "col": Color(0.7, 0.8, 1.0), "shape": "cilia", "unlock": 0, "thrust": 110.0,
		"stats": {"turn": 0.8}, "mass": 0.3},
	"baseplate": {"arch": ["phage"], "name": "Basalplatte", "desc": "Verankerung: längere Lyse-Kette, Lyse schadet stärker.",
		"cat": "utility", "col": Color(0.6, 0.75, 1.0), "shape": "capsomer", "unlock": 40,
		"stats": {"lysis_pct": 35.0, "armor": 1.0}, "mass": 0.4},
	"lysozyme": {"arch": ["phage"], "name": "Endolysin", "desc": "Zersetzt Zellwände: Lyse erzeugt einen Klon mehr.",
		"cat": "utility", "col": Color(0.95, 0.7, 1.0), "shape": "lyso", "unlock": 55,
		"stats": {"lysis_clones": 1.0, "dmg_pct": 8.0}, "mass": 0.3},

	# ---------- Fusionsteile (nur durch Evolutionsrezepte) ----------
	"venom_spike": {"name": "Giftstachel", "desc": "Rammstachel, der zusätzlich vergiftet.",
		"cat": "weapon", "col": Color(0.7, 1.0, 0.3), "shape": "spike", "unlock": -2,
		"weapon": {"type": "spike", "dmg": 18.0, "poison": 8.0}, "mass": 0.5},
	"storm_flagellum": {"name": "Blitzgeißel", "desc": "Schub plus elektrische Aura am Schwanz.",
		"cat": "move", "col": Color(0.5, 0.85, 1.0), "shape": "twin", "unlock": -2, "thrust": 190.0,
		"weapon": {"type": "aura", "dps": 9.0, "radius": 50.0}, "mass": 0.7},
	"hydra_maw": {"name": "Hydraschlund", "desc": "[LMT] Gewaltiger Biss; Beute wird manchmal zu Klonen.",
		"cat": "weapon", "col": Color(1.0, 0.4, 0.5), "shape": "mouth", "unlock": -2,
		"weapon": {"type": "melee", "dmg": 32.0, "cd": 0.6, "range": 44.0, "arc": 1.6, "heal": 0.4, "knock": 240.0},
		"stats": {"minion_kill": 20.0}, "mass": 0.9},
	"prism": {"name": "Prismenauge", "desc": "[LMT] Fächert fünf Lichtsporen, hohe Krit-Chance.",
		"cat": "weapon", "col": Color(1.0, 0.6, 1.0), "shape": "eye", "unlock": -2,
		"weapon": {"type": "shooter", "dmg": 8.0, "cd": 0.6, "speed": 560.0, "count": 5, "spread": 0.6, "pierce": 0,
			"energy": 8.0, "poison": 0.0, "slow": 0.0, "homing": false, "radial": false, "life": 0.9, "size": 5.0},
		"stats": {"crit": 12.0}, "mass": 0.5},
	"bulwark": {"name": "Bollwerk", "desc": "Spiegelnde Festungswand.",
		"cat": "defense", "col": Color(0.85, 0.9, 1.0), "shape": "mirror", "unlock": -2,
		"stats": {"hp": 50.0, "armor": 6.0, "thorns": 12.0, "reflect": 10.0}, "mass": 1.6},
	"plasma_jet": {"name": "Plasmadüse", "desc": "[Leertaste] Sprint, der am Ziel einen Stromstoß auslöst.",
		"cat": "move", "col": Color(0.6, 0.7, 1.0), "shape": "jet", "unlock": -2,
		"weapon": {"type": "dash", "power": 780.0, "cd": 1.1, "pulse_dmg": 30.0}, "mass": 0.7},
	"spore_cloud": {"name": "Sporenwolke", "desc": "Giftige Aura mit großem Radius.",
		"cat": "weapon", "col": Color(0.9, 1.0, 0.4), "shape": "acid", "unlock": -2,
		"weapon": {"type": "aura", "dps": 16.0, "radius": 85.0, "poison": 4.0}, "stats": {"poison_pct": 20.0}, "mass": 0.6},
	"sniper_eye": {"name": "Scharfschützenauge", "desc": "[LMT] Extrem schnelle, durchschlagende Nadeln.",
		"cat": "weapon", "col": Color(1.0, 0.95, 0.8), "shape": "needle", "unlock": -2,
		"weapon": {"type": "shooter", "dmg": 14.0, "cd": 0.2, "speed": 1150.0, "count": 1, "spread": 0.02, "pierce": 1,
			"energy": 3.0, "poison": 0.0, "slow": 0.0, "homing": false, "radial": false, "life": 0.9, "size": 4.0},
		"stats": {"crit": 15.0}, "mass": 0.5},

	# ---------- Weitere Fusionsteile ----------
	"grab_arm": {"arch": ["amoebe"], "name": "Fangarm", "desc": "[LMT] Langer Plasmaarm, der Beute zu dir heranzieht.",
		"cat": "weapon", "col": Color(1.0, 0.6, 0.9), "shape": "tentacle", "unlock": -2,
		"weapon": {"type": "melee", "dmg": 22.0, "cd": 0.5, "range": 72.0, "arc": 1.6, "heal": 0.1, "knock": -220.0},
		"stats": {"omni": 10.0}, "mass": 0.9},
	"digest_maw": {"arch": ["amoebe"], "name": "Verdauungsschlund", "desc": "[LMT] Ätzender Biss: heilt stark und vergiftet.",
		"cat": "weapon", "col": Color(0.95, 0.4, 0.95), "shape": "mouth", "unlock": -2,
		"weapon": {"type": "melee", "dmg": 26.0, "cd": 0.55, "range": 40.0, "arc": 1.5, "heal": 0.5, "knock": 160.0, "poison": 6.0},
		"stats": {"kill_heal": 4.0}, "mass": 0.8},
	"giant_vac": {"arch": ["amoebe"], "name": "Riesenvakuole", "desc": "Verschlingt fast alles und verdaut es restlos.",
		"cat": "utility", "col": Color(1.0, 0.8, 0.45), "shape": "vacuole", "unlock": -2,
		"stats": {"engulf_pct": 22.0, "digest_heal": 80.0, "hp": 15.0}, "mass": 0.8},
	"plasma_armor": {"arch": ["amoebe"], "name": "Plasmapanzer", "desc": "Dicke, zähe Plasmaschicht mit ätzender Oberfläche.",
		"cat": "defense", "col": Color(1.0, 0.55, 0.45), "shape": "ecto", "unlock": -2,
		"stats": {"hp": 60.0, "regen": 1.5, "thorns": 6.0}, "mass": 1.6},
	"virion_swarm": {"arch": ["virus"], "name": "Virionschwarm", "desc": "[LMT] Drei zielsuchende Virionen auf einmal.",
		"cat": "weapon", "col": Color(0.95, 0.55, 1.0), "shape": "virion", "unlock": -2,
		"weapon": {"type": "shooter", "dmg": 5.0, "cd": 0.6, "speed": 480.0, "count": 3, "spread": 0.4, "pierce": 0,
			"energy": 5.0, "poison": 0.0, "slow": 0.0, "homing": true, "radial": false, "life": 1.4, "size": 5.0}, "mass": 0.6},
	"fusion_prot": {"arch": ["virus"], "name": "Fusionsprotein", "desc": "Verschmilzt beim Rammen mit der Membran des Ziels.",
		"cat": "weapon", "col": Color(1.0, 0.4, 0.7), "shape": "spikeprot", "unlock": -2,
		"weapon": {"type": "spike", "dmg": 20.0}, "stats": {"infect_amp": 10.0}, "mass": 0.4},
	"icosa": {"arch": ["virus"], "name": "Ikosaeder-Panzer", "desc": "Perfekt geschlossenes Kapsid: Panzerung und Dornen.",
		"cat": "defense", "col": Color(0.75, 0.75, 1.0), "shape": "capsomer", "unlock": -2,
		"stats": {"armor": 7.0, "thorns": 8.0, "hp": 20.0}, "mass": 1.0},
	"provirus": {"arch": ["virus"], "name": "Provirus", "desc": "Schreibt sich ins Wirtsgenom: viele, starke Wirte.",
		"cat": "utility", "col": Color(1.0, 0.5, 1.0), "shape": "rtase", "unlock": -2,
		"stats": {"host_cap": 2.0, "host_pct": 40.0, "minion_kill": 10.0}, "mass": 0.5},
	"multi_plasmid": {"arch": ["bakterie"], "name": "Multiresistenz-Plasmid", "desc": "Gesammelte Resistenzgene: Resistenzen wachsen rasend.",
		"cat": "utility", "col": Color(0.3, 1.0, 0.9), "shape": "plasmid", "unlock": -2,
		"stats": {"resist_gain": 120.0, "armor": 2.0, "dna_pct": 15.0}, "mass": 0.4},
	"spore_coat": {"arch": ["bakterie"], "name": "Sporenhülle", "desc": "Überdauerungswand: rettet vor dem Tod, robust.",
		"cat": "defense", "col": Color(0.95, 0.8, 0.5), "shape": "endospore", "unlock": -2,
		"stats": {"cheat_death": 1.0, "hp": 40.0, "armor": 3.0}, "mass": 1.2},
	"symbiont": {"name": "Symbiont", "desc": "Verschmolzene Kraftwerke: Regeneration, Energie und Tempo.",
		"cat": "utility", "col": Color(0.7, 1.0, 0.4), "shape": "mito", "unlock": -2,
		"stats": {"regen": 2.0, "energy_regen": 6.0, "rate_pct": 10.0}, "mass": 0.6},
	"cilia_band": {"name": "Wimpernsaum", "desc": "Dichter Wimpernkranz: rasantes Rundum-Tempo und Wendigkeit.",
		"cat": "move", "col": Color(0.5, 1.0, 1.0), "shape": "cilia", "unlock": -2,
		"stats": {"omni": 55.0, "turn": 2.2, "dodge": 5.0}, "mass": 0.6},
	"secretor": {"name": "Sekretionsapparat", "desc": "Fabrik und Packstation in einem: Schaden und Angriffstempo.",
		"cat": "utility", "col": Color(1.0, 0.6, 0.5), "shape": "golgi", "unlock": -2,
		"stats": {"dmg_pct": 15.0, "rate_pct": 15.0}, "mass": 0.6},
	"ram": {"name": "Rammbock", "desc": "Gepanzerter Riesendorn: gewaltiger Rammschaden.",
		"cat": "weapon", "col": Color(0.9, 0.5, 0.3), "shape": "lance", "unlock": -2,
		"weapon": {"type": "spike", "dmg": 45.0}, "stats": {"armor": 4.0}, "mass": 2.0},

	# ---------- Boss-Teile (nur von Bossen) ----------
	"boss_tentacle": {"name": "Ur-Tentakel", "desc": "[LMT] Beute der Ur-Amöbe. Peitscht in riesigem Bogen und saugt Leben.",
		"cat": "weapon", "col": Color(0.4, 1.0, 0.9), "shape": "tentacle", "unlock": -3, "boss": "ursuppe",
		"weapon": {"type": "melee", "dmg": 45.0, "cd": 0.7, "range": 85.0, "arc": 2.6, "heal": 0.15, "knock": 320.0}, "mass": 1.0},
	"boss_magma": {"name": "Magmaherz", "desc": "Beute des Schlotwurms. Glühende Aura, starke Regeneration.",
		"cat": "weapon", "col": Color(1.0, 0.45, 0.1), "shape": "magma", "unlock": -3, "boss": "schlot",
		"weapon": {"type": "aura", "dps": 24.0, "radius": 95.0}, "stats": {"regen": 3.0, "hp": 30.0}, "mass": 1.2},
	"boss_cryo": {"name": "Kryokristall", "desc": "[LMT] Beute der Frostdiatomee. Schießt Eissplitter in alle Richtungen.",
		"cat": "weapon", "col": Color(0.6, 0.95, 1.0), "shape": "cryo", "unlock": -3, "boss": "eis",
		"weapon": {"type": "shooter", "dmg": 12.0, "cd": 1.0, "speed": 450.0, "count": 10, "spread": 0.0, "pierce": 0,
			"energy": 12.0, "poison": 0.0, "slow": 1.2, "homing": false, "radial": true, "life": 1.1, "size": 6.0}, "mass": 0.8},
	"boss_prion": {"name": "Prionenkrone", "desc": "Beute der Prionenkönigin. Getötete Gegner explodieren in Kettenreaktionen.",
		"cat": "utility", "col": Color(0.85, 1.0, 0.2), "shape": "crown", "unlock": -3, "boss": "saeure",
		"stats": {"explode_kill": 35.0, "poison_pct": 50.0, "dmg_pct": 10.0}, "mass": 0.6},
	"boss_phage": {"name": "Phagen-Injektor", "desc": "[LMT] Beute der Makrophage. Zielsuchende Phagen, Opfer werden zu Klonen.",
		"cat": "weapon", "col": Color(1.0, 0.35, 0.45), "shape": "injector", "unlock": -3, "boss": "blut",
		"weapon": {"type": "shooter", "dmg": 16.0, "cd": 0.45, "speed": 520.0, "count": 2, "spread": 0.25, "pierce": 0,
			"energy": 5.0, "poison": 0.0, "slow": 0.0, "homing": true, "radial": false, "life": 1.6, "size": 6.0},
		"stats": {"minion_kill": 15.0}, "mass": 0.8},
	"boss_genesis": {"name": "Genesis-Kern", "desc": "Beute des Ersten. Ein zweites Herz voller Urkraft.",
		"cat": "utility", "col": Color(1.0, 0.85, 1.0), "shape": "genesis", "unlock": -3, "boss": "kern",
		"stats": {"hp": 60.0, "regen": 4.0, "dmg_pct": 30.0, "rate_pct": 25.0, "proj_bonus": 1.0}, "mass": 1.0},
}

var RECIPES := {
	"spike|toxin": "venom_spike",
	"electro|flagellum": "storm_flagellum",
	"mitosis|mouth": "hydra_maw",
	"eye|spore": "prism",
	"mirror|wall": "bulwark",
	"electro|jet": "plasma_jet",
	"acid|spore": "spore_cloud",
	"eye|needle": "sniper_eye",
	"claw|pseudopod": "grab_arm",
	"lyso|mouth": "digest_maw",
	"food_vac|vacuole": "giant_vac",
	"ecto|slime": "plasma_armor",
	"spore|virion": "virion_swarm",
	"spike|spikeprot": "fusion_prot",
	"capsomer|wall": "icosa",
	"mitosis|rtase": "provirus",
	"efflux|plasmid": "multi_plasmid",
	"endospore|wall": "spore_coat",
	"chloro|mito": "symbiont",
	"cilia|fin": "cilia_band",
	"golgi|ribosome": "secretor",
	"chitin|lance": "ram",
}

var BIOMES := {
	"ursuppe": {"look": 2, "name": "Ursuppe", "seg": 0, "bg": Color(0.02, 0.1, 0.12), "wall": Color(0.1, 0.45, 0.42),
		"pal": [Color(0.2, 0.9, 0.8), Color(0.4, 1.0, 0.5), Color(0.3, 0.6, 1.0)], "hue": 0.45,
		"prefs": ["spike", "mouth", "flagellum", "cilia", "toxin", "chloro"],
		"boss": "Ur-Amöbe", "medium": "Urschleim-Agar", "boss_part": "boss_tentacle"},
	"schlot": {"look": 1, "name": "Thermalschlot", "seg": 1, "bg": Color(0.13, 0.04, 0.03), "wall": Color(0.55, 0.18, 0.06),
		"pal": [Color(1.0, 0.5, 0.15), Color(1.0, 0.8, 0.3), Color(1.0, 0.3, 0.3)], "hue": 0.04,
		"prefs": ["spike", "lance", "claw", "acid", "flagellum", "wall", "chitin"],
		"boss": "Schlotwurm", "medium": "Thermal-Kultur", "boss_part": "boss_magma"},
	"eis": {"look": 1, "name": "Eismeer", "seg": 1, "bg": Color(0.03, 0.07, 0.16), "wall": Color(0.35, 0.6, 0.85),
		"pal": [Color(0.6, 0.9, 1.0), Color(0.9, 0.95, 1.0), Color(0.4, 0.6, 1.0)], "hue": 0.56,
		"prefs": ["needle", "harpoon", "stinger", "cilia", "chitin", "fin"],
		"boss": "Frostdiatomee", "medium": "Kryo-Agar", "boss_part": "boss_cryo"},
	"saeure": {"look": 2, "name": "Säuresumpf", "seg": 2, "bg": Color(0.06, 0.09, 0.02), "wall": Color(0.45, 0.55, 0.1),
		"pal": [Color(0.8, 1.0, 0.2), Color(0.7, 0.3, 1.0), Color(1.0, 1.0, 0.4)], "hue": 0.22,
		"prefs": ["toxin", "spore", "acid", "slime", "peroxi", "pseudopod"],
		"boss": "Prionenkönigin", "medium": "Säure-Bouillon", "boss_part": "boss_prion"},
	"blut": {"look": 2, "name": "Wirtsblutbahn", "seg": 2, "bg": Color(0.13, 0.02, 0.05), "wall": Color(0.6, 0.1, 0.2),
		"pal": [Color(1.0, 0.3, 0.4), Color(1.0, 0.6, 0.7), Color(0.9, 0.9, 1.0)], "hue": 0.97,
		"prefs": ["mouth", "claw", "electro", "jet", "mirror", "lyso"],
		"boss": "Makrophage", "medium": "Blutagar", "boss_part": "boss_phage"},
	"kern": {"look": 1, "name": "Urozean-Kern", "seg": 3, "bg": Color(0.05, 0.02, 0.11), "wall": Color(0.45, 0.2, 0.7),
		"pal": [Color(0.8, 0.5, 1.0), Color(1.0, 0.85, 0.4), Color(0.4, 0.9, 1.0)], "hue": 0.78,
		"prefs": ["harpoon", "electro", "lance", "spore", "mouth", "twin_flagellum", "golgi", "mirror"],
		"boss": "Der Erste", "medium": "Urozean-Extrakt", "boss_part": "boss_genesis"},
	# Endboss: Blutgefäß unter dem gerissenen Objektträger (kein regulärer Abschnitt)
	"gefaess": {"look": 2, "name": "Blutgefäß", "seg": 4, "bg": Color(0.02, 0.12, 0.14), "wall": Color(0.55, 0.12, 0.18),
		"pal": [Color(0.3, 0.8, 0.8), Color(0.6, 0.15, 0.2), Color(0.85, 0.85, 0.95)], "hue": 0.5,
		"prefs": [], "boss": "Fresszelle", "medium": "Blutgefäß", "boss_part": "boss_genesis"},
}
const SEG_BIOMES := [["ursuppe"], ["schlot", "eis"], ["saeure", "blut"], ["kern"]]

var ARCHETYPES := {
	"bakterie": {"name": "Bakterie", "role": "Fernkampf · Gift · Anpassung", "start": true, "playable": true,
		"desc": "Robuster Stäbchen-Einzeller mit Geißel und Toxinen.",
		"mech": "Gentransfer: Besiegte Gegner hinterlassen Plasmide, die deinen Teilen neue Mutationen geben.\nResistenz: Schaden einer Sorte, die dich oft trifft, wird in jedem Raum schwächer.",
		"edit": "Stäbchenform, klassisches Raster mit Spiegelsymmetrie.",
		"color": Color(0.35, 0.9, 0.5), "wobble": 0.5, "style": "rod", "rule": "grid", "max_r": 5, "cap": 6, "hp": 45.0,
		"base_stats": {},
		"parts": [["toxin", 1, 0, 0], ["mito", -1, 0, 3], ["flagellum", -2, 0, 3]]},
	"amoebe": {"name": "Amöbe", "role": "Nahkampf · Tank · Wachstum", "start": true, "playable": true,
		"desc": "Formloser Räuber, der seine Beute umfließt.",
		"mech": "Phagozytose: Gegner unter 35 % Leben oder deutlich kleinere Zellen, die du berührst, werden verschlungen. Das heilt dich, lässt dich dauerhaft wachsen und gibt dir 12 s lang eine ihrer Waffen.",
		"edit": "Formlos: Organellen schweben frei im Zellplasma und müssen nicht aneinandergrenzen.",
		"color": Color(1.0, 0.6, 0.4), "wobble": 2.4, "style": "blob", "rule": "free", "max_r": 4, "cap": 6, "hp": 85.0,
		"base_stats": {"omni": 12.0, "turn": 0.6},
		"parts": [["mouth", 1, 0, 0], ["pseudopod", -1, 1, 2], ["pseudopod", 0, -1, 4], ["lyso", -1, 0, 3]]},
	"virus": {"name": "Virus", "role": "Beschwörer · Masse", "start": true, "playable": true,
		"desc": "Winziges Kapsid ohne eigenen Stoffwechsel – stark nur durch seine Wirte.",
		"mech": "Infektion: Jeder deiner Treffer infiziert. Infizierte Gegner erleiden mehr Schaden und erheben sich nach dem Tod als Wirte, die für dich kämpfen.",
		"edit": "Kapsid: Jedes Teil wird automatisch dreifach radialsymmetrisch kopiert. Wenige Plätze, aber jeder zählt dreifach.",
		"color": Color(0.75, 0.45, 1.0), "wobble": 0.0, "style": "capsid", "rule": "radial", "max_r": 3, "cap": 4, "hp": 15.0,
		"base_stats": {"omni": 45.0, "infect_amp": 15.0},
		"parts": [["virion", 1, 0, 0]]},
	"phage": {"name": "Phage", "role": "Assassine · Burst", "start": false, "playable": true,
		"hint": "Besiege einen Boss mit der Bakterie.",
		"desc": "Bakteriophage: Kopfkapsid auf einem Schwanzrohr. Rammt, injiziert, lysiert.",
		"mech": "Injektion: Rammtreffer injizieren dein Erbgut. Nach 1,4 s platzt das Opfer (Lyse): hoher Schaden und zwei Phagen-Klone, die für dich kämpfen. Bosse nehmen weniger Lyseschaden.",
		"edit": "Kopf-Schwanz-Bauweise: klassisches Raster, Spiegelsymmetrie, wenige Plätze.",
		"color": Color(0.55, 0.95, 0.85), "wobble": 0.0, "style": "phage", "rule": "grid", "max_r": 4, "cap": 5, "hp": 30.0,
		"base_stats": {"omni": 20.0, "crit": 8.0},
		"parts": [["phage_tail", 1, 0, 0], ["tail_fiber", -1, 0, 3], ["tail_fiber", 0, -1, -1]]},
	"pilz": {"name": "Pilz", "role": "Zonenkontrolle · Fallen", "start": false, "playable": false,
		"hint": "Erreiche das zweite Nährmedium mit der Amöbe.", "color": Color(0.9, 0.8, 0.5), "style": "blob"},
	"nanobot": {"name": "Nanobot", "role": "Technik · Präzision", "start": false, "playable": false,
		"hint": "Finde ein Fundstück in einer Schatzkammer.", "color": Color(0.7, 0.8, 0.9), "style": "capsid"},
	"parasit": {"name": "Parasit", "role": "Kontrolle · Risiko", "start": false, "playable": false,
		"hint": "Werde von einem deiner eigenen Ahnen getötet.", "color": Color(0.9, 0.4, 0.5), "style": "rod"},
}
const ARCH_ORDER := ["bakterie", "amoebe", "virus", "phage", "pilz", "nanobot", "parasit"]

## Nachbarschaftsregeln: "src" verstärkt angrenzende Teile, die "dst" erfüllen.
## dst: weapon, shooter, melee, spike, aimed (Schütze/Nahkampf), same, nucleus, defense, move, any
var LINK_RULES := [
	{"src": ["mito"], "dst": "weapon", "fx": {"cd_mult": 0.8}, "text": "+25 % Angriffstempo"},
	{"src": ["golgi"], "dst": "weapon", "fx": {"cd_mult": 0.85}, "text": "+18 % Angriffstempo"},
	{"src": ["ribosome"], "dst": "weapon", "fx": {"dmg_mult": 1.2}, "text": "+20 % Schaden"},
	{"src": ["vacuole", "food_vac"], "dst": "shooter", "fx": {"size_mult": 1.4, "dmg_mult": 1.15}, "text": "größere Projektile, +15 % Schaden"},
	{"src": ["eye"], "dst": "aimed", "fx": {"crit_add": 15.0}, "text": "+15 % Krit-Chance"},
	{"src": ["toxin", "venom_spike"], "dst": "spike", "fx": {"poison_add": 5.0}, "text": "Stachel vergiftet"},
	{"src": ["electro"], "dst": "shooter", "fx": {"stun_add": 0.15}, "text": "Projektile betäuben kurz"},
	{"src": ["lyso"], "dst": "melee", "fx": {"heal_add": 0.15}, "text": "Biss heilt +15 %"},
	{"src": ["flagellum", "twin_flagellum"], "dst": "same", "fx": {"thrust_mult": 1.2}, "text": "Geißelbündel: +20 % Schub"},
	{"src": ["chloro"], "dst": "same", "fx": {"stat_mult": 1.5}, "text": "Chloroplasten-Kette: +50 % Wirkung"},
	{"src": ["wall", "chitin", "capsomer", "endospore"], "dst": "nucleus", "fx": {"armor_add": 2.0}, "text": "Kernschutz: +2 Panzerung"},
	{"src": ["ecto", "slime"], "dst": "defense", "fx": {"stat_mult": 1.3}, "text": "+30 % Schutzwirkung"},
	{"src": ["peroxi"], "dst": "weapon", "fx": {"dmg_mult": 1.1, "poison_add": 2.0}, "text": "reaktive Waffe: Gift"},
	{"src": ["plasmid"], "dst": "any", "fx": {"mods_mult": 1.5}, "text": "Mutationen +50 %"},
	{"src": ["spikeprot"], "dst": "shooter", "fx": {"dmg_mult": 1.15}, "text": "+15 % Schaden"},
	{"src": ["cilia"], "dst": "move", "fx": {"thrust_mult": 1.15}, "text": "+15 % Schub"},
	{"src": ["mitosis"], "dst": "weapon", "fx": {"dmg_mult": 1.1}, "text": "+10 % Schaden"},
]


func link_match(dst: String, src_id: String, src_list: Array, dst_inst: Dictionary) -> bool:
	var did: String = dst_inst["id"]
	var def: Dictionary = PARTS[did]
	var wt: String = str(def["weapon"]["type"]) if def.has("weapon") else ""
	match dst:
		"weapon":
			return wt in ["melee", "shooter", "spike", "pulse", "aura"]
		"shooter":
			return wt == "shooter"
		"melee":
			return wt == "melee"
		"spike":
			return wt == "spike"
		"aimed":
			return wt == "shooter" or wt == "melee"
		"same":
			return src_list.has(did)
		"nucleus":
			return def["cat"] == "core"
		"defense":
			return def["cat"] == "defense"
		"move":
			return def.has("thrust")
		"any":
			return def["cat"] != "core" and def["cat"] != "struct"
	return false


## Maximale Haltbarkeit eines angebauten Teils (für Treffer auf einzelne Teile).
func part_max_hp(inst: Dictionary) -> float:
	var def: Dictionary = PARTS[inst["id"]]
	var base := 22.0
	match def["cat"]:
		"defense":
			base = 45.0
		"weapon":
			base = 28.0
		"move":
			base = 24.0
		"struct":
			base = 30.0
	return base * (1.0 + int(inst["rarity"]) * 0.35)

var _uid := 0


func rarity_mult(r: int) -> float:
	return RARITY_MULT[clampi(r, 0, 4)]


func rarity_color(r: int) -> Color:
	return RARITY_COLORS[clampi(r, 0, 4)]


func make_inst(id: String, rarity: int, rng: RandomNumberGenerator = null) -> Dictionary:
	_uid += 1
	var inst := {"id": id, "rarity": rarity, "mods": [], "uid": _uid}
	if rng != null and id != "nucleus":
		for k in RARITY_MODS[clampi(rarity, 0, 4)]:
			inst["mods"].append(roll_mod(rng, rarity))
	return inst


func roll_mod(rng: RandomNumberGenerator, rarity: int) -> Array:
	var pool: Array = MOD_POOL
	if rarity >= 3 and rng.randf() < 0.35:
		pool = RARE_MODS
	var m: Array = pool[rng.randi() % pool.size()]
	var v: float = rng.randf_range(float(m[1]), float(m[2])) * (1.0 + rarity * 0.15)
	v = snappedf(v, 0.1) if m[0] == "regen" else roundf(v)
	if m[0] == "proj_bonus" or m[0] == "pierce_bonus":
		v = 1.0
	return [m[0], v]


func roll_rarity(rng: RandomNumberGenerator, diff: float, luck: float, min_r: int = 0) -> int:
	var w: Array = [60.0, 26.0, 10.0, 3.5, 0.8]
	var boost: float = 1.0 + diff * 0.18 + luck
	for i in range(1, 5):
		w[i] = float(w[i]) * pow(boost, i * 0.8)
	var total := 0.0
	for i in range(min_r, 5):
		total += float(w[i])
	var x: float = rng.randf() * total
	for i in range(min_r, 5):
		x -= float(w[i])
		if x <= 0.0:
			return i
	return 4


func part_fits_arch(id: String, arch: String) -> bool:
	var def: Dictionary = PARTS[id]
	if not def.has("arch"):
		return true
	return (def["arch"] as Array).has(arch)


func arch_label(id: String) -> String:
	var def: Dictionary = PARTS[id]
	if not def.has("arch"):
		return ""
	var names: Array = []
	for a in def["arch"]:
		names.append(ARCHETYPES[a]["name"])
	return ", ".join(PackedStringArray(names))


func drop_pool() -> Array:
	var out: Array = []
	for id in PARTS:
		var def: Dictionary = PARTS[id]
		if def["cat"] == "core" or int(def["unlock"]) < 0:
			continue
		if not part_fits_arch(id, Run.arch):
			continue
		if Meta.part_unlocked(id):
			out.append(id)
	return out


func roll_part(rng: RandomNumberGenerator, diff: float, luck: float, min_r: int = 0) -> Dictionary:
	var pool := drop_pool()
	var id: String = pool[rng.randi() % pool.size()]
	return make_inst(id, roll_rarity(rng, diff, luck, min_r), rng)


# ------------------------------------------------------------------ Mutationsstation (Recycling)

## Drei Teile → ein neues. Rarität: Durchschnitt, mit Chance auf eine Stufe mehr
## (sicher bei drei gleichen Raritäten). Die Kategorie stammt meist von einem der Teile.
func mutate_preview(parts: Array) -> Dictionary:
	if parts.size() != 3:
		return {"ok": false, "text": "Wähle drei Teile."}
	var sum := 0
	var same := true
	for p in parts:
		sum += int(p["rarity"])
		same = same and int(p["rarity"]) == int(parts[0]["rarity"])
	var base: int = int(floor(sum / 3.0))
	var up: float = 1.0 if same else fposmod(sum / 3.0, 1.0) + 0.15
	var hi: int = mini(4, base + 1)
	var txt := "Ergebnis: zufälliges Teil, %s" % RARITY_NAMES[base]
	if hi > base:
		txt += (" → sicher %s" % RARITY_NAMES[hi]) if up >= 1.0 else (" (%d %% Chance auf %s)" % [int(minf(up, 1.0) * 100.0), RARITY_NAMES[hi]])
	return {"ok": true, "base": base, "up": up, "text": txt}


func mutate(parts: Array, rng: RandomNumberGenerator) -> Dictionary:
	var pv := mutate_preview(parts)
	if not pv["ok"]:
		return {}
	var r: int = int(pv["base"])
	if rng.randf() < float(pv["up"]):
		r = mini(4, r + 1)
	var pool := drop_pool()
	# 70 %: gleiche Kategorie wie eines der drei Teile
	if rng.randf() < 0.7:
		var cat: String = PARTS[parts[rng.randi() % 3]["id"]]["cat"]
		var sub: Array = []
		for id in pool:
			if PARTS[id]["cat"] == cat:
				sub.append(id)
		if not sub.is_empty():
			pool = sub
	# nicht einfach eines der Eingangsteile zurückgeben
	var ids: Array = []
	for p in parts:
		ids.append(p["id"])
	var fresh: Array = []
	for pid in pool:
		if not ids.has(pid):
			fresh.append(pid)
	if fresh.is_empty():
		fresh = drop_pool().filter(func(x): return not ids.has(x))
	if not fresh.is_empty():
		pool = fresh
	var id: String = pool[rng.randi() % pool.size()]
	return make_inst(id, r, rng)


# ------------------------------------------------------------------ Fusion

func recipe_key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


func fusion_preview(a: Dictionary, b: Dictionary) -> Dictionary:
	var ra := int(a["rarity"])
	var rb := int(b["rarity"])
	if a["id"] == b["id"]:
		if ra != rb:
			return {"ok": false, "text": "Gleiche Teile brauchen dieselbe Rarität."}
		if ra >= 4:
			return {"ok": false, "text": "Bereits legendär – höher geht es nicht."}
		return {"ok": true, "id": a["id"], "rarity": ra + 1,
			"text": "Ergebnis: %s (%s)" % [PARTS[a["id"]]["name"], RARITY_NAMES[ra + 1]]}
	var key := recipe_key(a["id"], b["id"])
	if RECIPES.has(key):
		if not Meta.has_upgrade("recipes"):
			return {"ok": false, "text": "Evolutionsrezept erkannt! Schalte „Evolutionsrezepte“ im Laborjournal frei."}
		var r: int = maxi(ra, rb)
		var rid: String = RECIPES[key]
		return {"ok": true, "id": rid, "rarity": r,
			"text": "Evolution: %s (%s)" % [PARTS[rid]["name"], RARITY_NAMES[r]]}
	return {"ok": false, "text": "Diese Teile lassen sich nicht verschmelzen."}


func fuse(a: Dictionary, b: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var pv := fusion_preview(a, b)
	if not pv["ok"]:
		return {}
	var r: int = pv["rarity"]
	var inst := make_inst(pv["id"], r, rng)
	# Mutationen der Eltern werden vererbt (eine mehr als normal möglich)
	var inherited: Array = (a["mods"] as Array) + (b["mods"] as Array)
	inherited.shuffle()
	while (inst["mods"] as Array).size() < RARITY_MODS[r] + 1 and inherited.size() > 0:
		inst["mods"].append(inherited.pop_back())
	# Mutationsfehler: Bei jeder Fusion kann die Replikation patzen – meist schädlich, selten ein Glückstreffer.
	if rng.randf() < 0.15:
		if rng.randf() < 0.65:
			var m: Array = MOD_POOL[rng.randi() % MOD_POOL.size()]
			var v := -snappedf(rng.randf_range(float(m[1]), float(m[2])), 0.5)
			inst["mods"].append([m[0], v])
			inst["_note"] = "Mutationsfehler! %s %s" % [_fmt(v), STAT_NAMES.get(m[0], m[0])]
		else:
			var m2: Array = RARE_MODS[rng.randi() % RARE_MODS.size()]
			inst["mods"].append([m2[0], float(m2[2])])
			inst["_note"] = "Glücklicher Kopierfehler! +%s %s" % [_fmt(float(m2[2])), STAT_NAMES.get(m2[0], m2[0])]
	return inst


# ------------------------------------------------------------------ Texte

func inst_title(inst: Dictionary) -> String:
	return "%s  [%s]" % [PARTS[inst["id"]]["name"], RARITY_NAMES[int(inst["rarity"])]]


func _fmt(v: float) -> String:
	if absf(v - roundf(v)) < 0.05:
		return str(int(roundf(v)))
	return "%.1f" % v


func inst_rich(inst: Dictionary) -> String:
	var def: Dictionary = PARTS[inst["id"]]
	var r := int(inst["rarity"])
	var m := rarity_mult(r)
	var col := rarity_color(r).to_html(false)
	var s := "[color=#%s][b]%s[/b] – %s[/color]\n" % [col, def["name"], RARITY_NAMES[r]]
	s += "[color=#aabbcc]%s[/color]\n" % def["desc"]
	if def.has("arch"):
		s += "[color=#cc99ff]Nur für: %s[/color]\n" % arch_label(inst["id"])
	if def.has("thrust"):
		s += "Schub: %s\n" % _fmt(float(def["thrust"]) * m)
	if def.has("weapon"):
		s += weapon_text(def["weapon"], m) + "\n"
	var st: Dictionary = def.get("stats", {})
	for k in st:
		var v: float = float(st[k])
		if v > 0.0:
			v *= m
		s += "%s%s %s\n" % ["+" if v > 0.0 else "", _fmt(v), STAT_NAMES.get(k, k)]
	for mod in inst["mods"]:
		var mv := float(mod[1])
		s += "[color=#%s]%s: %s%s %s[/color]\n" % ["ffdd66" if mv >= 0.0 else "ff7766", "Mutation" if mv >= 0.0 else "Fehlmutation", "+" if mv >= 0.0 else "", _fmt(mv), STAT_NAMES.get(mod[0], mod[0])]
	return s.strip_edges()


func inst_plain(inst: Dictionary) -> String:
	var rx := RegEx.new()
	rx.compile("\\[[^\\]]*\\]")
	return rx.sub(inst_rich(inst), "", true)


func weapon_text(w: Dictionary, m: float) -> String:
	match w["type"]:
		"spike":
			var t := "Kontakt: %s Schaden (mehr bei Tempo)" % _fmt(float(w["dmg"]) * m)
			if w.has("poison"):
				t += ", Gift %s/s" % _fmt(float(w["poison"]) * m)
			return t
		"melee":
			return "[LMT] Nahkampf: %s Schaden alle %.2fs" % [_fmt(float(w["dmg"]) * m), float(w["cd"])]
		"shooter":
			var t2 := "[LMT] Projektil: %s Schaden" % _fmt(float(w["dmg"]) * m)
			if int(w["count"]) > 1:
				t2 += " ×%d" % int(w["count"])
			t2 += " alle %.2fs" % float(w["cd"])
			if float(w["poison"]) > 0.0:
				t2 += ", Gift"
			if float(w["slow"]) > 0.0:
				t2 += ", verlangsamt"
			if w["homing"]:
				t2 += ", zielsuchend"
			return t2
		"pulse":
			return "[RMT] Puls: %s Schaden, Radius %d" % [_fmt(float(w["dmg"]) * m), int(w["radius"])]
		"aura":
			return "Aura: %s Schaden/s, Radius %d" % [_fmt(float(w["dps"]) * m), int(w["radius"])]
		"spawner":
			return "Erzeugt alle %ds einen Klon" % int(w["cd"])
		"dash":
			return "[Leertaste] Sprint, Stärke %s" % _fmt(float(w["power"]) * m)
	return ""


# ------------------------------------------------------------------ Generatoren

func _weapon_rot(spot: Vector2i) -> int:
	# Waffen schauen nach vorn bzw. schräg nach vorn
	if spot.y == 0:
		return 0
	return 1 if spot.y > 0 else 5


func _thrust_rot(spot: Vector2i) -> int:
	var o := CellDesign.outward_rot(spot.x, spot.y)
	if o == 2 or o == 3 or o == 4:
		return o
	return 3


func random_free_spot(d: CellDesign, rng: RandomNumberGenerator, max_r: int = 4) -> Vector2i:
	var spots: Array = []
	for p in d.parts:
		for dir in CellDesign.DIRS:
			var h := Vector2i(int(p["q"]), int(p["r"])) + (dir as Vector2i)
			if CellDesign.hex_dist(h, Vector2i.ZERO) <= max_r and d.can_place(h.x, h.y) and not spots.has(h):
				spots.append(h)
	if spots.is_empty():
		return Vector2i(999, 999)
	return spots[rng.randi() % spots.size()]


func place_auto(d: CellDesign, inst: Dictionary, spot: Vector2i) -> int:
	var def: Dictionary = PARTS[inst["id"]]
	var rot := CellDesign.outward_rot(spot.x, spot.y)
	if def.has("thrust") or (def.has("weapon") and def["weapon"]["type"] == "dash"):
		rot = _thrust_rot(spot)
	elif def["cat"] == "weapon":
		rot = _weapon_rot(spot)
	d.add_part(inst, spot.x, spot.y, rot)
	return rot


func gen_enemy_design(biome_id: String, diff: float, rng: RandomNumberGenerator, size_bonus: int = 0) -> CellDesign:
	var b: Dictionary = BIOMES[biome_id]
	var d := CellDesign.new()
	d.arch = ""
	d.init_nucleus()
	d.color = Color.from_hsv(fposmod(float(b["hue"]) + rng.randf_range(-0.08, 0.08), 1.0),
		rng.randf_range(0.5, 0.85), rng.randf_range(0.75, 1.0))
	d.wobble = rng.randf_range(0.6, 1.6)
	d.arch = ""
	d.look = ["round", "round", "rod", "blob", "capsid"][rng.randi() % 5]
	if d.look == "capsid":
		d.wobble = 0.0
	elif d.look == "blob":
		d.wobble = rng.randf_range(1.6, 2.6)
	var prefs: Array = b["prefs"]
	var weapons: Array = prefs.filter(func(x): return PARTS[x]["cat"] == "weapon")
	var movers: Array = prefs.filter(func(x): return PARTS[x].has("thrust"))
	if weapons.is_empty():
		weapons = ["spike"]
	if movers.is_empty():
		movers = ["flagellum"]
	var generic := ["wall", "mito", "chloro", "cilia", "spike", "flagellum", "ribosome"]
	var n := clampi(1 + int(diff * 0.45) + size_bonus + rng.randi_range(0, 1), 1, 16)
	var rd := diff * 0.6
	d.add_part(make_inst(weapons[rng.randi() % weapons.size()], roll_rarity(rng, rd, 0.0), rng), 1, 0, 0)
	n -= 1
	if n > 0:
		d.add_part(make_inst(movers[rng.randi() % movers.size()], roll_rarity(rng, rd, 0.0), rng), -1, 0, 3)
		n -= 1
	var tries := 0
	while n > 0 and tries < 80:
		tries += 1
		var id: String = prefs[rng.randi() % prefs.size()] if rng.randf() < 0.7 else generic[rng.randi() % generic.size()]
		var spot := random_free_spot(d, rng)
		if spot.x == 999:
			break
		var inst := make_inst(id, roll_rarity(rng, rd, 0.0), rng)
		var rot := place_auto(d, inst, spot)
		n -= 1
		var ms := CellDesign.mirror_hex(spot)
		if n > 0 and ms != spot and d.can_place(ms.x, ms.y):
			d.add_part(make_inst(id, int(inst["rarity"]), rng), ms.x, ms.y, CellDesign.mirror_rot(rot))
			n -= 1
	return d


# ------------------------------------------------------------------ Gegnerrollen

## Teile: [id, q, r, rot] (rot -1 = automatisch). "grow": Teile, die mit der Schwierigkeit dazukommen (gespiegelt).
const ROLES := {
	"rammer": {"name": "Rammer", "look": "rod", "speed": 1.15, "hp": 1.1,
		"parts": [["spike", 1, 0, 0], ["wall", 1, -1, -1], ["wall", 0, 1, -1], ["flagellum", -1, 0, 3]],
		"grow": ["wall", "flagellum", "chitin"], "upgrade": {"spike": "lance"}},
	"sniper": {"name": "Scharfschütze", "look": "rod", "speed": 0.9, "hp": 0.8,
		"parts": [["harpoon", 1, 0, 0], ["eye", 0, -1, -1], ["flagellum", -1, 0, 3]],
		"grow": ["cilia", "slime", "eye"], "upgrade": {}},
	"schwarm": {"name": "Schwärmer", "look": "round", "speed": 1.3, "hp": 0.32, "scale": 0.62, "group": 4,
		"parts": [["spike", 1, 0, 0], ["cilia", -1, 0, 3]], "grow": [], "upgrade": {}},
	"teiler": {"name": "Teiler", "look": "blob", "speed": 0.95, "hp": 1.1,
		"parts": [["mouth", 1, 0, 0], ["pseudopod", -1, 0, 3], ["slime", 0, 1, -1], ["slime", 1, -1, -1]],
		"grow": ["slime", "chloro"], "upgrade": {}},
	"panzer": {"name": "Panzer", "look": "capsid", "speed": 0.62, "hp": 1.7,
		"parts": [["mouth", 1, 0, 0], ["chitin", 1, -1, -1], ["chitin", 0, 1, -1], ["chitin", 2, -1, -1], ["chitin", 1, 1, -1], ["flagellum", -1, 0, 3]],
		"grow": ["wall", "mito"], "upgrade": {}},
	"heiler": {"name": "Heiler", "look": "round", "speed": 0.95, "hp": 0.9,
		"parts": [["chloro", 0, -1, -1], ["chloro", -1, 1, -1], ["cilia", -1, 0, 3], ["spike", 1, 0, 0]],
		"grow": ["slime", "chloro"], "upgrade": {}},
	"faenger": {"name": "Fänger", "look": "blob", "speed": 0.9, "hp": 1.0,
		"parts": [["stinger", 1, 0, 0], ["cilia", -1, 0, 3], ["wall", 0, 1, -1], ["wall", 1, -1, -1]],
		"grow": ["cilia", "wall"], "upgrade": {}},
	"kaperer": {"name": "Kaperer-Phage", "look": "phage", "speed": 1.2, "hp": 0.55, "scale": 0.75,
		"parts": [["phage_tail", 1, 0, 0], ["tail_fiber", -1, 0, 3], ["tail_fiber", 0, 1, -1]],
		"grow": ["capsomer"], "upgrade": {}},
	"minenleger": {"name": "Minenleger", "look": "round", "speed": 1.05, "hp": 0.9,
		"parts": [["flagellum", -1, 0, 3], ["vacuole", 0, -1, -1], ["vacuole", -1, 1, -1], ["spike", 1, 0, 0]],
		"grow": ["cilia", "slime"], "upgrade": {}},
	# Gegner aus dem Designpaket: feste Gestalt, Angriffe kommen aus FormAI (keine Waffenteile)
	"zangengleiter": {"name": "Zangengleiter", "elite_name": "Doppelkiefer", "form": "zangengleiter", "look": "round",
		"speed": 1.1, "hp": 1.0, "parts": [["wall", 1, 0, -1], ["wall", -1, 0, -1], ["cilia", 0, 1, -1]], "grow": [], "upgrade": {}},
	"stachelzyste": {"name": "Stachelzyste", "elite_name": "Kronenzyste", "form": "stachelzyste", "look": "round",
		"speed": 0.5, "hp": 1.2, "parts": [["wall", 1, 0, -1], ["vacuole", -1, 1, -1], ["wall", 0, -1, -1]], "grow": [], "upgrade": {}},
	"perlenschnur": {"name": "Perlenschnur", "elite_name": "Gabelwurm", "form": "perlenschnur", "look": "round",
		"speed": 1.0, "hp": 0.9, "parts": [["cilia", 1, 0, -1], ["wall", -1, 0, -1]], "grow": [], "upgrade": {}},
}

## Welche Rollen in welchem Nährmedium vorkommen (Gewichte).
const BIOME_ROLES := {
	"ursuppe": {"rammer": 3, "schwarm": 3, "teiler": 2, "sniper": 1, "zangengleiter": 2, "perlenschnur": 1},
	"schlot": {"rammer": 3, "panzer": 3, "minenleger": 3, "schwarm": 1, "stachelzyste": 2, "zangengleiter": 1},
	"eis": {"sniper": 3, "faenger": 3, "panzer": 2, "schwarm": 1, "perlenschnur": 2, "stachelzyste": 1},
	"saeure": {"teiler": 3, "minenleger": 2, "heiler": 2, "schwarm": 2, "sniper": 1, "kaperer": 2, "stachelzyste": 2},
	"blut": {"heiler": 3, "faenger": 2, "teiler": 2, "rammer": 2, "schwarm": 2, "kaperer": 2, "perlenschnur": 2, "zangengleiter": 2},
	"kern": {"rammer": 2, "sniper": 2, "schwarm": 2, "teiler": 2, "panzer": 2, "heiler": 2, "faenger": 2, "minenleger": 2, "kaperer": 2,
		"zangengleiter": 2, "stachelzyste": 2, "perlenschnur": 2},
}

## Biom-Varianten: Namenspräfix, Zusatzwerte und Teiletausch.
const BIOME_VARIANT := {
	"ursuppe": {"prefix": "", "bonus": {}, "swap": {}},
	"schlot": {"prefix": "Thermo-", "bonus": {"thorns": 3.0}, "swap": {"wall": "chitin", "spike": "lance"}},
	"eis": {"prefix": "Kryo-", "bonus": {"dodge": 8.0}, "swap": {"harpoon": "needle", "cilia": "fin"}},
	"saeure": {"prefix": "Säure-", "bonus": {"poison_pct": 50.0}, "swap": {"spike": "toxin", "mouth": "acid"}},
	"blut": {"prefix": "Blut-", "bonus": {"lifesteal": 12.0}, "swap": {"mouth": "claw"}},
	"kern": {"prefix": "Ur-", "bonus": {"armor": 3.0}, "swap": {}},
}


func pick_role(biome_id: String, rng: RandomNumberGenerator) -> String:
	var w: Dictionary = BIOME_ROLES.get(biome_id, BIOME_ROLES["kern"])
	var tot := 0.0
	for k in w:
		tot += float(w[k])
	var r := rng.randf() * tot
	for k in w:
		r -= float(w[k])
		if r <= 0.0:
			return k
	return w.keys()[0]


func role_name(role: String, biome_id: String) -> String:
	return str(BIOME_VARIANT[biome_id]["prefix"]) + str(ROLES[role]["name"])


func gen_role_design(role: String, biome_id: String, diff: float, rng: RandomNumberGenerator, size_bonus: int = 0) -> CellDesign:
	var rd: Dictionary = ROLES[role]
	var var_d: Dictionary = BIOME_VARIANT[biome_id]
	var b: Dictionary = BIOMES[biome_id]
	var d := CellDesign.new()
	d.arch = ""
	d.role = role
	d.form = str(rd.get("form", ""))
	d.init_nucleus()
	d.look = rd["look"]
	d.color = Color.from_hsv(fposmod(float(b["hue"]) + rng.randf_range(-0.06, 0.06), 1.0), rng.randf_range(0.55, 0.85), rng.randf_range(0.8, 1.0))
	d.wobble = 0.0 if d.look == "capsid" else (2.2 if d.look == "blob" else rng.randf_range(0.6, 1.2))
	d.bonus = (var_d["bonus"] as Dictionary).duplicate()
	var rar := diff * 0.6
	var swap: Dictionary = var_d["swap"]
	for e in rd["parts"]:
		var id: String = e[0]
		if diff >= 5.0 and rd["upgrade"].has(id):
			id = rd["upgrade"][id]
		if swap.has(id) and rng.randf() < 0.7:
			id = swap[id]
		var inst := make_inst(id, roll_rarity(rng, rar, 0.0), rng)
		var h := Vector2i(int(e[1]), int(e[2]))
		if int(e[3]) < 0:
			place_auto(d, inst, h)
		else:
			d.add_part(inst, h.x, h.y, int(e[3]))
	var n := clampi(int(diff * 0.35) + size_bonus, 0, 10)
	var grow: Array = rd["grow"]
	var tries := 0
	while n > 0 and not grow.is_empty() and tries < 40:
		tries += 1
		var spot := random_free_spot(d, rng)
		if spot.x == 999:
			break
		var gid: String = grow[rng.randi() % grow.size()]
		var gi := make_inst(gid, roll_rarity(rng, rar, 0.0), rng)
		var rot := place_auto(d, gi, spot)
		n -= 1
		var ms := CellDesign.mirror_hex(spot)
		if n > 0 and ms != spot and d.can_place(ms.x, ms.y):
			d.add_part(make_inst(gid, int(gi["rarity"]), rng), ms.x, ms.y, CellDesign.mirror_rot(rot))
			n -= 1
	d.cell_name = role_name(role, biome_id)
	return d


# ------------------------------------------------------------------ Handgemachte Bosse

## Feste Bauweise und Phasen. Fähigkeiten pro Phase: summon (Rolle, Intervall), nova (Intervall),
## mines (Intervall), heal (Anteil), enrage, shed (wirft Panzerung ab).
const BOSS_DEFS := {
	"ursuppe": {"look": "blob", "color": Color(0.35, 1.0, 0.85), "wobble": 2.6,
		"parts": [["boss_tentacle", 1, 0, 0], ["mouth", 1, -1, -1], ["mouth", 0, 1, -1], ["pseudopod", -1, 0, 3],
			["pseudopod", 0, -1, -1], ["pseudopod", -1, 1, -1], ["lyso", -2, 1, -1], ["slime", 2, -1, -1], ["slime", 1, 1, -1]],
		"phases": [
			{"at": 1.0, "text": "", "summon": ["schwarm", 7.0]},
			{"at": 0.6, "text": "Die Ur-Amöbe schnürt Teilzellen ab!", "summon": ["teiler", 6.0], "nova": 5.0},
			{"at": 0.3, "text": "Die Ur-Amöbe rast vor Hunger!", "summon": ["schwarm", 4.0], "nova": 3.5, "enrage": true}]},
	"schlot": {"look": "rod", "color": Color(1.0, 0.5, 0.2), "wobble": 0.8,
		"parts": [["lance", 2, 0, 0], ["zyto", 1, 0, 0], ["chitin", 1, -1, -1], ["chitin", 0, 1, -1], ["boss_magma", -1, 0, 0],
			["chitin", 0, -1, -1], ["chitin", -1, 1, -1], ["flagellum", -2, 0, 3], ["chitin", 2, -1, -1], ["chitin", 1, 1, -1]],
		"phases": [
			{"at": 1.0, "text": "", "charge": true},
			{"at": 0.65, "text": "Der Schlotwurm legt glühende Eier!", "charge": true, "mines": 1.4},
			{"at": 0.3, "text": "Der Schlotwurm sprengt seinen Panzer ab!", "charge": true, "mines": 1.0, "shed": true, "enrage": true}]},
	"eis": {"look": "capsid", "color": Color(0.6, 0.9, 1.0), "wobble": 0.0,
		"parts": [["boss_cryo", 1, 0, 0], ["needle", 0, 1, -1], ["needle", -1, 1, -1], ["needle", -1, 0, -1], ["needle", 0, -1, -1],
			["needle", 1, -1, -1], ["cilia", 2, -1, -1], ["cilia", -2, 1, -1]],
		"phases": [
			{"at": 1.0, "text": ""},
			{"at": 0.6, "text": "Die Frostdiatomee kristallisiert!", "nova": 3.0, "summon": ["faenger", 9.0]},
			{"at": 0.3, "text": "Eissturm!", "nova": 1.8, "summon": ["sniper", 8.0], "enrage": true}]},
	"saeure": {"look": "blob", "color": Color(0.8, 1.0, 0.25), "wobble": 2.0,
		"parts": [["toxin", 1, 0, 0], ["boss_prion", 0, 0, 0], ["toxin", 0, 1, -1], ["toxin", 1, -1, -1], ["acid", -1, 0, -1],
			["acid", -1, 1, -1], ["acid", 0, -1, -1], ["slime", 2, -1, -1], ["slime", 1, 1, -1], ["cilia", -2, 1, -1]],
		"phases": [
			{"at": 1.0, "text": "", "summon": ["teiler", 8.0]},
			{"at": 0.6, "text": "Die Prionenkönigin verseucht den Agar!", "mines": 2.0, "summon": ["heiler", 10.0]},
			{"at": 0.3, "text": "Die Königin regeneriert sich!", "heal": 0.15, "mines": 1.4, "nova": 3.0, "enrage": true}]},
	"blut": {"look": "blob", "color": Color(1.0, 0.45, 0.55), "wobble": 2.4,
		"parts": [["boss_phage", 1, 0, 0], ["mouth", 1, -1, -1], ["mouth", 0, 1, -1], ["lyso", -1, 0, -1], ["lyso", 0, -1, -1],
			["lyso", -1, 1, -1], ["jet", -2, 1, -1], ["ecto", 2, -1, -1], ["ecto", 1, 1, -1]],
		"phases": [
			{"at": 1.0, "text": "", "summon": ["heiler", 12.0]},
			{"at": 0.6, "text": "Die Makrophage streckt ihre Fangarme aus!", "summon": ["faenger", 7.0], "pull": true},
			{"at": 0.3, "text": "Die Makrophage gerät in Fressrausch!", "summon": ["schwarm", 5.0], "pull": true, "enrage": true}]},
	"kern": {"look": "round", "color": Color(0.85, 0.6, 1.0), "wobble": 1.2,
		"parts": [["harpoon", 1, 0, 0], ["boss_genesis", -1, 0, 0], ["electro", 0, 1, -1], ["electro", 1, -1, -1], ["lance", 2, -1, -1],
			["lance", 1, 1, -1], ["twin_flagellum", -2, 1, -1], ["twin_flagellum", -1, -1, -1], ["golgi", 0, -1, -1], ["golgi", -1, 1, -1]],
		"phases": [
			{"at": 1.0, "text": "", "nova": 4.0},
			{"at": 0.66, "text": "Der Erste ruft seine Nachkommen!", "summon": ["panzer", 9.0], "mines": 2.5},
			{"at": 0.33, "text": "Der Erste entfesselt die Urkraft!", "nova": 2.0, "summon": ["rammer", 6.0], "mines": 2.0, "enrage": true}]},
}


## Medikamente als Bosse: Die Laborantin gibt einen Wirkstoff in die Probe.
const DRUG_BOSSES := ["penicillin", "paracetamol", "ibuprofen", "aciclovir", "cortison"]
const DRUG_DEFS := {
	"penicillin": {"name": "Penicillin", "kind": "Antibiotikum", "look": "capsule", "color": Color(0.35, 0.95, 0.6),
		"accent": Color(1.0, 0.93, 0.8), "imprint": "PEN", "wobble": 0.0,
		"desc": "Der Sporengarten: Myzel wächst vom Rand ein. Die Pinsel leuchten nacheinander auf und setzen gebogene Sporenvorhänge frei; wo ein Pinsel dunkel bleibt, ist die Lücke. Seine Treffer reißen Teile dreimal so schnell ab, gegen Viren und Phagen wirkt es kaum.",
		"wallbreak": true, "weak_vs": ["virus", "phage"],
		"parts": [["spore", 2, 0, 0], ["needle", 1, -1, -1], ["needle", 1, 1, -1], ["wall", -1, 0, -1], ["wall", 0, -1, -1], ["wall", 0, 1, -1], ["cilia", -2, 0, 3]],
		"phases": [
			{"at": 1.0, "text": ""},
			{"at": 0.6, "text": "Der Sporengarten treibt neue Pinsel!", "summon": ["schwarm", 9.0]},
			{"at": 0.3, "text": "Penicillin: Hochdosis! Nur noch ein Pinsel bleibt dunkel.", "summon": ["schwarm", 7.0], "enrage": true}]},
	"paracetamol": {"name": "Paracetamol", "kind": "Schmerzmittel", "look": "tablet", "color": Color(0.78, 0.68, 1.0),
		"accent": Color(0.75, 0.8, 0.9), "imprint": "500", "wobble": 0.0,
		"desc": "Der Perlmuttrochen: Jeder Flügelschlag sendet einen betäubenden Ring. Die Öffnung jedes Rings ist gegenüber dem vorigen versetzt, schwimm spiralförmig hindurch. Bei Überdosis entstehen giftige Abbauprodukte.",
		"parts": [["spore", 2, 0, 0], ["spore", -2, 0, 3], ["electro", 0, 1, -1], ["electro", 0, -1, -1], ["cilia", -1, 1, -1]],
		"phases": [
			{"at": 1.0, "text": ""},
			{"at": 0.6, "text": "Paracetamol senkt das Fieber: Die Probe kühlt ab!", "cool": true},
			{"at": 0.3, "text": "Überdosis! Giftiges NAPQI entsteht!", "napqi": 2.6, "enrage": true}]},
	"ibuprofen": {"name": "Ibuprofen", "kind": "Schmerzmittel · Entzündungshemmer", "look": "oval", "color": Color(1.0, 0.5, 0.2),
		"accent": Color(1.0, 0.75, 0.5), "imprint": "IBU 400", "wobble": 0.0,
		"desc": "Der Glutkreisel: Eine Sichel glüht auf und zeigt, wohin er gleich stößt. In seiner Nähe machst du 30 % weniger Schaden, Gift wirkt nicht auf ihn.",
		"suppress": true,
		"parts": [["spore", 2, 0, 0], ["needle", 1, -1, -1], ["needle", 1, 1, -1], ["acid", -1, 0, -1], ["cilia", -2, 0, 3]],
		"phases": [
			{"at": 1.0, "text": ""},
			{"at": 0.6, "text": "Der Glutkreisel dreht schneller!", "summon": ["panzer", 11.0]},
			{"at": 0.3, "text": "Ibuprofen: Wirkspiegel steigt!", "summon": ["rammer", 8.0], "enrage": true}]},
	"aciclovir": {"name": "Aciclovir", "kind": "Virostatikum", "look": "oval", "color": Color(0.3, 0.42, 1.0),
		"accent": Color(0.7, 0.85, 1.0), "imprint": "ACV", "wobble": 0.0,
		"desc": "Die Echonatter: Sie schnellt im Zickzack und hinterlässt Nachbilder. Beim Angriff läuft ein Lichtimpuls die alte Spur rückwärts ab. Ihre Pulse zerstören Klone und Tochterzellen, gegen Viren und Phagen besonders stark.",
		"strong_vs": ["virus", "phage"],
		"parts": [["needle", 2, 0, 0], ["needle", 1, -1, -1], ["needle", 1, 1, -1], ["electro", -1, 0, -1], ["cilia", -2, 0, 3]],
		"phases": [
			{"at": 1.0, "text": "", "antiviral": 6.0},
			{"at": 0.6, "text": "Aciclovir blockiert die Replikation!", "antiviral": 4.5},
			{"at": 0.3, "text": "Aciclovir: Volle Wirkstoffdosis!", "antiviral": 3.5, "enrage": true}]},
	"cortison": {"name": "Cortison", "kind": "Hormon · Entzündungshemmer", "look": "capsule", "color": Color(1.0, 0.85, 0.3),
		"accent": Color(1.0, 1.0, 0.95), "imprint": "CRT", "wobble": 0.0,
		"desc": "Die Wabenfestung: Gepanzert nimmt sie kaum Schaden. Schwärmen die Platten zur Schalenwand aus, liegt der Kern frei, bis sie zurückkehren. Dazu heilt sie regelmäßig ihre Begleiter.",
		"parts": [["spore", 2, 0, 0], ["needle", 1, -1, -1], ["needle", 1, 1, -1], ["wall", -1, 0, -1], ["cilia", -2, 0, 3]],
		"phases": [
			{"at": 1.0, "text": "", "summon": ["rammer", 9.0], "buff": 7.0},
			{"at": 0.6, "text": "Cortison-Schub: Die Kulturen erstarken!", "summon": ["heiler", 10.0], "buff": 5.5},
			{"at": 0.3, "text": "Cortison: Stressreaktion!", "summon": ["schwarm", 6.0], "buff": 4.5, "enrage": true}]},
}


## Boss-Definition (Biom-Boss oder Medikament).
func boss_def(id: String) -> Dictionary:
	if DRUG_DEFS.has(id):
		return DRUG_DEFS[id]
	return BOSS_DEFS.get(id, {})


func gen_handmade_boss(biome_id: String, diff: float, rng: RandomNumberGenerator) -> CellDesign:
	var bd: Dictionary = boss_def(biome_id)
	var d := CellDesign.new()
	d.arch = ""
	d.role = "boss"
	d.init_nucleus()
	d.look = bd["look"]
	d.color = bd["color"]
	d.wobble = float(bd["wobble"])
	d.cell_name = str(bd["name"]) if bd.has("name") else str(BIOMES[biome_id]["boss"])
	d.accent = bd.get("accent", Color(0, 0, 0, 0))
	d.imprint = str(bd.get("imprint", ""))
	d.drug = biome_id if DRUG_DEFS.has(biome_id) else ""
	var rar := clampi(1 + int(diff / 4.0), 1, 4)
	for e in bd["parts"]:
		var id: String = e[0]
		var h := Vector2i(int(e[1]), int(e[2]))
		var r: int = 3 if id.begins_with("boss_") else rar
		var inst := make_inst(id, r, rng)
		if h == Vector2i.ZERO:
			# Boss-Organ ersetzt den Kern nicht, es sitzt direkt dahinter
			h = random_free_spot(d, rng, 2)
		if h.x == 999:
			continue
		if not d.is_free(h.x, h.y):
			continue
		if int(e[3]) < 0:
			place_auto(d, inst, h)
		else:
			d.add_part(inst, h.x, h.y, int(e[3]))
	d.mark_dirty()
	return d


func gen_boss_design(biome_id: String, diff: float, rng: RandomNumberGenerator) -> CellDesign:
	var b: Dictionary = BIOMES[biome_id]
	var d := gen_enemy_design(biome_id, diff + 3.0, rng, 7)
	d.cell_name = b["boss"]
	if d.look != "capsid":
		d.wobble = 2.2
	# Das Boss-Teil vorn einsetzen, damit es sofort sichtbar und gefährlich ist
	var bp := make_inst(b["boss_part"], 3, rng)
	var def: Dictionary = PARTS[b["boss_part"]]
	if def.has("weapon"):
		d.parts[1]["inst"] = bp
	else:
		var spot := random_free_spot(d, rng, 5)
		if spot.x != 999:
			place_auto(d, bp, spot)
	d.mark_dirty()
	return d


func minion_design(color: Color) -> CellDesign:
	var d := CellDesign.new()
	d.arch = ""
	d.init_nucleus()
	d.color = color.lightened(0.25)
	d.add_part(make_inst("spike", 0), 1, 0, 0)
	d.add_part(make_inst("flagellum", 0), -1, 0, 3)
	return d
