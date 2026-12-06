class_name FormDraw
extends RefCounted
## Grafik der Gegner aus dem Designpaket. Gezeichnet wird im lokalen Raum der Zelle,
## +x ist vorn. R ist die Grundlänge aus dem Atlas (halbe Körperbreite beim Gleiter,
## Radius ohne Stacheln bei der Zyste, Radius des Kopfsegments beim Wurm).
## Stil: glasig, doppelte Membrankante, Nachbilder nur an bewegten Teilen.

const PAL := {
	"zangengleiter": [Color("775032"), Color("ffc47f"), Color("ed9660"), Color("fff2b3")],
	"doppel_innen": [Color("7b3044"), Color("ff8993"), Color("e0606c"), Color("ffd0d4")],
	"stachelzyste": [Color("644180"), Color("e3b6ff"), Color("ae73ef"), Color("f7dcff")],
	"kronenzyste": [Color("713856"), Color("ff9bc8"), Color("f765a4"), Color("ffe3ef")],
	"perlenschnur": [Color("304f7b"), Color("9acdff"), Color("609cf1"), Color("c7fff6")],
}


## Grundlänge R im lokalen Raum, aus der Ausdehnung des Bauplans (passt zur Trefferfläche)
static func unit(d: CellDesign) -> float:
	var e := d.extent()
	match d.form:
		"zangengleiter":
			return e / 1.6
		"stachelzyste":
			return e * 0.95
		_:
			return e * 0.9


static func draw(ci: CanvasItem, d: CellDesign, t: float, opts: Dictionary) -> void:
	var r := unit(d)
	var elite: bool = opts.get("elite", false)
	Vis.blob_ellipse(ci, Vector2(r * 0.25, r * 0.4).rotated(-float(opts.get("rot", 0.0))), r * 2.0, r * 1.6, Color(0, 0, 0, 0.35))
	match d.form:
		"zangengleiter":
			_glider(ci, r, t, opts, elite)
		"stachelzyste":
			_cyst(ci, r, t, opts, elite)
		"perlenschnur":
			_worm(ci, r, t, opts, elite)
	var fl: float = float(opts.get("flash", 0.0))
	if fl > 0.0:
		Vis.blob(ci, Vector2.ZERO, r * 2.2, Color(2.0, 2.0, 2.0, fl * 0.5))


# ------------------------------------------------------------------ Bausteine

static func _hdr(c: Color, k: float, a: float = 1.0) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, a)


## glasiger Körper: dunkler Saum, hellere Mitte, doppelte Membrankante
static func _glass(ci: CanvasItem, poly: PackedVector2Array, pal: Array, glow_k: float = 1.0) -> void:
	if poly.size() < 3:
		return
	var c := Vector2.ZERO
	for q in poly:
		c += q
	c /= poly.size()
	var fill: Color = pal[0]
	var edge: Color = pal[1]
	if CellBody.uses(ci) and _star_shaped(poly, c):
		# Zell-Shader: durchscheinendes Plasma statt flacher Füllung, feine Membrankante
		var rel := PackedVector2Array()
		for q in poly:
			rel.append(q - c)
		var mid: Color = pal[2]
		CellBody.body(ci, rel, Color(mid.r, mid.g, mid.b, 1.0), poly.size() * 7, c)
		ci.draw_polyline(PartDraw.closed(poly), _hdr(edge, 1.1 * glow_k, 0.4), 1.2, true)
		return
	ci.draw_colored_polygon(poly, Color(fill.r, fill.g, fill.b, 0.82))
	var inner := PackedVector2Array()
	for q in poly:
		inner.append(c + (q - c) * 0.72 + Vector2(-1, -1.5))
	ci.draw_colored_polygon(inner, _hdr(fill, 1.45, 0.45))
	var inner2 := PackedVector2Array()
	for q in poly:
		inner2.append(c + (q - c) * 0.86)
	ci.draw_polyline(PartDraw.closed(inner2), _hdr(edge, 0.9, 0.35), 1.0, true)
	ci.draw_polyline(PartDraw.closed(poly), _hdr(pal[2], 1.0, 0.25 * glow_k), 6.0, true)
	ci.draw_polyline(PartDraw.closed(poly), _hdr(edge, 1.25 * glow_k, 0.95), 1.6, true)


