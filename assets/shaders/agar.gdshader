shader_type canvas_item;
// Nährboden unter dem Mikroskop: weiches Rauschen, Zellstruktur des Agars,
// wandernde Lichtmuster (Kaustik) und eine helle Durchlichtmitte.

uniform vec4 base_col : source_color = vec4(0.02, 0.1, 0.12, 1.0);
uniform vec4 tint_col : source_color = vec4(0.2, 0.6, 0.55, 1.0);
uniform float parallax = 0.15;
uniform vec2 cam = vec2(0.0);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.07 + vec2(3.1, 1.7);
		a *= 0.5;
	}
	return v;
}

float worley(vec2 p, float tm) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d = 1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash(i + g), hash(i + g + 17.3));
			o = 0.5 + 0.38 * sin(tm + 6.2831 * o);
			d = min(d, length(g + o - f));
		}
	}
	return d;
}

void fragment() {
	// Weltposition mit Parallaxe: der Agar liegt "tiefer" als die Zellen
	vec2 p = wpos - cam * parallax;
	float n = fbm(p * 0.0022 + vec2(TIME * 0.006, 0.0));
	float fine = fbm(p * 0.012);
	float cells = worley(p * 0.0045, TIME * 0.12);
	float caust = worley(p * 0.0028 + vec2(TIME * 0.015, -TIME * 0.01), TIME * 0.35);
	vec3 col = base_col.rgb * (0.7 + 0.65 * n);
	col += tint_col.rgb * 0.05 * fine;
	// feine Agar-Struktur: helle Ränder zwischen den Waben
	col += tint_col.rgb * smoothstep(0.55, 0.95, cells) * 0.035;
	// Kaustik: weiche, helle Lichtadern
	col += tint_col.rgb * pow(smoothstep(0.35, 0.0, caust), 2.0) * 0.07;
	// Durchlicht: Bildmitte heller
	vec2 suv = SCREEN_UV - 0.5;
	col *= 1.0 + 0.35 * (1.0 - smoothstep(0.0, 0.7, length(suv)));
	COLOR = vec4(col, 1.0);
}
