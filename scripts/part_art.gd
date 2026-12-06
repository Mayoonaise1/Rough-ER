class_name PartArt
## Überarbeitete Grafik der Anhänge und Waffen (Vorschlagsphase, zwei Stile):
##   1 = Anatomisch: lebendes Gewebe, schattierte Röhren, Chitin mit Rillen, Drüsensäcke
##   2 = Glas-Chitin: durchscheinend, leuchtende Kanten, Licht im Inneren
## Alle Teile setzen an der Membran an (anchor) und wachsen von dort nach außen.
## Gezeichnet wird mit Farbverläufen pro Vertex: Röhren sind am Rand dunkel und
## zur Lichtseite hell, das gibt Volumen ohne Texturen.

static var style := 0

const LIGHT := Vector2(-0.6, -0.8)


## Schnittpunkt des Strahls p + d*t mit dem Zellumriss (sternförmig um den Ursprung)
static func anchor(pts: PackedVector2Array, p: Vector2, d: Vector2) -> Vector2:
	var far: Vector2 = p + d * 400.0
	var best: Variant = null
	var bd := 1e9
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var hit: Variant = Geometry2D.segment_intersects_segment(p, far, a, b)
		if hit != null:
			var dist: float = (hit as Vector2).distance_to(p)
			if dist < bd:
				bd = dist
				best = hit
	if best == null:
		return p
	return best


static func handles(shape: String) -> bool:
	return style > 0 and shape in ["spike", "lance", "claw", "mouth", "toxin", "spore", "needle", "harpoon", "stinger",
		"injector", "flagellum", "twin", "cilia", "jet", "fin", "tentacle"]


# ------------------------------------------------------------------ Grundformen

## Schattierte Röhre entlang einer Mittellinie mit Halbbreiten w (fünf Längsreihen).
static func tube(ci: CanvasItem, c: PackedVector2Array, w: PackedFloat32Array, col: Color, a: float = 1.0) -> void:
	var n := c.size()
	if n < 2:
		return
	var points := PackedVector2Array()
	var cols := PackedColorArray()
	var rows := [1.0, 0.55, 0.0, -0.55, -1.0]
	var edge: Color
	var mid: Color
	var hi: Color
	if style == 2:
		edge = Color(col.r * 1.9, col.g * 1.9, col.b * 1.9, 0.95 * a)
		mid = Color(col.r * 0.5, col.g * 0.5, col.b * 0.55, 0.28 * a)
		hi = Color(col.r * 1.2 + 0.3, col.g * 1.2 + 0.3, col.b * 1.2 + 0.3, 0.6 * a)
	else:
		edge = Color(col.r * 0.38, col.g * 0.36, col.b * 0.4, a)
		mid = Color(col.r * 0.95, col.g * 0.95, col.b * 0.95, a)
		hi = col.lerp(Color(1.25, 1.25, 1.2), 0.45)
		hi.a = a
	for i in n:
		var tg: Vector2 = (c[mini(i + 1, n - 1)] - c[maxi(i - 1, 0)]).normalized()
		var nm: Vector2 = tg.orthogonal()
		# die Reihe zur Lichtseite ist das Glanzlicht
		var lit: float = signf(nm.dot(LIGHT))
		for r in rows:
			points.append(c[i] + nm * w[i] * r)
			var k: float = absf(r)
			var cc: Color = edge.lerp(mid, 1.0 - k)
			if r * lit > 0.3 and r * lit < 0.8:
				cc = hi
			cols.append(cc)
	var idx := PackedInt32Array()
	for i in n - 1:
		for r in 4:
			var a0: int = i * 5 + r
			var b0: int = (i + 1) * 5 + r
			idx.append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, points, cols)
	# Kontur: anatomisch dunkel, Glas-Chitin leuchtend
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in n:
		var tg2: Vector2 = (c[mini(i + 1, n - 1)] - c[maxi(i - 1, 0)]).normalized()
		left.append(c[i] + tg2.orthogonal() * w[i])
		right.append(c[i] - tg2.orthogonal() * w[i])
	var oc := Color(col.r * 0.2, col.g * 0.18, col.b * 0.22, 0.55 * a) if style != 2 else Color(col.r * 2.2, col.g * 2.2, col.b * 2.2, 0.7 * a)
	ci.draw_polyline(left, oc, 1.0, true)
	ci.draw_polyline(right, oc, 1.0, true)


