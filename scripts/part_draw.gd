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


static func blob(ci: CanvasItem, p: Vector2, r: float, c: Color) -> void:
	ci.draw_circle(p, r, c.darkened(0.45))
	ci.draw_circle(p, r * 0.82, c)
	ci.draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.3, Color(1, 1, 1, 0.35))


static func wave_line(ci: CanvasItem, p: Vector2, d: Vector2, length: float, amp: float, t: float, speed: float,
		c: Color, width: float, phase: float = 0.0, offset: Vector2 = Vector2.ZERO) -> void:
	var side := d.orthogonal()
	var pts := PackedVector2Array()
	for i in 12:
		var u: float = i / 11.0
		pts.append(p + offset + d * (length * 0.15 + u * length) + side * sin(u * 7.0 - t * speed + phase) * amp * u)
	ci.draw_polyline(pts, c, width, true)


static func draw_part(ci: CanvasItem, shape: String, p: Vector2, d: Vector2, c: Color, t: float, s: float, anim: float = 0.0) -> void:
	var side := d.orthogonal()
	var w: float = s / 16.0
	match shape:
		"nucleus":
			ci.draw_circle(p, s * 0.95, c.darkened(0.55))
			ci.draw_circle(p, s * 0.8, c.darkened(0.1))
			ci.draw_circle(p + Vector2(s * 0.12, s * 0.1), s * 0.36, glow(c.lightened(0.3), 1.5))
			ci.draw_circle(p + Vector2(-s * 0.3, -s * 0.3), s * 0.2, Color(1, 1, 1, 0.45))
		"flagellum":
			wave_line(ci, p, d, s * 2.8, s * 0.45, t, 14.0, glow(c, 1.4), 3.2 * w)
			ci.draw_circle(p + d * s * 0.3, s * 0.3, c)
		"twin":
			wave_line(ci, p, d, s * 3.0, s * 0.4, t, 16.0, glow(c, 1.4), 2.6 * w, 0.0, side * s * 0.2)
			wave_line(ci, p, d, s * 3.0, s * 0.4, t, 16.0, glow(c, 1.2), 2.6 * w, PI, -side * s * 0.2)
			ci.draw_circle(p + d * s * 0.3, s * 0.36, c)
		"cilia":
			ci.draw_circle(p, s * 0.4, c.darkened(0.2))
			for k in range(-2, 3):
				var a: float = d.angle() + k * 0.38 + sin(t * 18.0 + k) * 0.15
				var u := Vector2.from_angle(a)
				ci.draw_line(p + u * s * 0.35, p + u * s * 1.15, glow(c, 1.3), 1.6 * w, true)
		"pseudopod":
			var stretch: float = 1.0 + sin(t * 3.0) * 0.12
			ci.draw_circle(p + d * s * 0.35, s * 0.6, c.darkened(0.2))
			ci.draw_circle(p + d * s * 0.9 * stretch, s * 0.45, c)
			ci.draw_circle(p + d * s * 1.3 * stretch, s * 0.3, c.lightened(0.2))
		"jet":
			var cone := PackedVector2Array([p + side * s * 0.3, p + d * s * 1.2 + side * s * 0.6,
				p + d * s * 1.2 - side * s * 0.6, p - side * s * 0.3])
			ci.draw_colored_polygon(cone, c.darkened(0.25))
			ci.draw_polyline(closed(cone), c.lightened(0.3), 1.5 * w, true)
			var fl: float = 0.6 + sin(t * 30.0) * 0.2 + anim
			ci.draw_circle(p + d * s * (1.2 + fl * 0.4), s * 0.28 * fl, glow(Color(0.6, 0.9, 1.0), 2.0))
		"fin":
			var r: float = sin(t * 5.0) * 0.15
			var fin := PackedVector2Array([p, p + (d + side * (0.6 + r)).normalized() * s * 1.6,
				p + d * s * 1.9, p + (d - side * (0.6 - r)).normalized() * s * 1.6])
			ci.draw_colored_polygon(fin, with_a(c, 0.55))
			ci.draw_polyline(closed(fin), glow(c, 1.3), 1.2 * w, true)
		"spike", "lance":
			var length: float = 2.6 if shape == "lance" else 1.7
			var width: float = 0.5 if shape == "lance" else 0.36
			var tip := p + d * s * (length + anim * 0.3)
			var tri := PackedVector2Array([p + side * s * width, tip, p - side * s * width])
			ci.draw_colored_polygon(tri, c.darkened(0.15))
			ci.draw_polyline(PackedVector2Array([p + side * s * width, tip, p - side * s * width]), glow(c.lightened(0.3), 1.3), 1.5 * w, true)
			ci.draw_circle(tip, s * 0.08, glow(Color.WHITE, 1.5))
		"mouth":
			var open: float = 0.25 + anim * 0.6 + sin(t * 4.0) * 0.05
			ci.draw_circle(p + d * s * 0.5, s * 0.45, Color(0.15, 0.02, 0.05))
			for sgn in [-1.0, 1.0]:
				var b1: Vector2 = p + side * sgn * s * 0.15
				var b2: Vector2 = p + side * sgn * s * 0.65
				var tip2: Vector2 = p + d * s * 1.35 + side * sgn * s * (0.12 + open * 0.55)
				ci.draw_colored_polygon(PackedVector2Array([b1, tip2, b2]), c)
				ci.draw_line(b1, tip2, glow(c.lightened(0.4), 1.3), 1.3 * w, true)
		"claw":
			for sgn in [-1.0, 1.0]:
				var pts := PackedVector2Array()
				for i in 7:
					var u: float = i / 6.0
					pts.append(p + side * sgn * s * 0.25 + d * s * (0.2 + u * 1.3) + side * sgn * s * sin(u * PI) * (0.45 + anim * 0.3))
				ci.draw_polyline(pts, c, 3.0 * w, true)
				ci.draw_circle(pts[6], s * 0.1, glow(c.lightened(0.4), 1.4))
		"toxin", "spore", "needle", "harpoon", "stinger", "injector":
			ci.draw_circle(p, s * 0.5, c.darkened(0.4))
			var bl: float = 1.0 + (0.6 if shape == "needle" or shape == "harpoon" else 0.0) - anim * 0.25
			var bw: float = 0.18 if shape == "needle" else 0.28
			if shape == "spore":
				for k in [-0.35, 0.0, 0.35]:
					var dd := d.rotated(k)
					ci.draw_line(p, p + dd * s * 1.1, c.darkened(0.1), s * 0.25, true)
					ci.draw_circle(p + dd * s * 1.1, s * 0.16, glow(c, 1.6))
			else:
				var barrel := PackedVector2Array([p + side * s * bw, p + d * s * bl + side * s * bw * 0.7,
					p + d * s * bl - side * s * bw * 0.7, p - side * s * bw])
				ci.draw_colored_polygon(barrel, c.darkened(0.1))
				var muzzle_r: float = s * (0.42 if shape == "toxin" or shape == "stinger" else 0.18)
				ci.draw_circle(p + d * s * bl, muzzle_r, glow(c, 1.5 + anim))
				if shape == "harpoon":
					ci.draw_colored_polygon(PackedVector2Array([p + d * s * (bl + 0.5), p + d * s * bl + side * s * 0.3,
						p + d * s * bl - side * s * 0.3]), glow(c, 1.3))
				if shape == "injector":
					ci.draw_line(p + d * s * bl, p + d * s * (bl + 0.7), glow(Color.WHITE, 1.4), 1.5 * w, true)
			ci.draw_circle(p, s * 0.25, glow(c, 1.2))
		"electro":
			blob(ci, p, s * 0.55, c)
			for k in 3:
				var a: float = t * 3.0 + k * TAU / 3.0
				var pts := PackedVector2Array()
				for i in 5:
					var rr: float = s * (0.3 + i * 0.25)
					pts.append(p + Vector2.from_angle(a + sin(t * 40.0 + i * 2.0 + k) * 0.3) * rr)
				ci.draw_polyline(pts, glow(Color(0.6, 0.85, 1.0), 2.0 + anim), 1.2 * w, true)
		"acid", "magma":
			var pr: float = s * (1.0 + sin(t * 4.0) * 0.12)
			ci.draw_circle(p, pr, with_a(glow(c, 1.4), 0.22))
			blob(ci, p, s * 0.5, c)
			if shape == "magma":
				ci.draw_circle(p, s * 0.32, glow(c, 2.5))
		"wall", "chitin", "mirror":
			var hx := hexagon(p, s * 0.95)
			ci.draw_colored_polygon(hx, c.darkened(0.3))
			ci.draw_colored_polygon(hexagon(p, s * 0.6), c.darkened(0.05) if shape != "mirror" else glow(c, 1.2))
			ci.draw_polyline(closed(hx), c.lightened(0.35), 1.5 * w, true)
			if shape == "mirror":
				var sh: float = fposmod(t * 0.8, 2.0) - 1.0
				ci.draw_line(p + Vector2(-s * 0.5, s * sh * 0.5), p + Vector2(s * 0.5, s * sh * 0.5 - s * 0.3), Color(2, 2, 2, 0.6), 1.5 * w, true)
		"slime", "vacuole":
			ci.draw_circle(p, s * 0.85, with_a(c, 0.35))
			ci.draw_arc(p, s * 0.85, 0.0, TAU, 20, with_a(c.lightened(0.3), 0.8), 1.2 * w, true)
			ci.draw_circle(p + Vector2(-s * 0.3, -s * 0.3), s * 0.18, Color(1, 1, 1, 0.5))
		"mito":
			var ang: float = d.angle()
			ci.draw_colored_polygon(ellipse(p, s * 0.8, s * 0.45, ang), c.darkened(0.3))
			ci.draw_colored_polygon(ellipse(p, s * 0.65, s * 0.32, ang), c)
			var pts2 := PackedVector2Array()
			for i in 9:
				var u: float = i / 8.0 - 0.5
				pts2.append(p + d * u * s * 1.1 + side * sin(u * 18.0 + t * 2.0) * s * 0.18)
			ci.draw_polyline(pts2, glow(c.lightened(0.5), 1.5), 1.0 * w, true)
		"chloro":
			ci.draw_colored_polygon(ellipse(p, s * 0.75, s * 0.5, d.angle()), c.darkened(0.35))
			for k in 3:
				ci.draw_circle(p + d * (k - 1) * s * 0.35, s * 0.18, glow(c, 1.4))
		"ribosome":
			for k in 4:
				ci.draw_circle(p + Vector2.from_angle(k * TAU / 4.0 + t) * s * 0.35, s * 0.2, glow(c, 1.2))
		"lyso":
			blob(ci, p, s * 0.55, c)
			for k in 4:
				ci.draw_circle(p + Vector2.from_angle(k * 1.7 + t * 0.5) * s * 0.25, s * 0.08, Color(1, 1, 1, 0.7))
		"eye":
			ci.draw_circle(p, s * 0.6, Color(0.95, 0.95, 1.0))
			ci.draw_circle(p + d * s * 0.22, s * 0.32, Color(0.05, 0.02, 0.1))
			ci.draw_circle(p + d * s * 0.22, s * 0.14, glow(c, 2.2))
		"golgi":
			for k in 3:
				ci.draw_arc(p - d * s * (k * 0.25 - 0.3), s * (0.5 - k * 0.08), d.angle() - 1.1, d.angle() + 1.1, 10, glow(c, 1.2), 2.2 * w, true)
		"mitosis":
			var sp: float = 0.2 + sin(t * 2.0) * 0.12
			ci.draw_circle(p + side * s * sp, s * 0.42, with_a(c, 0.8))
			ci.draw_circle(p - side * s * sp, s * 0.42, with_a(c.lightened(0.2), 0.8))
			ci.draw_circle(p, s * 0.15, glow(c, 2.0))
		"plasmid":
			ci.draw_arc(p, s * 0.5, t, t + TAU * 0.85, 16, glow(c, 1.5), 2.0 * w, true)
		"peroxi":
			blob(ci, p, s * 0.5, c)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 0.3), p + Vector2(s * 0.2, 0), p + Vector2(0, s * 0.3), p + Vector2(-s * 0.2, 0)]), glow(c, 2.0))
		"tentacle":
			var pts3 := PackedVector2Array()
			for i in 14:
				var u: float = i / 13.0
				pts3.append(p + d * s * (0.2 + u * (3.6 + anim)) + side * sin(u * 6.0 - t * 6.0) * s * 0.6 * u)
			for i in 13:
				ci.draw_line(pts3[i], pts3[i + 1], glow(c, 1.0 + i * 0.05), (4.0 - i * 0.25) * w * 1.3, true)
		"cryo":
			for k in 6:
				var u := Vector2.from_angle(k * TAU / 6.0 + t * 0.4)
				ci.draw_colored_polygon(PackedVector2Array([p + u.orthogonal() * s * 0.15, p + u * s * 1.1, p - u.orthogonal() * s * 0.15]), glow(c, 1.4))
			ci.draw_circle(p, s * 0.3, glow(Color.WHITE, 1.5))
		"crown":
			blob(ci, p, s * 0.45, c)
			for k in 5:
				var u := Vector2.from_angle(k * TAU / 5.0 - t)
				ci.draw_colored_polygon(PackedVector2Array([p + u.rotated(0.3) * s * 0.4, p + u * s * 1.0, p + u.rotated(-0.3) * s * 0.4]), glow(c, 1.6))
		"genesis":
			ci.draw_circle(p, s * 0.6, glow(c, 1.5))
			for k in 3:
				ci.draw_arc(p, s * (0.75 + k * 0.18), t * (1.0 + k), t * (1.0 + k) + PI, 14, glow(Color(1.0, 0.8, 0.4), 2.0), 1.4 * w, true)
		"endospore":
			ci.draw_colored_polygon(ellipse(p, s * 0.75, s * 0.5, d.angle()), c.darkened(0.45))
			ci.draw_colored_polygon(ellipse(p, s * 0.5, s * 0.3, d.angle()), c)
			ci.draw_circle(p, s * 0.16, glow(c, 1.8))
		"efflux":
			ci.draw_circle(p, s * 0.5, c.darkened(0.35))
			for k in 3:
				var u := Vector2.from_angle(t * 2.0 + k * TAU / 3.0)
				ci.draw_line(p + u * s * 0.15, p + u * s * 0.55, glow(c, 1.4), 2.0 * w, true)
			ci.draw_circle(p, s * 0.15, glow(c, 1.8))
		"ecto":
			var pr2: float = 1.0 + sin(t * 2.0) * 0.08
			ci.draw_circle(p, s * 0.9 * pr2, with_a(c, 0.35))
			ci.draw_circle(p, s * 0.55 * pr2, with_a(c.lightened(0.2), 0.55))
		"virion":
			ci.draw_line(p, p + d * s * 0.9, c.darkened(0.2), s * 0.22, true)
			var vp := p + d * s * 1.05
			ci.draw_colored_polygon(hexagon(vp, s * 0.42), c.darkened(0.15))
			ci.draw_polyline(closed(hexagon(vp, s * 0.42)), glow(c, 1.5 + anim), 1.3 * w, true)
			ci.draw_circle(vp, s * 0.14, glow(Color.WHITE, 1.4))
		"spikeprot":
			var tip3 := p + d * s * (1.4 + anim * 0.3)
			ci.draw_line(p, tip3, c.darkened(0.1), s * 0.18, true)
			ci.draw_circle(tip3, s * 0.3, glow(c, 1.4))
			ci.draw_circle(tip3, s * 0.12, glow(Color.WHITE, 1.6))
		"capsomer":
			ci.draw_colored_polygon(hexagon(p, s * 0.7), c.darkened(0.3))
			ci.draw_colored_polygon(hexagon(p, s * 0.4), glow(c, 1.1))
			ci.draw_polyline(closed(hexagon(p, s * 0.7)), c.lightened(0.4), 1.2 * w, true)
		"rtase":
			for k in 7:
				var u2: float = (k / 6.0 - 0.5) * s * 1.1
				var x2: float = sin(t * 4.0 + k * 0.9) * s * 0.3
				ci.draw_circle(p + d * u2 + d.orthogonal() * x2, s * 0.1, glow(c, 1.5))
				ci.draw_circle(p + d * u2 - d.orthogonal() * x2, s * 0.1, glow(c.lightened(0.3), 1.3))
		"zyto":
			for k in 3:
				var u := Vector2.from_angle(k * PI / 3.0 + 0.3)
				ci.draw_line(p - u * s * 0.75, p + u * s * 0.75, with_a(glow(c, 1.3), 0.8), 1.4 * w, true)
			ci.draw_circle(p, s * 0.16, glow(c, 1.6))
		"schubgeissel", "sichelkiefer", "widerhakendorn", "sporentrichter", "faltenkraftwerk", "pulsvakuole":
			_atlas_part(ci, shape, p, d, c, t, s, anim)
		_:
			blob(ci, p, s * 0.55, c)


