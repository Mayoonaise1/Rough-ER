# Rough:ER

**Ein schnelles, forderndes Zell-Roguelike der Evolution.**
Inspiriert von *Pathogenic*, *Spore* und *Thrive*, aufgebaut wie *Dead Cells* und *Ember Knights*: Du steuerst eine Zelle, baust sie im Editor aus und suchst dir deinen Weg durch die Welt. 

Engine: **Godot 4.7** (GDScript), Ziel: **Windows-Anwendung (.exe)**.

---

## Schnellstart

1. **Godot 4.7** herunterladen (Standard-Version, nicht .NET; getestet mit 4.7.1): <https://godotengine.org/download>
2. Den kompletten Repo-Ordner herunterladen (grüner Button **Code → Download ZIP**) und entpacken.
3. Godot starten → im **Projektmanager** auf **Importieren** → die Datei `project.godot` aus dem entpackten Ordner wählen → **Importieren & Bearbeiten**.
4. **F5** drücken (oder oben rechts auf ▶): Das Spiel startet.

> Bitte **nicht** per Doppelklick auf `main.tscn` öffnen, sondern immer über den Projektmanager bzw. `project.godot`.

### Als Windows-.exe exportieren

1. In Godot: **Editor → Exportvorlagen verwalten → Herunterladen und installieren** (einmalig, die Vorlagen müssen zur Godot-Version passen, also 4.7.x).
2. **Projekt → Exportieren…** → Preset **„Windows Desktop“** ist bereits angelegt.
3. **Projekt exportieren** → Ergebnis landet in `build/Rough-ER.exe` (eine einzelne Datei, PCK eingebettet; im Dateinamen steht ein Bindestrich, weil Windows keinen Doppelpunkt erlaubt).

> Hinweis: Ab Godot 4.4 gehört zu jedem Skript eine `.uid`-Datei (z. B. `scripts/main.gd.uid`). Sie sind im Repo enthalten und sollten beim Verschieben oder Umbenennen von Skripten mitgenommen werden. Ältere Godot-Versionen (4.3) werden nicht mehr unterstützt.

## Steuerung

| Taste | Aktion |
|---|---|
| WASD / Pfeiltasten | Schwimmen |
| Maus | Zelle dreht sich zur Maus (Vorne = Zielrichtung) |
| Linke Maustaste | Primärwaffen (Kiefer, Klauen, Schützen) |
| Rechte Maustaste / Q | Puls-Organe (z. B. Elektrozyt) |
| Leertaste / Shift | Sprint, kurz unverwundbar (Düsen sprinten in ihre Schubrichtung) |
| E / F | Interagieren (Evolutionsknoten, Shop) |
| Tab | Nach gesäuberter Probe: zurück an den Labortisch, nächste Probe wählen |
| Esc | Pause |

**Editor:** LMT platzieren bzw. Teil aufnehmen · RMT entfernen · R/Mausrad drehen · S Symmetrie umschalten

**Mitose-Auswahl:** Tasten 1–3 oder Klick · **Labortisch:** Klick, Tasten 1–n oder Pfeiltasten + Enter

**Controller:** Linker Stick schwimmen · Rechter Stick zielen (feuert bei starkem Ausschlag) · RT Primärwaffen · LT/RB Puls · A/LB Sprint · X interagieren · Y nächste Probe · Start Pause

---

## Was im Prototyp schon funktioniert

- **Archetypen statt Startzellen:** Du wählst einen Mikroorganismus. Er bestimmt Spielstil, Optik, Bau-Regel im Editor und Teilepool.

  | Archetyp | Spielstil | Kernmechanik | Editor |
  |---|---|---|---|
  | **Bakterie** | Fernkampf, Gift, Anpassung | Gentransfer: Plasmide geben angebauten Teilen neue Mutationen. Resistenz: wiederholter Schaden einer Sorte wird pro Raum schwächer. | Stäbchenform, Raster mit Spiegelsymmetrie |
  | **Amöbe** | Nahkampf, Tank, Wachstum | Phagozytose: geschwächte oder kleine Gegner werden bei Berührung verschlungen, heilen, lassen dich dauerhaft wachsen und geben dir 12 s ihre Waffe. | Formlos: Organellen schweben frei |
  | **Virus** | Beschwörer | Infektion: infizierte Gegner nehmen mehr Schaden und kämpfen nach dem Tod als Wirte für dich. | Kapsid: jedes Teil wird dreifach radialsymmetrisch kopiert |
  | **Phage** | Assassine, Burst | Injektion: Rammtreffer mit dem Schwanzrohr injizieren Erbgut. Nach 1,4 s platzt das Opfer (Lyse): 30 + 35 % seines Lebens als Schaden (Bosse 8 %) und zwei Phagen-Klone, die für dich kämpfen. Basalplatte und Endolysin verstärken die Lyse. | Kopf-Schwanz-Bauweise, Raster mit Spiegelsymmetrie, nur 5 Plätze |

- **Archetypen entdecken:** Die Phage wird freigeschaltet, wenn du mit der Bakterie einen Boss besiegst. Pilz (zweites Nährmedium mit der Amöbe erreichen), Nanobot (Zyste in einer Schatzkammer öffnen) und Parasit (von einem eigenen Ahnen getötet werden) lassen sich schon entdecken. Sie erscheinen dann als „Entdeckt – noch in Entwicklung“ und folgen später.
- **Faire Kämpfe:** Gegner holen vor jedem Angriff sichtbar aus (roter Rand, Warnfläche). Stacheln von Gegnern sind nur während eines angekündigten Sturmangriffs gefährlich. Nahkampftreffer lassen Gegner taumeln und unterbrechen ihr Ausholen. Sprint und erlittene Treffer geben kurze Unverwundbarkeit.
- **Petrischale & Mikroskop:** Jeder Raum ist eine kleine Petrischale unter dem Okular. Nach dem Säubern zoomt die Kamera heraus, und am **Labortisch** stehen die nächsten Proben mit beschrifteten Etiketten bereit. Wenn du mit der Maus über eine Schale fährst, wird sie scharfgestellt. Ein Klick schiebt sie unters Objektiv.

