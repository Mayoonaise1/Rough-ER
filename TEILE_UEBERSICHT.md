# Teile-Übersicht für die Grafik-Überarbeitung

Alle 80 Teile aus `scripts/part_db.gd` (`PARTS`). Mehrere Teile teilen sich eine Zeichenform (`shape`), gezeichnet wird pro Form, nicht pro Teil.

Freischaltung: Start = von Anfang an, Zahl = DNA-Kosten im Laborjournal, nur Fusion = entsteht nur durch Fusion, nur Boss = Bossbeute.

## Waffen (32)

| ID | Name | Form (`shape`) | Angriffsart | Archetyp | Freischaltung | Beschreibung |
|---|---|---|---|---|---|---|
| `sichelkiefer` | Sichelkiefer | `sichelkiefer` | melee | alle | 45 DNA | [LMT] Zwei Sicheln an einem Gelenk: schließen blitzschnell und halten das Ziel kurz fest. |
| `widerhakendorn` | Widerhakendorn | `widerhakendorn` | melee | alle | 55 DNA | [LMT] Schnellt weit vor und zieht das getroffene Ziel mit den Widerhaken heran. |
| `sporentrichter` | Sporentrichter | `sporentrichter` | shooter | alle | 50 DNA | [LMT] Stößt eine kurze, giftige Sporenwolke in einem breiten Fächer aus. |
| `pulsvakuole` | Pulsvakuole | `pulsvakuole` | pulse | alle | 50 DNA | [RMT] Baut Druck auf und stößt Gegner mit einer Ringwelle weit weg. |
| `spike` | Stachel | `spike` | spike | alle | Start | Kontaktschaden in Spitzenrichtung. Je schneller du bist, desto härter – rammen! |
| `mouth` | Kiefer | `mouth` | melee | alle | Start | [LMT] Beißt in seine Richtung. Heilt um einen Teil des Schadens. |
| `claw` | Chitinklaue | `claw` | melee | alle | 30 DNA | [LMT] Schnelle Hiebe in weitem Bogen. |
| `toxin` | Toxinvakuole | `toxin` | shooter | bakterie | Start | [LMT] Verschießt Giftblasen in ihre Richtung. |
| `spore` | Sporenkanone | `spore` | shooter | alle | 35 DNA | [LMT] Streut drei Sporen in einem Fächer. |
| `needle` | Nadelwerfer | `needle` | shooter | bakterie | 45 DNA | [LMT] Sehr schnelle Kalknadeln. |
| `electro` | Elektrozyt | `electro` | pulse | alle | 50 DNA | [RMT] Elektrischer Puls um das Organ, betäubt kurz. |
| `acid` | Säurehülle | `acid` | aura | alle | 60 DNA | Ätzende Aura: schadet allen Gegnern in der Nähe des Organs. |
| `harpoon` | Pilus-Harpune | `harpoon` | shooter | bakterie | 65 DNA | [LMT] Langsamer, durchschlagender Pfeil. |
| `lance` | Kalkdorn | `lance` | spike | alle | 80 DNA | Riesiger Stachel: brutaler Rammschaden, aber schwer. |
| `stinger` | Nesselkapsel | `stinger` | shooter | alle | 55 DNA | [LMT] Schwerer Nesselschuss, verlangsamt stark. |
| `virion` | Virionwerfer | `virion` | shooter | virus | Start | [LMT] Verschießt infektiöse Virionen. |
| `spikeprot` | Spike-Protein | `spikeprot` | spike | virus | Start | Andock-Stachel: Kontaktschaden beim Rammen, infiziert. |
| `phage_tail` | Schwanzrohr | `lance` | spike | phage | Start | Injektionsnadel: Rammtreffer injizieren Erbgut (Lyse). |
| `venom_spike` | Giftstachel | `spike` | spike | alle | nur Fusion | Rammstachel, der zusätzlich vergiftet. |
| `hydra_maw` | Hydraschlund | `mouth` | melee | alle | nur Fusion | [LMT] Gewaltiger Biss; Beute wird manchmal zu Klonen. |
| `prism` | Prismenauge | `eye` | shooter | alle | nur Fusion | [LMT] Fächert fünf Lichtsporen, hohe Krit-Chance. |
| `spore_cloud` | Sporenwolke | `acid` | aura | alle | nur Fusion | Giftige Aura mit großem Radius. |
| `sniper_eye` | Scharfschützenauge | `needle` | shooter | alle | nur Fusion | [LMT] Extrem schnelle, durchschlagende Nadeln. |
| `grab_arm` | Fangarm | `tentacle` | melee | amoebe | nur Fusion | [LMT] Langer Plasmaarm, der Beute zu dir heranzieht. |
| `digest_maw` | Verdauungsschlund | `mouth` | melee | amoebe | nur Fusion | [LMT] Ätzender Biss: heilt stark und vergiftet. |
| `virion_swarm` | Virionschwarm | `virion` | shooter | virus | nur Fusion | [LMT] Drei zielsuchende Virionen auf einmal. |
| `fusion_prot` | Fusionsprotein | `spikeprot` | spike | virus | nur Fusion | Verschmilzt beim Rammen mit der Membran des Ziels. |
| `ram` | Rammbock | `lance` | spike | alle | nur Fusion | Gepanzerter Riesendorn: gewaltiger Rammschaden. |
| `boss_tentacle` | Ur-Tentakel | `tentacle` | melee | alle | nur Boss | [LMT] Beute der Ur-Amöbe. Peitscht in riesigem Bogen und saugt Leben. |
| `boss_magma` | Magmaherz | `magma` | aura | alle | nur Boss | Beute des Schlotwurms. Glühende Aura, starke Regeneration. |
| `boss_cryo` | Kryokristall | `cryo` | shooter | alle | nur Boss | [LMT] Beute der Frostdiatomee. Schießt Eissplitter in alle Richtungen. |
| `boss_phage` | Phagen-Injektor | `injector` | shooter | alle | nur Boss | [LMT] Beute der Makrophage. Zielsuchende Phagen, Opfer werden zu Klonen. |

