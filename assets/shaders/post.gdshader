shader_type canvas_item;
// Okular-Nachbearbeitung: runde Vignette, Farbsäume am Rand (chromatische Aberration),
// leichtes Filmkorn. Liegt über der Spielwelt, unter HUD und Menüs.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float aberration = 1.4;
uniform float vignette = 1.0;
uniform float grain = 0.035;
uniform float ocular = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	float aspect = px.y / px.x;
	vec2 c = uv - 0.5;
	vec2 ca = vec2(c.x * aspect, c.y);
	float d = length(ca);
	// Farbsäume nehmen zum Rand hin zu
	vec2 off = c * px * aberration * 60.0 * d * d;
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;
	// Runder Okularrand mit weichem Abfall
	float rad = 0.62 * aspect * 0.5 + 0.18;
	float vig = 1.0 - smoothstep(rad * 0.55, rad * 1.02, d) * 0.85 * vignette;
	float rim = smoothstep(rad * 0.98, rad * 1.12, d) * ocular;
	col *= vig;
	col = mix(col, vec3(0.0, 0.005, 0.01), rim);
	// Filmkorn (zeitlich wechselnd)
	float g = hash(uv * 911.0 + fract(TIME * 7.13)) - 0.5;
	col += g * grain;
	COLOR = vec4(col, 1.0);
}
