shader_type canvas_item;
// Nährboden unter dem Mikroskop: weiches Rauschen, Zellstruktur des Agars,
// wandernde Lichtmuster (Kaustik) und eine helle Durchlichtmitte.

uniform vec4 base_col : source_color = vec4(0.02, 0.1, 0.12, 1.0);
uniform vec4 tint_col : source_color = vec4(0.2, 0.6, 0.55, 1.0);
uniform float parallax = 0.15;
uniform vec2 cam = vec2(0.0);
// 0 = alter Look, 1 = Gel & Kristall (Lichtnetz, Schwebeteilchen), 2 = Biofilm (Fasern, Zellschatten)
uniform int look = 0;
// Deckkraft der Hintergrundstruktur: 1 = volle Stärke, kleiner = ruhiger, Spielelemente heben sich ab
uniform float strength = 0.55;

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Ganzzahl-Hash (PCG2D): liefert auf jeder GPU für denselben Gitterpunkt exakt denselben Wert.
// Der frühere sin()-Hash rundete auf manchen Treibern je nach Rechenweg anders, an den
// Gitterkanten entstanden dann harte Rechtecke im Rauschen.
uint pcg2d(uvec2 v) {
	v = v * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v = v ^ (v >> 16u);
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v = v ^ (v >> 16u);
	return v.x ^ v.y;
}

float hash(vec2 p) {
	vec2 f = floor(p);
	uvec2 s = uvec2(round(fract(p) * 1024.0));
	uvec2 q = uvec2(ivec2(f)) + s * uvec2(73856093u, 19349663u);
	return float(pcg2d(q) & 16777215u) / 16777216.0;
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

// Wasser-Kaustik: scharfe, wandernde Lichtlinien wie am Grund einer flachen Schale
float caustic(vec2 uv, float tm) {
	vec2 p = mod(uv * 6.2831, 6.2831) - 250.0;
	vec2 i = p;
	float c = 1.0;
	float inten = 0.005;
	for (int n = 0; n < 4; n++) {
		float t = tm * (1.0 - (3.5 / float(n + 1)));
		i = p + vec2(cos(t - i.x) + sin(t + i.y), sin(t - i.y) + cos(t + i.x));
		c += 1.0 / length(vec2(p.x / (sin(i.x + t) / inten), p.y / (cos(i.y + t) / inten)));
	}
	c /= 4.0;
	c = 1.17 - pow(c, 1.4);
	return clamp(pow(abs(c), 8.0), 0.0, 1.0);
}

vec3 look_gel(vec2 p) {
	float n = fbm(p * 0.0018 + vec2(TIME * 0.005, 0.0));
	vec3 col = base_col.rgb * (0.65 + 0.7 * n);
	// Lichtnetz in zwei Tiefen, leicht farbig aufgespalten
	vec2 uv = p * 0.00055;
	float tm = TIME * 0.12;
	float cr = caustic(uv, tm);
	float cg = caustic(uv + vec2(0.0035, 0.0), tm);
	float cb = caustic(uv + vec2(0.007, 0.0), tm);
	vec3 cc = vec3(cr, cg, cb);
	float deep = caustic(uv * 0.55 + 3.1, tm * 0.7);
	col += mix(tint_col.rgb, vec3(0.9, 1.0, 1.0), 0.3) * cc * 0.32 * (0.6 + 0.8 * n);
	col += tint_col.rgb * deep * 0.1;
	// Schwebeteilchen in verschiedenen Tiefen (unscharf)
	for (int k = 0; k < 2; k++) {
		float sc = k == 0 ? 0.012 : 0.03;
		vec2 g = p * sc + vec2(TIME * 0.05 * float(k + 1), 0.0);
		vec2 gi = floor(g);
		vec2 gf = fract(g) - 0.5;
		vec2 o = (vec2(hash(gi), hash(gi + 7.7)) - 0.5) * 0.6;
		float d = length(gf - o);
		float on = step(0.82, hash(gi + 3.3));
		col += mix(tint_col.rgb, vec3(1.0), 0.5) * on * exp(-d * d * (k == 0 ? 60.0 : 300.0)) * (k == 0 ? 0.08 : 0.15);
	}
	return col;
}

float ridge(vec2 p) {
	return 1.0 - abs(fbm(p) * 2.0 - 1.0);
}

vec3 look_film(vec2 p) {
	float tm = TIME * 0.02;
	vec2 w = p * 0.003 + vec2(fbm(p * 0.002 + tm), fbm(p * 0.002 - tm + 4.0)) * 1.5;
	float n = fbm(w);
	vec3 col = base_col.rgb * (0.6 + 0.8 * n);
	// Fasernetz der Schleimmatrix
	float f1 = pow(ridge(w * 1.6 + 2.0), 10.0);
	float f2 = pow(ridge(w * 3.4 + 7.0), 14.0);
	col += mix(tint_col.rgb, vec3(0.9, 0.95, 0.85), 0.3) * (f1 * 0.1 + f2 * 0.06);
	// abgestorbene Zellen tief im Film: unscharfe Ringe mit hellerem Kern
	float c1 = worley(p * 0.0035, TIME * 0.05);
	float ring = exp(-abs(c1 - 0.32) * 18.0);
	col += tint_col.rgb * (ring * 0.05 + exp(-c1 * c1 * 30.0) * 0.04);
	// feuchter Schimmer
	float sh = pow(fbm(w * 2.5 + 11.0), 4.0);
	col += vec3(0.8, 0.95, 1.0) * sh * 0.05;
	return col;
}

// Struktur zur ruhigen, etwas dunkleren Grundfarbe hin abschwächen
vec3 calm(vec3 c) {
	return mix(base_col.rgb * 0.85, c, strength);
}

void fragment() {
	if (look == 1 || look == 2) {
		vec2 pl = wpos - cam * parallax;
		vec3 c2 = look == 1 ? look_gel(pl) : look_film(pl);
		vec2 suv2 = SCREEN_UV - 0.5;
		c2 *= 1.0 + 0.35 * (1.0 - smoothstep(0.0, 0.7, length(suv2)));
		COLOR = vec4(calm(c2), 1.0);
	} else {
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
	COLOR = vec4(calm(col), 1.0);
}
}
