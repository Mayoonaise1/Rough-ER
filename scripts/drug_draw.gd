class_name DrugDraw
## Medikamenten-Bosse als fremdartige, leuchtende Mikro-Wesen im Stil der Zellen:
## durchscheinendes "Glas" mit Zelleinschlüssen, HDR-Glühen. Jede Form spielt auf
## Herkunft oder Wirkung an:
## Penicillin    Myzel mit glockenförmigen Sporenträgern (Penicillium-Schimmel)
## Paracetamol   schillernder Manta, der betäubende Wellenringe aussendet
## Ibuprofen     glühende Wurfklinge: Entzündung, die sich selbst zerschneidet
## Aciclovir     segmentierte Schlange mit Sichelkiefer, die DNA-Ketten kappt
## Cortison      Wabenkugel aus Steroid-Platten um einen Hormonkern
## Gezeichnet im lokalen Raum der Zelle (vorne = +x).


static func draw(ci: CanvasItem, d: CellDesign, col: Color, t: float, opts: Dictionary) -> void:
	var e: float = maxf(d.extent(), CellDesign.HEX * 2.2)
	var phase: int = int(opts.get("phase", 0))
	var angry: bool = bool(opts.get("angry", false))
	var hpk: float = float(opts.get("hpk", 1.0))
	if opts.has("shadow"):
		Vis.blob_ellipse(ci, (opts["shadow"] as Vector2) * 1.5, e * 1.7, e * 1.5, Color(0, 0, 0, 0.35))
	# angeschlagen: das Leuchten flackert
	var fk: float = 1.0
	if hpk < 0.4:
		fk = 0.75 + 0.25 * sin(t * 23.0) * sin(t * 7.0)
	match d.drug:
		"penicillin":
			_penicillin(ci, e, col, t, phase, angry, fk)
		"paracetamol":
			_paracetamol(ci, e, col, t, phase, angry, fk)
		"ibuprofen":
			_ibuprofen(ci, e, col, t, phase, angry, fk, opts)
		"aciclovir":
			_aciclovir(ci, e, col, t, phase, angry, fk)
		"cortison":
			_cortison(ci, e, col, t, phase, angry, fk, opts)
	var fl: float = float(opts.get("flash", 0.0))
	if fl > 0.0:
		Vis.blob(ci, Vector2.ZERO, e * 1.8, Color(1.6, 1.6, 1.6, fl * 0.45))


# ------------------------------------------------------------------ Bausteine