## Bauteile aus dem Designpaket (R = 0,3 Hexfelder, wie der Kernradius im Atlas)
static func _atlas_part(ci: CanvasItem, shape: String, p: Vector2, d: Vector2, c: Color, t: float, s: float, anim: float) -> void:
	var side := d.orthogonal()
	var R: float = s * 0.34
	var p0: Vector2 = p
	if shape in ["schubgeissel", "sichelkiefer", "widerhakendorn", "sporentrichter"]:
		p = p + d * s * 0.45  # Ansatz an der Membran, nicht in der Hexmitte
	var edge: Color = c.lightened(0.55)
	var fill := Color(c.r * 0.42, c.g * 0.42, c.b * 0.45, 0.85)
	match shape:
		"schubgeissel":
			# S-Linie 9R, Wurzel fest, Welle läuft zum freien Ende; beim Sprint zwei kräftige Wellen
			var amp: float = R * (1.2 + anim * 0.6)
			var pts := PackedVector2Array()
			for i in 25:
				var u: float = i / 24.0
				var ph: float = u * TAU * (1.0 + anim) - t * (7.0 + anim * 14.0)
				pts.append(p + d * u * R * 9.0 * (1.0 - anim * 0.08) + side * sin(ph) * amp * u)
			ci.draw_polyline(pts, Color(c.r, c.g, c.b, 0.75), R * 0.45, true)
			ci.draw_polyline(pts, glow(edge, 1.3), R * 0.14, true)
			ci.draw_circle(p, R * 0.6, fill)
			ci.draw_arc(p, R * 0.6, 0, TAU, 14, glow(edge, 1.2), 1.2, true)
		"sichelkiefer":
			# zwei Sicheln an einem gemeinsamen Gelenk; Angriff = zu, kurz halten, wieder auf
			var joint: Vector2 = p + d * R * 0.3
			var open: float = 0.12 + sin(t * 3.0) * 0.03 - anim * 0.42
			var L: float = R * 6.4
			for sg in [-1.0, 1.0]:
				var cl := PackedVector2Array()
				for i in 13:
					var u: float = i / 12.0
					cl.append(joint + (d * u * L + side * sg * L * 0.36 * sin(u * PI * 0.88)).rotated(-sg * open))
				var left := PackedVector2Array()
				var right := PackedVector2Array()
				for i in 13:
					var u: float = i / 12.0
					var dv: Vector2 = (cl[mini(i + 1, 12)] - cl[maxi(i - 1, 0)]).normalized()
					var ww: float = R * 0.55 * sin(minf(u * 1.7, 1.0) * PI * 0.5) * (1.0 - u) + R * 0.08
					left.append(cl[i] + dv.orthogonal() * ww)
					right.append(cl[i] - dv.orthogonal() * ww)
				right.reverse()
				var poly := left + right
				ci.draw_colored_polygon(poly, fill)
				ci.draw_polyline(closed(poly), glow(edge, 1.2 + anim * 0.6), 1.3, true)
				ci.draw_polyline(cl.slice(3, 12), glow(c.lightened(0.7), 1.3 + anim), 1.0, true)
			ci.draw_circle(joint, R * 0.55, fill)
			ci.draw_arc(joint, R * 0.55, 0, TAU, 14, glow(edge, 1.4), 1.4, true)
		"widerhakendorn":
			# gerader Schaft mit Hauptspitze und je zwei rückwärts gerichteten Haken; Angriff = Vorschnellen
			var push: float = R * 3.0 * anim
			var base: Vector2 = p + d * push
			var L: float = R * 8.4
			var hw: float = R * 0.32
			var poly := PackedVector2Array([base + side * hw])
			for k in [0.45, 0.72]:
				var hb: Vector2 = base + d * L * k
				poly.append(hb + side * hw)
				poly.append(hb - d * R * 1.0 + side * R * 1.4)
				poly.append(hb + d * R * 0.35 + side * hw)
			poly.append(base + d * L)
			for k in [0.72, 0.45]:
				var hb2: Vector2 = base + d * L * k
				poly.append(hb2 + d * R * 0.35 - side * hw)
				poly.append(hb2 - d * R * 1.0 - side * R * 1.4)
				poly.append(hb2 - side * hw)
			poly.append(base - side * hw)
			ci.draw_colored_polygon(poly, fill)
			ci.draw_polyline(closed(poly), glow(edge, 1.2 + anim * 0.8), 1.2, true)
			ci.draw_line(base + d * R * 0.5, base + d * L * 0.95, glow(Color("ffe2b8"), 1.3 + anim), 1.0, true)
			ci.draw_circle(p, R * 0.7, Color(c.r * 0.3, c.g * 0.3, c.b * 0.35, 0.9))
			ci.draw_line(p0, p, Color(c.r * 0.5, c.g * 0.5, c.b * 0.55, 0.9), R * 0.6, true)
		"sporentrichter":
			# enger Hals, aufgefächerter Trichter mit konkaver Lippe, drei Sporen wandern zur Lippe
			var L: float = R * 5.7
			var poly := PackedVector2Array()
			for i in 9:
				var u: float = i / 8.0
				poly.append(p + d * u * L + side * lerpf(R * 0.6, R * 2.5, u * u))
			for i in 9:
				var u: float = 1.0 - i / 8.0 * 2.0
				poly.append(p + d * (L - R * 0.9 * (1.0 - u * u)) + side * u * R * 2.5)
			for i in range(8, -1, -1):
				var u: float = i / 8.0
				poly.append(p + d * u * L - side * lerpf(R * 0.6, R * 2.5, u * u))
			ci.draw_colored_polygon(poly, fill)
			ci.draw_polyline(closed(poly), glow(edge, 1.2 + anim * 0.6), 1.2, true)
			for k in 3:
				var pos: float = lerpf(0.25 + k * 0.12, 0.85, clampf(anim * 1.5, 0.0, 1.0))
				var off: float = (k - 1) * R * lerpf(0.35, 1.3, pos)
				ci.draw_circle(p + d * L * pos + side * off, R * 0.42, glow(Color("f7dcff"), 1.2 + anim * 0.8))
		"faltenkraftwerk":
			# Kapsel 6,6R × 3,5R mit fünf Falten; helle Falten = Sprint-Ladung
			var ang: float = d.angle() + PI * 0.5
			var ax := Vector2.from_angle(ang)
			var cap := ellipse(p, R * 3.3, R * 1.75, ang, 22)
			ci.draw_colored_polygon(cap, Color(c.r * 0.45, c.g * 0.35, c.b * 0.25, 0.9))
			ci.draw_colored_polygon(ellipse(p + Vector2(-R * 0.2, -R * 0.2), R * 2.6, R * 1.2, ang, 18), Color(c.r, c.g * 0.85, c.b * 0.55, 0.35))
			ci.draw_polyline(closed(cap), glow(edge, 1.1), 1.2, true)
			var lit: int = int(floor(clampf(anim, 0.0, 1.0) * 5.0 + 0.001))
			for k in 5:
				var fx: Vector2 = p + ax * R * (k - 2) * 1.15
				var fh: float = R * (1.2 - absf(k - 2) * 0.18)
				var on: bool = k < lit
				ci.draw_line(fx - ax.orthogonal() * fh, fx + ax.orthogonal() * fh,
					glow(Color("fff2b3"), 1.8) if on else Color(c.r * 0.22, c.g * 0.16, c.b * 0.12, 1.0), 1.6 if on else 1.1, true)
		"pulsvakuole":
			# Blase 2,3R, Druckring 1,6R pulsiert; nach dem Stoß zieht er sich zusammen
			var ring_r: float = R * (1.6 + sin(t * TAU / 1.4) * 0.12) * (1.0 - anim * 0.6)
			ci.draw_circle(p, R * 2.3, Color(c.r * 0.35, c.g * 0.4, c.b * 0.42, 0.55))
			ci.draw_arc(p, R * 2.3, 0, TAU, 24, glow(edge, 1.1), 1.3, true)
			ci.draw_arc(p, ring_r, 0, TAU, 20, glow(c, 1.3 + anim), 1.2, true)
			ci.draw_circle(p + Vector2(-R * 0.9, R * 0.6), R * 0.3, Color(c.r, c.g, c.b, 0.5))
			ci.draw_circle(p + Vector2(R * 0.8, -R * 0.9), R * 0.22, Color(c.r, c.g, c.b, 0.5))
			ci.draw_circle(p, R * 0.6, glow(Color("e7fff6"), 1.4 + anim))


