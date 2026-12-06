shader_type canvas_item;
// Level-Elemente im Shader-Look: Hindernisse (Modus 6), Schalenrand (Modus 7),
// Zytoplasma-Spritzer (Modus 8) und Gefahrenzonen (Modus 9).
// Vorschläge: look 1 = Gel & Kristall (facettierte, lichtbrechende Salzkristalle, Glaswand),
//             look 2 = Biofilm & Kolonie (porige, feuchte Bakterienkolonien, Meniskus mit Tröpfchen).
// Daten in den Vertices, siehe scripts/level_look.gd.

uniform int look = 1;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

varying vec2 lp;

void vertex() {
	lp = VERTEX;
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

vec2 hash2(vec2 p) {
	return vec2(hash(p), hash(p + 17.31));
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
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v * 1.07;
}

// Voronoi: x = Abstand zur nächsten Zelle, y = Abstand zur Kante, zw = Zell-ID
vec4 voronoi(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	vec2 best = vec2(0.0);
	vec2 bestr = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 r = g + hash2(i + g) - f;
			float d = dot(r, r);
			if (d < d1) {
				d1 = d;
				best = i + g;
				bestr = r;
			}
		}
	}
	float de = 8.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 r = g + hash2(i + g) - f;
			if (dot(r - bestr, r - bestr) > 0.0001) {
				de = min(de, dot(0.5 * (bestr + r), normalize(r - bestr)));
			}
		}
	}
	return vec4(sqrt(d1), de, best);
}

vec3 screen_at(vec2 uv) {
	return textureLod(screen_tex, clamp(uv, vec2(0.001), vec2(0.999)), 0.0).rgb;
}

// ---------------------------------------------------------------- Hindernisse

vec4 crystal(float r, float R, float seed, vec3 base, vec2 suv) {
	float dn = (r - 1.0) * R;
	float inside = 1.0 - smoothstep(-1.2, 1.2, dn);
	float e = max(-dn, 0.0);
	vec2 q = lp / R;
	vec4 v = voronoi(q * 2.1 + seed * 3.7);
	// jede Facette ist eine schräge Fläche
	vec2 tilt = (hash2(v.zw + seed) - 0.5) * 1.4;
	vec2 dir = lp / max(length(lp), 0.001);
	vec3 nrm = normalize(vec3(tilt + dir * pow(clamp(r, 0.0, 1.0), 2.0) * 0.9, 1.0));
	vec3 L = normalize(vec3(-0.45, -0.6, 0.75));
	float diff = clamp(dot(nrm, L), 0.0, 1.0);
	float spec = pow(clamp(dot(reflect(-L, nrm), vec3(0.0, 0.0, 1.0)), 0.0, 1.0), 60.0);
	// Lichtbrechung: der Nährboden dahinter erscheint je Facette versetzt
	vec2 off = nrm.xy * 0.018;
	vec3 refr = vec3(screen_at(suv + off * 1.0).r, screen_at(suv + off * 1.15).g, screen_at(suv + off * 1.3).b);
	vec3 lite = mix(base, vec3(0.9, 0.97, 1.0), 0.3);
	vec3 col = refr * mix(vec3(1.0), base * 2.6, 0.7) * 1.1;
	col += base * (0.15 + 0.6 * diff);
	col = mix(col, lite * (0.3 + 0.8 * diff), 0.2);
	// helle Facettenkanten, an manchen Stellen funkelnd
	float edge = 1.0 - smoothstep(0.0, 0.035, v.y);
	col += lite * edge * (0.22 + 0.3 * diff);
	col += vec3(1.3, 1.35, 1.4) * spec * 0.45;
	float tw = pow(hash(v.zw + floor(TIME * 1.5)), 30.0);
	col += vec3(1.8) * tw * exp(-v.x * v.x * 40.0) * 0.6;
	// Außenkante mit Farbsaum (Dispersion)
	float rim = exp(-e / 2.0);
	col += vec3(1.3, 0.8, 1.6) * rim * 0.55 + lite * exp(-e / 6.0) * 0.35;
	float a = inside * 0.94;
	// Lichtschein außen
	float od = max(dn, 0.0);
	float halo = exp(-od / (R * 0.12 + 3.0)) * 0.22 * (1.0 - inside);
	return vec4(mix(lite * 1.1, col, inside), a + halo);
}

float worley(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash2(i + g);
			d = min(d, length(g + o - f));
		}
	}
	return d;
}

