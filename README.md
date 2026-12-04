# Rough-ER

**Ein schnelles, forderndes Zell-Roguelike der Evolution.**
Inspiriert von *Pathogenic*, *Spore* und *Thrive*, aufgebaut wie *Dead Cells* und *Ember Knights*: Du steuerst eine Zelle, baust sie im Editor aus und suchst dir deinen Weg durch die Welt. Mit genug Teilen und Fusionen entstehen Builds, die das Spiel „brechen“ können.

Engine: **Godot 4.3+** (GDScript), Ziel: **Windows-Anwendung (.exe)**.

---

## Schnellstart

1. **Godot 4.3 oder neuer** herunterladen (Standard-Version, nicht .NET): <https://godotengine.org/download>
2. Den kompletten Repo-Ordner herunterladen (grüner Button **Code → Download ZIP**) und entpacken.
3. Godot starten → im **Projektmanager** auf **Importieren** → die Datei `project.godot` aus dem entpackten Ordner wählen → **Importieren & Bearbeiten**.
4. **F5** drücken (oder oben rechts auf ▶): Das Spiel startet.

> Bitte **nicht** per Doppelklick auf `main.tscn` öffnen, sondern immer über den Projektmanager bzw. `project.godot`.

### Als Windows-.exe exportieren

1. In Godot: **Editor → Exportvorlagen verwalten → Herunterladen und installieren** (einmalig).
2. **Projekt → Exportieren…** → Preset **„Windows Desktop“** ist bereits angelegt.
3. **Projekt exportieren** → Ergebnis landet in `build/Rough-ER.exe` (eine einzelne Datei, PCK eingebettet).

> Hinweis: Der Code wurde mit einem GDScript-Parser auf Syntaxfehler geprüft, aber noch nicht in Godot selbst gestartet. Falls beim ersten Öffnen eine Fehlermeldung erscheint, kopiere sie mir einfach, dann behebe ich sie.

## Steuerung

| Taste | Aktion |
|---|---|
| WASD / Pfeiltasten | Schwimmen |
| Maus | Zelle dreht sich zur Maus (Vorne = Zielrichtung) |
| Linke Maustaste | Primärwaffen (Kiefer, Klauen, Schützen) |
| Rechte Maustaste / Q | Puls-Organe (z. B. Elektrozyt) |
| Leertaste / Shift | Sprint (Düsen sprinten in ihre Schubrichtung) |
| E / F | Interagieren (Evolutionsknoten, Ausgänge, Shop) |
| Esc | Pause |

**Editor:** LMT platzieren bzw. Teil aufnehmen · RMT entfernen · R/Mausrad drehen · S Symmetrie umschalten

---

## Was im Prototyp schon funktioniert

- **Zell-Editor auf Hex-Raster** mit Live-Vorschau, Spiegelsymmetrie, Drehung, Farbe, Membranbewegung und Namen.
  - **Platzierung hat Gameplay-Wirkung:** Geißeln schieben entgegen ihrer Schwanzrichtung. Eine Zelle mit Geißel hinten ist vorwärts schnell und rückwärts träge. Ein **Polardiagramm** zeigt das Tempo je Richtung live.
  - Stacheln, Kiefer und Schützen greifen **in die Richtung an, in die sie zeigen**. Blaue Pfeile zeigen den Schub, rote die Angriffsrichtung.
  - Teile müssen am Körper hängen. Wird eine Verbindung gekappt, fallen abgetrennte Teile ins Inventar.
- **3 Startzellen:** Schwimmer (Rammer), Räuber (Nahkampf/Lebensraub), Toxiker (Fernkampf/Gift).
- **Großer Itempool:** 40 Teile in 6 Kategorien:
  - 27 normale Teile
  - 8 Evolutionsteile, die nur durch Fusion entstehen
  - 6 Boss-Teile, die nur ihr jeweiliger Boss fallen lässt
