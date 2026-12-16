class_name PartArt
## Vorberechnetes Gewebe und farbige Funktionsschicht für Spielwelt und Oberfläche.
## Ein normiertes Rechteck je Atlasfeld wird über alle Zellen und Richtungen geteilt.

## Gewebe (oben) und Akzente (unten, um AKZENT_Y versetzt) in einer Textur:
## so werden alle Teilbilder einer Zelle zu einem einzigen Draw-Call gebündelt.
const TEILE := preload("res://assets/zellteile/teile.png")
const AKZENT_Y := 1912.0
const FELD := 112
const SPALTEN := 16
const BEWEGT := {"cilia": true, "fin": true, "flagellum": true, "jet": true,
	"pseudopod": true, "schubgeissel": true, "twin": true}
## Erstes Atlasfeld, Bildanzahl, nach außen gerichtete Grafik.
const FORM := {
	"acid": Vector3i(0, 8, 0),
	"capsomer": Vector3i(8, 1, 0),
	"chitin": Vector3i(9, 1, 0),
	"chloro": Vector3i(10, 1, 0),
	"cilia": Vector3i(11, 8, 1),
	"claw": Vector3i(19, 8, 1),
	"crown": Vector3i(27, 1, 0),
	"cryo": Vector3i(28, 8, 0),
	"ecto": Vector3i(36, 1, 0),
	"efflux": Vector3i(37, 1, 0),
	"electro": Vector3i(38, 8, 0),
	"endospore": Vector3i(46, 1, 0),
	"eye": Vector3i(47, 8, 0),
	"faltenkraftwerk": Vector3i(55, 8, 0),
	"fin": Vector3i(63, 8, 1),
	"flagellum": Vector3i(71, 8, 1),
	"genesis": Vector3i(79, 1, 0),
	"golgi": Vector3i(80, 1, 0),
	"harpoon": Vector3i(81, 8, 1),
	"injector": Vector3i(89, 8, 1),
	"jet": Vector3i(97, 8, 1),
	"lance": Vector3i(105, 8, 1),
	"lyso": Vector3i(113, 1, 0),
	"magma": Vector3i(114, 8, 0),
	"mirror": Vector3i(122, 1, 0),
	"mito": Vector3i(123, 1, 0),
	"mitosis": Vector3i(124, 1, 0),
	"mouth": Vector3i(125, 8, 1),
	"needle": Vector3i(133, 8, 1),
	"nucleus": Vector3i(141, 1, 0),
	"peroxi": Vector3i(142, 1, 0),
	"plasmid": Vector3i(143, 1, 0),
	"pseudopod": Vector3i(144, 8, 1),
	"pulsvakuole": Vector3i(152, 8, 0),
	"ribosome": Vector3i(160, 1, 0),
	"rtase": Vector3i(161, 1, 0),
	"schubgeissel": Vector3i(162, 8, 1),
	"sichelkiefer": Vector3i(170, 8, 1),
	"slime": Vector3i(178, 1, 0),
	"spike": Vector3i(179, 8, 1),
	"spikeprot": Vector3i(187, 8, 1),
	"spore": Vector3i(195, 8, 1),
	"sporentrichter": Vector3i(203, 8, 1),
	"stinger": Vector3i(211, 8, 1),
	"tentacle": Vector3i(219, 8, 1),
	"toxin": Vector3i(227, 8, 1),
	"twin": Vector3i(235, 8, 1),
	"vacuole": Vector3i(243, 1, 0),
	"virion": Vector3i(244, 8, 1),
	"wall": Vector3i(252, 1, 0),
	"widerhakendorn": Vector3i(253, 8, 1),
	"zyto": Vector3i(261, 1, 0),
}

static var _felder: Dictionary = {}