## Liegt jeder Umrisspunkt in gleicher Drehrichtung um c? Nur dann taugt der Fächer des Zell-Shaders.
static func _star_shaped(poly: PackedVector2Array, c: Vector2) -> bool:
	var sgn := 0.0
	for i in poly.size():
		var cr: float = (poly[i] - c).cross(poly[(i + 1) % poly.size()] - c)
		if absf(cr) < 0.0001:
			continue
		if sgn == 0.0:
			sgn = signf(cr)
		elif signf(cr) != sgn:
			return false
	return true


static func _glass_circle(ci: CanvasItem, p: Vector2, rad: float, pal: Array, glow_k: float = 1.0) -> void:
	_glass(ci, PartDraw.ellipse(p, rad, rad, 0.0, maxi(12, int(rad * 0.9))), pal, glow_k)


static func _dot(ci: CanvasItem, p: Vector2, rad: float, col: Color, a: float = 0.6) -> void:
	ci.draw_circle(p, rad, Color(col.r, col.g, col.b, a * 0.45))
	ci.draw_arc(p, rad, 0, TAU, 10, _hdr(col, 1.3, a), 1.0, true)


# ------------------------------------------------------------------ Zangengleiter / Doppelkiefer

## Öffnungswinkel der Zangen je Zustand (positiv = gespreizt)
static func _jaw_open(opts: Dictionary, t: float, inner: bool, elite: bool) -> float:
	var st: String = opts.get("state", "")
	var k: float = float(opts.get("k", 0.0))
	var s: float = float(opts.get("st_t", 0.0))
	var rest: float = 0.04 + 0.04 * sin(t * 3.0 + (1.0 if inner else 0.0))
	var shut: float = -0.42 if inner else -0.36
	match st:
		"tele":
			return lerpf(rest, 0.5 if not inner else 0.4, ease(k, 0.6))
		"act":
			var t0: float = 0.28 if inner else 0.0
			var wide: float = 0.4 if inner else 0.5
			if s < t0:
				return lerpf(wide, wide + 0.12, s / maxf(t0, 0.01))
			s -= t0
			if s < 0.09:
				return lerpf(wide + (0.12 if inner else 0.0), shut, s / 0.09)
			if s < 0.25:
				return shut
			return lerpf(shut, rest, clampf((s - 0.25) / 0.22, 0.0, 1.0))
	return rest


static func _sickle(ci: CanvasItem, joint: Vector2, sg: float, open: float, length: float, width: float, pal: Array, glow_k: float, ghost: float) -> void:
	# Sichel: weiter Bogen nach außen, Spitze krümmt sich zur Achse zurück
	var pts := PackedVector2Array()
	for i in 15:
		var u: float = i / 14.0
		var y: float = length * 0.42 * sin(u * PI * 0.86)
		pts.append(joint + Vector2(u * length, sg * y).rotated(sg * open))
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 15:
		var u: float = i / 14.0
		var dv: Vector2 = (pts[mini(i + 1, 14)] - pts[maxi(i - 1, 0)]).normalized()
		var w: float = width * (0.45 + 0.9 * sin(minf(u * 1.6, 1.0) * PI * 0.5)) * (1.0 - u)
		left.append(pts[i] + dv.orthogonal() * w * 0.5)
		right.append(pts[i] - dv.orthogonal() * w * 0.5)
	right.reverse()
	var poly := left + right
	if ghost > 0.0:
		ci.draw_colored_polygon(poly, _hdr(pal[2], 1.2, ghost))
		return
	_glass(ci, poly, pal, glow_k)
	ci.draw_polyline(pts.slice(2, 14), _hdr(pal[3], 1.2 * glow_k, 0.45), 1.0, true)