## Bewegung (11)

| ID | Name | Form (`shape`) | Angriffsart | Archetyp | Freischaltung | Beschreibung |
|---|---|---|---|---|---|---|
| `flagellum` | Geißel | `flagellum` | – | alle | Start | Schiebt die Zelle entgegen der Schwanzrichtung. Hinten angebracht = schnell vorwärts. |
| `cilia` | Wimpern | `cilia` | – | alle | Start | Feine Härchen: Tempo in alle Richtungen und mehr Wendigkeit. |
| `pseudopod` | Scheinfüßchen | `pseudopod` | – | amoebe | Start | Zäher Fortsatz: etwas Schub, etwas Leben. |
| `jet` | Kontraktile Düse | `jet` | dash | alle | 40 DNA | [Leertaste] Stoßartiger Sprint – in Schubrichtung der Düse. |
| `twin_flagellum` | Doppelgeißel | `twin` | – | bakterie | 70 DNA | Zwei verdrillte Geißeln: enormer Schub, kostet Energie-Regeneration. |
| `fin` | Gleitmembran | `fin` | – | alle | 55 DNA | Flossensaum: Schub, Wendigkeit und Ausweichen. |
| `schubgeissel` | Schubgeißel | `schubgeissel` | dash | alle | 35 DNA | Kräftige S-Geißel: Schub und [Leertaste] Sprint in Gegenrichtung der Geißel. |
| `tail_fiber` | Schwanzfasern | `cilia` | – | phage | Start | Dünne Beinchen: Schub und Wendigkeit. |
| `storm_flagellum` | Blitzgeißel | `twin` | aura | alle | nur Fusion | Schub plus elektrische Aura am Schwanz. |
| `plasma_jet` | Plasmadüse | `jet` | dash | alle | nur Fusion | [Leertaste] Sprint, der am Ziel einen Stromstoß auslöst. |
| `cilia_band` | Wimpernsaum | `cilia` | – | alle | nur Fusion | Dichter Wimpernkranz: rasantes Rundum-Tempo und Wendigkeit. |

## Verteidigung (12)