static func _centroid(poly: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for q in poly:
		c += q
	return c / maxf(1.0, poly.size())


## Durchscheinende, leuchtende Fläche: dunkler Grund, hellerer Kern, Glühkante.
static func _glass(ci: CanvasItem, poly: PackedVector2Array, col: Color, a: float, fk: float, inner_col: Color = Color(0, 0, 0, 0)) -> void:
	if poly.size() < 3:
		return
	var c := _centroid(poly)
	ci.draw_colored_polygon(poly, Color(col.r * 0.5, col.g * 0.5, col.b * 0.55, a))
	var inner := PackedVector2Array()
	for q in poly:
		inner.append(c + (q - c) * 0.7)
	var ic: Color = col if inner_col.a <= 0.0 else inner_col
	ci.draw_colored_polygon(inner, Color(ic.r, ic.g, ic.b, a * 0.6))
	ci.draw_polyline(PartDraw.closed(poly), Color(col.r, col.g, col.b, 0.22 * fk), 5.0, true)
	ci.draw_polyline(PartDraw.closed(poly), Color(col.r * 1.6 * fk, col.g * 1.6 * fk, col.b * 1.6 * fk, 0.9), 1.6, true)


## kleiner Zelleinschluss
static func _celldot(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(p, r, Color(col.r, col.g, col.b, 0.28))
	ci.draw_arc(p, r, 0, TAU, 12, Color(col.r * 1.4, col.g * 1.4, col.b * 1.4, 0.55), 1.0, true)


## verjüngter Strang entlang einer Linie (für Äste, Schwänze)
static func _limb(pts: PackedVector2Array, w0: float, w1: float) -> PackedVector2Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var dv: Vector2 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var w: float = lerpf(w0, w1, float(i) / float(n - 1))
		left.append(pts[i] + dv.orthogonal() * w)
		right.append(pts[i] - dv.orthogonal() * w)
	right.reverse()
	return left + right


static func _hex(c: Vector2, r: float, rot: float, sx: float = 1.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 6:
		var v := Vector2.from_angle(TAU * i / 6.0) * r
		v.x *= sx
		p.append(c + v.rotated(rot))
	return p


# ------------------------------------------------------------------ Penicillin

static func _penicillin(ci: CanvasItem, e: float, col: Color, t: float, phase: int, angry: bool, fk: float) -> void:
	# Sporenring
	var ring_r: float = e * (2.0 - phase * 0.12 + 0.05 * sin(t * 1.2))
	for k in 32:
		var a: float = k * TAU / 32.0 + t * 0.12
		var tw: float = 0.5 + 0.5 * sin(t * 3.0 + k * 1.3)
		var sp := Vector2.from_angle(a) * ring_r
		Vis.blob(ci, sp, e * 0.09, Color(col.r, col.g, col.b, 0.35 * tw * fk))
		ci.draw_circle(sp, e * 0.025, Color(col.r * 1.8, col.g * 1.8, col.b * 1.5, 0.5 + 0.5 * tw))
	Vis.blob(ci, Vector2.ZERO, e * 2.2, Color(col.r, col.g, col.b, 0.08))
	# Äste mit Gabelung und Sporenglocken
	for k in 7:
		var a0: float = k * TAU / 7.0 + 0.2 + sin(t * 0.6 + k) * 0.05
		var p := Vector2.from_angle(a0) * e * 0.3
		var dv := Vector2.from_angle(a0)
		var main := PackedVector2Array([p])
		for s in 5:
			dv = dv.rotated(sin(k * 2.3 + s) * 0.18)
			p += dv * e * 0.15
			main.append(p)
		_glass(ci, _limb(main, e * 0.11, e * 0.07), col, 0.5, fk)
		for side in [-1.0, 1.0]:
			var bd := dv.rotated(side * (0.45 + 0.08 * sin(t * 0.9 + k)))
			var bp := p
			var br := PackedVector2Array([bp])
			for s in 4:
				bd = bd.rotated(-side * 0.08)
				bp += bd * e * 0.13
				br.append(bp)
			_glass(ci, _limb(br, e * 0.065, e * 0.04), col, 0.5, fk)
			_bell(ci, bp, bd, e, col, t + k + side, fk, angry)
	# Myzel-Zentrum
	var body := PackedVector2Array()
	for i in 40:
		var a: float = TAU * i / 40.0
		body.append(Vector2.from_angle(a) * e * (0.48 + 0.05 * sin(a * 7.0 + t * 1.5)))
	_glass(ci, body, col, 0.6, fk)
	for k in 7:
		_celldot(ci, Vector2.from_angle(k * 2.39996 + t * 0.2) * e * (0.1 + fposmod(k * 0.13, 0.3)), e * 0.08, col.lightened(0.3))
	Vis.blob(ci, Vector2.ZERO, e * 0.35, Color(col.r * 1.8, col.g * 1.8, col.b * 1.5, 0.5 * fk))


## glockenförmiger Sporenträger mit hängenden Sporentropfen
static func _bell(ci: CanvasItem, p: Vector2, dv: Vector2, e: float, col: Color, t: float, fk: float, angry: bool) -> void:
	var sd := dv.orthogonal()
	var w: float = e * 0.22
	var bell := PackedVector2Array()
	for i in 13:
		var u: float = float(i) / 12.0
		var a: float = lerpf(-PI * 0.5, PI * 0.5, u)
		bell.append(p + dv * (cos(a) * w * 0.35 - w * 0.1) + sd * sin(a) * w)
	bell.append(p + dv * w * 0.9 + sd * w * 0.85)
	bell.append(p + dv * w * 0.9 - sd * w * 0.85)
	var bc := col.lerp(Color(0.6, 1.0, 0.4), 0.4)
	Vis.blob(ci, p + dv * w * 0.5, w * 2.2, Color(bc.r, bc.g, bc.b, 0.3 * fk))
	_glass(ci, bell, bc, 0.6, fk)
	for k in 5:
		var off: float = (k - 2) * w * 0.38
		var ln: float = w * (0.6 + 0.25 * sin(t * 2.0 + k)) * (1.4 if angry else 1.0)
		var a0 := p + dv * w * 0.9 + sd * off
		ci.draw_line(a0, a0 + dv * ln, Color(bc.r * 1.5, bc.g * 1.5, bc.b * 1.3, 0.6), 1.2, true)
		ci.draw_circle(a0 + dv * ln, 2.0, Color(bc.r * 2.0, bc.g * 2.0, bc.b * 1.5, 0.9))


# ------------------------------------------------------------------ Paracetamol

static func _paracetamol(ci: CanvasItem, e: float, col: Color, t: float, phase: int, angry: bool, fk: float) -> void:
	var tox := phase >= 2
	var c := col.lerp(Color(0.8, 0.9, 0.35), 0.6) if tox else col
	var c2 := Color(1.0, 0.75, 0.85) if not tox else Color(0.95, 0.9, 0.4)
	# betäubende Wellenringe, gestrichelt, laufen nach außen
	for k in 4:
		var ph: float = fposmod(t * 0.3 + k * 0.25, 1.0)
		var rr: float = e * (0.9 + ph * 1.9)
		var wc := Color(0.4, 0.9, 0.85) if not tox else Color(0.8, 1.0, 0.3)
		for s in 7:
			var a0: float = s * TAU / 7.0 + k * 0.4 + t * 0.1
			ci.draw_arc(Vector2(-e * 0.3, 0), rr, a0, a0 + TAU / 7.0 * 0.7, 16, Color(wc.r, wc.g, wc.b, 0.3 * (1.0 - ph) * fk), 3.0, true)
	# Schwanz
	var tail := PackedVector2Array()
	for k in 14:
		var u: float = k / 13.0
		tail.append(Vector2(-e * 0.4 - u * e * 1.9, sin(t * 2.5 - u * 5.0) * e * 0.18 * u))
	_glass(ci, _limb(tail, e * 0.07, e * 0.01), c, 0.5, fk)
	# Flügel: Manta von oben (Kopf vorne), Spitzen nach hinten gebogen
	var flap: float = sin(t * (1.8 + phase * 0.6))
	var half := [Vector2(0.75, 0.0), Vector2(0.7, -0.16), Vector2(0.5, -0.35), Vector2(0.45, -0.7), Vector2(0.3, -1.1),
		Vector2(0.0, -1.5), Vector2(-0.45, -1.9), Vector2(-0.55, -1.72), Vector2(-0.4, -1.45), Vector2(-0.52, -1.15),
		Vector2(-0.38, -0.85), Vector2(-0.5, -0.55), Vector2(-0.42, -0.3), Vector2(-0.55, -0.08)]
	var body := PackedVector2Array()
	for q in half:
		var v: Vector2 = Vector2(q.x * 1.7, q.y) * e
		var wk: float = clampf(absf(q.y) - 0.3, 0.0, 1.5)
		v.y *= 1.0 + flap * 0.07 * wk
		v.x -= flap * e * 0.06 * wk
		body.append(v)
	for i in range(half.size() - 1, -1, -1):
		var v: Vector2 = body[i]
		if absf(v.y) > 0.01:
			body.append(Vector2(v.x, -v.y))
	Vis.blob(ci, Vector2.ZERO, e * 2.0, Color(c.r, c.g, c.b, 0.1 * fk))
	_glass(ci, body, c, 0.6, fk, c2)
	var sheen := PackedVector2Array()
	for q in body:
		sheen.append(q * 0.45 + Vector2(e * 0.1, 0))
	ci.draw_colored_polygon(sheen, Color(1.0, 0.95, 0.85, 0.18))
	# Adern zu den Flügelspitzen
	for sy in [-1.0, 1.0]:
		for k in 4:
			var tip: Vector2 = Vector2(body[3 + k].x, body[3 + k].y * -sy)
			ci.draw_line(Vector2(e * 0.15, 0), tip * 0.9, Color(c2.r * 1.3, c2.g * 1.3, c2.b * 1.3, 0.3), 1.2, true)
		for k in 6:
			var pp := Vector2(lerpf(0.25, -0.3, k / 5.0) * e, sy * e * (0.45 + k * 0.22))
			_celldot(ci, pp, e * (0.07 - k * 0.006), c2)
	# Rückenleiste
	var ridge := PartDraw.ellipse(Vector2(0.05 * e, 0), e * 0.5, e * 0.13, 0.0, 16)
	_glass(ci, ridge, c2, 0.55, fk)
	Vis.blob(ci, Vector2(e * 0.35, 0), e * 0.3, Color(c2.r * 1.6, c2.g * 1.6, c2.b * 1.6, 0.45 * fk))
	if tox:
		for k in 3:
			var ph: float = fposmod(t * 0.7 + k * 0.33, 1.0)
			Vis.blob(ci, Vector2(-e * 0.5 - ph * e, (k - 1) * e * 0.6), e * 0.12, Color(1.6, 1.7, 0.3, 0.5 * (1.0 - ph)))
	if angry:
		Vis.blob(ci, Vector2(e * 0.45, 0), e * 0.25, Color(1.8, 1.8, 2.0, 0.5))


# ------------------------------------------------------------------ Ibuprofen

static func _ibuprofen(ci: CanvasItem, e: float, col: Color, t: float, phase: int, angry: bool, fk: float, opts: Dictionary = {}) -> void:
	var spin: float = t * (2.2 + phase * 0.9 + (1.5 if angry else 0.0))
	var tele_k: float = float(opts.get("tele_k", 0.0))
	if opts.has("tele_ang"):
		# vor dem Vorstoß richtet sich die erste Sichel mit der Spitze auf das Ziel aus
		spin = lerp_angle(spin, float(opts["tele_ang"]) - 1.25, minf(1.0, tele_k * 3.0))
	var red := col.lerp(Color(0.95, 0.15, 0.15), 0.5)
	var yel := Color(1.0, 0.8, 0.25)
	# Bewegungsschleier hinter den Klingen
	for k in 3:
		var a0: float = spin + k * TAU / 3.0
		for j in 3:
			var rr: float = e * (1.15 + j * 0.25)
			ci.draw_arc(Vector2.ZERO, rr, a0 - 1.4 + j * 0.15, a0 - 0.2, 20, Color(1.0, 0.45 - j * 0.1, 0.3 + j * 0.15, (0.16 - j * 0.04) * fk), 6.0 - j, true)
	Vis.blob(ci, Vector2.ZERO, e * 2.0, Color(1.0, 0.4, 0.15, 0.1 * fk))
	# drei gebogene Klingen
	for k in 3:
		var a0: float = spin + k * TAU / 3.0
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		var mid := PackedVector2Array()
		for i in 16:
			var u: float = i / 15.0
			var cpos := Vector2.from_angle(a0 + u * 1.25) * lerpf(e * 0.35, e * 1.8, u)
			var nxt := Vector2.from_angle(a0 + (u + 0.02) * 1.25) * lerpf(e * 0.35, e * 1.8, u + 0.02)
			var nrm := (nxt - cpos).normalized().orthogonal()
			var w: float = e * 0.38 * pow(1.0 - u, 0.8) * minf(1.0, 0.45 + u * 3.0)
			outer.append(cpos - nrm * w)
			inner.append(cpos + nrm * w * 0.55)
			mid.append(cpos)
		inner.reverse()
		var blade := outer + inner
		_glass(ci, blade, red, 0.6, fk, Color(1.0, 0.55, 0.2))
		if k == 0 and tele_k > 0.0:
			Vis.blob(ci, mid[10], e * 0.9, Color(2.0, 1.2, 0.3, 0.5 * tele_k))
			ci.draw_colored_polygon(blade, Color(2.2, 1.5, 0.5, 0.55 * tele_k))
		ci.draw_polyline(outer.slice(2, 16), Color(2.0 * fk, 1.4 * fk, 0.4, 0.8), 1.8, true)
		# Widerhaken
		var hb: Vector2 = mid[6]
		var hd := Vector2.from_angle(a0 + 0.6 + PI * 0.75)
		var hook := PackedVector2Array([hb + hd.orthogonal() * e * 0.08, hb + hd * e * 0.45, hb - hd.orthogonal() * e * 0.08])
		_glass(ci, hook, red, 0.55, fk)
		for i in range(3, 13, 3):
			_celldot(ci, mid[i], e * 0.09 * (1.0 - i / 16.0), yel)
	# Zahnradkern
	var gear := PackedVector2Array()
	for i in 24:
		var a: float = -spin * 0.5 + TAU * i / 24.0
		gear.append(Vector2.from_angle(a) * e * (0.42 if i % 2 == 0 else 0.34))
	_glass(ci, gear, Color(1.0, 0.45, 0.15), 0.8, fk)
	ci.draw_arc(Vector2.ZERO, e * 0.26, 0, TAU, 28, Color(2.0, 1.2, 0.3, 0.8 * fk), 2.0, true)
	Vis.blob(ci, Vector2.ZERO, e * 0.45, Color(2.0, 1.6, 0.4, 0.6 * fk))
	ci.draw_circle(Vector2.ZERO, e * 0.12, Color(2.4, 2.0, 0.6))


# ------------------------------------------------------------------ Aciclovir

static func _aciclovir(ci: CanvasItem, e: float, col: Color, t: float, phase: int, angry: bool, fk: float) -> void:
	var cyan := Color(0.3, 0.9, 1.0)
	var mag := Color(0.85, 0.35, 1.0)
	# Nachbilder (wie ein verwischter Schweif)
	for g in [2, 1]:
		var pts := _snake(e, t - g * 0.22, phase)
		for i in range(pts.size() - 1, -1, -1):
			var r: float = _seg_r(e, i, pts.size())
			ci.draw_circle(pts[i] - Vector2(g * e * 0.15, 0), r, Color(cyan.r, cyan.g, cyan.b, 0.07 * fk))
			ci.draw_arc(pts[i] - Vector2(g * e * 0.15, 0), r, 0, TAU, 14, Color(cyan.r, cyan.g, cyan.b, 0.18 * fk), 1.2, true)
	var seg := _snake(e, t, phase)
	Vis.blob(ci, seg[0], e * 1.2, Color(col.r, col.g, col.b, 0.12 * fk))
	for i in range(seg.size() - 1, 0, -1):
		var r: float = _seg_r(e, i, seg.size())
		var dv: Vector2 = (seg[i - 1] - seg[i]).normalized()
		var sp := PartDraw.ellipse(seg[i], r * 1.15, r, dv.angle(), 16)
		_glass(ci, sp, col, 0.6, fk, col.lerp(mag, 0.3))
		_celldot(ci, seg[i] + dv.orthogonal() * r * 0.25, r * 0.35, mag if i % 2 == 0 else cyan)
	# Kopf mit Sichelkiefer
	var head: Vector2 = seg[0]
	var hdir: Vector2 = (seg[0] - seg[1]).normalized()
	var open_k: float = 0.35 + 0.15 * sin(t * 4.0) + (0.4 if angry else 0.0)
	for side in [-1.0, 1.0]:
		var jaw := PackedVector2Array()
		var inn := PackedVector2Array()
		for i in 12:
			var u: float = i / 11.0
			var a: float = side * (open_k + 0.1) - side * u * (1.6 + open_k)
			var dvv := hdir.rotated(a)
			var r0: float = e * (0.35 + u * 0.45)
			jaw.append(head + hdir * e * 0.15 + dvv * r0)
			inn.append(head + hdir * e * 0.15 + dvv * (r0 - e * 0.16 * sin(u * PI) - 1.0))
		inn.reverse()
		_glass(ci, jaw + inn, col.lerp(cyan, 0.4), 0.6, fk)
	var hp := PartDraw.ellipse(head, e * 0.42, e * 0.3, hdir.angle(), 18)
	_glass(ci, hp, col, 0.7, fk, col.lerp(mag, 0.25))
	var eye: Vector2 = head + hdir * e * 0.12
	var ec := cyan if phase < 2 else Color(1.0, 0.4, 0.5)
	Vis.blob(ci, eye, e * 0.3, Color(ec.r, ec.g, ec.b, 0.6 * fk))
	ci.draw_circle(eye, e * 0.07, Color(ec.r * 2.2, ec.g * 2.2, ec.b * 2.2))


static func _snake(e: float, t: float, phase: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	var n := 14
	for i in n:
		var u: float = float(i) / float(n - 1)
		p.append(Vector2(e * 0.9 - i * e * 0.27, sin(t * (2.8 + phase * 0.6) - i * 0.62) * e * 0.42 * pow(u, 0.6)))
	return p


static func _seg_r(e: float, i: int, n: int) -> float:
	return e * 0.27 * (1.0 - float(i) / float(n) * 0.65)


# ------------------------------------------------------------------ Cortison

static func _cortison(ci: CanvasItem, e: float, col: Color, t: float, phase: int, angry: bool, fk: float, opts: Dictionary = {}) -> void:
	var beat: float = pow(maxf(0.0, sin(t * (2.0 + phase * 0.7))), 6.0)
	var mag := Color(1.0, 0.25, 0.75)
	# umkreisende Kristalle mit Punktlinien zum Kern
	var orbit: float = e * (1.95 - phase * 0.15)
	for k in 6:
		var a: float = k * TAU / 6.0 + t * 0.25
		var cp := Vector2.from_angle(a) * orbit
		var dir := -cp.normalized()
		for s in 5:
			var dp := cp + dir * (e * 0.3 + s * e * 0.12)
			ci.draw_circle(dp, 1.8, Color(1.8, 1.5, 0.4, 0.6 * fk))
		var cr := _hex(cp, e * 0.24, a + t * 0.6, 0.6)
		Vis.blob(ci, cp, e * 0.4, Color(col.r, col.g, col.b, 0.2 * fk))
		_glass(ci, cr, col, 0.6, fk, col.lightened(0.25))
	# Hormonkern
	Vis.blob(ci, Vector2.ZERO, e * 1.9, Color(col.r, col.g, col.b, 0.1))
	Vis.blob(ci, Vector2.ZERO, e * (0.9 + beat * 0.2), Color(mag.r * 1.4, mag.g * 1.4, mag.b * 1.4, 0.75 * fk))
	for k in 8:
		_celldot(ci, Vector2.from_angle(k * 2.39996 + t * 0.5) * e * (0.08 + fposmod(k * 0.11, 0.3)), e * 0.06, Color(1.3, 0.5, 1.0))
	ci.draw_circle(Vector2.ZERO, e * 0.1, Color(2.4, 1.2, 2.0))
	if bool(opts.get("plates_out", false)):
		# Platten sind ausgeschwärmt: offener, pulsierender Kern
		Vis.blob(ci, Vector2.ZERO, e * (1.1 + beat * 0.3), Color(mag.r * 1.8, mag.g * 1.8, mag.b * 1.8, 0.7 * fk))
		ci.draw_arc(Vector2.ZERO, e * (0.5 + beat * 0.1), 0, TAU, 40, Color(2.2, 0.6, 1.8, 0.8), 2.0, true)
		ci.draw_circle(Vector2.ZERO, e * 0.14, Color(2.6, 1.4, 2.2))
		return
	# Wabenplatten: innerer Ring 6, äußerer Ring 12
	var sw: float = 1.0 + beat * 0.06
	for k in 12:
		var a: float = k * TAU / 12.0 + 0.13
		var c := Vector2.from_angle(a) * e * 1.02 * sw
		_plate(ci, c, e * 0.3, a, col, fk)
	for k in 6:
		var a: float = k * TAU / 6.0
		var c := Vector2.from_angle(a) * e * 0.62 * sw
		_plate(ci, c, e * 0.27, a, col, fk)
	# der Kern leuchtet durch die Öffnung
	Vis.blob(ci, Vector2.ZERO, e * (0.7 + beat * 0.15), Color(mag.r * 1.6, mag.g * 1.6, mag.b * 1.6, 0.55 * fk))
	ci.draw_circle(Vector2.ZERO, e * 0.09, Color(2.4, 1.2, 2.0))


static func _plate(ci: CanvasItem, c: Vector2, r: float, a: float, col: Color, fk: float) -> void:
	var hx := _hex(c, r * 0.94, a + PI / 6.0)
	ci.draw_colored_polygon(hx, Color(col.r * 0.8, col.g * 0.75, col.b * 0.4, 0.45))
	_glass(ci, hx, col, 0.3, fk, col.lightened(0.35))
	var top := _hex(c + Vector2(-r * 0.12, -r * 0.15), r * 0.55, a + PI / 6.0)
	ci.draw_colored_polygon(top, Color(1.3, 1.2, 0.8, 0.18 * fk))