static func _glider(ci: CanvasItem, r: float, t: float, opts: Dictionary, elite: bool) -> void:
	var pal: Array = PAL["zangengleiter"]
	var st: String = opts.get("state", "")
	var k: float = float(opts.get("k", 0.0))
	var s: float = float(opts.get("st_t", 0.0))
	var glow_k: float = 1.0 + (k * 0.9 if st == "tele" else 0.0)
	var joint := Vector2(1.3 * r, 0)
	var body_c := Vector2(-0.3 * r, 0)
	# Nachbilder des Körpers beim Gleiten
	var spd: float = clampf(float(opts.get("speed", 0.0)) / 220.0, 0.0, 1.0)
	for g in 3:
		var off: float = (g + 1) * 0.22 * r * (0.4 + spd)
		ci.draw_colored_polygon(PartDraw.ellipse(body_c - Vector2(off, 0), 1.6 * r, 1.0 * r, 0.0, 26), _hdr(pal[2], 0.9, 0.08 - g * 0.02))
	# Zangen: Außenpaar 2,5R (Elite 3R), Elite mit innerem Paar 1,7R
	var outer_len: float = r * (3.0 if elite else 2.5)
	var op: float = _jaw_open(opts, t, false, elite)
	for sg in [-1.0, 1.0]:
		if st == "act" and s < 0.14:
			_sickle(ci, joint, sg, _jaw_open({"state": "tele", "k": 1.0}, t, false, elite), outer_len, r * 0.42, pal, 1.0, 0.18)
		_sickle(ci, joint, sg, op, outer_len, r * 0.42, pal, glow_k, 0.0)
	if elite:
		var ip: Array = PAL["doppel_innen"]
		var op2: float = _jaw_open(opts, t, true, elite)
		for sg in [-1.0, 1.0]:
			if st == "act" and s > 0.28 and s < 0.42:
				_sickle(ci, joint, sg, 0.7, r * 1.7, r * 0.32, ip, 1.0, 0.18)
			_sickle(ci, joint, sg, op2, r * 1.7, r * 0.32, ip, glow_k, 0.0)
	# Körper: Oval 3,2R × 2R
	_glass(ci, PartDraw.ellipse(body_c, 1.6 * r, 1.0 * r, 0.0, 34), pal, glow_k)
	for v in [Vector2(-0.95, -0.5), Vector2(-1.05, 0.45), Vector2(0.35, -0.55), Vector2(0.15, 0.6)]:
		_dot(ci, body_c + v * r * Vector2(1.0, 0.9) + Vector2(0.3 * r, 0), r * 0.1, pal[3], 0.45)
	# Kern: warmer Leuchtpunkt
	var pulse: float = 0.85 + 0.15 * sin(t * 2.5)
	Vis.blob(ci, body_c, r * 0.9, _hdr(pal[3], 1.2, 0.3 * pulse))
	ci.draw_circle(body_c, r * 0.24, _hdr(pal[3], 1.3, 0.7))
	ci.draw_circle(body_c, r * 0.13, _hdr(pal[3], 2.2, 1.0))
	# Gelenk: leuchtet bei der Vorwarnung auf
	var jk: float = k if st == "tele" else ((1.0 - clampf(s / 0.3, 0.0, 1.0)) if st == "act" else 0.0)
	Vis.blob(ci, joint, r * (0.35 + jk * 0.7), _hdr(pal[3], 1.0 + jk * 1.8, 0.3 + jk * 0.6))
	ci.draw_circle(joint, r * 0.2, _hdr(pal[0], 1.4, 0.95))
	ci.draw_arc(joint, r * 0.2, 0, TAU, 14, _hdr(pal[1], 1.3 + jk, 1.0), 1.4, true)
	ci.draw_circle(joint, r * 0.08, _hdr(pal[3], 1.8 + jk * 1.5, 1.0))


# ------------------------------------------------------------------ Stachelzyste / Kronenzyste