vec4 colony(float r, float R, float seed, vec3 base) {
	float tm = TIME * 0.4 + seed * 9.0;
	vec2 q = lp / R;
	// knollige, langsam atmende Kontur
	float lump = fbm(q * 1.6 + seed * 5.0 + vec2(tm * 0.08, 0.0));
	float dn = (r - 1.0) * R + (lump - 0.5) * R * 0.34 - sin(tm) * R * 0.01;
	float inside = 1.0 - smoothstep(-2.0, 2.0, dn);
	float e = max(-dn, 0.0);
	// Poren und Knubbel
	float w = worley(q * 3.4 + seed * 2.0);
	float w2 = worley(q * 11.0 + seed * 4.0 + 3.0);
	float pore = (1.0 - smoothstep(0.06, 0.2, w)) * smoothstep(0.45, 0.6, noise(q * 3.0 + seed));
	float rings = 0.5 + 0.5 * sin(r * 22.0 + lump * 8.0);
	float h = (w * 0.6 + w2 * 0.25 + fbm(q * 6.0) * 0.3) * R * 0.09 - pore * R * 0.06;
	vec2 dir = lp / max(length(lp), 0.001);
	float slope = pow(clamp(r, 0.0, 1.0), 3.0) * 1.4;
	vec3 nrm = normalize(vec3(dir * slope * 2.0 - vec2(dFdx(h), dFdy(h)), 2.0));
	vec3 L = normalize(vec3(-0.45, -0.6, 0.75));
	float diff = clamp(dot(nrm, L), 0.0, 1.0);
	float spec = pow(clamp(dot(reflect(-L, nrm), vec3(0.0, 0.0, 1.0)), 0.0, 1.0), 22.0);
	vec3 deep = base * 0.3 + vec3(0.01, 0.015, 0.02);
	vec3 lite = base * 1.55 + vec3(0.06, 0.06, 0.05);
	vec3 col = mix(deep, lite, 0.15 + 0.6 * diff) * (0.85 + 0.25 * rings);
	// Poren: dunkle Öffnungen mit hellem, feuchtem Wulst
	col = mix(col, deep * 0.35, pore * 0.85);
	col += lite * (1.0 - smoothstep(0.0, 0.05, abs(w - 0.22))) * 0.18 * smoothstep(0.45, 0.6, noise(q * 3.0 + seed));
	// Durchscheinen am Rand (Licht dringt in die Kolonie ein)
	float sss = exp(-e / (R * 0.18 + 1.0));
	col += lite * sss * 0.4;
	col += vec3(1.2, 1.25, 1.3) * spec * 0.7 * (1.0 - pore);
	// glitzernder Schleim
	float slime = pow(noise(q * 30.0 + tm), 12.0);
	col += vec3(1.3) * slime * 0.5;
	float a = inside * 0.97;
	float od = max(dn, 0.0);
	float halo = exp(-od / (R * 0.1 + 2.0)) * 0.3 * (1.0 - inside);
	return vec4(mix(lite * 0.8, col, inside), a + halo);
}


// ---------------------------------------------------------------- Spritzer

vec4 stain(float r, float R, float seed, vec3 base, float alpha) {
	vec2 q = lp / max(R, 4.0);
	float n = fbm(q * 2.6 + seed * 3.0);
	float dn = (r - 1.0) * R + (n - 0.5) * R * 0.35;
	float inside = 1.0 - smoothstep(-1.5, 1.5, dn);
	float e = max(-dn, 0.0);
	// Kaffeerand: am Rand sammelt sich der Farbstoff
	float ring = exp(-e / (R * 0.06 + 1.0));
	vec3 col;
	float a;
	if (look == 2) {
		// nasser, glänzender Schmier mit Bläschen
		float h = fbm(q * 5.0 + seed) * R * 0.06;
		vec3 nrm = normalize(vec3(-dFdx(h), -dFdy(h), 1.0));
		vec3 L = normalize(vec3(-0.45, -0.6, 0.75));
		float spec = pow(clamp(dot(reflect(-L, nrm), vec3(0.0, 0.0, 1.0)), 0.0, 1.0), 30.0);
		float w = worley(q * 6.0 + seed * 7.0);
		float bub = (1.0 - smoothstep(0.1, 0.16, w)) * step(0.6, hash(floor(q * 6.0 + seed * 7.0)));
		float bubr = exp(-abs(w - 0.13) * 60.0) * step(0.6, hash(floor(q * 6.0 + seed * 7.0)));
		col = base * (0.55 + 0.5 * n) + base * ring * 0.6 + vec3(1.2) * spec * 0.5 + vec3(1.0) * bubr * 0.6;
		a = inside * (0.32 + 0.35 * ring + 0.4 * spec + bub * 0.2);
	} else {
		// Farbwolke, die im Gel zerfließt, mit auskristallisierten Körnchen
		float cloud = fbm(q * 3.5 + seed * 2.0 + TIME * 0.02);
		vec2 gi = floor(q * 14.0 + seed);
		vec2 gf = fract(q * 14.0 + seed) - 0.5;
		float grain = step(0.86, hash(gi)) * exp(-dot(gf, gf) * 40.0);
		col = base * (0.5 + 0.7 * cloud) + base * ring * 0.5 + mix(base, vec3(1.0), 0.6) * grain * 0.9;
		a = inside * (0.18 + 0.3 * cloud + 0.35 * ring) + grain * inside * 0.6;
		// weicher Hof: der Farbstoff diffundiert
		a += exp(-max(dn, 0.0) / (R * 0.25 + 2.0)) * (1.0 - inside) * 0.12;
	}
	return vec4(col, clamp(a, 0.0, 1.0) * alpha);
}