## Phagenkopf: dichte Dreiecksfacetten, Kragen vorn, aufgewickelte DNA im Inneren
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


## Organelle im Level-Look: weicher Leuchtfleck statt hartem Symbol, Form nur angedeutet
static func _organic_organelle(ci: CanvasItem, def: Dictionary, pos: Vector2, d: Vector2, pc: Color, col: Color, t: float, s: float, an: float, i: int) -> void:
	var pulse: float = 0.85 + 0.15 * sin(t * 2.0 + i * 1.7)
	if def["cat"] == "core":
		Vis.blob(ci, pos, s * 1.9, Color(col.r * 0.5, col.g * 0.55, col.b * 0.6, 0.55))
		ci.draw_circle(pos, s * 0.78, Color(col.r * 0.55, col.g * 0.6, col.b * 0.62, 0.55))
		ci.draw_arc(pos, s * 0.78, 0, TAU, 32, Color(col.r * 1.3, col.g * 1.3, col.b * 1.3, 0.35), 1.5, true)
		Vis.blob(ci, pos + Vector2(s * 0.12, s * 0.08), s * 0.7, Color(1.4, 1.5, 1.1, 0.5 * pulse))
		ci.draw_circle(pos + Vector2(s * 0.12, s * 0.08), s * 0.16, Color(1.6, 1.7, 1.3, 0.9))
		return
	var oc := _tone(pc, col, 0.45)
	if def["shape"] == "faltenkraftwerk" or def["cat"] == "weapon":
		# Ladeanzeige und Waffenorgane bleiben lesbar
		draw_part(ci, def["shape"], pos, d, oc, t, s, an)
		return
	var ang: float = d.angle() + sin(t * 0.7 + i) * 0.2
	var elong: float = 1.6 if def["shape"] in ["mito", "chloro", "golgi", "secretor", "symbiont"] else 1.0
	var fire: float = 1.0 + an * 0.8
	Vis.blob_ellipse(ci, pos, s * 0.95 * elong, s * 0.95, Color(oc.r, oc.g, oc.b, 0.45 * pulse))
	ci.draw_colored_polygon(ellipse(pos, s * 0.36 * elong, s * 0.3, ang, 14), Color(oc.r * 0.9, oc.g * 0.9, oc.b * 0.9, 0.35))
	Vis.blob(ci, pos, s * 0.45, Color(oc.r * 1.8 * fire, oc.g * 1.8 * fire, oc.b * 1.8 * fire, 0.55 * pulse))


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
	var widx := {}
	var wi := 0
	for w in d.get_stats()["weapons"]:
		widx[int(w.get("part", -1))] = wi
		wi += 1
	# 1) Anhänge (unter der Membran)
	for i in d.parts.size():
		var p: Dictionary = d.parts[i]
		var def: Dictionary = PartDB.PARTS[p["inst"]["id"]]
		var hj := bool(p.get("hijack", false))
		if not is_appendage(def["cat"], def["shape"]) or (bool(p.get("broken", false)) and not hj):
			continue
		var an: float = float(anims[widx[i]]) if widx.has(i) and widx[i] < anims.size() else 0.0
		var ac: Color = def["col"] if d.is_active(i) else (def["col"] as Color).darkened(0.55)
		if hj:
			ac = (def["col"] as Color).lerp(Color(0.8, 0.3, 1.0), 0.75).darkened(0.2 + sin(t * 8.0) * 0.15)
		elif organic:
			ac = _tone(ac, col, 0.5)
		var apos := CellDesign.hex_to_px(int(p["q"]), int(p["r"]))
		var adir := CellDesign.dir_vec(int(p["rot"]))
		if PartArt.handles(def["shape"]):
			# überarbeitete Teile: Ansatz genau an der Membran
			PartArt.draw(ci, def["shape"], PartArt.anchor(pts, apos, adir), adir, ac, t, s, an)
			continue
		if shader and def["shape"] == "pseudopod":
			# Scheinfüßchen als ausfließender Plasmalappen
			var stretch: float = 1.0 + sin(t * 3.0 + i) * 0.12
			var lobe := PackedVector2Array()
			for k in 16:
				var la: float = TAU * k / 16.0
				var lx: float = cos(la) * s * 0.95 * stretch
				lobe.append(Vector2(lx * (1.15 if lx > 0.0 else 1.0), sin(la) * s * 0.5 * (1.0 - 0.25 * maxf(cos(la), 0.0))))
			CellBody.body(ci, lobe, col.lerp(ac, 0.3), d.get_instance_id() % 197 + i, apos + adir * s * 0.75 * stretch, adir.angle())
			continue
		draw_part(ci, def["shape"], apos, adir, ac, t, s, an)
		if shader:
			continue
		if organic:
			# weicher Ansatz: der Anhang wächst aus der Membran
			Vis.blob(ci, apos + adir * s * 0.3, s * 1.1, Color(col.r * 0.8, col.g * 0.8, col.b * 0.8, 0.4))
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
			for k in 14:
				var ga: float = k * 2.39996 + t * 0.35 * float(k % 3 - 1)
				var gr: float = ext0 * 0.2 + fposmod(k * 37.0, ext0 * 0.6)
				ci.draw_circle(Vector2.from_angle(ga) * gr, 1.6, Color(col.r * 1.3, col.g * 1.3, col.b * 1.3, 0.45))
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
		if not d.is_active(i):
			pc = pc.darkened(0.55)
		if shader and organic:
			_shader_organelle(ci, def, CellDesign.hex_to_px(int(p["q"]), int(p["r"])), CellDesign.dir_vec(int(p["rot"])), pc, col, t, s, an, i)
			continue
		if organic:
			_organic_organelle(ci, def, CellDesign.hex_to_px(int(p["q"]), int(p["r"])), CellDesign.dir_vec(int(p["rot"])), pc, col, t, s, an, i)
			continue
		draw_part(ci, def["shape"], CellDesign.hex_to_px(int(p["q"]), int(p["r"])), CellDesign.dir_vec(int(p["rot"])),
			pc, t, s, an)