- **Zell-Editor auf Hex-Raster** mit Live-Vorschau, Spiegelsymmetrie, Drehung, Farbe, Membranbewegung und Namen.
  - **Platzierung hat Gameplay-Wirkung:** Geißeln schieben entgegen ihrer Schwanzrichtung. Eine Zelle mit Geißel hinten ist vorwärts schnell und rückwärts träge. Ein **Polardiagramm** zeigt das Tempo je Richtung live.
  - Stacheln, Kiefer und Schützen greifen **in die Richtung an, in die sie zeigen**. Blaue Pfeile zeigen den Schub, rote die Angriffsrichtung.
  - Teile müssen am Körper hängen. Wird eine Verbindung gekappt, fallen abgetrennte Teile ins Inventar.
- **Nachbarschaft zählt (Editor):** Teile verstärken angrenzende Teile. Beispiele: Mitochondrium neben einer Waffe gibt +25 % Angriffstempo, eine Vakuole neben einem Schützen größere Projektile, ein Augenfleck neben einer zielenden Waffe mehr Krit, eine Toxinvakuole neben einem Stachel macht ihn giftig, Geißeln nebeneinander bilden ein Bündel, und Panzerung am Kern gibt Kernschutz. Leuchtende Linien im Editor zeigen jede Verbindung. Beim Platzieren siehst du vorab, welche Verbindungen entstehen.
- **Energie vom Kern & Zytoskelett:** Teile verlieren mit jedem Schritt Abstand zum Kern 10 % Kraft (höchstens 40 %). Das **Zytoskelett** belegt keinen Kapazitätsplatz und leitet verlustfrei. So lassen sich lange Arme und Stachelketten bauen. Teile ohne Verbindung zum Kern sind inaktiv.
- **Treffer auf einzelne Teile:** Ein Treffer landet auf dem Teil, das in Einschlagrichtung außen sitzt. Panzerteile fangen 30 % ab, deshalb lohnt sich vordere Panzerung. Teile mit erschöpfter Haltbarkeit reißen ab. Beim Spieler wachsen sie am nächsten Evo-Knoten nach. Gegner verlieren Waffen und Geißeln und lassen abgerissene Teile manchmal fallen, Eliten und Bosse häufiger.
- **Mitose-Stufen & Grundwerte:** Gesammelte Biomasse füllt den Wachstumsbalken unter der Energieleiste. Bei jeder Stufe teilt sich die Zelle, und du wählst 1 aus 3 Karten: **Angriff** (+8 % auf alle Waffen-Teile), **Stoffwechsel** (+8 % auf Fortbewegung und Organellen, +Regeneration), **Membran** (+8 % auf Schutz-Teile, +Leben), Zellvergrößerung, Knospung (neues Teil), Spontanmutation, Zellruhe oder eine Archetyp-Karte (Resistenzgene, große Nahrungsvakuole, Replikase, Holin-Gen). Biomasse bleibt dabei als Währung erhalten.
- **Endosymbiose:** Gegner unter 20 % Leben tragen einen grünen, gestrichelten Ring. Mit **E** nimmst du sie auf (einmal pro Probe, höchstens 3 pro Lauf). Jede Rolle wird zu einer dauerhaften Organelle: Rammer → Panzerung und Dornen, Scharfschütze → Krit, Schwärmer → Tempo, Teiler → Klone bei Kill, Panzer → Leben, Heiler → Regeneration, Fänger → Sammelradius und Lebensraub, Minenleger → Explosion bei Kill, Kaperer → Schaden, sonst Mitochondrium (Angriffs- und Energietempo).
- **Kolonie und Vielzelligkeit:** Ab Mitose-Stufe 3 kann die Karte **Koloniebildung** erscheinen (zweimal). Eine Tochterzelle bleibt dann als Kopie deiner Zelle bei dir (30 % Leben, kämpft mit) und erscheint in jeder Probe neu. Mit zwei Tochterzellen und ab Stufe 6 folgt **Vielzelligkeit**: drei Tochterzellen mit 60 % Leben, dazu +15 % Schaden und +30 Leben für dich.
- **Mutationsfehler:** Jede Fusion kann mit 15 % Wahrscheinlichkeit patzen. Meist entsteht eine Fehlmutation (rot, z. B. −10 % Schaden), seltener ein glücklicher Kopierfehler mit einer seltenen Mutation (Zusatz-Projektil, Durchschlag, Klone).
- **Kaperer-Phagen:** Neue Gegnerrolle in Säuresumpf, Blutbahn und Kern. Kleine Kapside rammen dich mit ihrem Schwanzrohr und übernehmen dabei für 5 s eines deiner Teile (höchstens zwei gleichzeitig, danach 3 s Ruhe). Es leuchtet violett und fällt aus. Manchmal setzt der Treffer eine weitere Kaperer-Phage frei.
- **Großer Itempool:** 73 Teile in 6 Kategorien (ohne Zellkern):
  - 45 normale Teile, viele davon archetypspezifisch (z. B. Schwanzrohr, Schwanzfasern, Basalplatte und Endolysin nur für die Phage)
  - 22 Evolutionsteile, die nur durch Fusion entstehen (davon je 4 nur für Amöbe und Virus, 4 nur für die Bakterie)
  - 6 Boss-Teile, die nur ihr jeweiliger Boss fallen lässt