// ---------------------------------------------------------------- Gefahrenzonen

vec4 zone(float r, float R, vec3 base, float alpha) {
	vec2 q = lp / max(R, 4.0);
	float edge = exp(-abs(r - 1.0) * R / 2.5);
	float inside = 1.0 - smoothstep(0.98, 1.02, r);
	float waves = exp(-abs(fract(r * 1.0 - TIME * 0.35) - 0.5) * 30.0) + exp(-abs(fract(r * 1.0 - TIME * 0.35 + 0.33) - 0.5) * 30.0) * 0.6;
	vec3 lite = base * 1.8;
	vec3 col;
	float a;
	if (look == 2) {
		// blubbernder Schleimtümpel
		float n = fbm(q * 3.0 + vec2(TIME * 0.1, 0.0));
		vec2 bq = q * 5.0 + vec2(0.0, TIME * 0.15);
		vec2 bi = floor(bq);
		vec2 bf = fract(bq) - 0.5;
		float life = fract(TIME * 0.4 + hash(bi) * 7.0);
		float br = 0.08 + 0.25 * life;
		float bd = length(bf - (hash2(bi) - 0.5) * 0.4);
		float bubble = exp(-abs(bd - br) * 70.0) * (1.0 - life) * step(0.45, hash(bi + 3.0));
		col = base * (0.45 + 0.6 * n) + lite * bubble * 0.9 + lite * waves * 0.15;
		a = inside * (0.18 + 0.15 * n + bubble * 0.6 + waves * 0.08);
	} else {
		// kristallines Ionenfeld: schimmerndes Wabengitter
		vec2 h = q * 7.0;
		vec2 hr = vec2(h.x + h.y * 0.57735, h.y * 1.1547);
		vec2 hf = fract(hr) - 0.5;
		float lat = exp(-abs(abs(hf.x) + abs(hf.y) * 0.0 - 0.5) * 40.0) + exp(-abs(abs(hf.y) - 0.5) * 40.0);
		float shim = 0.5 + 0.5 * sin(TIME * 2.0 + hash(floor(hr)) * 6.28);
		col = base * 0.6 + lite * lat * 0.35 * shim + lite * waves * 0.3;
		a = inside * (0.1 + lat * 0.18 * shim + waves * 0.14);
	}
	col += lite * edge * 0.8;
	a += edge * 0.55;
	return vec4(col, clamp(a, 0.0, 1.0) * alpha);
}

// ---------------------------------------------------------------- Schalenrand

