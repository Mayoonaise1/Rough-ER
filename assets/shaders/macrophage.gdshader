shader_type canvas_item;
// Fresszelle des Endbosses, pro Pixel berechnet statt aus Polygonen gezeichnet:
// Körper und Fangarme als weich verschmolzene Distanzfelder mit ausgefranstem Rand,
// milchig durchscheinendes Plasma, schillernder Membranrand und feine Falten aus
// verzerrtem Rauschen, leuchtender violetter Kern, gläserne Vakuolen, Granula und
// die goldene Membranfalte (Trefferzone) mit drei Kerben.

uniform float R = 165.0;
uniform float rot = 0.0;
uniform float tm = 0.0;
uniform float pulse = 0.0;
uniform float alpha = 1.0;
uniform float flash = 0.0;
uniform float arm_k = 0.0;
uniform vec2 arm_a[4];
uniform vec2 arm_b[4];
uniform float fold_dir = 0.0;
uniform float fold_open = 0.0;
uniform float fold_show = 0.0;
uniform vec3 notches = vec3(-1.0);
uniform vec2 nuc = vec2(0.0);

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
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

float cone(vec2 p, vec2 a, vec2 b, float ra, float rb) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.001), 0.0, 1.0);
	return length(pa - ba * h) - mix(ra, rb, h);
}

float body_r(float a) {
	float r = R * (1.0 + 0.08 * sin(3.0 * a + tm * 0.9) + 0.06 * sin(5.0 * a - tm * 1.3)
		+ 0.03 * sin(9.0 * a + tm * 2.0) + 0.018 * sin(17.0 * a - tm * 3.0));
	float fwd = cos(a - rot);
	r *= 1.0 + 0.1 * fwd - arm_k * 0.14 * max(0.0, -fwd);
	return r * (1.0 + pulse * 0.02);
}

float scene(vec2 p) {
	float d = length(p) - body_r(atan(p.y, p.x));
	if (arm_k > 0.02) {
		for (int i = 0; i < 3; i++) {
			float w0 = mix(46.0, 30.0, float(i) / 3.0);
			float w1 = mix(46.0, 30.0, float(i + 1) / 3.0);
			d = smin(d, cone(p, arm_a[i], arm_a[i + 1], w0, w1), 34.0);
			d = smin(d, cone(p, arm_b[i], arm_b[i + 1], w0, w1), 34.0);
		}
	}
	return d;
}