## Gewölbter Sack (Ellipse) mit Lichtpunkt oben links.
static func sac(ci: CanvasItem, p: Vector2, rx: float, ry: float, rot: float, col: Color, a: float = 1.0) -> void:
	var n := 18
	var points := PackedVector2Array()
	var cols := PackedColorArray()
	var hl: Vector2 = Vector2(-0.3 * rx, -0.35 * ry).rotated(0.0)
	points.append(p + hl.rotated(rot) * 0.0 + LIGHT.normalized() * minf(rx, ry) * 0.35)
	if style == 2:
		cols.append(Color(col.r * 0.6 + 0.2, col.g * 0.6 + 0.2, col.b * 0.6 + 0.25, 0.35 * a))
	else:
		cols.append(col.lerp(Color(1.2, 1.2, 1.15), 0.35) * Color(1, 1, 1, a))
	for i in n:
		var ang: float = TAU * i / n
		points.append(p + Vector2(cos(ang) * rx, sin(ang) * ry).rotated(rot))
		if style == 2:
			cols.append(Color(col.r * 1.8, col.g * 1.8, col.b * 1.8, 0.9 * a))
		else:
			cols.append(Color(col.r * 0.4, col.g * 0.38, col.b * 0.42, a))
	var idx := PackedInt32Array()
	for i in n:
		idx.append_array([0, 1 + i, 1 + (i + 1) % n])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, points, cols)
	var ring := PackedVector2Array()
	for i in n + 1:
		ring.append(points[1 + i % n])
	var oc := Color(col.r * 0.2, col.g * 0.18, col.b * 0.22, 0.5 * a) if style != 2 else Color(col.r * 2.2, col.g * 2.2, col.b * 2.2, 0.8 * a)
	ci.draw_polyline(ring, oc, 1.0, true)
	ci.draw_circle(p + Vector2(-0.35 * rx, -0.4 * ry), minf(rx, ry) * 0.16, Color(1.4, 1.4, 1.4, 0.55 * a))


static func _curve(p: Vector2, d: Vector2, length: float, bend: float, n: int, wave := 0.0, ph := 0.0) -> PackedVector2Array:
	var side := d.orthogonal()
	var out := PackedVector2Array()
	for i in n:
		var u: float = float(i) / (n - 1)
		out.append(p + d * u * length + side * (bend * u * u * length + sin(u * 7.0 - ph) * wave * u))
	return out


