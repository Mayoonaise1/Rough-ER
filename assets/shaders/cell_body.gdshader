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
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v * 1.07;
}

vec4 body(float r, float R, float seed, vec3 base, float alpha) {
	float tm = TIME + seed * 13.0;
	vec2 p = lp / max(R, 4.0) * 3.2 + vec2(seed * 7.3, seed * 3.1);
	// weicher, langsam wabernder Rand
	float sm = noise(p * 1.1 + vec2(tm * 0.25, 0.0)) * 0.7 + noise(p * 2.3 - vec2(0.0, tm * 0.3)) * 0.3;
	float dn = (r - 1.0) * R + (sm - 0.5) * R * 0.12;
	float edge = max(R * 0.05, 1.2);
	float inside = 1.0 - smoothstep(-edge, edge, dn);
	float e = max(-dn, 0.0);
	float rim = exp(-e / (R * 0.1 + 1.0));
	float rim2 = exp(-e / (R * 0.35));

	vec2 w = p * 0.8 + vec2(fbm(p * 0.9 + tm * 0.06), fbm(p * 0.9 - tm * 0.07 + 5.0)) * 1.8;
	float n2 = fbm(w * 1.3);
	float cloud = fbm(p + w);
	// Wölbung analytisch (Mitte der Zelle liegt im Ursprung), feine Falten aus dem Rauschen
	vec2 dir = lp / max(length(lp), 0.001);
	float slope = pow(clamp(r, 0.0, 1.0), 3.0) * 1.5;
	float h = sin(n2 * 6.0) * R * 0.035 * (0.5 + 0.5 * rim2) + cloud * R * 0.03;
	vec3 nrm = normalize(vec3(dir * slope * 2.6 - vec2(dFdx(h), dFdy(h)), 2.6));
	vec3 L = normalize(vec3(-0.45, -0.6, 0.75));
	float diff = clamp(dot(nrm, L), 0.0, 1.0);
	float spec = pow(clamp(dot(reflect(-L, nrm), vec3(0.0, 0.0, 1.0)), 0.0, 1.0), 28.0);
	float fres = pow(1.0 - nrm.z, 1.6);
	vec3 irid = 0.62 + 0.38 * cos(6.2831 * (n2 * 1.1 + tm * 0.02 + vec3(0.05, 0.38, 0.62)));
	vec3 lite = mix(base, vec3(0.85, 0.93, 1.0), 0.45);
	irid = mix(lite, irid, 0.4);

	vec3 deep = base * 0.28 + vec3(0.03, 0.05, 0.06);
	vec3 col = mix(deep, lite, 0.3 + 0.45 * cloud) * (0.7 + 0.4 * diff);
	float vv = fbm(w * 1.6 + vec2(3.1, tm * 0.04));
	float veil = exp(-abs(vv - 0.5) * 11.0);
	col += mix(lite, vec3(0.78, 0.7, 1.0), n2 * 0.5) * veil * 0.35;
	float caus = pow(0.5 + 0.5 * sin(n2 * 9.0 + cloud * 4.0 - tm * 0.2), 6.0);
	col += lite * caus * 0.2 * (0.4 + 0.6 * rim2);
	col += irid * (fres * 0.45 + rim * 0.6);
	col += vec3(1.0, 1.05, 1.1) * spec * 0.55;
	float a = 0.36 + 0.18 * cloud + 0.32 * rim + 0.15 * veil + 0.22 * fres + 0.25 * spec + 0.1 * caus;

	// Leuchthof außen
	float od = max(dn, 0.0);
	float halo = exp(-od / (R * 0.22 + 2.0)) * 0.16 + exp(-od / (R * 0.06 + 1.0)) * 0.2;
	halo *= 1.0 - smoothstep(0.25, 0.4, r - 1.0);
	vec3 outc = mix(lite * 0.9, col, inside);
	float outa = mix(halo, clamp(a, 0.0, 1.0), inside);
	return vec4(outc, outa * alpha);
}

vec4 nucleus(float r, float R, float seed, vec3 base, float alpha) {
	float tm = TIME + seed * 11.0;
	vec2 p = lp / max(R, 3.0) * 2.0 + seed * 5.0;
	float nd = r + (fbm(p * 1.2 + tm * 0.05) - 0.5) * 0.2;
	float inn = 1.0 - smoothstep(0.88, 1.0, nd);
	float swirl = fbm(p * 1.6 + vec2(nd * 3.0, tm * 0.08));
	float rings = mix(swirl, 0.5 + 0.5 * sin(nd * 12.0 + swirl * 9.0 - tm * 0.5), 0.45);
	vec3 dark = base * 0.55;
	vec3 lite = mix(base, vec3(1.0), 0.35) * 1.1;
	vec3 col = mix(dark, lite, rings * 0.6 + swirl * 0.4);
	// Hülle: heller Saum, dunkle Fuge davor
	col *= 1.0 - exp(-abs(nd - 1.02) * 26.0) * 0.3;
	col += lite * exp(-abs(nd - 0.93) * 16.0) * 0.45;
	float core = exp(-nd * nd * 10.0);
	col += mix(lite, vec3(1.0), 0.3) * core * 0.45;
	// Glanzlicht oben links
	vec2 hq = lp / max(R, 1.0) - vec2(-0.35, -0.4);
	col += vec3(1.1) * exp(-dot(hq, hq) * 30.0) * 0.6;
	float a = inn * (0.72 + 0.15 * rings) + core * 0.2;
	float glow = exp(-max(nd - 1.0, 0.0) * 9.0) * (1.0 - inn) * 0.3;
	col = mix(lite, col, inn);
	return vec4(col, clamp(a + glow, 0.0, 1.0) * alpha);
}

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