static func _spike(ci: CanvasItem, a: float, r: float, length: float, base_w: float, pal: Array, glow: float) -> void:
	var d := Vector2.from_angle(a)
	var b := d * r * 0.92
	var tip := d * (r + length)
	var poly := PackedVector2Array([b + d.orthogonal() * base_w, tip, b - d.orthogonal() * base_w])
	ci.draw_colored_polygon(poly, _hdr(pal[0], 1.2, 0.9))
	ci.draw_polyline(PartDraw.closed(poly), _hdr(pal[1], 1.0 + glow, 0.9), 1.3, true)
	ci.draw_line(b, tip, _hdr(pal[3], 1.0 + glow, 0.4 + glow * 0.3), 1.0, true)
	if glow > 0.05:
		Vis.blob(ci, tip, r * (0.25 + glow * 0.3), _hdr(pal[3], 1.0 + glow * 1.5, 0.3 + glow * 0.5))


static func _cyst(ci: CanvasItem, r: float, t: float, opts: Dictionary, elite: bool) -> void:
	var pal: Array = PAL["kronenzyste" if elite else "stachelzyste"]
	var st: String = opts.get("state", "")
	var k: float = float(opts.get("k", 0.0))
	var s: float = float(opts.get("st_t", 0.0))
	var since: float = float(opts.get("since", 9.0))
	Vis.blob(ci, Vector2.ZERO, r * 2.3, _hdr(pal[2], 1.0, 0.12 + (k * 0.2 if st == "tele" else 0.0)))
	# Nachwuchs der Stacheln nach dem Abschuss
	var regrow: float = clampf((since - 0.15) / 0.6, 0.0, 1.0)
	if elite:
		for i in 12:
			var a: float = TAU * i / 12.0
			var long_sp: bool = i % 2 == 0
			var length: float
			var glow := 0.0
			if long_sp:
				length = 0.92 * r
				if st == "tele":
					length = lerpf(0.92, 1.3, ease(k, 0.5)) * r
					glow = k
				elif st == "act":
					length = 0.15 * r
				else:
					length = lerpf(0.15, 0.92, regrow) * r
			else:
				length = 0.42 * r
				if st == "act":
					if s < 0.32:
						glow = s / 0.32
						length = lerpf(0.42, 0.6, glow) * r
					else:
						length = 0.12 * r
				elif since < 1.0 and st == "":
					length = lerpf(0.12, 0.42, clampf((since - 0.45) / 0.5, 0.0, 1.0)) * r
			_spike(ci, a, r, length, r * (0.2 if long_sp else 0.15), pal, glow)
	else:
		for i in 8:
			var a: float = TAU * i / 8.0
			var length: float = 0.42 * r
			var glow := 0.0
			if st == "tele":
				length = (0.42 + 0.25 * ease(k, 0.5)) * r
				glow = k
			elif st == "act":
				length = 0.12 * r
			else:
				length = lerpf(0.12, 0.42, regrow) * r
			_spike(ci, a, r, length, r * 0.2, pal, glow)
	# Körper: leicht atmende Kugel
	var body := PackedVector2Array()
	var n := 36
	var breathe: float = 1.0 + 0.03 * sin(t * 2.2) + (0.06 * k if st == "tele" else 0.0)
	for i in n:
		var a: float = TAU * i / n
		var rr: float = r * breathe * (1.0 + 0.012 * sin(a * (12.0 if elite else 8.0)) + 0.015 * sin(a * 3.0 + t * 1.5))
		body.append(Vector2.from_angle(a) * rr)
	_glass(ci, body, pal, 1.0 + (k * 0.8 if st == "tele" else 0.0))
	# einige Bläschen im Zytoplasma
	for i in 4:
		var a: float = i * 2.1 + 0.6 + sin(t * 0.4 + i) * 0.15
		_dot(ci, Vector2.from_angle(a) * r * (0.45 + 0.12 * (i % 2)), r * (0.11 if i % 2 == 0 else 0.07), pal[3], 0.5)
	# Kern
	var pulse: float = 0.8 + 0.2 * sin(t * 3.0)
	Vis.blob(ci, Vector2.ZERO, r * 0.55, _hdr(pal[3], 1.4, 0.45 * pulse + (0.4 * k if st == "tele" else 0.0)))
	ci.draw_circle(Vector2.ZERO, r * 0.2, _hdr(pal[3], 1.3, 0.6))
	ci.draw_circle(Vector2.ZERO, r * 0.11, _hdr(pal[3], 2.2, 1.0))
	# Lichtpunkt
	ci.draw_colored_polygon(PartDraw.ellipse(Vector2(-r * 0.35, -r * 0.45), r * 0.25, r * 0.1, -0.6, 12), Color(1, 1, 1, 0.12))