- **5 Raritätsstufen** (Gewöhnlich → Legendär) skalieren die Werte. Dazu kommen zufällige **Mutationen** (Affixe) wie +Schaden, Lebensraub, Explosion bei Kill oder Zusatz-Projektile.
- **Fusion:**
  - 2 gleiche Teile gleicher Rarität ergeben eine Stufe höher.
  - **Evolutionsrezepte** verschmelzen zwei verschiedene Teile zu einem neuen Teil, z. B. Stachel + Toxinvakuole → Giftstachel.
  - Mutationen werden vererbt.
- **Synergien zum „Brechen“ des Spiels:** Gift stapelt unbegrenzt, Explosion bei Kill löst Kettenreaktionen aus, Klone bei Kill, Projektil-Reflexion, Dornen, zielsuchende Phagen, Zusatz-Projektile auf allen Schützen …
- **Run-Struktur wie Slay the Spire, aber in der Welt:** Nach jedem Raum erscheinen **Strömungen (Ausgänge)** mit Raumtyp und Belohnung: Kampf, Elite, Schatzkammer oder Mutagen.
  - 4 Segmente: Ursuppe → Thermalschlot *oder* Eismeer → Säuresumpf *oder* Wirtsblutbahn → Urozean-Kern.
  - Jedes Segment endet mit einem Boss. Danach folgt eine **Evolutionsstation** mit Shop, Zellwachstum (+Kapazität), Neu-Würfeln und voller Heilung. Dort wählst du das nächste Biom.
- **Evolutionsknoten** nach jedem gesäuberten Raum: Editor öffnen und einmalig heilen.
- **Ahnen-System:**
  - Zellen aus **gescheiterten Läufen** werden gespeichert und tauchen später als Gegner auf („Ahne: …“). Sie lassen eigene Teile fallen.
  - **Siegreiche Zellen werden Champions** und können als Bosse zurückkehren.
- **Metaprogression (Genlabor):** DNA bleibt nach dem Tod erhalten. Damit schaltest du dauerhaft frei:
  - Teile für den Genpool
  - Kapazität (+5)
  - Start-Leben
  - Glück
  - Funktionen wie Evolutionsrezepte, Neu-Würfeln, dritter Ausgang, Erbgut und veredelte Startteile
- **Gegner nutzen dasselbe Teilesystem** wie der Spieler. Sie werden pro Biom prozedural und meist symmetrisch gebaut.
- **Look:** Top-down mit 2,5D-Schatten, durchscheinenden Membranen, HDR-Glow, mehrschichtiger Parallaxe (Hintergrund und Vordergrund), Lichtstrahlen und wabernder Membran.

## Projektstruktur

```
project.godot          Projekt (Autoloads: PartDB, Meta, Run)
main.tscn              Einstiegsszene
scripts/
  part_db.gd           Alle Teile, Raritäten, Mutationen, Rezepte, Biome, Gegner-/Boss-Generator
  cell_design.gd       Bauplan einer Zelle (Hex-Raster), Werte, Tempo je Richtung
  cell.gd              Lebende Zelle: Bewegung, Waffen, Schaden, Status, KI
  part_draw.gd         Prozedurale Grafik für Teile und Zellen
  arena.gd             Räume, Wellen, Bosse, Beute, Ausgänge, Evolutionsstation
  cell_editor.gd       Der Evolutions-Editor
  meta.gd              Metaprogression & Speicherstand (user://rough_er_meta.json)
  run_state.gd         Zustand des aktuellen Laufs, Wegwahl
  main.gd              Menüs, Genlabor, Ahnenarchiv, Pause, Ablauf
  hud.gd, fx_layer.gd, parallax_field.gd, projectile.gd, pickup.gd, interactable.gd, cell_preview.gd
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
5. Segment-**Boss** → einzigartiges Boss-Teil → **Evolutionsstation** → nächstes Biom wählen
6. Tod oder Sieg → DNA ins **Genlabor**, Zelle ins **Ahnenarchiv**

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
- Ahnen-Teilen zwischen Spielern (Import/Export von Zellen)
