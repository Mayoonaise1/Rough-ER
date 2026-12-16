class_name PartDraw
extends RefCounted
## Prozedurales Zeichnen von Zellteilen und ganzen Zellen (bunter, leuchtender Look).
## Farben > 1.0 erzeugen dank HDR-2D und Glow ein Leuchten.

static func glow(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


static func with_a(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


static func ellipse(center: Vector2, rx: float, ry: float, ang: float, n: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a: float = TAU * i / n
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry).rotated(ang))
	return pts


static func hexagon(center: Vector2, size: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		pts.append(center + Vector2.from_angle(PI / 6.0 + i * PI / 3.0) * size)
	return pts


static func closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	if pts.size() > 0:
		out.append(pts[0])
	return out


## Viele kleine gefüllte Kreise (Achtecke) gleicher Farbe in einem einzigen Zeichenbefehl.
static var _dot_idx := {}
static var _dot_ring := PackedVector2Array()


static func dots(ci: CanvasItem, centers: PackedVector2Array, r: float, c: Color) -> void:
	var n := centers.size()
	if n == 0:
		return
	if _dot_ring.is_empty():
		for k in 8:
			_dot_ring.append(Vector2.from_angle(TAU * k / 8.0))
	if not _dot_idx.has(n):
		var idx := PackedInt32Array()
		for m in n:
			var b := m * 9
			for k in 8:
				idx.append_array([b, b + 1 + k, b + 1 + (k + 1) % 8])
		_dot_idx[n] = idx
	var pts := PackedVector2Array()
	pts.resize(n * 9)
	var cols := PackedColorArray()
	cols.resize(n * 9)
	cols.fill(c)
	for m in n:
		var b := m * 9
		var ctr := centers[m]
		pts[b] = ctr
		for k in 8:
			pts[b + 1 + k] = ctr + _dot_ring[k] * r
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _dot_idx[n], pts, cols)


static func draw_part(ci: CanvasItem, shape: String, p: Vector2, d: Vector2, c: Color, t: float, s: float, anim: float = 0.0) -> void:
	var basis := c.lerp(Color(0.54, 0.83, 0.78, c.a), 0.44)
	PartArt.draw(ci, shape, p, d, c, t, s, anim, basis)


static func _phage_head(ci: CanvasItem, pts: PackedVector2Array, col: Color, t: float, ak: float = 1.0) -> void:
	var n := pts.size()
	var verts: Array = []
	for k in 6:
		verts.append(pts[int(round(k * n / 6.0)) % n])
	var lc := Color(col.r * 1.5, col.g * 1.5, col.b * 1.5, 0.35 * ak)
	var inner: Array = []
	for k in 6:
		inner.append(((verts[k] as Vector2) + (verts[(k + 1) % 6] as Vector2)) * 0.5 * 0.55)
	for k in 6:
		ci.draw_line(verts[k], inner[k], lc, 1.0, true)
		ci.draw_line(verts[(k + 1) % 6], inner[k], lc, 1.0, true)
		ci.draw_line(inner[k], inner[(k + 1) % 6], lc, 1.0, true)
	ci.draw_line(verts[0], verts[3], Color(lc.r, lc.g, lc.b, 0.2), 1.0, true)
	# DNA: Doppelstrang in Bernstein, langsam drehend
	var hx: float = (verts[0] as Vector2).x
	var hy: float = absf((verts[1] as Vector2).y)
	var dna := Color(1.5, 1.05, 0.45, 0.7)
	for strand in 2:
		var line := PackedVector2Array()
		for i in 25:
			var u: float = i / 24.0
			var x: float = lerpf(-hx * 0.55, hx * 0.45, u)
			line.append(Vector2(x, sin(u * TAU * 2.5 + t * 1.6 + strand * PI) * hy * 0.32))
		ci.draw_polyline(line, dna, 1.4, true)
	for i in 10:
		var u: float = (i + 0.5) / 10.0
		var x: float = lerpf(-hx * 0.55, hx * 0.45, u)
		var y: float = sin(u * TAU * 2.5 + t * 1.6) * hy * 0.32
		ci.draw_line(Vector2(x, y), Vector2(x, -y), Color(dna.r, dna.g, dna.b, 0.3), 1.0, true)
	# Kragen vorn, an dem das Schwanzrohr ansetzt
	var cx: float = hx * 0.78
	ci.draw_line(Vector2(cx, -hy * 0.42), Vector2(cx, hy * 0.42), Color(col.r * 1.8, col.g * 1.8, col.b * 1.8, 0.8), 2.4, true)
	ci.draw_line(Vector2(cx - 3.0, -hy * 0.32), Vector2(cx - 3.0, hy * 0.32), Color(col.r * 1.4, col.g * 1.4, col.b * 1.4, 0.5), 1.2, true)


static func _tone(c: Color, cell: Color, k: float) -> Color:
	return c.lerp(cell, k)


static func is_appendage(cat: String, shape: String) -> bool:
	if cat == "move" or cat == "weapon":
		return not (shape in ["acid", "magma", "electro", "cryo", "pulsvakuole"])
	return false


## Zeichnet eine komplette Zelle im aktuellen lokalen Koordinatensystem.
## opts: shadow (Vector2), flash (float), tint (Color), rim (Color), anims (Array), arrows (bool)
static func draw_cell(ci: CanvasItem, d: CellDesign, t: float, opts: Dictionary = {}) -> void:
	var pts := d.outline(t)
	var s := CellDesign.HEX
	if opts.has("shadow"):
		# weicher Kontaktschatten statt harter Kopie
		var off: Vector2 = opts["shadow"]
		var se := d.extent()
		Vis.blob_ellipse(ci, off * 1.3, se * 1.45, se * 1.3, Color(0, 0, 0, 0.42))
	var col: Color = d.color
	if opts.has("tint"):
		col = col.lerp(opts["tint"], 0.45)
	if d.drug != "":
		DrugDraw.draw(ci, d, col, t, opts)
		return
	if d.form != "":
		FormDraw.draw(ci, d, t, opts)
		return
	if d.is_pill():
		_draw_pill(ci, d, pts, col, t, opts)
		return
	var anims: Array = opts.get("anims", [])
	var shader := CellBody.uses(ci) and bool(opts.get("organic", false))
	# Level-Look: Bauteile verschmelzen mit der Zelle (der Editor zeigt sie klar abgegrenzt)
	var organic: bool = opts.get("organic", false)
	# Weapon-Index pro Teil (für Animationen)
	var widx: Dictionary = d.draw_cache.get("widx", {})
	if not d.draw_cache.has("widx"):
		var wi := 0
		for w in d.get_stats()["weapons"]:
			widx[int(w.get("part", -1))] = wi
			wi += 1
		d.draw_cache["widx"] = widx
	var kanten: Dictionary = d.draw_cache.get("kanten", {})
	d.draw_cache["kanten"] = kanten
	var haut := pts.duplicate()
	# 1) Anhänge (unter der Membran)
	for i in d.parts.size():
		var p: Dictionary = d.parts[i]
		var def: Dictionary = PartDB.PARTS[p["inst"]["id"]]
		var hj := bool(p.get("hijack", false))
		if not is_appendage(def["cat"], def["shape"]) or (bool(p.get("broken", false)) and not hj):
			continue
		var an: float = float(anims[widx[i]]) if widx.has(i) and widx[i] < anims.size() else 0.0
		var ac: Color = def["col"]
		var basis := col
		if hj:
			ac = ac.lerp(Color(0.8, 0.3, 1.0), 0.75).darkened(0.2 + sin(t * 8.0) * 0.15)
			basis = ac
		else:
			ac = _tone(ac, col, 0.16)
			if not d.is_active(i):
				ac = ac.darkened(0.55)
				basis = basis.darkened(0.55)
		var apos := CellDesign.hex_to_px(int(p["q"]), int(p["r"]))
		var adir := CellDesign.dir_vec(int(p["rot"]))
		var hit := PartArt.socket(pts, apos, adir, int(kanten.get(i, -1)))
		kanten[i] = int(hit.z)
		PartArt.graft(pts, haut, hit, adir, s)
		var ansatz := Vector2(hit.x, hit.y)
		if def["shape"] == "eye":
			ansatz += adir * s * 0.40
		PartArt.draw(ci, def["shape"], ansatz, adir, ac, t, s, an, basis)
	pts = haut
	# 2) Membran (durchscheinend, Fresnel-artig: Rand dichter als die Mitte)
	var st := d.style()
	var ext0 := d.extent()
	if shader:
		# Zell-Shader: Plasma, Schlieren, Glanz und Membran pro Pixel
		var fl0: float = opts.get("flash", 0.0)
		CellBody.body(ci, pts, col.lerp(Color(1.4, 1.4, 1.4), clampf(fl0, 0.0, 1.0) * 0.5), d.get_instance_id() % 197)
		_draw_style_marks(ci, d, st, pts, col, t, ext0, 0.4)
		_draw_organelles(ci, d, col, t, s, anims, widx, opts, organic, true)
		if opts.has("rim"):
			var rc: Color = opts["rim"]
			ci.draw_polyline(closed(pts), Color(rc.r, rc.g, rc.b, 0.55), 1.6, true)
		if opts.get("arrows", false):
			_draw_arrows(ci, d)
		return
	Vis.blob(ci, Vector2.ZERO, ext0 * 1.7, Color(col.r, col.g, col.b, 0.10))
	ci.draw_colored_polygon(pts, Color(col.r * 0.45, col.g * 0.45, col.b * 0.5, 0.5))
	var inner := PackedVector2Array()
	for q in pts:
		inner.append(q * 0.84 + Vector2(-s * 0.12, -s * 0.15))
	ci.draw_colored_polygon(inner, Color(col.r * 0.8, col.g * 0.8, col.b * 0.8, 0.22))
	Vis.blob(ci, Vector2(-ext0 * 0.15, -ext0 * 0.2), ext0 * 0.9, Color(col.r * 1.2, col.g * 1.2, col.b * 1.2, 0.16))
	# Zytoplasma: treibende Körnchen
	var ng := clampi(int(ext0 / 5.0), 6, 22)
	for k in ng:
		var ga: float = k * 2.39996 + t * 0.22 * float(k % 3 - 1)
		var gr: float = ext0 * 0.15 + fposmod(k * 41.0 + sin(t * 0.7 + k) * 4.0, ext0 * 0.6)
		ci.draw_circle(Vector2.from_angle(ga) * gr, 1.1 + float(k % 3) * 0.4, Color(col.r * 1.25, col.g * 1.25, col.b * 1.25, 0.28))
	# Fresnel-Saum: mehrere nach innen verblassende Linien
	for k in 3:
		var band := PackedVector2Array()
		var f: float = 1.0 - 0.045 * float(k + 1)
		for q in pts:
			band.append(q * f)
		ci.draw_polyline(closed(band), Color(col.r, col.g, col.b, 0.22 - k * 0.06), 4.0 - k, true)
	_draw_style_marks(ci, d, st, pts, col, t, ext0)
	_draw_organelles(ci, d, col, t, s, anims, widx, opts, organic, false)
	# 4) Umriss und Glanzlicht
	var rim: Color = opts.get("rim", glow(col.lightened(0.35), 1.35))
	ci.draw_polyline(closed(pts), Color(rim.r, rim.g, rim.b, 0.25), 5.0, true)
	ci.draw_polyline(closed(pts), rim, 2.0, true)
	if st == "rod":
		for i in range(0, pts.size(), 2):
			var nrm: Vector2 = pts[i].normalized()
			ci.draw_line(pts[i], pts[i] + nrm * 5.0, Color(rim.r, rim.g, rim.b, 0.45), 1.0, true)
	# Glanzlicht nach dem echten Umriss ausrichten (bei Stäbchen lag es sonst außerhalb der Membran)
	var ga: float = -2.3
	var gi: int = int(round(fposmod(ga, TAU) / TAU * pts.size())) % pts.size()
	var gr: float = (pts[gi] as Vector2).length()
	var gdir := Vector2.from_angle(ga)
	ci.draw_colored_polygon(ellipse(gdir * gr * 0.62, gr * 0.3, gr * 0.12, ga + PI * 0.5, 12), Color(1, 1, 1, 0.12))
	ci.draw_circle(gdir * gr * 0.74, maxf(1.5, gr * 0.06), Color(1.3, 1.3, 1.3, 0.5))
	var fl: float = opts.get("flash", 0.0)
	if fl > 0.0:
		ci.draw_colored_polygon(pts, Color(1.5, 1.5, 1.5, fl * 0.55))
	if opts.get("arrows", false):
		_draw_arrows(ci, d)


## Medikament: glänzende, undurchsichtige Tablette oder Kapsel mit Prägung.
static func _draw_pill(ci: CanvasItem, d: CellDesign, pts: PackedVector2Array, col: Color, t: float, opts: Dictionary) -> void:
	var st := d.style()
	var ext := d.extent()
	var bb := Rect2()
	for q in pts:
		bb = bb.expand(q)
	# Grundkörper mit Schattierung (dunkler Rand, helle Mitte)
	ci.draw_colored_polygon(pts, col.darkened(0.35))
	var mid := PackedVector2Array()
	for q in pts:
		mid.append(q * 0.9 + Vector2(-1.5, -2.0))
	ci.draw_colored_polygon(mid, col.darkened(0.1))
	var top := PackedVector2Array()
	for q in pts:
		top.append(q * 0.72 + Vector2(-3.0, -4.0))
	ci.draw_colored_polygon(top, col)
	if st == "capsule" and d.accent.a > 0.0:
		# zweite Kapselhälfte
		var half := PackedVector2Array([Vector2(bb.position.x - 2, bb.position.y - 2), Vector2(0, bb.position.y - 2),
			Vector2(0, bb.end.y + 2), Vector2(bb.position.x - 2, bb.end.y + 2)])
		var ac: Color = d.accent
		for poly in Geometry2D.intersect_polygons(pts, half):
			ci.draw_colored_polygon(poly, ac.darkened(0.3))
		for poly in Geometry2D.intersect_polygons(mid, half):
			ci.draw_colored_polygon(poly, ac.darkened(0.08))
		for poly in Geometry2D.intersect_polygons(top, half):
			ci.draw_colored_polygon(poly, ac)
		# Nahtstelle (überlappende Kapselhälften)
		ci.draw_line(Vector2(0, bb.position.y + 3), Vector2(0, bb.end.y - 3), Color(0, 0, 0, 0.35), 3.0, true)
		ci.draw_line(Vector2(2, bb.position.y + 4), Vector2(2, bb.end.y - 4), Color(1, 1, 1, 0.25), 1.2, true)
	if st == "tablet":
		# Bruchkerbe
		ci.draw_line(Vector2(-bb.size.x * 0.4, 0), Vector2(bb.size.x * 0.4, 0), Color(0, 0, 0, 0.28), 3.0, true)
		ci.draw_line(Vector2(-bb.size.x * 0.4, 2), Vector2(bb.size.x * 0.4, 2), Color(1, 1, 1, 0.35), 1.0, true)
		ci.draw_arc(Vector2.ZERO, ext * 0.92, 0, TAU, 48, Color(0, 0, 0, 0.12), 2.0, true)
	if d.imprint != "":
		var font := ThemeDB.fallback_font
		var fs := int(clampf(ext * 0.32, 9.0, 22.0))
		var sz := font.get_string_size(d.imprint, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var tp := Vector2(-sz.x * 0.5 + (bb.size.x * 0.22 if st == "capsule" else 0.0), (-6.0 if st == "tablet" else fs * 0.35))
		ci.draw_string(font, tp + Vector2(0, 1.5), d.imprint, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.35))
		ci.draw_string(font, tp, d.imprint, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.darkened(0.55))
	# Glanz der Beschichtung
	ci.draw_colored_polygon(ellipse(Vector2(-bb.size.x * 0.18, -bb.size.y * 0.27), bb.size.x * 0.28, bb.size.y * 0.09, -0.1, 16), Color(1, 1, 1, 0.38))
	ci.draw_circle(Vector2(bb.size.x * 0.2, -bb.size.y * 0.25), 2.5, Color(1.6, 1.6, 1.6, 0.7))
	ci.draw_polyline(closed(pts), col.darkened(0.55), 2.0, true)
	var fl: float = opts.get("flash", 0.0)
	if fl > 0.0:
		ci.draw_colored_polygon(pts, Color(1.5, 1.5, 1.5, fl * 0.55))


static func arrow(ci: CanvasItem, from: Vector2, to: Vector2, c: Color, width: float) -> void:
	ci.draw_line(from, to, c, width, true)
	var dir := (to - from).normalized()
	var side := dir.orthogonal()
	var hs: float = width * 3.0
	ci.draw_colored_polygon(PackedVector2Array([to + dir * hs, to + side * hs, to - side * hs]), c)


static func _draw_arrows(ci: CanvasItem, d: CellDesign) -> void:
	var s := CellDesign.HEX
	for p in d.parts:
		var def: Dictionary = PartDB.PARTS[p["inst"]["id"]]
		var pos := CellDesign.hex_to_px(int(p["q"]), int(p["r"]))
		var dir := CellDesign.dir_vec(int(p["rot"]))
		if def.has("thrust") or (def.has("weapon") and def["weapon"]["type"] == "dash"):
			# Schubrichtung: wohin das Organ die Zelle schiebt
			arrow(ci, pos, pos - dir * s * 1.1, Color(0.4, 0.9, 1.6, 0.9), 1.3)
		if def.has("weapon") and def["weapon"]["type"] in ["spike", "melee", "shooter"]:
			arrow(ci, pos + dir * s * 0.4, pos + dir * s * 1.6, Color(1.7, 0.45, 0.4, 0.9), 1.3)

## Stil-Merkmale auf der Membran (Zellwand, Granula, Phagenkopf, Kapsid)
static func _draw_style_marks(ci: CanvasItem, d: CellDesign, st: String, pts: PackedVector2Array, col: Color, t: float, ext0: float, ak: float = 1.0) -> void:
	match st:
		"rod":
			var wall := PackedVector2Array()
			for q in pts:
				wall.append(q * 0.88)
			ci.draw_polyline(closed(wall), Color(col.r, col.g, col.b, 0.45 * ak), 1.2, true)
		"blob":
			# 14 Körnchen als ein einziger Zeichenbefehl (vorher 14 einzelne Kreise)
			var gp := PackedVector2Array()
			gp.resize(14)
			for k in 14:
				var ga: float = k * 2.39996 + t * 0.35 * float(k % 3 - 1)
				var gr: float = ext0 * 0.2 + fposmod(k * 37.0, ext0 * 0.6)
				gp[k] = Vector2.from_angle(ga) * gr
			dots(ci, gp, 1.6, Color(col.r * 1.3, col.g * 1.3, col.b * 1.3, 0.45))
		"phage":
			_phage_head(ci, pts, col, t, ak)
		"capsid":
			var cr := d.capsid_r()
			for k in 6:
				var vo := Vector2.from_angle(k * PI / 3.0) * cr
				var vi := Vector2.from_angle(k * PI / 3.0 + PI / 6.0) * cr * 0.5
				var vi2 := Vector2.from_angle(k * PI / 3.0 - PI / 6.0) * cr * 0.5
				ci.draw_line(vo, vi, Color(col.r * 1.4, col.g * 1.4, col.b * 1.4, 0.3 * ak), 1.0, true)
				ci.draw_line(vo, vi2, Color(col.r * 1.4, col.g * 1.4, col.b * 1.4, 0.3 * ak), 1.0, true)
				ci.draw_line(vi, vi2, Color(col.r * 1.4, col.g * 1.4, col.b * 1.4, 0.2 * ak), 1.0, true)


## Organellen (bei shader = true glänzende Bläschen bzw. Zellkern aus dem Zell-Shader)
static func _draw_organelles(ci: CanvasItem, d: CellDesign, col: Color, t: float, s: float, anims: Array, widx: Dictionary,
		opts: Dictionary, organic: bool, shader: bool) -> void:
	for i in d.parts.size():
		var p: Dictionary = d.parts[i]
		var def: Dictionary = PartDB.PARTS[p["inst"]["id"]]
		if is_appendage(def["cat"], def["shape"]):
			continue
		var an: float = float(anims[widx[i]]) if widx.has(i) and widx[i] < anims.size() else 0.0
		if def["shape"] == "faltenkraftwerk":
			an = float(opts.get("charge", 1.0))
		var pc: Color = def["col"]
		if def["cat"] == "core":
			pc = col.lerp(pc, 0.5)
		if bool(p.get("hijack", false)):
			# von einer Kaperer-Phage übernommen: violett eingefärbt, pulsierend
			draw_part(ci, def["shape"], CellDesign.hex_to_px(int(p["q"]), int(p["r"])), CellDesign.dir_vec(int(p["rot"])),
				pc.lerp(Color(0.8, 0.3, 1.0), 0.75).darkened(0.2 + sin(t * 8.0) * 0.15), t, s, 0.0)
			continue
		if bool(p.get("broken", false)):
			ci.draw_circle(CellDesign.hex_to_px(int(p["q"]), int(p["r"])), s * 0.35, Color(0.15, 0.08, 0.08, 0.6))
			continue
		var pos := CellDesign.hex_to_px(int(p["q"]), int(p["r"]))
		var dir := CellDesign.dir_vec(int(p["rot"]))
		var basis := col
		pc = _tone(pc, col, 0.16 if organic else 0.08)
		if not d.is_active(i):
			pc = pc.darkened(0.55)
			basis = basis.darkened(0.55)
		if shader and def["cat"] == "core":
			CellBody.nucleus(ci, pos, s * 0.85, s * 0.74, t * 0.15 + i, basis.lerp(Color(0.62, 0.45, 1.0), 0.55), 60 + i)
		else:
			PartArt.draw(ci, def["shape"], pos, dir, pc, t, s, an, basis)
