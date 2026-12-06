shader_type canvas_item;
// Galeriestudie: Eine gemeinsame Distanzfläche erzeugt genau eine Außenmembran.
varying vec2 lp;
uniform float radien[48];
uniform vec4 achsen[5];
uniform vec4 farben[5];
uniform float phase;
uniform float biss;
uniform float variante;
uniform vec4 grund : source_color;
void vertex(){ lp = VERTEX; }
#include "res://assets/shaders/zellgewebe.gdshaderinc"

float verbinden(float a, float b, float k) {
	float h = max(k - abs(a-b), 0.0) / k;
	return min(a,b) - h*h*k*0.25;
}

vec2 lokal(int i, vec2 p) {
	vec2 v = p - achsen[i].xy;
	vec2 d = achsen[i].zw;
	return vec2(dot(v,d),dot(v,vec2(-d.y,d.x)));
}

float oval(vec2 p, vec2 r) {
	return (length(p/r)-1.0)*min(r.x,r.y);
}

float auslauf(vec2 p, float laenge, float mitte, float breite) {
	vec2 rand = vec2(max(-12.0-p.x,p.x-laenge), abs(p.y-mitte));
	return length(max(rand,vec2(0.0))) - breite;
}

void fragment() {
	vec2 p = lp;
	float a = fract(atan(p.y,p.x)/6.2831853+1.0)*48.0;
	int i = int(a)%48;
	float R = mix(radien[i],radien[(i+1)%48],fract(a));
	float rumpf = length(p)-R;
	vec2 k = lokal(0,p);
	float L = mix(25.0,33.0,0.55);
	float u = clamp(k.x/L,0.0,1.0);
	float bogen = (mix(5.4,8.0,0.55)*sin(3.14159*u)+3.6*(1.0-u)+mix(3.0,4.7,0.55)*u)*(1.0-0.93*biss*u);
	float kiefer = auslauf(vec2(k.x,abs(k.y)),L,bogen,(1.0-u)*(4.6+1.2*0.55)+0.4);
	// Kleine nach innen gerichtete Höcker auf den beiden Kauleisten.
	float zahnreihe = pow(max(0.0,cos((k.x-10.0)*.89)),2.0)*smoothstep(6.0,10.0,k.x)*(1.0-smoothstep(21.0,26.0,k.x));
	kiefer -= 1.65*zahnreihe*(1.0-smoothstep(-1.3,1.3,abs(k.y)-bogen));
	vec2 g = lokal(1,p);
	float dr = oval(g-vec2(1.0,0.0),vec2(11.0+2.0*biss,6.1+0.55));
	float kanal = auslauf(g,14.0+5.0*0.55,1.7*sin(g.x*.12),1.75);
	float druese = verbinden(dr,kanal,3.0);
	vec2 z = lokal(2,p);
	float len = 42.0+6.0*0.55;
	float v = clamp(z.x/len,0.0,1.0);
	float schwung = sin(v*5.7-phase*3.1)*(6.0+3.0*0.55)*v;
	float geissel = auslauf(z,len,schwung,0.45+5.0*pow(1.0-v,1.5));
	vec2 f = lokal(3,p);
	float fl = 21.0+8.0*0.55;
	float w = clamp(f.x/fl,0.0,1.0);
	float saumbogen = -4.5*sin(3.14159*w)+w*w*(4.5+1.5*sin(phase*2.0));
	float saum = auslauf(f,fl,saumbogen,(1.0-w)*(6.3+4.0*sin(w*3.14))+0.45);
	float haut = verbinden(verbinden(verbinden(verbinden(rumpf,kiefer,9.0),druese,8.5),geissel,10.0),saum,11.0);
	float anteil = smoothstep(-8.0,6.0,rumpf);
	float rand = mix(R,8.0,anteil);
	vec3 basis = grund.rgb;
	basis = mix(basis,farben[0].rgb,.48*smoothstep(1.0,L,k.x)*(1.0-smoothstep(0.0,4.0,kiefer)));
	float sekret = exp(-dot((g-vec2(1.5,0.0))/vec2(6.4,3.7),(g-vec2(1.5,0.0))/vec2(6.4,3.7)));
	basis = mix(basis,farben[1].rgb,.7*sekret);
	vec2 m = lokal(4,p);
	m.y += 1.8*sin(m.x*.18);
	float organ = oval(m,vec2(10.0,4.7));
	float falten = .5+.5*cos(m.x*1.04+sin(m.y*.6)*1.6);
	float innen = 1.0-smoothstep(-1.3,1.4,organ);
	basis = mix(basis,farben[4].rgb,innen*(.25+.34*falten));
	vec2 normal = normalize(p+vec2(.0001));
	vec4 hautfarbe = tissue(max(0.0,1.0+haut/rand),rand,.31,basis,1.0,R,normal);
	hautfarbe.rgb = mix(hautfarbe.rgb, mix(hautfarbe.rgb,farben[4].rgb,.40)*(.81+.29*falten),innen*.84);
	hautfarbe.rgb += innen*((falten-.45)*.15+exp(-abs(organ+.5)*1.6)*.12);
	hautfarbe.rgb = mix(hautfarbe.rgb,farben[1].rgb*.83,sekret*.46);
	hautfarbe.rgb += sekret*(.025+.055*cos(g.x*1.45+g.y*.85));
	// Der Ansatz trägt das Plasma des Körpers. Erst distal wird das eigene Material sichtbar.
	float staerke = mix(.57,.84,variante);
	float schneide = smoothstep(2.0,15.0,k.x)*(1.0-smoothstep(-.4,.8,kiefer));
	float grat = exp(-abs(abs(k.y)-bogen+.75)*1.3);
	vec3 horn = mix(farben[0].rgb,vec3(1.0,.90,.70),.26)*(.50+.42*grat+.16*u);
	hautfarbe.rgb = mix(hautfarbe.rgb,horn,staerke*schneide);
	float tasche = oval(g-vec2(1.2,0.0),vec2(9.2,4.7));
	float kammer = 1.0-smoothstep(-1.4,1.4,tasche);
	float lappen = exp(-dot((g-vec2(2.5,-.9))/vec2(2.8,1.8),(g-vec2(2.5,-.9))/vec2(2.8,1.8)))
		+.67*exp(-dot((g-vec2(-2.2,1.0))/vec2(2.4,1.6),(g-vec2(-2.2,1.0))/vec2(2.4,1.6)));
	vec3 saft = mix(farben[1].rgb,grund.rgb,.19)*(.42+.51*lappen+.23*exp(-abs(tasche+.6)));
	hautfarbe.rgb = mix(hautfarbe.rgb,saft,staerke*kammer);
	float ader = exp(-abs(z.y-schwung)*1.1)*smoothstep(-2.0,9.0,z.x)*(1.0-smoothstep(-.3,.8,geissel));
	hautfarbe.rgb = mix(hautfarbe.rgb,farben[2].rgb*.86,ader*staerke);
	float faecher = smoothstep(-1.0,8.0,f.x)*(1.0-smoothstep(-.5,1.0,saum));
	float rippen = pow(.5+.5*cos(f.x*.83+(f.y-saumbogen)*.71),3.0);
	hautfarbe.rgb = mix(hautfarbe.rgb,farben[3].rgb*(.48+.38*rippen+.10*w),staerke*faecher);
	hautfarbe.rgb = mix(hautfarbe.rgb,mix(farben[4].rgb,grund.rgb,.25)*(.49+.44*falten),staerke*innen);
	hautfarbe.a = mix(hautfarbe.a,.94,staerke*max(max(kammer,innen),schneide));
	vec4 kern = nucleus(length(p/vec2(13.6,11.84)),13.0,.37,mix(grund.rgb,vec3(.62,.45,1.0),.55),1.0);
	float alpha = kern.a + hautfarbe.a*(1.0-kern.a);
	COLOR = vec4((kern.rgb*kern.a + hautfarbe.rgb*hautfarbe.a*(1.0-kern.a))/max(alpha,.00001),alpha);
}
