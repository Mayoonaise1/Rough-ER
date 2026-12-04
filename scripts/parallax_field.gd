class_name ParallaxField
extends Node2D
## Mehrschichtiger Parallaxe-Hintergrund (oder Vordergrund) für den Unterwasser-/Schwimm-Look.
## Schichten mit factor < 1 wirken weit entfernt, > 1 liegen vor der Kamera.

const TILE := 2800.0
var layers: Array = []
var bg_col := Color(0.02, 0.08, 0.1)
var foreground := false
var t := 0.0
var focus_override = null


func setup(biome: Dictionary, fg: bool, seed_val: int) -> void:
	foreground = fg
	bg_col = biome["bg"]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var pal: Array = biome["pal"]
	if fg:
		layers.append(_layer(rng, pal, 1.35, 14, 30.0, 110.0, 0.05, "soft"))
		layers.append(_layer(rng, pal, 1.6, 30, 1.5, 3.0, 0.35, "dot"))
	else:
		layers.append(_layer(rng, pal, 0.1, 14, 160.0, 380.0, 0.05, "soft"))
		layers.append(_layer(rng, pal, 0.3, 26, 14.0, 40.0, 0.1, "cellish"))
		layers.append(_layer(rng, pal, 0.55, 80, 2.0, 5.0, 0.3, "dot"))
		layers.append(_layer(rng, pal, 0.8, 70, 1.0, 2.5, 0.5, "dot"))


func _layer(rng: RandomNumberGenerator, pal: Array, factor: float, n: int, rmin: float, rmax: float, alpha: float, kind: String) -> Dictionary:
	var items: Array = []
	for i in n:
		items.append({
			"p": Vector2(rng.randf() * TILE, rng.randf() * TILE),
			"r": rng.randf_range(rmin, rmax),
			"c": pal[rng.randi() % pal.size()],
			"ph": rng.randf() * TAU,
			"sp": rng.randf_range(0.2, 0.8),
			"amp": rng.randf_range(5.0, 30.0),
		})
	return {"f": factor, "items": items, "a": alpha, "kind": kind}


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var focus := Vector2.ZERO
	if focus_override != null:
		focus = focus_override
	else:
		var cam := get_viewport().get_camera_2d()
		if cam != null:
			focus = cam.get_screen_center_position()
	if not foreground:
		draw_rect(Rect2(focus - Vector2(2600, 1600), Vector2(5200, 3200)), bg_col)
		# Lichtstrahlen von oben (Kaustik-Look)
		for i in 5:
			var x: float = fposmod(i * 640.0 - focus.x * 0.05 + sin(t * 0.2 + i) * 80.0, 3200.0) - 1600.0
			var top := focus + Vector2(x, -1200)
			var poly := PackedVector2Array([top, top + Vector2(160, 0), top + Vector2(560, 2400), top + Vector2(260, 2400)])
			draw_colored_polygon(poly, Color(1, 1, 1, 0.018 + sin(t * 0.5 + i * 1.3) * 0.008))
	for L in layers:
		var f: float = L["f"]
		var alpha: float = L["a"]
		for it in L["items"]:
			var base: Vector2 = (it["p"] as Vector2) + Vector2(sin(t * float(it["sp"]) + float(it["ph"])), cos(t * float(it["sp"]) * 0.8 + float(it["ph"]))) * float(it["amp"])
			var rel: Vector2 = base - focus * f
			rel.x = fposmod(rel.x + TILE * 0.5, TILE) - TILE * 0.5
			rel.y = fposmod(rel.y + TILE * 0.5, TILE) - TILE * 0.5
			var pos := focus + rel
			var c: Color = it["c"]
			var r: float = it["r"]
			match L["kind"]:
				"soft":
					for k in 4:
						draw_circle(pos, r * (1.0 - k * 0.22), Color(c.r, c.g, c.b, alpha))
				"cellish":
					draw_circle(pos, r, Color(c.r, c.g, c.b, alpha))
					draw_arc(pos, r, 0, TAU, 20, Color(c.r, c.g, c.b, alpha * 2.0), 1.5, true)
					draw_circle(pos + Vector2(r * 0.2, -r * 0.1), r * 0.3, Color(c.r, c.g, c.b, alpha * 2.5))
				"dot":
					draw_circle(pos, r, Color(c.r * 1.3, c.g * 1.3, c.b * 1.3, alpha))