- **5 Raritätsstufen** (Gewöhnlich → Legendär) skalieren die Werte. Dazu kommen zufällige **Mutationen** (Affixe) wie +Schaden, Lebensraub, Explosion bei Kill oder Zusatz-Projektile.
- **Fusion:**
  - 2 gleiche Teile gleicher Rarität ergeben eine Stufe höher.
  - **Evolutionsrezepte** verschmelzen zwei verschiedene Teile zu einem neuen Teil, z. B. Stachel + Toxinvakuole → Giftstachel.
  - Mutationen werden vererbt.
  - Rezepte (22): Stachel + Toxinvakuole → Giftstachel · Elektrozyt + Geißel → Blitzgeißel · Mitosekern + Kiefer → Hydraschlund · Augenfleck + Sporenkanone → Prismenauge · Spiegelmembran + Zellwand → Bollwerk · Elektrozyt + Kontraktile Düse → Plasmadüse · Säurehülle + Sporenkanone → Sporenwolke · Augenfleck + Nadelwerfer → Scharfschützenauge · Mitochondrium + Chloroplast → Symbiont · Wimpern + Gleitmembran → Wimpernsaum · Golgi-Apparat + Ribosom → Sekretionsapparat · Kalkdorn + Chitinpanzer → Rammbock
  - Amöbe: Scheinfüßchen + Chitinklaue → Fangarm (zieht Beute heran) · Lysosom + Kiefer → Verdauungsschlund · Nahrungsvakuole + Speichervakuole → Riesenvakuole · Ektoplasma + Schleimkapsel → Plasmapanzer
  - Virus: Virionwerfer + Sporenkanone → Virionschwarm · Spike-Protein + Stachel → Fusionsprotein · Kapsomer + Zellwand → Ikosaeder-Panzer · Reverse Transkriptase + Mitosekern → Provirus
  - Bakterie: Plasmid + Effluxpumpe → Multiresistenz-Plasmid · Endospore + Zellwand → Sporenhülle
- **Synergien zum „Brechen“ des Spiels:** Gift stapelt unbegrenzt, Explosion bei Kill löst Kettenreaktionen aus, Klone bei Kill, Projektil-Reflexion, Dornen, zielsuchende Phagen, Zusatz-Projektile auf allen Schützen …
- **Run-Struktur wie Slay the Spire, aber in der Spielwelt:** Am Labortisch wählst du die nächste Probe nach Raumtyp und Belohnung: Kampf, Elite, Schatzkammer oder Mutagen.
  - 4 Segmente: Ursuppe → Thermalschlot *oder* Eismeer → Säuresumpf *oder* Wirtsblutbahn → Urozean-Kern.
  - Jedes Segment endet mit einer **auffälligen Probe** (Boss). Danach folgt der **Brutschrank** mit Shop, Zellwachstum (+Kapazität), Neu-Würfeln und voller Heilung. Danach wählst du das nächste Nährmedium.
- **Evolutionsknoten** nach jedem gesäuberten Raum: Editor öffnen und einmalig heilen.
- **Ahnen-System (Kryo-Archiv):**
  - Zellen aus **gescheiterten Läufen** werden gespeichert und tauchen später als Gegner auf („Ahne: …“). Sie lassen eigene Teile fallen.
  - **Siegreiche Zellen werden Champions** und können als Bosse zurückkehren.
- **Stammbaum:** Jeder Lauf wird als Zweig eingetragen, mit Generation, Räumen, Kills, BSL und Sieg (★). Klick auf einen Zweig zeigt die Zelle. Mit **„Als Nachfahre starten“** (auch direkt auf dem Endbildschirm) beginnst du einen Lauf als nächste Generation (z. B. „Phage II“). Du erbst das beste Teil des Vorfahren eine Raritätsstufe schwächer, bekommst aber eine zufällige **Erbschwäche**: Dünne Membran (−15 Leben), Träge Erbanlage (−10 % Tempo) oder Brüchiges Gerüst (Teile nehmen 50 % mehr Schaden). Der Stammbaum zeigt auch alle Archetypen und ihre Entdeckungsbedingungen.
- **Zellcodes:** Jede Zelle aus Stammbaum oder Kryo-Archiv lässt sich als kurzer Text (`RER1:…`) in die Zwischenablage kopieren. Im Kryo-Archiv fügst du einen Code ein und importierst die Zelle. Sie wird als Champion eingefroren und kann dir als Boss begegnen. So lassen sich Zellen mit anderen teilen.
- **Sporenkapsel:** Beim Tod bleiben 40 % der Lauf-DNA plus ein Zehntel der Biomasse als Sporenkapsel in genau der Probe liegen, in der du gestorben bist. Erreichst du im nächsten Lauf dieselbe Probe (gleiches Nährmedium, gleiche Raumnummer), erscheint die Kapsel nach dem Säubern und kann geborgen werden. Ein neuer Tod ersetzt die alte Kapsel.
- **Metaprogression (Laborjournal):** DNA bleibt nach dem Tod erhalten. Damit schaltest du dauerhaft frei:
  - Teile für den Genpool
  - Kapazität (+5)
  - Start-Leben
  - Glück
  - Funktionen wie Evolutionsrezepte, Neu-Würfeln, dritter Ausgang, Erbgut und veredelte Startteile