void fragment() {
	vec2 p = lp;
	float d = scene(p);
	if (d > 170.0) {
		discard;
	}
	float ang = atan(p.y, p.x);
	// weicher Rand mit dicken, tropfenden Ausstülpungen (nur nach außen)
	float n1 = fbm(p * 0.009 + vec2(tm * 0.05, -tm * 0.035));
	float lob = fbm(vec2(ang * 3.2, tm * 0.12) + n1);
	float bulge = smoothstep(0.45, 0.8, lob) * 26.0 * smoothstep(-60.0, 0.0, -d) ;
	float sm = noise(p * 0.012 + vec2(tm * 0.08, 0.0)) * 0.7 + noise(p * 0.025 - vec2(0.0, tm * 0.1)) * 0.3;
	float dn = d - bulge + (sm - 0.5) * 14.0;
	float inside = 1.0 - smoothstep(-5.0, 5.0, dn);
	float e = max(-dn, 0.0);
	float rim = exp(-e / 12.0);
	float rim2 = exp(-e / 55.0);

	// verzerrtes Rauschen: seidige Schlieren wie Licht in Gallerte
	vec2 w = p * 0.007 + vec2(fbm(p * 0.009 + tm * 0.025), fbm(p * 0.009 - tm * 0.03 + 5.0)) * 2.2;
	float n2 = fbm(w * 1.4);
	float cloud = fbm(p * 0.01 + w * 1.1);
	float h = sqrt(clamp(e / 100.0, 0.0, 1.0)) * 46.0 + sin(n2 * 6.0) * 5.0 * (0.5 + 0.5 * rim2) + cloud * 4.0;
	vec3 nrm = normalize(vec3(-dFdx(h), -dFdy(h), 2.6));
	vec3 L = normalize(vec3(-0.45, -0.6, 0.75));
	float diff = clamp(dot(nrm, L), 0.0, 1.0);
	float spec = pow(clamp(dot(reflect(-L, nrm), vec3(0.0, 0.0, 1.0)), 0.0, 1.0), 28.0);
	float fres = pow(1.0 - nrm.z, 1.6);
	// Perlmutt: türkis, flieder, mintgrün
	vec3 irid = 0.62 + 0.38 * cos(6.2831 * (n2 * 1.1 + ang * 0.1 + tm * 0.02 + vec3(0.05, 0.38, 0.62)));
	irid = mix(vec3(0.62, 0.82, 0.95), irid, 0.55);

	// durchscheinendes, leicht türkises Plasma
	vec3 deep = vec3(0.16, 0.30, 0.40);
	vec3 milk = vec3(0.55, 0.72, 0.82);
	vec3 col = mix(deep, milk, 0.35 + 0.45 * cloud) * (0.7 + 0.4 * diff);
	// innere Membranlappen: große, überlappende Schleier mit hellen Kanten
	float vv = fbm(w * 1.7 + vec2(3.1, tm * 0.04));
	float veil = exp(-abs(vv - 0.5) * 11.0);
	float veil2 = exp(-abs(fbm(w * 3.1 + 7.0) - 0.5) * 16.0) * 0.5;
	col += mix(vec3(0.55, 0.75, 0.9), vec3(0.78, 0.68, 1.0), n2) * (veil * 0.42 + veil2 * 0.25);
	// sanfte Lichtbänder (Kaustik)
	float caus = pow(0.5 + 0.5 * sin(n2 * 9.0 + cloud * 4.0 - tm * 0.2), 6.0);
	col += vec3(0.7, 0.9, 1.0) * caus * 0.22 * (0.4 + 0.6 * rim2);
	col += irid * (fres * 0.45 + rim * 0.55);
	col += vec3(1.0, 1.05, 1.1) * spec * 0.55;
	float a = 0.34 + 0.18 * cloud + 0.3 * rim + 0.18 * veil + 0.22 * fres + 0.25 * spec + 0.12 * caus;

	// großer Kern: eigene Hülle, wolkig-konzentrisches Inneres, leuchtende Mitte
	vec2 q = p - nuc;
	float ca = cos(rot + 0.4);
	float sa = sin(rot + 0.4);
	q = vec2(ca * q.x + sa * q.y, -sa * q.x + ca * q.y);
	float nd = length(q / vec2(0.44 * R, 0.36 * R));
	nd += (fbm(p * 0.022 + tm * 0.04) - 0.5) * 0.22;
	float nuc_in = 1.0 - smoothstep(0.9, 1.0, nd);
	float swirl = fbm(q * 0.05 + vec2(nd * 3.0, tm * 0.06));
	float rings = 0.5 + 0.5 * sin(nd * 15.0 + swirl * 11.0 - tm * 0.4);
	rings = mix(swirl, rings, 0.45);
	vec3 ncol = mix(vec3(0.36, 0.30, 0.66), vec3(0.72, 0.62, 0.98), rings * 0.6 + swirl * 0.4);
	col = mix(col, ncol, nuc_in * 0.78);
	a = max(a, nuc_in * (0.55 + 0.15 * rings));
	// Kernhülle: heller Saum mit dunkler Fuge davor
	col *= 1.0 - exp(-abs(nd - 1.04) * 26.0) * 0.35;
	col += vec3(0.75, 0.72, 1.05) * exp(-abs(nd - 0.95) * 18.0) * 0.6;
	float core = exp(-nd * nd * 9.0);
	col += vec3(1.5, 1.3, 1.8) * core * 1.1 + vec3(0.6, 0.45, 0.9) * exp(-nd * nd * 2.5) * 0.35;
	a = max(a, core * 0.9);

	// gläserne Vakuolen (weich, perlig)
	for (int i = 0; i < 7; i++) {
		float fi = float(i);
		float va = rot + 0.6 + fi * 0.85 + sin(tm * 0.5 + fi) * 0.1;
		vec2 vc = vec2(cos(va), sin(va)) * R * (0.56 + 0.2 * sin(fi * 1.7));
		float vr = 9.0 + mod(fi, 3.0) * 6.5;
		float vd = length(p - vc) - vr;
		float fill = 1.0 - smoothstep(-2.0, 1.5, vd);
		float rr = clamp(length(p - vc) / vr, 0.0, 1.0);
		vec3 pearl = mix(vec3(0.85, 0.92, 0.95), irid * vec3(0.8, 0.95, 1.05), rr * rr) * (0.6 + 0.5 * (1.0 - rr) + 0.4 * pow(rr, 6.0));
		col = mix(col, pearl, fill * 0.7);
		col += vec3(0.8, 0.92, 1.0) * exp(-abs(vd) / 2.2) * 0.55;
		vec2 hl = vc + vec2(-0.3, -0.35) * vr;
		col += vec3(1.3, 1.3, 1.2) * exp(-dot(p - hl, p - hl) / (vr * vr * 0.05)) * 0.8;
		a = max(a, fill * 0.7);
	}

	// Granula-Haufen (Lysosomen)
	float ga = rot + 2.4;
	vec2 gc = vec2(cos(ga), sin(ga)) * R * 0.45;
	col += vec3(1.0, 0.95, 0.7) * exp(-dot(p - gc, p - gc) / 500.0) * 0.25;
	for (int i = 0; i < 11; i++) {
		float fi = float(i);
		vec2 bp = gc + vec2(cos(fi * 2.4), sin(fi * 2.4)) * (3.0 + mod(fi, 4.0) * 5.0);
		float bd = length(p - bp);
		float ball = 1.0 - smoothstep(3.0, 5.0, bd);
		col = mix(col, vec3(1.0, 0.96, 0.82) * (1.15 - bd * 0.1), ball * 0.8);
		col += vec3(0.9, 0.85, 0.6) * exp(-bd * bd / 40.0) * 0.15;
		a = max(a, ball * 0.8);
	}

	// goldene Membranfalte: glühende Sichel mit Funken
	float fdiff = abs(atan(sin(ang - fold_dir), cos(ang - fold_dir)));
	float half_w = 0.55;
	float gold = 0.0;
	float gglow = 0.0;
	float es = max(-(d - bulge * 0.6), 0.0);
	if (fdiff < half_w * 1.3) {
		float prof = cos(clamp(fdiff / half_w, 0.0, 1.0) * 1.5708);
		float th = R * (0.07 + 0.12 * fold_open) * prof;
		gold = (1.0 - smoothstep(th - 2.5, th + 2.5, es - 4.0)) * smoothstep(0.0, 4.0, es) * smoothstep(half_w, half_w * 0.8, fdiff) * inside;
		gglow = exp(-max(es - th, 0.0) / 14.0) * prof * inside;
		for (int j = 0; j < 3; j++) {
			float hpk = j == 0 ? notches.x : (j == 1 ? notches.y : notches.z);
			if (hpk < 0.0) {
				continue;
			}
			float nang = fold_dir - half_w * 0.6 + half_w * 0.6 * float(j);
			float ndiff = abs(atan(sin(ang - nang), cos(ang - nang))) * length(p);
			float cut = 1.0 - smoothstep(2.0, 4.5, ndiff);
			cut *= 1.0 - smoothstep(R * 0.2, R * 0.24, e);
			if (hpk <= 0.0) {
				col += vec3(2.4, 1.0, 0.25) * cut * 1.1;
			} else {
				gold *= 1.0 - cut * 0.9;
			}
		}
	}
	// innen dunkler Bernstein, außen heller Goldrand, darin funkelnde Punkte
	float gt = clamp(es / max(R * (0.07 + 0.12 * fold_open), 1.0), 0.0, 1.0);
	vec3 gcol = mix(vec3(1.9, 1.05, 0.3), vec3(0.75, 0.32, 0.08), gt * 0.7);
	vec2 sg = floor(p / 7.0);
	float spark = step(0.9, hash(sg)) * exp(-dot(fract(p / 7.0) - 0.5, fract(p / 7.0) - 0.5) * 40.0);
	spark *= 0.5 + 0.5 * sin(tm * 3.0 + hash(sg + 3.0) * 20.0);
	gcol += vec3(2.0, 1.6, 0.9) * spark * 0.9;
	float gvis = mix(0.4 * fold_show, 1.0, fold_open);
	col = mix(col, gcol * (0.8 + 0.4 * diff), gold * gvis);
	col += vec3(0.9, 0.5, 0.15) * gglow * gvis * 0.35 * (1.0 - gold);
	a = max(a, gold * gvis * 0.95);

	// Leuchthof außerhalb der Membran; bei offener Falte goldenes Glimmen
	float od = max(dn, 0.0);
	float halo = exp(-od / 34.0) * 0.16 + exp(-od / 8.0) * 0.18;
	vec3 hcol = vec3(0.5, 0.72, 0.85);
	float gnear = (1.0 - smoothstep(0.0, half_w * 1.3, fdiff)) * fold_open;
	hcol = mix(hcol, vec3(2.2, 1.3, 0.4), gnear);
	halo *= 1.0 + gnear * 1.5;

	col += vec3(1.5) * flash * 0.4;
	vec3 outc = mix(hcol, col, inside);
	float outa = mix(halo, clamp(a, 0.0, 1.0), inside) * alpha;
	COLOR = vec4(outc, outa);
}
