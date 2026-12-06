shader_type canvas_item;
// Gemeinsamer Zell-Shader für alle Zellen (ein Material für alle, damit Godot bündeln kann).
// Was gezeichnet wird, steht in den Vertexdaten (siehe scripts/cell_body.gd):
//   UV.x = Saat * 4 + r      r: 0 = Mitte, 1 = Membran, darüber Leuchthof
//   UV.y = Modus + R / 1000  Modus 2 = Zellkörper, 4 = Kern/Organelle; R = Radius in Pixeln
//   COLOR = Grundfarbe, Alpha = Deckkraft
// Die Mitte der Zelle bzw. des Kerns muss im lokalen Ursprung liegen (draw_set_transform).
// Alles andere (Linien, Kreise, Text) behält seine normale Farbe.

varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

#include "res://assets/shaders/zellgewebe.gdshaderinc"

void fragment() {
	float mode = floor(UV.y + 0.001);
	if (mode == 2.0 || mode == 4.0) {
		float R = fract(UV.y + 0.0001) * 1000.0;
		float seed = floor(UV.x / 4.0);
		float r = UV.x - seed * 4.0;
		float sd = fract(seed * 0.1373);
		if (mode == 2.0) {
			COLOR = body(r, R, sd, COLOR.rgb, COLOR.a);
		} else {
			COLOR = nucleus(r, R, sd, COLOR.rgb, COLOR.a);
		}
	}
}