# ------------------------------------------------------------------ Perlenschnur / Gabelwurm

## Punkte entlang einer Polylinie in festen Abständen (vom Anfang aus)
static func _along(line: Array, dists: Array) -> Array:
	var out: Array = []
	var acc := 0.0
	var seg := 0
	for want in dists:
		var dw: float = want
		while seg < line.size() - 1:
			var a: Vector2 = line[seg]
			var b: Vector2 = line[seg + 1]
			var l: float = a.distance_to(b)
			if acc + l >= dw:
				out.append(a.lerp(b, (dw - acc) / maxf(l, 0.001)))
				break
			acc += l
			seg += 1
		if seg >= line.size() - 1:
			var last: Vector2 = line[line.size() - 1]
			var prev: Vector2 = line[maxi(0, line.size() - 2)]
			var dirv: Vector2 = (last - prev).normalized() if last != prev else Vector2.LEFT
			out.append(last + dirv * (dw - acc))
	return out


## Rückgrat hinter dem Kopf: aus der Spur oder als ruhige S-Kurve
static func _spine(r: float, t: float, opts: Dictionary, total: float) -> Array:
	var line: Array = [Vector2.ZERO]
	var tr: Array = opts.get("trail", [])
	if tr.size() > 3:
		for i in range(tr.size() - 1, -1, -1):
			var p: Vector2 = tr[i]
			if p.distance_to(line[line.size() - 1]) > 0.5:
				line.append(p)
	var len := 0.0
	for i in line.size() - 1:
		len += (line[i] as Vector2).distance_to(line[i + 1])
	if len < total * 0.9:
		line = []
		for i in 24:
			var s: float = total * 1.1 * i / 23.0
			line.append(Vector2(-s, sin(s / total * TAU * 0.9 - t * 2.4) * r * 0.55 * clampf(s / (r * 2.0), 0.0, 1.0)))
	return line