- **Spielgefühl:** Hitstop bei Kills, Krits, abgerissenen Teilen und Boss-Phasen, dazu Zytoplasma-Spritzer, die auf dem Agar liegen bleiben.
- **Prozeduraler Sound:** Alle Effekte (Schuss, Biss, Treffer, Kill, Sprint, Explosion, Mine, Mitose …) werden beim Start synthetisiert. Die Musik entsteht live: Drone, Bass und Arpeggio in eigener Tonleiter und eigenem Tempo je Nährmedium. Im Kampf wird sie dichter, nach dem Säubern ruhiger. Musik und Soundeffekte lassen sich im Pausenmenü abschalten.
- **Controller (Xbox-Belegung):** linker Stick bewegen, rechter Stick zielen und feuern, RT Primärwaffe, LT/RB Puls, A/LB Sprint, X interagieren, Y nächste Probe, Start Pause. Menüs, Mitose-Karten und der Labortisch (Steuerkreuz + A) funktionieren mit dem Controller. Der Zell-Editor braucht weiterhin die Maus.
- **Laborereignisse** mitten in einer Probe: **Gram-Färbung** (gefärbte Gegner nehmen +25 % Schaden), **Pipette** (saugt alles im Schatten an und zerquetscht es, oder tropft frisches Nährmedium mit Biomasse und Heilung auf), **UV-Lampe** (ein Lichtstreifen wandert über die Schale und verbrennt alles; wer 1,5 s darin bleibt, mutiert ein Teil) und **Temperatur** (Hitze beschleunigt alle Zellen, Kälte macht sie träge).
- **Selektionsdruck:** Ab dem zweiten Nährmedium werden die Kulturen resistent gegen die Schadensart, mit der du am meisten Schaden machst (bis −30 %, ab BSL-3 bis −40 %). Abwechslung im Build zahlt sich aus. Labortisch und HUD zeigen den aktuellen Druck.
- **Neue Proben am Labortisch:**
  - **Belohnungsvorschau** auf dem Etikett (+Biomasse, +DNA, +Teil, +Heilung)
  - **Kontaminierte Proben** mit Fluch (Schimmel: Gegner regenerieren · Lysierend: −25 % Leben · Überwuchert: Zusatzwelle · Sporenregen: Minen) und doppelter Beute
  - **Tauschprobe** (Händler ohne Gegner)
  - **Geheimprobe** mit unleserlichem Etikett und Bonus-Teil
- **Vergrößerung wählen:** Am Objektivrevolver (Klick oder M) stellst du 10×, 40× oder 100× ein. 10× bringt viele kleine Zellen in einer größeren Schale, 100× wenige riesige Zellen mit +60 % Beute.
- **Biosicherheitsstufen (BSL-1 bis BSL-4+n)** als Schwierigkeitsgrad bei der Archetypenwahl. BSL-2: Gegner +20 % Leben. BSL-3: zusätzlich +15 % Schaden, mehr Kontamination, stärkerer Selektionsdruck. BSL-4: zusätzlich halbe Heilung am Evo-Knoten und ein Ereignis in jeder Probe. Danach je Stufe +15 % auf alles. Jede Stufe gibt +25 % DNA, und ein Sieg schaltet die nächste Stufe frei.
- **Laborjournal-Notizen:** Entdeckungen (Ereignisse, Bosse, Selektionsdruck, Probenarten, BSL-Freigaben) hinterlassen Notizen. Die neueste steht am Labortisch, alle sind im Laborjournal nachzulesen.
- **Gegner nutzen dasselbe Teilesystem** wie der Spieler. Sie werden pro Biom prozedural und meist symmetrisch gebaut.
- **9 Gegnerrollen** mit eigenem Verhalten (die neunte, die Kaperer-Phage, ist oben beschrieben): **Rammer** (Sturmangriff mit Stachel und Frontpanzer), **Scharfschütze** (hält Abstand und zeigt seinen Schuss lange als Laserlinie an), **Schwärmer** (kleine, schnelle Gruppen), **Teiler** (spaltet sich beim Tod zweimal), **Panzer** (dicker Frontschild, also flankieren), **Heiler** (grüner Rand, heilt Verbündete in der Nähe, zuerst ausschalten), **Fänger** (Schüsse ziehen dich heran) und **Minenleger** (legt blinkende Minen, die bei Annäherung explodieren).
- **Biom-Varianten:** Jedes Nährmedium mischt die Rollen anders und verändert sie. Thermo-Gegner haben Dornen und Chitin, Kryo-Gegner weichen aus, Säure-Gegner vergiften, Blut-Gegner haben Lebensraub, Ur-Gegner sind gepanzert.
- **6 handgemachte Bosse mit 3 Phasen:** Ur-Amöbe (Schwärme, Teilzellen, Fressrausch), Schlotwurm (Rammen, glühende Minen, sprengt seinen Panzer ab), Frostdiatomee (Eis-Novas, Fänger, Eissturm), Prionenkönigin (Teiler, Säureminen, Regeneration), Makrophage (Heiler, Fangschüsse, Fressrausch) und Der Erste (alles zusammen). Novas werden mit einem gelben Ring angekündigt. Champions (siegreiche Zellen) können weiterhin an Stelle des Bosses erscheinen.
- **Wer wartet in der auffälligen Probe?**

  | Abschnitt | Biom-Boss | Medikament | Champion |
  |---|---|---|---|
  | 1 | 50 % | 50 % | – |
  | 2 | etwa 45 % | etwa 45 % | 12 % |
  | 3 | Rest | garantiert, falls noch keins kam, sonst 50 % | 12 % |
  | 4 (Kern) | Rest | 30 % | 30 % |

  In jedem Lauf begegnet dir so mindestens ein Medikament, und keins kommt in einem Lauf doppelt.
