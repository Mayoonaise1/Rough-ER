# Arbeitsauftrag: Grafik der Zellteile (Waffen, Bewegung, Organellen) neu gestalten

Kopiere diesen Text als Auftrag an die KI. Die Teileliste steht in `TEILE_UEBERSICHT.md`.

---

## Auftrag

Du arbeitest am Godot-Spiel **Rough:ER**, einem schnellen Zell-Roguelike in **Godot 4.7.1 (GDScript, kein C#)**.
Repository: https://github.com/Mayoonaise1/Rough-ER (Branch `main`).
Der Spieler baut seine Zelle im Editor aus Teilen auf einem Hexraster: Waffen, Geißeln, Organellen usw.
Die Gegner nutzen dieselben Teile.

**Ziel:** Alle Teile bekommen eine neue, hochwertige Grafik. Lies vorher `TEILE_UEBERSICHT.md`: Dort stehen alle 80 Teile und die 51 Zeichenformen (`shape`), denn gezeichnet wird pro Form.

### Was den Nutzer an der jetzigen Grafik stört (wörtlich sinngemäß)
- Die Angriffswaffen sitzen sehr merkwürdig an der Zelle. Sie schweben neben der Membran oder stecken mitten in der Zelle statt organisch herauszuwachsen.
- Die Teile sehen sehr „roh“ aus. Sie bestehen meist nur aus extrem einfachen Formen: Dreiecke, Kreise, Linien, Vielecke.
- Ingame an der Zelle wirkt das noch schlechter als im Editor.

### Was der Nutzer bereits gut findet (Stil nicht brechen)
- Die Zellkörper verwenden einen Shader-Look: `assets/shaders/cell_body.gdshader` und `scripts/cell_body.gd`. Er wirkt wie eine lebende, leuchtende Zelle unter dem Mikroskop, mit marmoriertem Plasma, weichem Membranschimmer und gewölbtem Zellkern.
  - Vorbild ist die Fresszelle: `assets/shaders/macrophage.gdshader`. Dazu sagte der Nutzer: „genau das, was ich möchte“.
- Die Level haben eigene Shader-Looks: `assets/shaders/terrain.gdshader`, `agar.gdshader` und `vessel.gdshader`.
- Die Teile sollen zu diesem Zell-Look passen. Sie sollen wie Organe und Anhänge derselben Zelle aussehen und nicht wie aufgeklebte Vektorsymbole.

### Ein abgelehnter Versuch (nicht wiederholen)
`scripts/part_art.gd` (Klasse `PartArt`) war ein Versuch mit zwei Stilen:
- „Anatomisch“: Röhren mit Farbverlauf, Drüsensäcke, Chitinringe.
- „Glas-Chitin“: durchscheinend, mit leuchtenden Kanten.

Der Nutzer hat beides **klar abgelehnt** („gefällt mir gar nicht“). Die Datei ist inaktiv (`PartArt.style = 0`). In `scripts/part_draw.gd` (in `draw_cell`, Abschnitt „1) Anhänge“) steht ein Aufruf mit `PartArt.handles(...)`.

- Nutzbar sind davon `PartArt.anchor()` (Schnitt eines Strahls mit dem Zellumriss, damit der Ansatz genau auf der Membran liegt) und die Testgalerie.
- Den Rest darfst du entfernen oder ersetzen.
- Vektor-Röhren mit Vertex-Farbverlauf reichen offenbar nicht aus. Denk über einen eigenen Teile-Shader nach, der zum Zell-Shader passt: Licht, Volumen, Plasma-Textur, weicher Übergang in die Membran.

## Wie das Zeichnen heute funktioniert

- **`scripts/part_draw.gd`** (Klasse `PartDraw`) ist die zentrale Stelle.
  - `draw_part(ci, shape, p, d, c, t, s, anim)` zeichnet eine Form.
    - `p` = Mittelpunkt des Hexfelds, `d` = Richtung nach außen (Einheitsvektor), `c` = Farbe.
    - `t` = Zeit in Sekunden, `s` = Hexgröße (`CellDesign.HEX = 16`).
    - `anim` = Angriffsanimation (0 = Ruhe, steigt beim Angriff).
  - `_atlas_part(...)` enthält die neueren Formen `schubgeissel`, `sichelkiefer`, `widerhakendorn`, `sporentrichter` und `pulsvakuole`.
  - `draw_cell(ci, design, t, opts)` zeichnet die ganze Zelle.
    - Zuerst kommen die Anhänge (`is_appendage`: Kategorie `move` und `weapon`, außer `acid`, `magma`, `electro`, `cryo` und `pulsvakuole`), unter der Membran.
    - Danach folgen der Zellkörper (Shader) und die Organellen (`_draw_organelles`, `_shader_organelle`).
  - Position eines Teils: `CellDesign.hex_to_px(q, r)`. Richtung: `CellDesign.dir_vec(rot)`. Den Zellumriss liefert `design.outline(t)` als Punktliste um den Ursprung.