| ID | Name | Form (`shape`) | Angriffsart | Archetyp | Freischaltung | Beschreibung |
|---|---|---|---|---|---|---|
| `wall` | Zellwand | `wall` | – | alle | Start | Robuste Wand: Leben und Panzerung. Schwer. |
| `slime` | Schleimkapsel | `slime` | – | alle | 30 DNA | Glitschige Hülle: Leben und Ausweichen. |
| `mirror` | Spiegelmembran | `mirror` | – | alle | 75 DNA | Reflektiert Projektile und verletzt Angreifer im Nahkampf. |
| `chitin` | Chitinpanzer | `chitin` | – | alle | 40 DNA | Dicke Panzerung, macht etwas träge. |
| `endospore` | Endospore | `endospore` | – | bakterie | 50 DNA | Überdauerungsform: rettet dich einmal pro Raum vor dem Tod. |
| `ecto` | Ektoplasma | `ecto` | – | amoebe | 30 DNA | Zähflüssige Außenschicht: viel Leben und Regeneration. |
| `envelope` | Virushülle | `slime` | – | virus | Start | Lipidhülle aus dem letzten Wirt: Leben und Ausweichen. |
| `capsomer` | Kapsomer | `capsomer` | – | virus | 35 DNA | Kapsid-Baustein: Panzerung und Dornen. |
| `bulwark` | Bollwerk | `mirror` | – | alle | nur Fusion | Spiegelnde Festungswand. |
| `plasma_armor` | Plasmapanzer | `ecto` | – | amoebe | nur Fusion | Dicke, zähe Plasmaschicht mit ätzender Oberfläche. |
| `icosa` | Ikosaeder-Panzer | `capsomer` | – | virus | nur Fusion | Perfekt geschlossenes Kapsid: Panzerung und Dornen. |
| `spore_coat` | Sporenhülle | `endospore` | – | bakterie | nur Fusion | Überdauerungswand: rettet vor dem Tod, robust. |

## Organellen / Nutzen (23)

| ID | Name | Form (`shape`) | Angriffsart | Archetyp | Freischaltung | Beschreibung |
|---|---|---|---|---|---|---|
| `faltenkraftwerk` | Faltenkraftwerk | `faltenkraftwerk` | – | alle | 45 DNA | Fünf Falten laden den Sprint: Energie-Regeneration und kürzere Sprint-Abklingzeit. |
| `mito` | Mitochondrium | `mito` | – | alle | Start | Kraftwerk: Energie-Regeneration und Angriffstempo. |
| `chloro` | Chloroplast | `chloro` | – | alle | Start | Photosynthese: regeneriert Leben. |
| `vacuole` | Speichervakuole | `vacuole` | – | alle | 25 DNA | Mehr Energie und größerer Sammelradius. |
| `ribosome` | Ribosom | `ribosome` | – | alle | 35 DNA | Proteinfabrik: mehr Schaden. |
| `lyso` | Lysosom | `lyso` | – | amoebe | Start | Verdaut Beute: Heilung pro Kill und Lebensraub. |
| `eye` | Augenfleck | `eye` | – | alle | 40 DNA | Lichtsinn: höhere kritische Trefferchance. |
| `golgi` | Golgi-Apparat | `golgi` | – | alle | 50 DNA | Verpackt Wirkstoffe schneller: Angriffstempo. |
| `mitosis` | Mitosekern | `mitosis` | spawner | alle | 90 DNA | Schnürt regelmäßig einen kleinen Kampfklon ab. |
| `plasmid` | Plasmid | `plasmid` | – | bakterie | 60 DNA | Fremde Gene: mehr DNA und Biomasse. |
| `peroxi` | Peroxisom | `peroxi` | – | bakterie | 85 DNA | Reaktive Stoffe: mehr Giftschaden, Gegner explodieren manchmal. |
| `efflux` | Effluxpumpe | `efflux` | – | bakterie | 40 DNA | Pumpt Schadstoffe hinaus: Resistenzen bauen sich schneller und höher auf. |
| `food_vac` | Nahrungsvakuole | `vacuole` | – | amoebe | Start | Verschlingt größere Beute und verdaut sie nahrhafter. |
| `rtase` | Reverse Transkriptase | `rtase` | – | virus | 45 DNA | Mehr und stärkere Wirte, mehr Schaden gegen Infizierte. |
| `baseplate` | Basalplatte | `capsomer` | – | phage | 40 DNA | Verankerung: längere Lyse-Kette, Lyse schadet stärker. |
| `lysozyme` | Endolysin | `lyso` | – | phage | 55 DNA | Zersetzt Zellwände: Lyse erzeugt einen Klon mehr. |
| `giant_vac` | Riesenvakuole | `vacuole` | – | amoebe | nur Fusion | Verschlingt fast alles und verdaut es restlos. |
| `provirus` | Provirus | `rtase` | – | virus | nur Fusion | Schreibt sich ins Wirtsgenom: viele, starke Wirte. |
| `multi_plasmid` | Multiresistenz-Plasmid | `plasmid` | – | bakterie | nur Fusion | Gesammelte Resistenzgene: Resistenzen wachsen rasend. |
| `symbiont` | Symbiont | `mito` | – | alle | nur Fusion | Verschmolzene Kraftwerke: Regeneration, Energie und Tempo. |
| `secretor` | Sekretionsapparat | `golgi` | – | alle | nur Fusion | Fabrik und Packstation in einem: Schaden und Angriffstempo. |
| `boss_prion` | Prionenkrone | `crown` | – | alle | nur Boss | Beute der Prionenkönigin. Getötete Gegner explodieren in Kettenreaktionen. |
| `boss_genesis` | Genesis-Kern | `genesis` | – | alle | nur Boss | Beute des Ersten. Ein zweites Herz voller Urkraft. |