- **Medikamenten-Bosse:** Statt eines Bosses dosiert die Laborantin ein Medikament in die Probe. Jedes Medikament ist ein fremdartiges, leuchtendes Mikro-Wesen im Stil der Zellen (durchscheinend, mit Zelleinschlüssen). Es hat ein eigenes Angriffsmuster mit klarer Vorwarnung und einer Lücke, die man lesen lernt. Medikamente haben 1,5-faches Leben.

  | Medikament | Gestalt und Muster | Besonderheit |
  |---|---|---|
  | Penicillin | **Sporengarten:** Ein blassgrünes Myzel wächst vom Schalenrand ein. Die Pinsel leuchten nacheinander auf und setzen gebogene Sporenvorhänge frei. Wo ein Pinsel dunkel bleibt, ist der Durchschlupf. | Treffer reißen Teile dreimal so schnell ab. Gegen Viren und Phagen fast wirkungslos. |
  | Paracetamol | **Perlmuttrochen:** Jeder Flügelschlag sendet einen betäubenden Ring. Die Öffnung jedes Rings ist gegenüber dem vorigen versetzt, deshalb weicht man auf einer Spiralbahn aus. | Kühlt ab Phase 2 die Schale. Bei Überdosis entstehen giftige NAPQI-Pfützen. |
  | Ibuprofen | **Glutkreisel:** Drei Sichelmembranen rotieren um einen Bernsteinkern. Kurz vor dem Vorstoß glüht eine Sichel auf, und ihre Ausrichtung verrät die Stoßrichtung. | Hemmt in der Nähe deinen Schaden um 30 % und ist immun gegen Gift. |
  | Aciclovir | **Echonatter:** Ein blauviolettes Band schnellt im Zickzack und hinterlässt Nachbilder. Beim Angriff läuft ein Lichtimpuls die alte Spur rückwärts ab. | Antivirale Pulse töten Klone und Minions. Besonders stark gegen Viren und Phagen. |
  | Cortison | **Wabenfestung:** Goldene Sechseckplatten umschließen einen magentafarbenen Kern. Gepanzert nimmt sie nur 15 % Schaden. Schwärmen die Platten zur Schalenwand aus, liegt der Kern frei (160 % Schaden), bis der Panzer zurückkehrt. | Heilt und stärkt regelmäßig ihre Begleiter. |

  Jedes Medikament hinterlässt eine Notiz im Laborjournal.
- **Endboss „Die letzte Schleuse“: das Immunsystem der forschenden Person.**
  - **Der Unfall:** Nach dem Kern-Boss endet die Musik. Der Glasrand kippt langsam, außerhalb des Fokus rutscht der Objektträger, es knackt, ein Riss erscheint, und ein dunkler Blutstropfen berührt ihn. Wer zum Riss schwimmt, wird über die Kante gezogen.
  - **Die Gefäßgabel:** Unten der Zulauf, in der Mitte die Gewebezunge mit zwei Strömungsästen, oben die Kammer mit der Schleuse zum Auslauf. Rote Blutkörperchen treiben unscharf in der Tiefe, die Wände pulsieren mit dem Herzschlag.
  - **Ankunft:** Nach dem ersten Herzschlag kommen beim zweiten die Blutkörperchen. Beim dritten löst sich die Fresszelle von der Wand, dann erscheint der Titel.
  - **Die Fresszelle:** etwa drei Pfeilzelllängen breit, milchig durchscheinend, mit violettem Kern. Vor einem Zugriff fließt ihr Inneres in zwei stumpfe Arme. Der erste zielt auf deine Position, der zweite leicht voraus und folgt frühem Ausweichen. Nach 0,8 Sekunden schließen beide. Ein Zugriff kostet 24 % deines Lebens.
  - **Die goldene Falte:** Nur nach einem Fehlgriff liegt an der hinteren Flanke, auf der Seite deines Ausbruchs, die goldene Membranfalte für 1,4 Sekunden frei. Nur dort nimmt die Fresszelle Schaden, alles andere prallt ab. Gift wirkt nur bei offener Falte.
  - **Phasen:**
    1. **Der erste Griff** (100–70 %): nur die Fresszelle.
    2. **Die Treibjagd** (70–40 %): zwei Granulozyten mit gelapptem violettem Kern. Der Verfolger folgt deiner Schwimmspur und verdichtet vor dem Vorstoß den Kern. Der Abfänger läuft außen um die Gewebezunge und bremst an der Gabelung, auf die du zuhältst. Packt die Fresszelle den Verfolger, bleibt die Falte 2 Sekunden offen.
    3. **Das Serum** (40–15 %): Ein Schatten zieht über das Okular, ein Kolben klickt. Goldene Y-Antikörper kommen in zwei Wellen durch beide Äste, 0,9 Sekunden versetzt. Jedes Y haftet an dir. Beim dritten wirst du langsamer, und der Verfolger stößt vor.
    4. **Die letzte Schleuse** (ab 15 %): Die Fresszelle verkeilt sich im Auslauf. Ihre Falte trägt drei Kerben zu je 100 Strukturpunkten. In sechs Herzschlägen greift sie beim zweiten, vierten und sechsten zu, nach jedem Fehlgriff ist die Falte 1,2 Sekunden offen. Bleiben Kerben übrig, zieht sich die Kammer zusammen (18 % Schaden, in den Ästen bist du sicher), und die sechs Schläge beginnen neu.
  - **Der letzte Moment:** Bricht die letzte Kerbe, lösen sich die Arme von der Wand, die Musik verstummt, und der Auslauf bleibt einen langen Herzschlag offen. Wer hindurchschwimmt, entkommt. Über der leeren Petrischale fährt das Mikroskop ein letztes Mal scharf. Wer stattdessen noch einmal zubeißt oder zu lange wartet, wird eingeschlossen; eine Kerbe wächst halb nach.
  - Alle Werte sind erste, noch ungetestete Entwurfswerte.
