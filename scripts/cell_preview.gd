class_name CellPreview
extends Control
## Zeigt eine Zelle als animierte Vorschau (Startauswahl, Kryo-Archiv, Endbildschirm).

var design: CellDesign
var t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	t = randf() * 10.0


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	if design == null:
		return
	var ext: float = design.extent() + CellDesign.HEX * 2.6
	var sc: float = minf(size.x, size.y) * 0.5 / ext
	draw_set_transform(size * 0.5, -PI / 2.0 + sin(t * 0.6) * 0.15, Vector2(sc, sc))
	PartDraw.draw_cell(self, design, t, {"shadow": Vector2(5, -7)})
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