static func _worm(ci: CanvasItem, r: float, t: float, opts: Dictionary, elite: bool) -> void:
	var pal: Array = PAL["perlenschnur"]
	var st: String = opts.get("state", "")
	var k: float = float(opts.get("k", 0.0))
	var squeeze: float = 1.0
	if st == "tele":
		squeeze = lerpf(1.0, 0.62, ease(k, 0.5))
	elif st == "act":
		squeeze = 1.15
	# Rumpf: 7 Perlen (Gabelwurm: 4 Stammglieder hinter der Gabelung)
	var radii: Array = []
	var cnt: int = 4 if elite else 7
	for i in cnt:
		radii.append(r * (lerpf(0.75, 0.4, i / 3.0) if elite else lerpf(1.0, 0.4, i / 6.0)))
	var dists: Array = [0.0]
	for i in cnt - 1:
		dists.append(float(dists[i]) + (float(radii[i]) + float(radii[i + 1])) * 0.86 * squeeze)
	var spine := _spine(r, t, opts, float(dists[cnt - 1]) + r)
	var pos: Array = _along(spine, dists)
	# Faden zwischen den Perlen
	var thread := PackedVector2Array()
	for p in pos:
		thread.append(p)
	if thread.size() > 1:
		ci.draw_polyline(thread, _hdr(pal[2], 1.0, 0.35), r * 0.3, true)
		ci.draw_polyline(thread, _hdr(pal[1], 1.1, 0.55), 1.0, true)
	for i in range(cnt - 1, -1, -1):
		var gk: float = 1.0 + (0.5 * k if st == "tele" else 0.0)
		_glass_circle(ci, pos[i], radii[i], pal, gk)
		ci.draw_arc(pos[i], float(radii[i]) * 0.72, PI * 1.05, PI * 1.45, 8, _hdr(pal[3], 1.2, 0.5), 1.2, true)
		if i > 0:
			Vis.blob(ci, pos[i], float(radii[i]) * 0.8, _hdr(pal[3], 1.2, 0.12 + 0.08 * sin(t * 4.0 - i * 0.9)))
	if elite:
		var heads: Array = opts.get("heads", [Vector2(4.2 * r, -1.95 * r), Vector2(4.2 * r, 1.95 * r)])
		if not opts.has("heads"):
			var spread: float = lerpf(1.95, 2.85, ease(k, 0.5)) if st == "tele" else 1.95
			heads = [Vector2(4.2 * r, -spread * r), Vector2(4.2 * r, spread * r)]
		for hi in 2:
			var h: Vector2 = heads[hi]
			var sg: float = -1.0 if hi == 0 else 1.0
			# Ast: weicher Bogen von der Gabelung zum Kopf
			var ctrl := Vector2(h.x * 0.35, h.y * 0.05 + sg * r * 0.3)
			var br := PackedVector2Array()
			for i in 13:
				var u: float = i / 12.0
				br.append(Vector2.ZERO.lerp(ctrl, u).lerp(ctrl.lerp(h, u), u))
			ci.draw_polyline(br, _hdr(pal[2], 1.0, 0.35), r * 0.3, true)
			ci.draw_polyline(br, _hdr(pal[1], 1.1, 0.55), 1.0, true)
			for j in range(3, 0, -1):
				var u: float = j / 4.0
				var bp: Vector2 = br[int(u * 12.0)]
				_glass_circle(ci, bp, r * lerpf(0.55, 0.85, u), pal, 1.0)
			_worm_head(ci, h, (h - br[10]).angle(), r, pal, st, k, t)
		# Gabelungsknoten
		_glass_circle(ci, Vector2.ZERO, r * 0.8, pal, 1.0)
		Vis.blob(ci, Vector2.ZERO, r * 0.6, _hdr(pal[3], 1.3, 0.3))
	else:
		_worm_head(ci, pos[0], 0.0 if pos.size() < 2 else ((pos[0] as Vector2) - (pos[1] as Vector2)).angle(), r, pal, st, k, t)


static func _worm_head(ci: CanvasItem, p: Vector2, ang: float, r: float, pal: Array, st: String, k: float, t: float) -> void:
	var fwd := Vector2.from_angle(ang)
	if st == "act":
		# Nachbilder hinter dem Kopf beim Vorstoß
		for g in 3:
			Vis.blob(ci, p - fwd * r * (0.9 + g * 0.8), r * (0.9 - g * 0.15), _hdr(pal[2], 1.4, 0.22 - g * 0.06))
	var gk: float = 1.0 + (0.8 * k if st == "tele" else (0.6 if st == "act" else 0.0))
	ci.draw_arc(p, r * 1.16, 0, TAU, 32, _hdr(pal[1], gk, 0.3), 1.2, true)
	_glass_circle(ci, p, r, pal, gk)
	# Kern: kühler Leuchtpunkt mit Ring
	Vis.blob(ci, p, r * 0.9, _hdr(pal[3], 1.3, 0.3 * gk))
	ci.draw_arc(p, r * 0.42, 0, TAU, 20, _hdr(pal[3], 1.2 * gk, 0.7), 1.4, true)
	ci.draw_circle(p, r * 0.24, _hdr(pal[3], 2.0 * gk, 1.0))
	if st == "tele":
		# Bogen vor dem Kopf: hier stößt er gleich hin
		ci.draw_arc(p, r * (1.5 + k * 0.4), ang - 0.6, ang + 0.6, 16, _hdr(pal[3], 1.0 + k * 1.6, 0.3 + k * 0.6), 2.0 + k * 2.0, true)
