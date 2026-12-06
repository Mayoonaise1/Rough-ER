shader_type canvas_item;
// Blutgefäß des Endbosses: Gewebe mit Fettzellen und Kapillaren, dreischichtige Gefäßwand
// (Bindegewebe, glatte Muskulatur, Endothel mit Zellkernen) und strömendes Plasma.
// Die Gefäßäste kommen als Kapseln (a, b, Radius) aus scripts/immune_fight.gd.

uniform vec4 segs[8];
uniform float rads[8];
uniform int nseg = 8;
uniform vec4 outlet = vec4(0.0, -900.0, 0.0, -1500.0);
uniform float outlet_r = 125.0;
uniform float mouth_y = -930.0;
uniform float pulse = 0.0;
uniform float wall = 40.0;

varying vec2 wp;

void vertex() {
	wp = VERTEX;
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

// x: Abstand zur Zellmitte, y: Abstand zur Zellgrenze
vec2 cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + hash2(i + g) - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec2(d1, d2 - d1);
}

float capsule(vec2 p, vec2 a, vec2 b, out vec2 dir, out float along) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.001), 0.0, 1.0);
	dir = normalize(ba);
	along = h * length(ba);
	return length(pa - ba * h);
}

void fragment() {
	vec2 p = wp;
	float wob = (noise(p * 0.006 + TIME * 0.05) - 0.5) * 22.0 + pulse * 5.0;
	float dl = 1e5;
	vec2 dir = vec2(0.0, -1.0);
	vec2 dsum = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		if (i >= nseg) {
			break;
		}
		vec2 dd;
		float al;
		float d = capsule(p, segs[i].xy, segs[i].zw, dd, al) - rads[i];
		dl = min(dl, d);
		// Strömungsrichtung weich gemischt (Blut fließt zum Auslauf, also nach oben)
		dd *= sign(-dd.y + 0.001);
		dsum += dd * exp(-max(d, -400.0) / 90.0);
	}
	vec2 od;
	float oal;
	float dout = capsule(p, outlet.xy, outlet.zw, od, oal) - outlet_r;
	bool in_out = dout < dl && p.y < mouth_y;
	float d = min(dl, dout) - wob;
	dir = normalize(dsum + vec2(0.0, -0.0001));
	vec2 perp = vec2(-dir.y, dir.x);
	vec3 col;
	if (d < 0.0) {
		// Plasma: Strömungsschlieren längs des Gefäßes, Blutplättchen
		float depth = clamp(-d / 220.0, 0.0, 1.0);
		vec2 fq = vec2(dot(p, dir) * 0.006 + TIME * 0.5, dot(p, perp) * 0.02);
		float flow = fbm(fq);
		float flow2 = fbm(fq * 2.3 + 4.0);
		col = mix(vec3(0.05, 0.2, 0.22), vec3(0.015, 0.09, 0.11), depth);
		col += vec3(0.08, 0.25, 0.26) * pow(flow, 3.0) * 0.8 + vec3(0.1, 0.2, 0.2) * flow2 * 0.15;
		vec2 gq = vec2(dot(p, dir) * 0.05 + TIME * 3.0, dot(p, perp) * 0.05);
		vec2 gi = floor(gq);
		vec2 gf = fract(gq) - 0.5;
		float plt = step(0.93, hash(gi)) * exp(-dot(gf, gf) * 30.0);
		col += vec3(0.55, 0.4, 0.45) * plt * 0.35;
		// Wandnähe: Licht fällt durch das Endothel
		col += vec3(0.25, 0.08, 0.1) * exp(d / 14.0) * 0.6;
		if (in_out) {
			col = mix(col, vec3(0.008, 0.05, 0.065) * (0.8 + 0.4 * flow), 0.85);
		}
	} else if (d < wall) {
		float u = d / wall;
		// Wölbung der Wand: Licht von oben links
		float h = sin(u * 3.1416);
		vec2 g = vec2(dFdx(d), dFdy(d));
		float lit = clamp(0.55 + dot(normalize(g + 0.0001), vec2(0.45, 0.6)) * 0.3 * (1.0 - u * 2.0), 0.0, 1.0);
		vec2 cq = vec2(dot(p, dir) * 0.03, dot(p, perp) * 0.09);
		if (u < 0.28) {
			// Endothel: flache Zellen mit länglichen Kernen
			vec2 c = cells(cq);
			col = vec3(0.62, 0.24, 0.28) * (0.8 + 0.3 * fbm(p * 0.05));
			col = mix(col, vec3(0.42, 0.14, 0.32), (1.0 - smoothstep(0.12, 0.2, c.x)) * 0.8);
			col += vec3(0.9, 0.5, 0.55) * (1.0 - smoothstep(0.0, 0.05, c.y)) * 0.25;
		} else if (u < 0.6) {
			// glatte Muskulatur: feine Ringstreifen quer zum Gefäß
			float st = 0.5 + 0.5 * sin(dot(p, dir) * 0.2 + fbm(p * 0.03) * 6.0);
			col = mix(vec3(0.38, 0.09, 0.13), vec3(0.55, 0.16, 0.2), st);
		} else {
			// Bindegewebe: verwobene Fasern
			float fib = pow(1.0 - abs(fbm(p * 0.04 + dir * 3.0) * 2.0 - 1.0), 6.0);
			col = vec3(0.26, 0.06, 0.09) + vec3(0.35, 0.15, 0.16) * fib * 0.6;
		}
		col *= 0.6 + 0.6 * lit;
		// feuchter Glanz an der Innenkante
		col += vec3(1.0, 0.6, 0.65) * exp(-d / 2.5) * 0.45 + vec3(0.6, 0.3, 0.35) * h * 0.08;
	} else {
		// Gewebe: Fettzellen, Kapillaren, Bindegewebsfasern
		float far = clamp((d - wall) / 300.0, 0.0, 1.0);
		vec2 c = cells(p * 0.012);
		float membrane = 1.0 - smoothstep(0.0, 0.06, c.y);
		col = mix(vec3(0.12, 0.035, 0.055), vec3(0.08, 0.025, 0.05), far);
		col += vec3(0.18, 0.07, 0.08) * (1.0 - c.x) * 0.35;
		col += vec3(0.32, 0.13, 0.15) * membrane * 0.25 * (1.0 - far * 0.6);
		float cap = pow(1.0 - abs(fbm(p * 0.006 + 3.0) * 2.0 - 1.0), 18.0);
		col += vec3(0.45, 0.05, 0.08) * cap * 0.25;
		float fib = pow(1.0 - abs(fbm(p * 0.02 + 9.0) * 2.0 - 1.0), 10.0);
		col += vec3(0.25, 0.12, 0.14) * fib * 0.2;
		// Schatten, den das Gefäß wirft
		col *= 0.55 + 0.45 * smoothstep(0.0, 60.0, d - wall);
	}
	COLOR = vec4(col, 1.0);
}