## Organelle im Shader-Look: Zellkern als großes, gemasertes Bläschen, Organellen als kleine Perlen
static func _shader_organelle(ci: CanvasItem, def: Dictionary, pos: Vector2, d: Vector2, pc: Color, col: Color, t: float, s: float, an: float, i: int) -> void:
	if PartArt.handles(def["shape"]):
		PartArt.draw(ci, def["shape"], pos, d, _tone(pc, col, 0.35), t, s, an)
		return
	if def["cat"] == "core":
		var nc: Color = col.lerp(Color(0.62, 0.45, 1.0), 0.55)
		CellBody.nucleus(ci, pos, s * 0.85, s * 0.74, t * 0.15 + i, nc, 60 + i)
		return
	var oc := _tone(pc, col, 0.35)
	if def["shape"] == "faltenkraftwerk" or def["cat"] == "weapon":
		draw_part(ci, def["shape"], pos, d, oc, t, s, an)
		return
	var ang: float = d.angle() + sin(t * 0.7 + i) * 0.2
	var elong: float = 1.6 if def["shape"] in ["mito", "chloro", "golgi", "secretor", "symbiont"] else 1.0
	var fire: float = 1.0 + an * 0.8
	CellBody.nucleus(ci, pos, s * 0.42 * elong, s * 0.36, ang, Color(oc.r * fire, oc.g * fire, oc.b * fire), 80 + i)