- **Gegner aus dem Designpaket:** drei neue Gegnerrollen mit eigener Gestalt und eigenem Angriffsmuster. Als Elite erscheinen sie in einer stärkeren Variante.

  | Gegner | Elite | Muster |
  |---|---|---|
  | Zangengleiter | Doppelkiefer | Gleitet in Bögen heran, bremst und spreizt die Sicheln (das Gelenk leuchtet), dann ein schneller Biss mit kurzer Verlangsamung. Der Doppelkiefer beißt 0,28 s später ein zweites Mal mit dem inneren Paar. |
  | Stachelzyste | Kronenzyste | Hält Abstand und dreht sich langsam. Die Stacheln wachsen sichtbar und feuern entlang ihrer Achsen. Die Kronenzyste schießt erst mit den langen Stacheln, dann verzögert mit den kurzen in die Lücken. |
  | Perlenschnur | Gabelwurm | Folgt deiner Spur statt dir direkt. Sie staucht sich mit einem Bogen vor dem Kopf und schießt dann entlang deines letzten Wegs vor. Der Gabelwurm spreizt zwei Köpfe, umfasst dich von beiden Seiten und schwenkt dann nach innen. |

- **Zellformen und Teile aus dem Designpaket:**
  - **Zellformen** (Wahl beim Start nach dem Archetyp, danach fest; nur Bakterie und Amöbe, Kapsid-Zellen haben eine feste Hülle). Die Form legt sich um die Bauteile und schneidet nie in sie hinein:
    - Pfeilzelle: Tempo +14 %, Drehtempo +1, Krit +5 %, Leben −15
    - Schildzelle: Panzerung +5, Leben +30, Dornen +4, Tempo −10 %, Drehtempo −0,4
    - Knospenzelle: Regeneration +1,5/s, Ausweichen +7 %, Sammelradius +40, Schaden −8 %
  - **Sichelkiefer:** schließt blitzschnell und hält das Ziel kurz fest.
  - **Widerhakendorn:** schnellt weit vor und zieht das Ziel heran.
  - **Sporentrichter:** kurze, giftige Sporenwolke im 70°-Fächer.
  - **Schubgeißel:** Schub und ein eigener Sprint.
  - **Faltenkraftwerk:** Energie und kürzere Sprint-Abklingzeit. Die fünf Falten zeigen die Sprint-Ladung.
  - **Pulsvakuole:** Druckwelle, die Gegner weit wegstößt.
  - Alle sechs Teile werden im Laborjournal mit DNA freigeschaltet.
- **Mutationsstation:** In der Tauschprobe und im Brutschrank. Drei Teile aus dem Inventar werden zu einem neuen, zufälligen Teil. Die Rarität ist der Durchschnitt der drei, mit Chance auf eine Stufe mehr (sicher bei drei gleichen Raritäten). Meist stammt die Kategorie von einem der drei Teile.
- **Speichern und Fortsetzen:** Der Lauf wird automatisch gespeichert, sobald der Labortisch erscheint. Im Hauptmenü setzt „Fortsetzen“ dort fort. Das Pausemenü hat „Speichern & Hauptmenü“; die laufende Probe zählt dann nicht. Tod, Sieg oder ein neuer Lauf löschen den Spielstand (`user://rough_er_run.save`).
- **Editor:** Inventar und Fusion zeigen die Teile als Kacheln mit Grafik und Rarität. Details erscheinen beim Überfahren im Infofeld, die Bedienung steht als eine Zeile unter dem Raster, die Evolutionsrezepte lassen sich aufklappen.
- **Boss-Vorschau:** Der Boss einer auffälligen Probe (Biom-Boss, Medikament oder Champion) wird beim Erzeugen der Probe festgelegt. Am Labortisch sieht man so genau den Boss, der darin wartet.
- **Tab-Schutz:** Liegen beim Weiterziehen noch ungenutzte Dinge in der Schale (Evolutionsknoten, Truhe, Mutagen, Sporenkapsel oder Teile im Inventar), warnt der erste Tab-Druck und zählt sie auf. Der zweite Druck zieht trotzdem weiter und sammelt vorher alle liegende Beute ein.
- **Look:**
  - **Mikroskop-Optik:** ein Nachbearbeitungs-Shader legt eine runde Okular-Vignette, Farbsäume am Rand (chromatische Aberration) und leichtes Filmkorn über die Welt.
  - **Hintergrund:** ein Agar-Shader erzeugt Nährboden-Struktur, Waben und Lichtkaustik. Die Parallaxe-Ebenen zeigen unscharfe Teilchen, im Vordergrund als Bokeh.
  - **Membranen:** dichter Fresnel-Saum, Zytoplasma-Körnchen, Farbhof, weicher Kontaktschatten und Glanzpunkt.
  - **Weitere Elemente:** Hindernisse mit weichem Schatten, Verlauf und Glanz. Funken und Spritzer werden als weiche, leuchtende Partikel gezeichnet.
  - **Level-Look:** Im Level verschmelzen die Bauteile mit der Zelle. Organellen schimmern als weiche Leuchtflecken, Anhänge wachsen aus der Membran, die Farben ziehen zur Zellfarbe. Der Editor zeigt die Teile weiterhin klar abgegrenzt.
  - **Level-Shader:** Nährboden, Hindernisse und Schalenrand werden pro Pixel berechnet, in zwei Looks, die sich zwischen den Biomen abwechseln (Schlüssel `look` in `PartDB.BIOMES`):
    - **Gel & Kristall** (Thermalschlot, Eismeer, Urozean-Kern): klares Gel mit wandernden Lichtnetzen und Schwebeteilchen, facettierte Kristalle, die den Hintergrund echt brechen, Glaswand mit Lichtstreifen und Farbsaum.
    - **Biofilm & Kolonie** (Ursuppe, Säuresumpf, Wirtsblutbahn): Schleimschicht mit Fasernetz und schemenhaften Zellresten, knollige, porige Bakterienkolonien mit Wachstumsringen und feuchtem Glanz, nasser Meniskus mit Kondenströpfchen.
    - **Spritzer und Gefahrenzonen** folgen dem Look: Besiegte Zellen hinterlassen einen Fleck in ihrer Farbe (im Gel eine zerfließende Farbwolke mit auskristallisierten Körnchen, im Biofilm ein nasser Schmier mit Bläschen). Säure- und Lähmzonen sind im Gel schimmernde Wabenfelder, im Biofilm blubbernde Tümpel.
    - **Blutgefäß des Endbosses** (`vessel.gdshader`): Gewebe mit Fettzellen, Kapillaren und Fasern, dreischichtige Gefäßwand (Endothel mit Zellkernen, glatte Muskulatur, Bindegewebe), Plasma mit Strömungsschlieren entlang der Äste und Blutplättchen. Blutkörperchen und Schleusenlippen nutzen den Zell-Shader.
  - **Zell-Shader:** Im Level wird jeder Zellkörper pro Pixel berechnet: durchscheinendes Plasma mit seidigen Schlieren, gewölbtes Licht mit Glanz, schillernde Membran mit weichem Hof. Der Zellkern ist ein gemasertes, glänzendes Bläschen, Scheinfüßchen fließen als Plasmalappen aus. Alle Zellen teilen sich ein Material: Farbe, Größe und Art stecken in den Vertexdaten, damit Godot die Zeichenaufrufe bündeln kann. Die Fresszelle des Endbosses hat einen eigenen, noch detaillierteren Shader. Medikamente bleiben glänzende, undurchsichtige Tabletten.
  - **Zellteile im Stil F.** Die 80 Teile verwenden 52 Zeichenformen. `scripts/part_art.gd` mischt marmoriertes Gewebe in Zellfarbe mit einer Akzentschicht in Teilefarbe. Der Ansatz sitzt auf dem animierten Zellumriss. Der Membranhals verändert nur die Zeichnung. Spielwelt, Gegner, Platzierungsvorschau, Kacheln und Beute nutzen dieselben Grafiken. Der Zellkern im Level behält seinen Volumenshader.
  - **Dateien und Leistung.** `assets/zellteile/teile.png` enthält oben das Gewebeblatt und darunter das Akzentblatt (vorberechnete Beleuchtung und Animationsphasen). Godot zeichnet pro Teil zwei texturierte Vierecke (`draw_primitive`) aus dieser einen Textur; dadurch fasst die Engine alle Teilbilder einer Zelle zu einem Draw-Call zusammen. `tools/teile_atlas.py` erzeugt die Textur bei Bedarf mit NumPy und Pillow. Im Spiel ist Python entbehrlich.
  - **Galerietest.** `godot --path . --rendering-driver opengl3 --resolution 1600x900 res://tests/autoplay.tscn -- AUSGABE teile` zeigt Ruhe und Angriff, alle 52 Formen als Kacheln, drei Beuteteile im Level und den Editor.
  - **Phage:** langgestreckter, facettierter Kopf mit Kragen und sichtbarer DNA-Spirale. So unterscheidet sie sich klar vom runden Sechseck-Kapsid des Virus.
  - **Bestehende Basis:** HDR-Glow, mehrschichtige Parallaxe, Lichtstrahlen und wabernde Membranen.
  - **Oberfläche:** Schrift Exo 2 (SIL Open Font License, `assets/fonts/OFL-Exo2.txt`), Titel mit Kontur, Schaltflächen mit Leuchtschatten.