- **Weitere Aufrufer von `draw_part`**, die alle mit der neuen Grafik gut aussehen müssen:
  - `scripts/part_tile.gd`: Inventar- und Shop-Kacheln, das Teil steht einzeln da.
  - `scripts/cell_editor.gd`: Editor-Vorschau beim Platzieren, Symmetrie und Spiegelung.
  - `scripts/pickup.gd`: Teil liegt als Beute im Level, klein (s = 11).
  - Auch `cell_preview.gd`, `lab_table.gd`, `drug_draw.gd`, `immune_fight.gd` und `fx_layer.gd` nutzen `PartDraw`.
- **Shader-Material:** Der Zell-Knoten hat `material = CellBody.material()`, und dasselbe Material gilt für alles, was er zeichnet.
  - Normale Zeichenbefehle mit UV = 0 lässt der Shader unverändert.
  - Der Zellkörper kodiert Daten in UV und COLOR. Die Kodierung ist in `scripts/cell_body.gd` beschrieben: UV.x = seed*4 + r, UV.y = Modus + R/1000; Modus 2 = Körper, 4 = Zellkern.
  - Ein Teile-Shader kann neue Modi in dasselbe Material einbauen, damit alles in einem Draw-Batch bleibt.
- **Angriffsanimationen:** Die Werte kommen über `opts["anims"]`. Waffen sollen beim Angriff sichtbar reagieren: zubeißen, ausfahren, pumpen.

## Anforderungen

1. **Ansatz:** Jedes Anhängsel wächst sichtbar aus der Membran heraus, mit einer Gewebebasis, die in den Zellkörper übergeht. Nichts schwebt, nichts steckt sichtbar im Zellinneren. Das gilt auch bei unregelmäßigen Zellformen und für alle 6 Drehrichtungen.
2. **Qualität:** Kein Teil besteht nur aus Grundformen. Jedes hat Volumen, Licht und Schatten, Materialstruktur und eine erkennbare Funktion.
   - Beispiele: Ein Kiefer erkennt man als Kiefer, eine Giftdrüse als Drüse.
   - Jede Form muss auf 16 px Hexgröße und als Kachel noch lesbar sein.
3. **Einheitlicher Stil:** Alle Teile passen zueinander und zum Zell-Shader.
   - Die Teilfarbe (`def["col"]`) bleibt erkennbar. Sie wird im Spiel mit der Zellfarbe gemischt (`_tone`).
   - Inaktive Teile sind abgedunkelt, gekaperte Teile violett pulsierend. Diese Zustände bleiben.
4. **Animation:** Bewegungsteile bewegen sich (Geißel schlägt, Wimpern als Welle). Waffen zeigen den Angriff über `anim`.
5. **Leistung:** Das Spiel ruckelt schon heute bei vielen Gegnern (Ryzen 9 5950X, RX 9070 XT, also liegt es am Code).
   - Die neue Grafik darf nicht spürbar teurer werden.
   - Möglichst wenige Zeichenaufrufe pro Teil. Lieber Shader als hunderte `draw_*`-Aufrufe.
   - Kein Mesh-Neubau pro Frame, wenn es sich vermeiden lässt.
6. **Vollständigkeit:** Alle Zeichenformen aus `TEILE_UEBERSICHT.md` überarbeiten. Dazu gehören auch Organellen (`mito`, `golgi`, `vacuole`, …) und Verteidigungsteile (`wall`, `chitin`, `slime`, …), soweit sie roh aussehen.

## Vorgehen

1. **Erst zwei kurze Stilbeispiele** an wenigen Teilen zeigen (je 4–6 Teile an einer Zelle, als Screenshot) und den Nutzer wählen lassen. Erst danach alle Teile umsetzen. Der Nutzer möchte Vorschläge immer zuerst sehen.
2. Die Testgalerie nutzen: `tests/part_style_gallery.gd` und der Testmodus `teile` in `tests/autoplay.gd`. Sie zeigt Beispielzellen nebeneinander, mit Nahaufnahmen (`close_design`).
3. Testlauf mit Screenshots (unter Linux mit xvfb; unter Windows ohne `xvfb-run`):
   ```
   godot --path . --rendering-driver opengl3 --resolution 1600x900 res://tests/autoplay.tscn -- <Ausgabeordner> teile
   ```
   - Weitere Modi: `zellen`, `fresszelle`, `level`, `immun`. Ohne Modus läuft der komplette Regressionstest.
   - Er muss **ohne `SCRIPT ERROR` und `SHADER ERROR`** durchlaufen.
   - Nach neuen Skripten oder Shadern einmal `godot --headless --path . --import` ausführen.
4. Zum Schluss auch Kacheln, Editor, Beute-Pickups und Gegner im Level prüfen.
5. `README.md` aktualisieren: Abschnitt zu Shadern und Dateien.

## Regeln

- GDScript-Stil wie im Projekt: Tabs, statische Typen, deutsche Kommentare und Texte.
- Keine Spielwerte ändern (Schaden, Reichweite, Hitboxen). Nur Optik.
- Klassennamen und öffentliche Funktionen (`PartDraw.draw_part`, `draw_cell`, `is_appendage`) beibehalten, damit die Aufrufer funktionieren.
- Neue Skripte brauchen ihre `.uid`-Datei. Godot erzeugt sie beim Import, sie gehören mit ins Repo.
- Antworten an den Nutzer auf Deutsch.