## xy = äußerster Austritt auf der Montageachse, z = Kantenindex im Umriss.
static func socket(pts: PackedVector2Array, p: Vector2, d: Vector2, hint: int = -1) -> Vector3:
	var n := pts.size()
	if n == 0:
		return Vector3(p.x, p.y, -1.0)
	# Schneller Weg: der Umriss wackelt nur um wenige Pixel, der Ansatz bleibt daher auf
	# derselben Kante wie im letzten Frame (oder einer Nachbarkante).
	if hint >= 0 and absf(p.cross(d)) >= 0.001:
		var hb := -INF
		var hr := Vector3.ZERO
		for step in range(-2, 3):
			var hi := posmod(hint + step, n)
			var ha := pts[hi]
			var he := pts[(hi + 1) % n] - ha
			var hden := d.cross(he)
			if absf(hden) < 0.00001:
				continue
			var hu := (ha - p).cross(d) / hden
			var hdist := (ha - p).cross(he) / hden
			if hu >= 0.0 and hu <= 1.0 and hdist > hb:
				hb = hdist
				var hq := p + d * hdist
				hr = Vector3(hq.x, hq.y, hi)
		if hb > -INF:
			return hr
	# Die meisten Hexteile liegen auf einer radialen Hauptachse. Am sternförmigen
	# Umriss ist der positive Schnitt eindeutig; auch gestreckte Phagen werden geprüft.
	if absf(p.cross(d)) < 0.001:
		var k := posmod(roundi(d.angle() * n / TAU), n)
		for step in range(-1, 2):
			var i := posmod(k + step, n)
			var a := pts[i]
			var edge := pts[(i + 1) % n] - a
			var den := d.cross(edge)
			if absf(den) > 0.00001:
				var u := a.cross(d) / den
				var distance := a.cross(edge) / den
				if u >= -0.00001 and u <= 1.00001 and distance > 0.0:
					return Vector3(d.x * distance, d.y * distance, i)
	var best := -INF
	var result := Vector3.ZERO
	for i in n:
		var a := pts[i]
		var edge := pts[(i + 1) % n] - a
		var den := d.cross(edge)
		if absf(den) < 0.00001:
			continue
		var u := (a - p).cross(d) / den
		var dist := (a - p).cross(edge) / den
		if u >= 0.0 and u <= 1.0 and dist > best:
			best = dist
			var q := p + d * dist
			result = Vector3(q.x, q.y, i)
	if best == -INF:
		# Bei einer verfehlten Achse am nächsten auswärts weisenden Rand ansetzen.
		var nearest := INF
		for i in n:
			var a := pts[i]
			var b := pts[(i + 1) % n]
			if (b - a).cross(d) >= 0.0:
				continue
			var q := Geometry2D.get_closest_point_to_segment(p, a, b)
			if p.distance_squared_to(q) < nearest:
				result = Vector3(q.x, q.y, i)
				nearest = p.distance_squared_to(q)
	return result


static func anchor(pts: PackedVector2Array, p: Vector2, d: Vector2) -> Vector2:
	var hit := socket(pts, p, d)
	return Vector2(hit.x, hit.y)


## Ein schmaler Membranhals verbindet das ursprüngliche Randstück mit dem Anhang.
## Die Auslenkung betrifft ausschließlich die Zeichenkopie.
static func graft(outline: PackedVector2Array, skin: PackedVector2Array, hit: Vector3,
		dir: Vector2, s: float) -> void:
	if hit.z < 0.0:
		return
	var root := Vector2(hit.x, hit.y)
	for step in range(-2, 4):
		var i := posmod(int(hit.z) + step, outline.size())
		var offset := outline[i].distance_to(root) / (s * 0.76)
		if offset >= 1.0:
			continue
		var shift := dir * s * 0.38 * (1.0 - smoothstep(0.0, 1.0, offset))
		if shift.length_squared() > skin[i].distance_squared_to(outline[i]):
			skin[i] = outline[i] + shift


## Eckpunkte (lokal) und UVs für Gewebe- und Akzentbild eines Atlasfelds, einmal berechnet.
static func _feld(index: int, aussen: bool) -> Array:
	if _felder.has(index):
		return _felder[index]
	var seite := float(FELD) / (30.0 if aussen else 54.0)
	var links := -0.63 if aussen else -seite * 0.5
	var rect := Rect2(links, -seite * 0.5, seite, seite)
	# Außerhalb dieses Streifens sind die Anhangsbilder vollständig transparent.
	var ausschnitt := Rect2(0, 0.22, 1, 0.56) if aussen else Rect2(0, 0, 1, 1)
	var uv := Vector2(index % SPALTEN, floori(float(index) / SPALTEN)) * FELD
	var groesse := TEILE.get_size()
	var ecken := PackedVector2Array()
	var uv_g := PackedVector2Array()
	var uv_a := PackedVector2Array()
	for e: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		var punkt := ausschnitt.position + e * ausschnitt.size
		ecken.append(rect.position + punkt * rect.size)
		uv_g.append((uv + punkt * FELD) / groesse)
		uv_a.append((uv + punkt * FELD + Vector2(0.0, AKZENT_Y)) / groesse)
	var feld := [ecken, uv_g, uv_a]
	_felder[index] = feld
	return feld


static var _farben := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])


static func draw(ci: CanvasItem, shape: String, p: Vector2, d: Vector2, col: Color,
		t: float, s: float, anim: float, gewebe: Color) -> void:
	if not FORM.has(shape):
		return
	var daten: Vector3i = FORM[shape]
	var frame := roundi(clampf(anim, 0.0, 1.0) * (daten.y - 1))
	if BEWEGT.has(shape):
		frame = posmod(floori(t * 14.0 + anim * 3.0), daten.y)
	var feld := _feld(daten.x + frame, daten.z != 0)
	var trafo := Transform2D(d.angle(), Vector2.ONE * s, 0.0, p)
	# Vierecke statt Meshes: Godot bündelt sie (gleiche Textur) zu einem Draw-Call
	var ecken: PackedVector2Array = trafo * (feld[0] as PackedVector2Array)
	_farben.fill(gewebe)
	ci.draw_primitive(ecken, _farben, feld[1], TEILE)
	_farben.fill(col)
	ci.draw_primitive(ecken, _farben, feld[2], TEILE)