## Projektstruktur

```
project.godot          Projekt (Autoloads: PartDB, Meta, Run, Sfx)
main.tscn              Einstiegsszene
scripts/
  part_db.gd           Alle Teile, Raritäten, Mutationen, Rezepte, Biome, Gegner-/Boss-Generator
  cell_design.gd       Bauplan einer Zelle (Hex-Raster), Werte, Tempo je Richtung
  cell.gd              Lebende Zelle: Bewegung, Waffen, Schaden, Status, KI
  part_draw.gd         Prozedurale Grafik für Teile und Zellen
  level_look.gd        Level-Look je Biom, Zeichenhilfen für Hindernisse und Schalenrand
  cell_body.gd         Zeichenhilfe für den Zell-Shader: ein Material für alle Zellen, Daten in den Vertices
  arena.gd             Petrischale: Wellen, Bosse, Beute, Brutschrank
  lab_table.gd         Labortisch: Wahl der nächsten Probe
  cell_editor.gd       Der Evolutions-Editor
  part_tile.gd         Kachel für ein Teil (Inventar, Fusion, Mutationsstation)
  recycler.gd          Mutationsstation
  meta.gd              Metaprogression & Speicherstand (user://rough_er_meta.json)
  (Archetypen stehen in part_db.gd unter ARCHETYPES)
  run_state.gd         Zustand des aktuellen Laufs, Wegwahl
  main.gd              Menüs, Laborjournal, Kryo-Archiv, Stammbaum, Pause, Ablauf
  lineage_tree.gd      Zeichnet den Stammbaum
  drug_draw.gd         Gestalt der Medikamenten-Bosse
  drug_ai.gd           Angriffsmuster der Medikamenten-Bosse
  form_draw.gd         Gestalt der Gegner aus dem Designpaket (Zangengleiter, Stachelzyste, Perlenschnur)
  form_ai.gd           Angriffsmuster dieser Gegner und ihrer Elitevarianten
  immune_fight.gd      Endboss: Gefäßgabel, Fresszelle, Granulozyten, Serum, Herzschläge
  vis.gd               Weiche Texturen (Blobs, Bokeh) für Partikel und Schatten
  hud.gd, fx_layer.gd, parallax_field.gd, projectile.gd, pickup.gd, interactable.gd, cell_preview.gd
assets/shaders/        agar.gdshader (Nährboden), post.gdshader (Okular-Nachbearbeitung),
                      macrophage.gdshader (Fresszelle des Endbosses, pro Pixel gerendert),
                      cell_body.gdshader (gemeinsamer Zell-Shader für alle Zellen im Level),
                      terrain.gdshader (Hindernisse, Schalenrand, Spritzer, Gefahrenzonen; zwei Level-Looks),
                      vessel.gdshader (Blutgefäß des Endbosses)
assets/fonts/          Exo 2 (OFL)
tools/make_icon.tscn   Rendert icon.png mit dem Zeichencode des Spiels; icon.ico (Windows) entsteht daraus
icon.png, icon.ico     Spiel- und Exe-Icon: die Bakterie im Level-Look in der Petrischale
```