static func _taper(n: int, w0: float, w1: float, pw := 1.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n:
		var u: float = float(i) / (n - 1)
		out.append(lerpf(w0, w1, pow(u, pw)))
	return out


# ------------------------------------------------------------------ Teile

## p: Ansatzpunkt an der Membran, d: Richtung nach außen, s: Hexgröße
static func draw(ci: CanvasItem, shape: String, p: Vector2, d: Vector2, c: Color, t: float, s: float, anim: float) -> void:
	var side := d.orthogonal()
	var base: Vector2 = p - d * s * 0.35  # etwas in die Membran eingesenkt
	match shape:
		"spike", "lance":
			var lance := shape == "lance"
			var length: float = s * ((2.9 if lance else 2.0) + anim * 0.3)
			var cl := _curve(base, d, length, 0.0 if lance else 0.12, 12)
			var w := _taper(12, s * (0.5 if lance else 0.4), s * 0.02, 0.8)
			# Gelenkkragen: Gewebewulst, aus dem der Dorn herauswächst
			sac(ci, p + d * s * 0.05, s * (0.62 if lance else 0.52), s * 0.3, side.angle(), c.darkened(0.25))
			tube(ci, cl, w, c)
			# Längsrillen und Wachstumsringe
			for k in [-0.35, 0.35]:
				var rl := PackedVector2Array()
				for i in range(2, 10):
					var tg: Vector2 = (cl[mini(i + 1, 11)] - cl[i - 1]).normalized()
					rl.append(cl[i] + tg.orthogonal() * w[i] * k)
				ci.draw_polyline(rl, Color(c.r * 0.45, c.g * 0.45, c.b * 0.5, 0.5) if style != 2 else Color(c.r * 1.6, c.g * 1.6, c.b * 1.6, 0.45), 0.8, true)
			for i in ([2, 3, 4] if lance else [2, 3]):
				var tg3: Vector2 = (cl[i + 1] - cl[i - 1]).normalized()
				ci.draw_line(cl[i] + tg3.orthogonal() * w[i], cl[i] - tg3.orthogonal() * w[i], Color(c.r * 0.35, c.g * 0.35, c.b * 0.4, 0.6) if style != 2 else Color(c.r * 2.0, c.g * 2.0, c.b * 2.0, 0.6), 1.0, true)
			ci.draw_circle(cl[11], s * 0.07, Color(1.6, 1.6, 1.6, 0.9))
		"claw":
			for sg in [-1.0, 1.0]:
				var open: float = 0.25 + anim * 0.35 + sin(t * 3.0) * 0.04
				var root: Vector2 = base + side * sg * s * 0.3
				var joint: Vector2 = root + (d * s * 0.85 + side * sg * s * (0.35 + open * 0.5))
				var upper := PackedVector2Array([root, root.lerp(joint, 0.5), joint])
				tube(ci, upper, PackedFloat32Array([s * 0.26, s * 0.22, s * 0.2]), c)
				# Haken krümmt sich nach innen
				var hook := PackedVector2Array()
				for i in 9:
					var u: float = i / 8.0
					var ang: float = -sg * (0.2 + u * (1.4 - open))
					hook.append(joint + d.rotated(ang * u) * s * 1.05 * u)
				tube(ci, hook, _taper(9, s * 0.2, s * 0.015, 0.9), c)
				sac(ci, joint, s * 0.2, s * 0.2, 0.0, c.lightened(0.1))
				ci.draw_circle(hook[8], s * 0.05, Color(1.6, 1.6, 1.6, 0.8))
		"mouth":
			var open2: float = 0.3 + anim * 0.6 + sin(t * 4.0) * 0.05
			var mc: Vector2 = p + d * s * 0.2
			# Schlund, Lippen, Zahnkranz
			sac(ci, mc, s * 0.62, s * (0.5 + open2 * 0.15), d.angle(), c)
			var throat := Color(0.12, 0.02, 0.05) if style != 2 else Color(c.r * 0.3, c.g * 0.1, c.b * 0.2, 0.8)
			ci.draw_colored_polygon(PartDraw.ellipse(mc + d * s * 0.1, s * 0.34, s * (0.18 + open2 * 0.18), d.angle(), 16), throat)
			for k in 7:
				var ta: float = d.angle() + PI * 0.5 + (k - 3) * 0.42
				var tp: Vector2 = mc + d * s * 0.1 + Vector2.from_angle(ta) * s * 0.36
				var tt: Vector2 = tp + (mc + d * s * 0.1 - tp).normalized() * s * 0.17
				ci.draw_colored_polygon(PackedVector2Array([tp + Vector2.from_angle(ta + 1.57) * s * 0.05, tt, tp - Vector2.from_angle(ta + 1.57) * s * 0.05]), Color(1.25, 1.2, 1.1, 0.95))
			# zwei Kieferhaken
			for sg2 in [-1.0, 1.0]:
				var hk := PackedVector2Array()
				for i in 7:
					var u2: float = i / 6.0
					hk.append(mc + side * sg2 * s * 0.5 + (d * u2 * s * 0.75 + side * sg2 * sin(u2 * 2.2) * s * (0.25 + open2 * 0.3)).rotated(-sg2 * u2 * 0.9))
				tube(ci, hk, _taper(7, s * 0.14, s * 0.02), c.lightened(0.15))
		"toxin", "spore", "needle", "harpoon", "stinger", "injector":
			var gland: Vector2 = base + d * s * 0.35
			var bl: float = (1.7 if shape in ["needle", "harpoon", "injector"] else 1.1) - anim * 0.25
			if shape == "spore":
				# drei Sporenkapseln auf Stielen
				for k in [-0.45, 0.0, 0.45]:
					var dd: Vector2 = d.rotated(k)
					var stalk := _curve(gland, dd, s * 0.95, 0.0, 5)
					tube(ci, stalk, _taper(5, s * 0.12, s * 0.07), c.darkened(0.15))
					sac(ci, stalk[4] + dd * s * 0.12, s * 0.2, s * 0.16, dd.angle(), c.lightened(0.15))
				sac(ci, gland, s * 0.42, s * 0.36, d.angle(), c)
			else:
				# Drüsensack mit leuchtendem Gift, Düse aus Chitinringen
				var nozzle := _curve(gland, d, s * bl, 0.0, 8)
				var wn: float = 0.12 if shape in ["needle", "injector"] else 0.2
				tube(ci, nozzle, _taper(8, s * wn * 1.5, s * wn, 1.0), c.darkened(0.1))
				for i in [2, 4, 6]:
					var tg4: Vector2 = d.orthogonal()
					ci.draw_line(nozzle[i] + tg4 * s * wn * 1.35, nozzle[i] - tg4 * s * wn * 1.35, Color(c.r * 0.35, c.g * 0.35, c.b * 0.4, 0.7) if style != 2 else Color(c.r * 2, c.g * 2, c.b * 2, 0.7), 1.0, true)
				var gr: float = s * (0.55 if shape in ["toxin", "stinger"] else 0.42)
				sac(ci, gland, gr, gr * 0.85, d.angle(), c)
				# Flüssigkeit im Sack (glüht beim Schuss)
				ci.draw_circle(gland + d * s * 0.05, gr * 0.5, Color(c.r * (1.4 + anim), c.g * (1.4 + anim), c.b * (1.4 + anim), 0.55))
				var tip: Vector2 = nozzle[7]
				match shape:
					"harpoon":
						for sg3 in [-1.0, 1.0]:
							ci.draw_colored_polygon(PackedVector2Array([tip + d * s * 0.45, tip + side * sg3 * s * 0.28 - d * s * 0.05, tip + side * sg3 * s * 0.08]), Color(c.r * 1.3, c.g * 1.3, c.b * 1.3))
					"stinger":
						# Nesselkapsel mit aufgerolltem Faden
						var coil := PackedVector2Array()
						for i in 16:
							coil.append(gland + Vector2.from_angle(i * 0.9 + t * 2.0) * gr * (0.15 + i * 0.03))
						ci.draw_polyline(coil, Color(1.3, 1.2, 1.4, 0.6), 0.8, true)
						ci.draw_arc(tip, s * 0.2, 0, TAU, 12, Color(c.r * 1.6, c.g * 1.6, c.b * 1.6, 0.8), 1.4, true)
					"injector":
						ci.draw_line(tip, tip + d * s * 0.7, Color(1.5, 1.5, 1.5, 0.9), 1.2, true)
					_:
						ci.draw_arc(tip, s * wn * 1.1, 0, TAU, 10, Color(c.r * 1.8, c.g * 1.8, c.b * 1.8, 0.9), 1.4, true)
						ci.draw_circle(tip, s * wn * 0.6, Color(c.r * (1.5 + anim * 2.0), c.g * (1.5 + anim * 2.0), c.b * (1.5 + anim * 2.0), 0.8))
		"flagellum", "twin":
			var nf: int = 2 if shape == "twin" else 1
			for k in nf:
				var off: Vector2 = side * s * (0.22 * (1.0 if k == 0 else -1.0)) if nf == 2 else Vector2.ZERO
				var ph: float = t * 14.0 + k * PI
				var cl2 := _curve(base + off, d, s * 3.1, 0.0, 22, s * 0.5, ph)
				tube(ci, cl2, _taper(22, s * 0.2, s * 0.03, 0.7), c, 0.95)
			# Basalkörper (Motor) an der Membran
			sac(ci, base + d * s * 0.2, s * 0.3, s * 0.26, d.angle(), c.darkened(0.1))
			ci.draw_arc(base + d * s * 0.2, s * 0.18, 0, TAU, 12, Color(c.r * 1.6, c.g * 1.6, c.b * 1.6, 0.7), 1.0, true)
		"cilia":
			# Wimpernreihe entlang der Membran, metachrone Welle
			for k in 9:
				var u3: float = (k - 4) / 4.0
				var root2: Vector2 = base + d * s * 0.3 + side * u3 * s * 0.8
				var beat: float = sin(t * 16.0 - k * 0.8)
				var dd2: Vector2 = d.rotated(u3 * 0.35 + beat * 0.35)
				var hair := _curve(root2, dd2, s * 1.0, beat * 0.25, 6)
				tube(ci, hair, _taper(6, s * 0.06, s * 0.015), c.lightened(0.1), 0.9)
		"jet":
			# Muskeltrichter mit Ringmuskeln, Ausstoß leuchtet
			var funnel := _curve(base, d, s * 1.3, 0.0, 7)
			tube(ci, funnel, _taper(7, s * 0.3, s * 0.55, 1.4), c)
			for i in [2, 4]:
				var wi: float = lerpf(s * 0.3, s * 0.55, pow(i / 6.0, 1.4))
				ci.draw_line(funnel[i] + side * wi, funnel[i] - side * wi, Color(c.r * 0.35, c.g * 0.35, c.b * 0.4, 0.7) if style != 2 else Color(c.r * 2, c.g * 2, c.b * 2, 0.7), 1.2, true)
			ci.draw_colored_polygon(PartDraw.ellipse(funnel[6], s * 0.16, s * 0.5, d.angle(), 14), Color(0.05, 0.02, 0.05, 0.85) if style != 2 else Color(c.r * 0.3, c.g * 0.3, c.b * 0.35, 0.7))
			var fl: float = 0.6 + sin(t * 30.0) * 0.2 + anim
			ci.draw_circle(funnel[6] + d * s * 0.3 * fl, s * 0.25 * fl, Color(0.8, 1.2, 1.6, 0.5))
		"fin":
			# Flossensaum: Strahlen mit Haut dazwischen
			var r: float = sin(t * 5.0) * 0.15
			var tips: Array = []
			for k in 5:
				var u4: float = (k - 2) / 2.0
				tips.append(base + d.rotated(u4 * (0.75 + r)) * s * (1.9 - absf(u4) * 0.4))
			# Haut: Fächer mit eingebuchtetem Saum zwischen den Strahlen, innen dunkler
			var skin := PackedVector2Array([base])
			var sc := PackedColorArray()
			var inner := Color(c.r * 0.45, c.g * 0.45, c.b * 0.5, 0.75) if style != 2 else Color(c.r * 0.4, c.g * 0.4, c.b * 0.45, 0.25)
			var outer := Color(c.r * 1.05, c.g * 1.05, c.b * 1.05, 0.55) if style != 2 else Color(c.r * 1.7, c.g * 1.7, c.b * 1.7, 0.6)
			sc.append(inner)
			for k in tips.size():
				var tp2: Vector2 = tips[k]
				skin.append(tp2)
				sc.append(outer)
				if k < tips.size() - 1:
					var nx: Vector2 = tips[k + 1]
					skin.append(base.lerp((tp2 + nx) * 0.5, 0.82))
					sc.append(outer.lerp(inner, 0.3))
			var fidx := PackedInt32Array()
			for k in skin.size() - 2:
				fidx.append_array([0, k + 1, k + 2])
			RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), fidx, skin, sc)
			var hem := skin.slice(1)
			ci.draw_polyline(hem, Color(c.r * 0.3, c.g * 0.3, c.b * 0.35, 0.6) if style != 2 else Color(c.r * 2.0, c.g * 2.0, c.b * 2.0, 0.7), 1.0, true)
			for tp3 in tips:
				var ray := _curve(base, ((tp3 as Vector2) - base).normalized(), ((tp3 as Vector2) - base).length(), 0.05, 6)
				tube(ci, ray, _taper(6, s * 0.08, s * 0.02), c.lightened(0.1))
		"tentacle":
			var cl3 := PackedVector2Array()
			for i in 16:
				var u5: float = i / 15.0
				cl3.append(base + d * s * (u5 * (3.6 + anim)) + side * sin(u5 * 6.0 - t * 6.0) * s * 0.6 * u5)
			var w3 := _taper(16, s * 0.42, s * 0.06, 0.8)
			tube(ci, cl3, w3, c)
			for i in range(2, 14, 2):
				var tg5: Vector2 = (cl3[i + 1] - cl3[i - 1]).normalized()
				ci.draw_circle(cl3[i] + tg5.orthogonal() * w3[i] * 0.45, w3[i] * 0.28, Color(c.r * 1.3, c.g * 1.2, c.b * 1.2, 0.7))