vec4 glass_rim(float s, float rad, vec3 base, vec2 suv) {
	// s: Abstand zur Schalenwand in Pixeln (negativ = in der Schale)
	float ang = atan(lp.y, lp.x);
	float band = 1.0 - smoothstep(0.0, 4.0, abs(s - 22.0) - 22.0);  // Glaswand 0..44 px
	float inner = exp(-max(-s, 0.0) / 30.0) * step(s, 0.0);
	// Brechung: hinter der Wand verzerrt
	vec2 dirv = lp / max(length(lp), 1.0);
	vec2 off = dirv * 0.02 * band * sin((s / 44.0) * 3.1416);
	vec3 refr = vec3(screen_at(suv - off * 1.0).r, screen_at(suv - off * 1.2).g, screen_at(suv - off * 1.4).b);
	vec3 lite = vec3(0.85, 0.95, 1.0);
	vec3 col = refr * 1.1 + lite * 0.06 * band;
	// Lichtstreifen längs der Wand
	float streak = pow(0.5 + 0.5 * sin(ang * 3.0 + 0.6), 14.0) + pow(0.5 + 0.5 * sin(ang * 5.0 - 1.9), 24.0) * 0.6;
	col += lite * streak * band * 0.8 * exp(-abs(s - 30.0) / 6.0);
	// scharfe Glaskanten mit Farbsaum
	float e0 = exp(-abs(s) / 1.6);
	float e1 = exp(-abs(s - 44.0) / 1.4);
	col += vec3(0.6, 1.0, 1.4) * e0 * 0.8 + vec3(1.3, 0.9, 1.2) * e1 * 0.5;
	// Meniskus innen
	col += mix(base, lite, 0.5) * inner * 0.25;
	float a = band * 0.9 + e0 * 0.6 + inner * 0.3;
	return vec4(col, clamp(a, 0.0, 1.0));
}

vec4 wet_rim(float s, float rad, vec3 base) {
	float ang = atan(lp.y, lp.x);
	vec2 pol = vec2(ang * rad / 30.0, s / 30.0);
	float band = 1.0 - smoothstep(0.0, 6.0, abs(s - 18.0) - 18.0);
	// Meniskus: nasser, glänzender Saum, der in den Agar ausläuft
	float men = exp(-max(-s, 0.0) / 40.0) * step(s, 2.0);
	// Kondenströpfchen auf dem Rand
	vec2 dp = pol * vec2(1.0, 1.0) * 1.3;
	vec2 ci = floor(dp);
	vec2 cf = fract(dp) - 0.5;
	vec2 o = (hash2(ci) - 0.5) * 0.5;
	float dr = 0.12 + 0.22 * hash(ci + 5.0);
	float dd = length(cf - o) / dr;
	float drop = (1.0 - smoothstep(0.85, 1.0, dd)) * step(0.35, hash(ci + 9.0)) * band;
	vec3 lite = mix(base, vec3(0.95, 1.0, 1.0), 0.6);
	vec3 col = mix(base * 0.4, lite, 0.25) * band;
	col += lite * men * 0.35;
	// Tropfen: dunkler Rand, heller Glanzpunkt oben links
	vec2 hl = cf - o - vec2(-0.3, -0.35) * dr;
	col += vec3(1.5) * exp(-dot(hl, hl) / (dr * dr * 0.04)) * drop;
	col = mix(col, lite * 0.6, drop * smoothstep(0.6, 1.0, dd) * 0.6);
	float e0 = exp(-abs(s) / 2.0);
	col += lite * e0 * 0.7;
	float a = band * 0.55 + men * 0.35 + drop * 0.5 + e0 * 0.5;
	return vec4(col, clamp(a, 0.0, 1.0));
}

void fragment() {
	float mode = floor(UV.y + 0.0001);
	if (mode == 6.0) {
		float R = fract(UV.y + 0.0001) * 1000.0;
		float seed = floor(UV.x / 4.0);
		float r = UV.x - seed * 4.0;
		float sd = fract(seed * 0.1373) * 10.0;
		if (look == 2) {
			COLOR = colony(r, R, sd, COLOR.rgb) * vec4(1.0, 1.0, 1.0, COLOR.a);
		} else {
			COLOR = crystal(r, R, sd, COLOR.rgb, SCREEN_UV) * vec4(1.0, 1.0, 1.0, COLOR.a);
		}
	} else if (mode == 8.0 || mode == 9.0) {
		float R = fract(UV.y + 0.0001) * 1000.0;
		float seed = floor(UV.x / 4.0);
		float r = UV.x - seed * 4.0;
		if (mode == 8.0) {
			COLOR = stain(r, R, fract(seed * 0.1373) * 10.0, COLOR.rgb, COLOR.a);
		} else {
			COLOR = zone(r, R, COLOR.rgb, COLOR.a);
		}
	} else if (mode == 7.0) {
		float rad = fract(UV.y + 0.00001) * 10000.0;
		float s = (UV.x - 4.0) * 100.0;
		if (look == 2) {
			COLOR = wet_rim(s, rad, COLOR.rgb);
		} else {
			COLOR = glass_rim(s, rad, COLOR.rgb, SCREEN_UV);
		}
	}
}