**Neue Teile hinzufügen:** Einen Eintrag in `PARTS` in `scripts/part_db.gd` ergänzen. Waffentypen: `spike`, `melee`, `shooter`, `pulse`, `aura`, `spawner`, `dash`. Werte-Schlüssel stehen in `STAT_NAMES`. Für eine eigene Optik eine `shape` in `part_draw.gd` anlegen.

---

## Design-Dokument (Kurzfassung)

### Vision
Spore-Kreativität trifft Dead-Cells-Tempo. Jeder Lauf beginnt mit einer simplen Zelle und endet mit einem individuell gebauten, oft absurd starken Organismus. Der Editor ist **das Herz des Spiels**: Form, Ausrichtung und Anordnung der Teile *sind* das Gameplay.

### Kernschleife
1. **Raum** betreten → Wellen von Gegnern (schnell, 45–90 s)
2. **Beute** sammeln: Biomasse (Lauf-Währung), DNA (Meta-Währung), Teile
3. **Evolutionsknoten**: Teile anbauen, umbauen, fusionieren
4. **Strömung wählen**: Risiko oder Belohnung (Elite, Schatz, Mutagen, Kampf)
5. Segment-**Boss** → einzigartiges Boss-Teil → **Brutschrank** → nächstes Biom wählen
6. Tod oder Sieg → DNA ins **Laborjournal**, Zelle ins **Kryo-Archiv**

### Säulen
- **Bauen mit Bedeutung:** Fortbewegungsorgane bestimmen Richtungstempo, Waffen die Angriffsrichtung, Masse die Trägheit.
- **Build-Vielfalt:** großer Itempool × Raritäten × Mutationen × Fusionen × Positionierung.
- **Brechbarkeit:** Effekte stapeln bewusst ohne harte Obergrenzen.
- **Lebendige Evolution:** Deine eigene Geschichte bevölkert die Welt (Ahnen und Champions).
- **Tempo:** kurze Räume, schnelle Kämpfe, kein Leerlauf.

### Nächste Ausbaustufen (Vorschläge)
- Mehr Inhalte: weitere Teile pro Biom, Biom-spezifische Gegnerverhalten, je Biom 2–3 Bosse mit eigenen Angriffsmustern
- Teile mit Größen (2–3 Hex-Felder), Gelenke/Segmente und frei skalierbare Membran wie in Spore
- Echte Synergie-Tags (z. B. „Elektrisch“, „Toxisch“, „Rammer“) mit Set-Boni
- Fluch- und Segen-Räume, Händler-Events, Geheimräume
- Sound und Musik, Controller-Unterstützung, Einstellungsmenü
- Schwierigkeitsgrade wie die „Boss Cells“ in Dead Cells

## Automatischer Testlauf

`tests/autoplay.tscn` startet jeden Archetyp mit einem Autopiloten. Der Lauf öffnet Editor und Labortisch, wechselt in die nächste Probe und speichert dabei Screenshots:

```
godot --path . res://tests/autoplay.tscn -- <ausgabeordner>
```

Mit `-- <ausgabeordner> e6` läuft nur der kurze Abschnitt zu Phage, Stammbaum, Nachfahren, Sporenkapsel und Zellcodes, mit `e7` nur Endosymbiose, Kolonie, Vielzelligkeit, Mutationsfehler und Kaperer-Phagen, mit `e8` nur die fünf Medikamenten-Bosse (zuerst als Galerie) und der Tab-Schutz, mit `gal` nur die Galerie, mit `form` die neuen Gegner und Teile aus dem Designpaket (Galerien, Kämpfe gegen Grund- und Eliteform, Spielzellen mit den drei Zellformen). Mit `neu` laufen Zellformwahl, Editor-Kacheln, Mutationsstation, Archetypen im Editor- und Level-Look, Boss-Vorschau sowie Speichern und Fortsetzen. Mit `immun` laufen der Unfall nach dem Kern-Boss, alle vier Phasen des Endbosses, Durchbruch, Flucht und Siegbild, vorher eine Stichprobe zur Boss-Verteilung. Mit `zellen` entstehen eine Galerie aller Zellarten im Shader-Look und ein Kampfbild, mit `fresszelle` Nahaufnahmen der Fresszelle und der Granulozyten (Ruhe, Fangarme, offene Falte, Kerben, normaler Zoom), um ihren Shader-Look zu prüfen. Mit `level` entsteht je Biom ein Bild mit seinem Level-Look (mit Spritzern und Gefahrenzonen). Mit `look` entsteht das ursprüngliche Vorschaubild zum Level-Look (`tests/cell_look_preview.gd`). Mit `leistung` läuft ein Kampfraum mit vielen Gegnern (Anzahl über die Umgebungsvariable `BENCH_N`, Standard 60); ausgegeben werden Frame-Zeit, Draw-Calls pro Frame und deren Aufteilung auf die Ebenen (Zellen, Hintergrund, Vordergrund, Effekte, HUD, Terrain).

Der Testordner ist vom Windows-Export ausgeschlossen.
