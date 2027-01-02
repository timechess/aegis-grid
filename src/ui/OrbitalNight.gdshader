shader_type canvas_item;
render_mode unshaded;

uniform float time_s;
uniform vec2 origin;
uniform float phase;
varying vec2 position;

void vertex() {
	position = VERTEX - origin;
}

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031, .11369, .13787));
	v += dot(v, v.yzx + 19.19);
	return fract((v.x + v.y) * v.z);
}

float field(vec2 p) {
	vec2 i = floor(p);
	vec2 a = fract(p);
	a = a*a*(3.-2.*a);
	return mix(mix(hash(i),hash(i+vec2(1,0)),a.x),
		mix(hash(i+vec2(0,1)),hash(i+1.),a.x),a.y);
}

float cloud(vec2 p) {
	float f = 0.;
	float weight = .51;
	for (int i = 0; i < 5; i++) {
		f += field(p)*weight;
		p = mat2(vec2(1.69,1.17),vec2(-1.17,1.69))*p+8.4;
		weight *= .5;
	}
	return f;
}

vec3 stars(vec2 p, float pitch, float density) {
	vec2 cell = floor(p/pitch);
	float k = hash(cell);
	vec2 delta = mod(p,pitch)-pitch*(.2+.6*vec2(hash(cell+41.),hash(cell+4.)));
	float r = dot(delta,delta);
	float core = exp(-r*(1.9-1.35*k));
	float bloom = exp(-sqrt(r)*.39);
	float rays = exp(-abs(delta.x*delta.y)*.9-length(delta)*.24);
	float light = core*(.8+k)+step(.984,k)*(.35*bloom+1.1*rays);
	return step(1.-density,k)*light*mix(vec3(.55,.76,1.),vec3(1.,.82,.58),hash(cell+1.));
}

void fragment() {
	vec2 p = position;
	float t = time_s*.018;
	vec2 normal = p - vec2(1640.,1946.);
	float d = length(normal)-1770.;
	float lon = atan(normal.x,-normal.y)*1770.;
	float dawn = exp(-abs(lon+1620.)*.0046);
	vec3 sky = vec3(.009,.023,.064);
	vec3 rim = mix(vec3(.12,.56,1.),vec3(1.42,.57,.21),dawn);
	if (d > -3.) {
		vec2 q = vec2(lon*.0024,d*.006);
		float mist = cloud(q+vec2(phase,t*.15));
		float band = d-121.-86.*sin(lon*.004+phase)-mist*98.;
		float dust = cloud(q*3.+vec2(0.,mist*4.));
		sky += vec3(.085,.135,.32)*pow(mist,2.) + vec3(.08,.045,.14)*dust*mist;
		float ridge = exp(-abs(band)*.011);
		sky += mix(vec3(.03,.12,.44),vec3(.02,.45,.55),mist)*ridge*dust;
		float rays = field(vec2(lon*.06+t,1.+d*.0009));
		sky += vec3(.02,.21,.23)*rays*ridge*exp(-abs(band-20.)*.018);
		vec2 s = p+phase*91.;
		sky += stars(s,18.,.3)*.42 + stars(s+122.,57.,.52)*.85;
		sky += rim*(.35*exp(-abs(d)*.021)+.86*exp(-abs(d)*.12));
	}
	if (d < 0.) {
		float depth = sqrt(abs(d)*600.);
		vec2 uv = vec2(lon+t*13.,depth);
		float land = cloud(uv*.005+phase);
		float storm = cloud(uv*.018+land*3.);
		float fog = smoothstep(.38,.82,storm)*(.2+land);
		float city = pow(field(uv*.18),3.)*pow(hash(floor(uv*.65)),3.)*smoothstep(.51,.67,land)*smoothstep(.3,.61,storm);
		vec3 surface = vec3(.006,.018,.051)+vec3(.018,.06,.115)*(land+fog);
		surface += vec3(1.42,.73,.28)*city;
		surface += (rim*.62+vec3(.2,.32,.45)*fog)*exp(d*.017);
		sky = mix(sky,surface,smoothstep(0.,3.,-d));
	}
	vec2 sun = vec2(lon+1620.,d);
	sky += vec3(1.,.53,.19)*(.85*exp(-length(sun)*.009)+1.75*exp(-length(sun*vec2(.55,1.7))*.036));
	sky += vec3(.68,.92,1.)*exp(-abs(d)*.53);
	// Let the horizon read as one narrow source through the glazing.
	float falloff = smoothstep(0.,300.,abs(d));
	sky *= mix(.84,.57,falloff)+.15*dawn;
	sky += vec3(.94,.65,.38)*exp(-length(sun*vec2(.23,2.4))*.054);
	sky += (hash(floor(p))-.5)*.013;
	COLOR = vec4(sky,1.);
}