## Struktur (1)

| ID | Name | Form (`shape`) | Angriffsart | Archetyp | Freischaltung | Beschreibung |
|---|---|---|---|---|---|---|
| `zyto` | Zytoskelett | `zyto` | – | alle | Start | Leitbahn: Teile, die über sie mit dem Kern verbunden sind, verlieren keine Kraft durch Entfernung. Belegt keinen Platz. |

## Kern (1)

| ID | Name | Form (`shape`) | Angriffsart | Archetyp | Freischaltung | Beschreibung |
|---|---|---|---|---|---|---|
| `nucleus` | Zellkern | `nucleus` | – | alle | Kern | Das Herz deiner Zelle. Kann nicht entfernt werden. |

## Zeichenformen und welche Teile sie nutzen (52)

| Form | Teile |
|---|---|
| `acid` | acid, spore_cloud |
| `capsomer` | capsomer, baseplate, icosa |
| `chitin` | chitin |
| `chloro` | chloro |
| `cilia` | cilia, tail_fiber, cilia_band |
| `claw` | claw |
| `crown` | boss_prion |
| `cryo` | boss_cryo |
| `ecto` | ecto, plasma_armor |
| `efflux` | efflux |
| `electro` | electro |
| `endospore` | endospore, spore_coat |
| `eye` | eye, prism |
| `faltenkraftwerk` | faltenkraftwerk |
| `fin` | fin |
| `flagellum` | flagellum |
| `genesis` | boss_genesis |
| `golgi` | golgi, secretor |
| `harpoon` | harpoon |
| `injector` | boss_phage |
| `jet` | jet, plasma_jet |
| `lance` | lance, phage_tail, ram |
| `lyso` | lyso, lysozyme |
| `magma` | boss_magma |
| `mirror` | mirror, bulwark |
| `mito` | mito, symbiont |
| `mitosis` | mitosis |
| `mouth` | mouth, hydra_maw, digest_maw |
| `needle` | needle, sniper_eye |
| `nucleus` | nucleus |
| `peroxi` | peroxi |
| `plasmid` | plasmid, multi_plasmid |
| `pseudopod` | pseudopod |
| `pulsvakuole` | pulsvakuole |
| `ribosome` | ribosome |
| `rtase` | rtase, provirus |
| `schubgeissel` | schubgeissel |
| `sichelkiefer` | sichelkiefer |
| `slime` | slime, envelope |
| `spike` | spike, venom_spike |
| `spikeprot` | spikeprot, fusion_prot |
| `spore` | spore |
| `sporentrichter` | sporentrichter |
| `stinger` | stinger |
| `tentacle` | grab_arm, boss_tentacle |
| `toxin` | toxin |
| `twin` | twin_flagellum, storm_flagellum |
| `vacuole` | vacuole, food_vac, giant_vac |
| `virion` | virion, virion_swarm |
| `wall` | wall |
| `widerhakendorn` | widerhakendorn |
| `zyto` | zyto |
